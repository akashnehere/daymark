import { isLogCompleted, type Habit, type HabitLog, type HabitSchedule } from "./domainModels";
import { addingDays, startOfWeek, type LocalDateKey } from "./localDateKey";
import { isHabitScheduled } from "./scheduleEngine";

export type StreakUnit = "days" | "weeks";

export interface HabitStreakSummary {
  currentStreak: number;
  longestStreak: number;
  totalCompletedDays: number;
  unit: StreakUnit;
}

export function summarizeStreak(
  habit: Habit,
  schedule: HabitSchedule,
  logsByDate: Record<LocalDateKey, HabitLog>,
  today: LocalDateKey,
  firstWeekday: number = 2
): HabitStreakSummary {
  if (today < habit.startDate) {
    return {
      currentStreak: 0,
      longestStreak: 0,
      totalCompletedDays: 0,
      unit: schedule.scheduleType === "weekly_quota" ? "weeks" : "days"
    };
  }

  let totalCompleted = 0;
  for (const [date, log] of Object.entries(logsByDate)) {
    if (date >= habit.startDate && date <= today && isLogCompleted(log, habit)) {
      totalCompleted += 1;
    }
  }

  if (schedule.scheduleType === "weekly_quota") {
    return summarizeWeeklyQuota(
      habit,
      Math.max(1, schedule.weeklyTarget ?? 3),
      logsByDate,
      today,
      firstWeekday,
      totalCompleted
    );
  }

  // Longest streak scan from startDate to today
  let longest = 0;
  let running = 0;
  let cursor = habit.startDate;
  while (cursor <= today) {
    if (isHabitScheduled(habit, schedule, cursor, true)) {
      const log = logsByDate[cursor];
      if (log) {
        if (log.status === "skipped") {
          // Neutral skip preserves streak
        } else if (isLogCompleted(log, habit)) {
          running += 1;
          if (running > longest) longest = running;
        } else {
          running = 0;
        }
      } else if (cursor < today) {
        running = 0;
      }
    }
    cursor = addingDays(cursor, 1);
  }

  // Current streak backward walk from today
  let current = 0;
  let backCursor = today;
  if (isHabitScheduled(habit, schedule, today, true)) {
    if (isLogCompleted(logsByDate[today], habit)) {
      current += 1;
    }
    backCursor = addingDays(today, -1);
  }

  while (backCursor >= habit.startDate) {
    if (isHabitScheduled(habit, schedule, backCursor, true)) {
      const log = logsByDate[backCursor];
      if (log) {
        if (log.status === "skipped") {
          backCursor = addingDays(backCursor, -1);
          continue;
        } else if (isLogCompleted(log, habit)) {
          current += 1;
        } else {
          break;
        }
      } else {
        break;
      }
    }
    backCursor = addingDays(backCursor, -1);
  }

  return {
    currentStreak: current,
    longestStreak: Math.max(longest, current),
    totalCompletedDays: totalCompleted,
    unit: "days"
  };
}

function summarizeWeeklyQuota(
  habit: Habit,
  weeklyTarget: number,
  logsByDate: Record<LocalDateKey, HabitLog>,
  today: LocalDateKey,
  firstWeekday: number,
  totalCompleted: number
): HabitStreakSummary {
  const startWeek = startOfWeek(habit.startDate, firstWeekday);
  const currentWeek = startOfWeek(today, firstWeekday);

  const countInWeek = (weekStart: LocalDateKey): number => {
    let done = 0;
    for (let offset = 0; offset < 7; offset += 1) {
      const day = addingDays(weekStart, offset);
      if (day >= habit.startDate && day <= today && isLogCompleted(logsByDate[day], habit)) {
        done += 1;
      }
    }
    return done;
  };

  let longest = 0;
  let running = 0;
  let cursor = startWeek;
  while (cursor <= currentWeek) {
    const done = countInWeek(cursor);
    if (done >= weeklyTarget) {
      running += 1;
      if (running > longest) longest = running;
    } else if (cursor < currentWeek) {
      running = 0;
    }
    cursor = addingDays(cursor, 7);
  }

  let current = 0;
  let backWeek = currentWeek;
  if (countInWeek(currentWeek) >= weeklyTarget) {
    current += 1;
  }
  backWeek = addingDays(currentWeek, -7);
  while (backWeek >= startWeek) {
    if (countInWeek(backWeek) >= weeklyTarget) {
      current += 1;
      backWeek = addingDays(backWeek, -7);
    } else {
      break;
    }
  }

  return {
    currentStreak: current,
    longestStreak: Math.max(longest, current),
    totalCompletedDays: totalCompleted,
    unit: "weeks"
  };
}
