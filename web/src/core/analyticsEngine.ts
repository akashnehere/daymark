import {
  isLogCompleted,
  type DaymarkSnapshot,
  type Habit,
  type HabitLog,
  type HabitSchedule
} from "./domainModels";
import { addingDays, startOfWeek, todayDateKey, type LocalDateKey } from "./localDateKey";
import { isHabitScheduled } from "./scheduleEngine";
import { summarizeStreak, type HabitStreakSummary } from "./streakEngine";

export interface TodayHabitItem {
  id: string;
  habit: Habit;
  schedule: HabitSchedule;
  log?: HabitLog;
  streak: HabitStreakSummary;
  isCompleted: boolean;
  currentValue: number;
  progressRatio: number;
}

export interface DailyDashboardSummary {
  date: LocalDateKey;
  items: TodayHabitItem[];
  scheduledCount: number;
  completedCount: number;
  completionRatio: number;
  percentageInt: number;
}

export interface HeatmapCell {
  date: LocalDateKey;
  scheduledCount: number;
  completedCount: number;
  ratio: number;
  /** 0 (0%), 1 (1-33%), 2 (34-66%), 3 (67-99%), 4 (100%). */
  level: 0 | 1 | 2 | 3 | 4;
}

export interface TrendPoint {
  date: LocalDateKey;
  completionRatio: number;
  percentage: number;
}

export interface HabitPerformance {
  habit: Habit;
  consistencyRatio: number;
  consistencyPercent: number;
  scheduledOpportunities: number;
  completedCount: number;
  streak: HabitStreakSummary;
}

function defaultSchedule(habitId: string): HabitSchedule {
  return {
    id: `sched-${habitId}`,
    habitId,
    scheduleType: "daily",
    daysOfWeek: [1, 2, 3, 4, 5, 6, 7]
  };
}

export function dailySummary(
  snapshot: DaymarkSnapshot,
  date: LocalDateKey,
  today: LocalDateKey = todayDateKey(),
  firstWeekday: number = 2,
  includeLoggedNonActive: boolean = false
): DailyDashboardSummary {
  const sortedHabits = [...snapshot.habits].sort((a, b) => {
    if (a.sortOrder !== b.sortOrder) return a.sortOrder - b.sortOrder;
    return a.createdAt.localeCompare(b.createdAt);
  });

  const items: TodayHabitItem[] = [];
  for (const habit of sortedHabits) {
    const schedule = snapshot.schedulesByHabit[habit.id] ?? defaultSchedule(habit.id);
    const logs = snapshot.logsByHabit[habit.id] ?? {};
    const log = logs[date];
    const scheduledActive = isHabitScheduled(habit, schedule, date, false);
    const hasHistoricalLog = includeLoggedNonActive && log !== undefined && date >= habit.startDate;
    if (!scheduledActive && !hasHistoricalLog) continue;

    const streak = summarizeStreak(habit, schedule, logs, today, firstWeekday);
    const isCompleted = isLogCompleted(log, habit);
    const currentValue = log?.status === "skipped" ? 0 : log?.value ?? 0;
    const progressRatio = habit.targetValue > 0 ? Math.min(1, Math.max(0, currentValue / habit.targetValue)) : 0;

    items.push({
      id: habit.id,
      habit,
      schedule,
      log,
      streak,
      isCompleted,
      currentValue,
      progressRatio
    });
  }

  const scheduledCount = items.filter((item) => item.log?.status !== "skipped").length;
  const completedCount = items.filter((item) => item.isCompleted).length;
  const completionRatio = scheduledCount > 0 ? completedCount / scheduledCount : 0;
  return {
    date,
    items,
    scheduledCount,
    completedCount,
    completionRatio,
    percentageInt: Math.round(completionRatio * 100)
  };
}

export function habitPerformances(
  snapshot: DaymarkSnapshot,
  start: LocalDateKey,
  end: LocalDateKey,
  today: LocalDateKey = todayDateKey(),
  firstWeekday: number = 2
): HabitPerformance[] {
  if (start > end) return [];

  return [...snapshot.habits]
    .filter((h) => h.status !== "archived")
    .sort((a, b) => a.sortOrder - b.sortOrder)
    .map((habit) => {
      const schedule = snapshot.schedulesByHabit[habit.id] ?? defaultSchedule(habit.id);
      const logs = snapshot.logsByHabit[habit.id] ?? {};
      const effectiveStart = start > habit.startDate ? start : habit.startDate;
      let opportunities = 0;
      let completed = 0;

      if (effectiveStart <= end) {
        if (schedule.scheduleType === "weekly_quota") {
          const target = Math.max(1, schedule.weeklyTarget ?? 3);
          let weekStart = startOfWeek(effectiveStart, firstWeekday);
          const lastWeekStart = startOfWeek(end, firstWeekday);
          while (weekStart <= lastWeekStart) {
            let weekDone = 0;
            let activeDaysInWindow = 0;
            for (let offset = 0; offset < 7; offset += 1) {
              const d = addingDays(weekStart, offset);
              if (d >= effectiveStart && d <= end) {
                activeDaysInWindow += 1;
                if (isLogCompleted(logs[d], habit)) weekDone += 1;
              }
            }
            if (activeDaysInWindow > 0) {
              const scaledTarget = Math.min(target, activeDaysInWindow);
              opportunities += scaledTarget;
              completed += Math.min(weekDone, scaledTarget);
            }
            weekStart = addingDays(weekStart, 7);
          }
        } else {
          let cursor = effectiveStart;
          while (cursor <= end) {
            if (isHabitScheduled(habit, schedule, cursor, true)) {
              const log = logs[cursor];
              if (log?.status !== "skipped") {
                opportunities += 1;
                if (isLogCompleted(log, habit)) completed += 1;
              }
            }
            cursor = addingDays(cursor, 1);
          }
        }
      }

      const ratio = opportunities > 0 ? completed / opportunities : 0;
      const streak = summarizeStreak(habit, schedule, logs, today, firstWeekday);

      return {
        habit,
        consistencyRatio: ratio,
        consistencyPercent: Math.round(ratio * 100),
        scheduledOpportunities: opportunities,
        completedCount: completed,
        streak
      };
    });
}

export function consistencyRate(
  snapshot: DaymarkSnapshot,
  start: LocalDateKey,
  end: LocalDateKey,
  firstWeekday: number = 2
): number {
  if (start > end) return 0;
  const perfs = habitPerformances(snapshot, start, end, end, firstWeekday);
  const totalOpp = perfs.reduce((sum, p) => sum + p.scheduledOpportunities, 0);
  const totalDone = perfs.reduce((sum, p) => sum + p.completedCount, 0);
  return totalOpp > 0 ? Math.min(1, totalDone / totalOpp) : 0;
}

export function computeHeatmap(
  snapshot: DaymarkSnapshot,
  start: LocalDateKey,
  end: LocalDateKey,
  firstWeekday: number = 2
): HeatmapCell[] {
  if (start > end) return [];
  const cells: HeatmapCell[] = [];
  let cursor = start;
  while (cursor <= end) {
    const summary = dailySummary(snapshot, cursor, end, firstWeekday, false);
    const ratio = summary.completionRatio;
    let level: 0 | 1 | 2 | 3 | 4 = 0;
    if (summary.scheduledCount > 0 && summary.completedCount > 0) {
      if (ratio < 0.34) level = 1;
      else if (ratio < 0.67) level = 2;
      else if (ratio < 1) level = 3;
      else level = 4;
    }
    cells.push({
      date: cursor,
      scheduledCount: summary.scheduledCount,
      completedCount: summary.completedCount,
      ratio,
      level
    });
    cursor = addingDays(cursor, 1);
  }
  return cells;
}

export function trendSeries(
  snapshot: DaymarkSnapshot,
  start: LocalDateKey,
  end: LocalDateKey,
  firstWeekday: number = 2
): TrendPoint[] {
  return computeHeatmap(snapshot, start, end, firstWeekday).map((cell) => ({
    date: cell.date,
    completionRatio: cell.ratio,
    percentage: Math.round(cell.ratio * 100)
  }));
}
