import { resolvedReminderIntervalMinutes, type Habit, type HabitSchedule, type Reminder } from "./domainModels";

export interface ReminderTriggerSlot {
  identifier: string;
  habitId: string;
  title: string;
  hour: number;
  minute: number;
  isoWeekday?: number;
  isTimeSensitive: boolean;
}

export function parseClockMinutes(clock: string | null | undefined, fallbackHour = 8, fallbackMinute = 0): number {
  if (!clock) return fallbackHour * 60 + fallbackMinute;
  const parts = clock.split(":").map((p) => Number(p));
  if (parts.length !== 2 || Number.isNaN(parts[0]) || Number.isNaN(parts[1])) {
    return fallbackHour * 60 + fallbackMinute;
  }
  const h = Math.max(0, Math.min(23, Math.trunc(parts[0])));
  const m = Math.max(0, Math.min(59, Math.trunc(parts[1])));
  return h * 60 + m;
}

export function formatClock(hour: number, minute: number): string {
  return `${String(hour).padStart(2, "0")}:${String(minute).padStart(2, "0")}`;
}

export function planReminderTriggers(
  items: Array<{ habit: Habit; schedule: HabitSchedule; reminder: Reminder }>,
  maxTotalSlots: number = 60
): ReminderTriggerSlot[] {
  const result: ReminderTriggerSlot[] = [];

  for (const { habit, schedule, reminder } of items) {
    if (result.length >= maxTotalSlots) break;
    if (habit.status !== "active" || !reminder.enabled) continue;

    const weekdays: Array<number | undefined> =
      schedule.scheduleType === "weekdays"
        ? (schedule.daysOfWeek.length > 0 ? schedule.daysOfWeek : [1, 2, 3, 4, 5, 6, 7])
        : [undefined];

    if (reminder.mode === "fixed_time") {
      const total = parseClockMinutes(reminder.reminderTime, 8, 0);
      const hour = Math.floor(total / 60);
      const minute = total % 60;
      for (const wd of weekdays) {
        if (result.length >= maxTotalSlots) break;
        const suffix = wd ? `w${wd}` : "daily";
        result.push({
          identifier: `daymark.rem.${habit.id}.${suffix}.${hour}.${minute}`,
          habitId: habit.id,
          title: habit.name,
          hour,
          minute,
          isoWeekday: wd,
          isTimeSensitive: Boolean(reminder.isTimeSensitive)
        });
      }
      continue;
    }

    const startMin = parseClockMinutes(reminder.windowStart, 8, 0);
    const endMin = Math.max(startMin, parseClockMinutes(reminder.windowEnd, 20, 0));
    const step = resolvedReminderIntervalMinutes(reminder);

    for (let cursor = startMin; cursor <= endMin; cursor += step) {
      if (result.length >= maxTotalSlots) break;
      const hour = Math.floor(cursor / 60);
      const minute = cursor % 60;
      for (const wd of weekdays) {
        if (result.length >= maxTotalSlots) break;
        const suffix = wd ? `w${wd}` : "daily";
        result.push({
          identifier: `daymark.rem.${habit.id}.${suffix}.int.${hour}.${minute}`,
          habitId: habit.id,
          title: habit.name,
          hour,
          minute,
          isoWeekday: wd,
          isTimeSensitive: Boolean(reminder.isTimeSensitive)
        });
      }
    }
  }

  return result;
}

const ICS_DAY_CODES: Record<number, string> = {
  1: "MO",
  2: "TU",
  3: "WE",
  4: "TH",
  5: "FR",
  6: "SA",
  7: "SU"
};

/** Generates a standard iCalendar (.ics) file for zero-server calendar alerts on iOS/macOS/Android. */
export function buildReminderCalendarICS(
  items: Array<{ habit: Habit; schedule: HabitSchedule; reminder: Reminder }>,
  startDateStr: string
): string {
  const slots = planReminderTriggers(items, 120);
  const dateCompact = startDateStr.replace(/-/g, "");
  const nowStamp = new Date().toISOString().replace(/[-:]/g, "").split(".")[0] + "Z";

  const lines: string[] = [
    "BEGIN:VCALENDAR",
    "VERSION:2.0",
    "PRODID:-//DayMark//Habit Reminders//EN",
    "CALSCALE:GREGORIAN"
  ];

  for (const slot of slots) {
    const hhmmss = `${String(slot.hour).padStart(2, "0")}${String(slot.minute).padStart(2, "0")}00`;
    const rrule = slot.isoWeekday
      ? `RRULE:FREQ=WEEKLY;BYDAY=${ICS_DAY_CODES[slot.isoWeekday]}`
      : "RRULE:FREQ=DAILY";
    const escapedTitle = slot.title.replace(/([,;\\])/g, "\\$1");
    lines.push(
      "BEGIN:VEVENT",
      `UID:${slot.identifier}@daymark.app`,
      `DTSTAMP:${nowStamp}`,
      `DTSTART:${dateCompact}T${hhmmss}`,
      `SUMMARY:${escapedTitle}`,
      rrule,
      "BEGIN:VALARM",
      "TRIGGER:PT0M",
      "ACTION:DISPLAY",
      `DESCRIPTION:${escapedTitle}`,
      "END:VALARM",
      "END:VEVENT"
    );
  }

  lines.push("END:VCALENDAR");
  return lines.join("\r\n");
}
