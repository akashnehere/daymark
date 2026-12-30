import {
  resolvedDefaultIncrement,
  type DaymarkSnapshot,
  type Habit,
  type HabitLog,
  type LogStatus
} from "./domainModels";
import { todayDateKey, type LocalDateKey } from "./localDateKey";

export type QuickRecordAction =
  | { type: "toggle_checkbox" }
  | { type: "add_default" }
  | { type: "add_amount"; delta: number }
  | { type: "set_value"; value: number; explicitStatus?: LogStatus }
  | { type: "mark_complete" }
  | { type: "skip_today" }
  | { type: "reset_today" };

export interface QuickRecordResult {
  habit: Habit;
  log: HabitLog;
  deltaApplied?: number;
}

export function parsePositiveAmount(rawText: string): number | null {
  let cleaned = rawText.trim();
  if (cleaned.startsWith("+")) {
    cleaned = cleaned.slice(1).trim();
  }
  if (!cleaned) return null;
  const normalized = cleaned.replace(/,/g, ".");
  const value = Number(normalized);
  if (!Number.isFinite(value) || value <= 0) return null;
  return Math.round(value * 100) / 100;
}

export function computeNextLog(
  habit: Habit,
  existingLog: HabitLog | undefined,
  action: QuickRecordAction,
  date: LocalDateKey = todayDateKey(),
  nowISO: string = new Date().toISOString()
): QuickRecordResult {
  const activeBase = existingLog?.status === "skipped" ? 0 : (existingLog?.value ?? 0);
  const logId = existingLog?.id ?? crypto.randomUUID();

  let value = 0;
  let status: LogStatus = "pending";
  let deltaApplied: number | undefined;

  switch (action.type) {
    case "toggle_checkbox": {
      const currentlyDone =
        existingLog?.status === "completed" ||
        (activeBase >= habit.targetValue && existingLog?.status !== "skipped");
      value = currentlyDone ? 0 : habit.targetValue;
      status = currentlyDone ? "pending" : "completed";
      break;
    }
    case "add_default": {
      if (habit.trackingType === "checkbox") {
        value = 1;
        status = "completed";
        deltaApplied = 1;
      } else {
        const step = resolvedDefaultIncrement(habit);
        value = Math.max(0, Math.round((activeBase + step) * 100) / 100);
        status = value >= habit.targetValue ? "completed" : "partial";
        deltaApplied = step;
      }
      break;
    }
    case "add_amount": {
      const next = Math.max(0, Math.round((activeBase + action.delta) * 100) / 100);
      value = next;
      status = next >= habit.targetValue ? "completed" : next > 0 ? "partial" : "pending";
      deltaApplied = action.delta;
      break;
    }
    case "set_value": {
      const clamped = Math.max(0, Math.round(action.value * 100) / 100);
      value = clamped;
      if (action.explicitStatus) {
        status = action.explicitStatus;
      } else if (clamped >= habit.targetValue) {
        status = "completed";
      } else if (clamped > 0) {
        status = "partial";
      } else {
        status = "pending";
      }
      break;
    }
    case "mark_complete": {
      value = habit.trackingType === "checkbox" ? 1 : Math.max(activeBase, habit.targetValue);
      status = "completed";
      break;
    }
    case "skip_today": {
      value = 0;
      status = "skipped";
      break;
    }
    case "reset_today": {
      value = 0;
      status = "pending";
      break;
    }
  }

  const completedAt = status === "completed" ? (existingLog?.completedAt ?? nowISO) : null;
  const log: HabitLog = {
    id: logId,
    habitId: habit.id,
    logDate: date,
    value,
    status,
    completedAt,
    updatedAt: nowISO
  };

  return { habit, log, deltaApplied };
}

export function applyQuickRecordToSnapshot(
  snapshot: DaymarkSnapshot,
  habitId: string,
  action: QuickRecordAction,
  date: LocalDateKey = todayDateKey()
): { snapshot: DaymarkSnapshot; result: QuickRecordResult } | null {
  const habit = snapshot.habits.find((h) => h.id === habitId);
  if (!habit) return null;

  const existing = snapshot.logsByHabit[habitId]?.[date];
  const result = computeNextLog(habit, existing, action, date);

  const nextLogsForHabit = {
    ...(snapshot.logsByHabit[habitId] ?? {}),
    [date]: result.log
  };

  return {
    snapshot: {
      ...snapshot,
      logsByHabit: {
        ...snapshot.logsByHabit,
        [habitId]: nextLogsForHabit
      }
    },
    result
  };
}
