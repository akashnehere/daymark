import { describe, expect, it } from "vitest";
import { computeHeatmap, consistencyRate, dailySummary } from "./analyticsEngine";
import { backupToSnapshot, decodeAndValidateBackup, encodeBackup } from "./backupCodec";
import { quickIncrementOptions, resolvedDefaultIncrement, type DaymarkSnapshot, type Habit } from "./domainModels";
import { addingDays, daysBetween, isoWeekday, makeDateKey, startOfWeek } from "./localDateKey";
import { applyQuickRecordToSnapshot, parsePositiveAmount } from "./quickRecorder";
import { buildReminderCalendarICS, planReminderTriggers } from "./reminderPlanner";
import { isHabitScheduled } from "./scheduleEngine";
import { summarizeStreak } from "./streakEngine";

function makeHabit(overrides: Partial<Habit> = {}): Habit {
  return {
    id: overrides.id ?? "11111111-1111-4111-8111-111111111111",
    name: overrides.name ?? "Drink Water",
    trackingType: overrides.trackingType ?? "numeric",
    targetValue: overrides.targetValue ?? 3,
    defaultIncrement: overrides.defaultIncrement ?? 0.25,
    unit: overrides.unit ?? "L",
    colorHex: overrides.colorHex ?? "#279AF4",
    symbolName: overrides.symbolName ?? "drop.fill",
    startDate: overrides.startDate ?? "2026-12-01",
    status: overrides.status ?? "active",
    sortOrder: overrides.sortOrder ?? 0,
    pinnedForWidget: true,
    createdAt: "2026-12-01T08:00:00Z",
    updatedAt: "2026-12-01T08:00:00Z"
  };
}

describe("DayMark Core TypeScript Engine", () => {
  it("validates calendar dates, leap years, and week boundaries", () => {
    expect(makeDateKey(2024, 2, 29)).toBe("2024-02-29");
    expect(makeDateKey(2026, 2, 29)).toBeNull();
    expect(addingDays("2026-12-31", 1)).toBe("2027-01-01");
    expect(daysBetween("2026-12-01", "2026-12-16")).toBe(15);
    expect(isoWeekday("2026-12-16")).toBe(3); // Wednesday
    expect(startOfWeek("2026-12-16", 2)).toBe("2026-12-14"); // Monday
  });

  it("evaluates schedules and neutral skip streak preservation", () => {
    const habit = makeHabit({ trackingType: "checkbox", targetValue: 1, unit: "" });
    const schedule = { id: "s1", habitId: habit.id, scheduleType: "daily" as const, daysOfWeek: [1, 2, 3, 4, 5, 6, 7] };

    expect(isHabitScheduled(habit, schedule, "2026-12-05")).toBe(true);

    const logs = {
      "2026-12-14": { id: "l1", habitId: habit.id, logDate: "2026-12-14", value: 1, status: "completed" as const, updatedAt: "2026-12-14T10:00:00Z" },
      "2026-12-15": { id: "l2", habitId: habit.id, logDate: "2026-12-15", value: 0, status: "skipped" as const, updatedAt: "2026-12-15T10:00:00Z" },
      "2026-12-16": { id: "l3", habitId: habit.id, logDate: "2026-12-16", value: 1, status: "completed" as const, updatedAt: "2026-12-16T10:00:00Z" }
    };

    const summary = summarizeStreak(habit, schedule, logs, "2026-12-16", 2);
    expect(summary.currentStreak).toBe(2);
    expect(summary.totalCompletedDays).toBe(2);
  });

  it("plans sub-hour repeating reminders and exports valid iCalendar (.ics)", () => {
    const habit = makeHabit();
    const schedule = { id: "s1", habitId: habit.id, scheduleType: "daily" as const, daysOfWeek: [1, 2, 3, 4, 5, 6, 7] };
    const reminder = {
      id: "r1",
      habitId: habit.id,
      mode: "interval" as const,
      intervalMinutes: 45,
      windowStart: "08:00",
      windowEnd: "09:30",
      enabled: true,
      isTimeSensitive: true,
      notificationIds: []
    };

    const slots = planReminderTriggers([{ habit, schedule, reminder }]);
    expect(slots).toHaveLength(3); // 08:00, 08:45, 09:30
    expect(slots[1].hour).toBe(8);
    expect(slots[1].minute).toBe(45);

    const ics = buildReminderCalendarICS([{ habit, schedule, reminder }], "2026-12-28");
    expect(ics).toContain("BEGIN:VCALENDAR");
    expect(ics).toContain("DTSTART:20261228T084500");
  });

  it("supports quick recorder amounts, heatmap levels, and JSON backup compatibility", () => {
    expect(parsePositiveAmount("+0.5")).toBe(0.5);
    expect(parsePositiveAmount("1,25")).toBe(1.25);
    expect(parsePositiveAmount("-2")).toBeNull();

    const habit = makeHabit();
    expect(resolvedDefaultIncrement(habit)).toBe(0.25);
    expect(quickIncrementOptions(habit)).toEqual([0.25, 0.5, 1]);

    let snapshot: DaymarkSnapshot = {
      categories: [],
      habits: [habit],
      schedulesByHabit: {
        [habit.id]: { id: "s1", habitId: habit.id, scheduleType: "daily", daysOfWeek: [1, 2, 3, 4, 5, 6, 7] }
      },
      logsByHabit: {},
      remindersByHabit: {},
      settings: {}
    };

    const first = applyQuickRecordToSnapshot(snapshot, habit.id, { type: "add_default" }, "2026-12-16")!;
    snapshot = first.snapshot;
    expect(first.result.log.value).toBe(0.25);
    expect(first.result.log.status).toBe("partial");

    const second = applyQuickRecordToSnapshot(snapshot, habit.id, { type: "add_amount", delta: 2.75 }, "2026-12-16")!;
    snapshot = second.snapshot;
    expect(second.result.log.value).toBe(3);
    expect(second.result.log.status).toBe("completed");

    const summary = dailySummary(snapshot, "2026-12-16", "2026-12-16");
    expect(summary.percentageInt).toBe(100);
    expect(consistencyRate(snapshot, "2026-12-16", "2026-12-16")).toBe(1);
    expect(computeHeatmap(snapshot, "2026-12-16", "2026-12-16")[0].level).toBe(4);

    snapshot.goals = [
      {
        id: "g-1",
        title: "Launch My Portfolio",
        coverStyle: "workspace",
        targetDate: "2026-12-31",
        steps: [
          { id: "s1", title: "Design wireframes", completed: true },
          { id: "s2", title: "Write About Me", completed: false }
        ],
        createdAt: "2026-12-01T08:00:00Z",
        updatedAt: "2026-12-16T08:00:00Z"
      }
    ];

    const encoded = encodeBackup(snapshot);
    const decoded = decodeAndValidateBackup(encoded);
    const restored = backupToSnapshot(decoded);
    expect(restored.habits[0].name).toBe("Drink Water");
    expect(restored.logsByHabit[habit.id]["2026-12-16"].value).toBe(3);
    expect(restored.goals?.[0].title).toBe("Launch My Portfolio");
    expect(restored.goals?.[0].steps).toHaveLength(2);
  });
});
