import {
  CURRENT_BACKUP_SCHEMA_VERSION,
  type DaymarkBackup,
  type DaymarkSnapshot,
  type HabitLog
} from "./domainModels";

export function validateBackup(backup: DaymarkBackup): void {
  if (
    typeof backup.schemaVersion !== "number" ||
    backup.schemaVersion < 1 ||
    backup.schemaVersion > CURRENT_BACKUP_SCHEMA_VERSION
  ) {
    throw new Error(`Unsupported backup schema version: ${String(backup.schemaVersion)}`);
  }

  const habitIds = new Set<string>();
  for (const habit of backup.habits) {
    if (!habit.name || !habit.name.trim()) {
      throw new Error(`Habit ${habit.id} has an empty name`);
    }
    if (typeof habit.targetValue !== "number" || habit.targetValue <= 0) {
      throw new Error(`Habit ${habit.id} has an invalid target value`);
    }
    habitIds.add(habit.id);
  }

  for (const schedule of backup.schedules) {
    if (!habitIds.has(schedule.habitId)) {
      throw new Error(`Schedule references unknown habit ${schedule.habitId}`);
    }
  }
  for (const log of backup.logs) {
    if (!habitIds.has(log.habitId)) {
      throw new Error(`Log references unknown habit ${log.habitId}`);
    }
  }
  for (const reminder of backup.reminders) {
    if (!habitIds.has(reminder.habitId)) {
      throw new Error(`Reminder references unknown habit ${reminder.habitId}`);
    }
  }
}

export function snapshotToBackup(snapshot: DaymarkSnapshot, nowISO: string = new Date().toISOString()): DaymarkBackup {
  const schedules = Object.values(snapshot.schedulesByHabit).sort((a, b) => a.habitId.localeCompare(b.habitId));
  const logs: HabitLog[] = [];
  for (const perHabit of Object.values(snapshot.logsByHabit)) {
    for (const log of Object.values(perHabit)) {
      logs.push(log);
    }
  }
  logs.sort((a, b) => (a.logDate !== b.logDate ? a.logDate.localeCompare(b.logDate) : a.habitId.localeCompare(b.habitId)));

  const reminders = Object.values(snapshot.remindersByHabit).sort((a, b) => a.habitId.localeCompare(b.habitId));
  const backup: DaymarkBackup = {
    schemaVersion: CURRENT_BACKUP_SCHEMA_VERSION,
    exportedAt: nowISO,
    categories: snapshot.categories,
    habits: snapshot.habits,
    schedules,
    logs,
    reminders,
    ...(snapshot.goals && snapshot.goals.length > 0 ? { goals: snapshot.goals } : {})
  };
  validateBackup(backup);
  return backup;
}

export function encodeBackup(snapshot: DaymarkSnapshot, nowISO?: string): string {
  return JSON.stringify(snapshotToBackup(snapshot, nowISO), null, 2);
}

export function decodeAndValidateBackup(rawJSON: string): DaymarkBackup {
  const parsed = JSON.parse(rawJSON) as DaymarkBackup;
  validateBackup(parsed);
  return parsed;
}

export function backupToSnapshot(backup: DaymarkBackup, settings: Record<string, string> = {}): DaymarkSnapshot {
  validateBackup(backup);
  const schedulesByHabit: DaymarkSnapshot["schedulesByHabit"] = {};
  for (const s of backup.schedules) {
    schedulesByHabit[s.habitId] = s;
  }
  const logsByHabit: DaymarkSnapshot["logsByHabit"] = {};
  for (const l of backup.logs) {
    if (!logsByHabit[l.habitId]) logsByHabit[l.habitId] = {};
    logsByHabit[l.habitId][l.logDate] = l;
  }
  const remindersByHabit: DaymarkSnapshot["remindersByHabit"] = {};
  for (const r of backup.reminders) {
    remindersByHabit[r.habitId] = { ...r, isTimeSensitive: Boolean(r.isTimeSensitive), notificationIds: [] };
  }
  return {
    categories: backup.categories ?? [],
    habits: backup.habits,
    schedulesByHabit,
    logsByHabit,
    remindersByHabit,
    goals: backup.goals ?? [],
    settings
  };
}
