import type { Habit, HabitSchedule } from "./domainModels";
import { addingDays, daysBetween, isoWeekday, type LocalDateKey } from "./localDateKey";

export function isHabitScheduled(
  habit: Habit,
  schedule: HabitSchedule,
  date: LocalDateKey,
  includeNonActive: boolean = false
): boolean {
  if (date < habit.startDate) return false;
  if (!includeNonActive && habit.status !== "active") return false;

  switch (schedule.scheduleType) {
    case "daily":
    case "weekly_quota":
      return true;
    case "weekdays":
      return schedule.daysOfWeek.includes(isoWeekday(date));
    case "interval": {
      const interval = Math.max(2, schedule.intervalDays ?? 2);
      const diff = daysBetween(habit.startDate, date);
      return diff >= 0 && diff % interval === 0;
    }
  }
}

export function nextScheduledDate(
  habit: Habit,
  schedule: HabitSchedule,
  fromDate: LocalDateKey,
  maxLookaheadDays: number = 90
): LocalDateKey | null {
  if (habit.status !== "active" || maxLookaheadDays < 0) return null;
  const searchStart = fromDate >= habit.startDate ? fromDate : habit.startDate;
  for (let offset = 0; offset <= maxLookaheadDays; offset += 1) {
    const candidate = addingDays(searchStart, offset);
    if (isHabitScheduled(habit, schedule, candidate)) {
      return candidate;
    }
  }
  return null;
}
