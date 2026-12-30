import type { LocalDateKey } from "./localDateKey";

export type TrackingType = "checkbox" | "numeric" | "duration";
export type HabitStatus = "active" | "paused" | "archived";
export type ScheduleType = "daily" | "weekdays" | "interval" | "weekly_quota";
export type LogStatus = "pending" | "partial" | "completed" | "skipped";
export type ReminderMode = "fixed_time" | "interval";

export interface HabitUnitOption {
  symbol: string;
  labelKey: string;
  defaultTarget: number;
  defaultIncrement: number;
}

export const NUMERIC_UNIT_PRESETS: HabitUnitOption[] = [
  { symbol: "L", labelKey: "Liters", defaultTarget: 3, defaultIncrement: 0.25 },
  { symbol: "ml", labelKey: "Milliliters", defaultTarget: 2000, defaultIncrement: 250 },
  { symbol: "glasses", labelKey: "Glasses", defaultTarget: 8, defaultIncrement: 1 },
  { symbol: "km", labelKey: "Kilometers", defaultTarget: 5, defaultIncrement: 1 },
  { symbol: "mi", labelKey: "Miles", defaultTarget: 3, defaultIncrement: 0.5 },
  { symbol: "steps", labelKey: "Steps", defaultTarget: 10000, defaultIncrement: 1000 },
  { symbol: "pages", labelKey: "Pages", defaultTarget: 20, defaultIncrement: 5 },
  { symbol: "reps", labelKey: "Reps", defaultTarget: 50, defaultIncrement: 10 },
  { symbol: "hrs", labelKey: "Hours", defaultTarget: 2, defaultIncrement: 0.5 },
  { symbol: "kcal", labelKey: "Calories", defaultTarget: 500, defaultIncrement: 100 },
  { symbol: "kg", labelKey: "Kilograms", defaultTarget: 1, defaultIncrement: 0.5 }
];

export function findNumericUnitPreset(unit: string): HabitUnitOption | undefined {
  const trimmed = unit.trim().toLowerCase();
  return NUMERIC_UNIT_PRESETS.find((opt) => opt.symbol.toLowerCase() === trimmed);
}

export const HABIT_PALETTE: string[] = [
  "#279AF4", "#EC7A58", "#A6678A", "#C56AF7",
  "#6E7BF1", "#F3BF56", "#ED80A2", "#F6D24A",
  "#E34D63", "#61C7FA", "#7014F5", "#EB7068",
  "#84B4EB", "#4088AD", "#B8D6FA", "#C38D5D",
  "#A0ACF9", "#7CB0AA", "#F6D489", "#88997A",
  "#F1AF8A", "#2D4B7B", "#5FAF9F", "#D46D7F"
];

export function nextHabitColor(usedColors: string[]): string {
  const used = new Set(usedColors.map((c) => c.toUpperCase()));
  const unused = HABIT_PALETTE.find((c) => !used.has(c.toUpperCase()));
  return unused ?? HABIT_PALETTE[usedColors.length % HABIT_PALETTE.length];
}

export interface HabitCategory {
  id: string;
  name: string;
  colorHex: string;
  symbolName: string;
  sortOrder: number;
}

export interface Habit {
  id: string;
  name: string;
  categoryId?: string | null;
  trackingType: TrackingType;
  targetValue: number;
  defaultIncrement?: number | null;
  unit: string;
  colorHex: string;
  symbolName: string;
  startDate: LocalDateKey;
  status: HabitStatus;
  sortOrder: number;
  pinnedForWidget: boolean;
  createdAt: string; // ISO 8601
  updatedAt: string; // ISO 8601
}

export interface HabitSchedule {
  id: string;
  habitId: string;
  scheduleType: ScheduleType;
  daysOfWeek: number[]; // ISO 1=Mon ... 7=Sun
  intervalDays?: number | null;
  weeklyTarget?: number | null;
}

export interface HabitLog {
  id: string;
  habitId: string;
  logDate: LocalDateKey;
  value: number;
  status: LogStatus;
  completedAt?: string | null;
  updatedAt: string;
}

export interface Reminder {
  id: string;
  habitId: string;
  mode: ReminderMode;
  reminderTime?: string | null; // "HH:mm"
  intervalHours?: number | null;
  intervalMinutes?: number | null;
  windowStart?: string | null; // "HH:mm"
  windowEnd?: string | null; // "HH:mm"
  enabled: boolean;
  isTimeSensitive?: boolean;
  notificationIds: string[];
}

export interface GoalStep {
  id: string;
  title: string;
  completed: boolean;
}

export type GoalCoverStyle = "workspace" | "runner" | "summit" | "books" | "minimal";

export interface GoalItem {
  id: string;
  title: string;
  coverStyle: GoalCoverStyle;
  targetDate?: LocalDateKey | null;
  steps: GoalStep[];
  createdAt: string;
  updatedAt: string;
}

export interface DaymarkSnapshot {
  categories: HabitCategory[];
  habits: Habit[];
  schedulesByHabit: Record<string, HabitSchedule>;
  logsByHabit: Record<string, Record<LocalDateKey, HabitLog>>;
  remindersByHabit: Record<string, Reminder>;
  goals?: GoalItem[];
  settings: Record<string, string>;
}

export interface DaymarkBackup {
  schemaVersion: number;
  exportedAt: string;
  categories: HabitCategory[];
  habits: Habit[];
  schedules: HabitSchedule[];
  logs: HabitLog[];
  reminders: Reminder[];
  goals?: GoalItem[];
}

export const CURRENT_BACKUP_SCHEMA_VERSION = 1;

export function isLogCompleted(log: HabitLog | undefined, habit: Habit): boolean {
  if (!log || log.status === "skipped") return false;
  return log.status === "completed" || log.value >= habit.targetValue;
}

export function resolvedDefaultIncrement(habit: Habit): number {
  if (typeof habit.defaultIncrement === "number" && habit.defaultIncrement > 0) {
    return habit.defaultIncrement;
  }
  if (habit.trackingType === "duration") {
    return Math.min(habit.targetValue, 5);
  }
  const preset = findNumericUnitPreset(habit.unit);
  if (preset) {
    return Math.min(habit.targetValue, preset.defaultIncrement);
  }
  if (habit.targetValue <= 5) return 0.25;
  if (habit.targetValue >= 1000) return 100;
  return 1;
}

export function quickIncrementOptions(habit: Habit): number[] {
  const base = resolvedDefaultIncrement(habit);
  const second = Math.round(base * 2 * 100) / 100;
  const third = Math.round(base * 4 * 100) / 100;
  return [base, second, third];
}

export function resolvedReminderIntervalMinutes(reminder: Reminder): number {
  if (typeof reminder.intervalMinutes === "number" && Number.isFinite(reminder.intervalMinutes)) {
    return Math.max(5, Math.min(720, Math.round(reminder.intervalMinutes)));
  }
  if (typeof reminder.intervalHours === "number" && Number.isFinite(reminder.intervalHours)) {
    return Math.max(1, Math.min(12, Math.round(reminder.intervalHours))) * 60;
  }
  return 120;
}
