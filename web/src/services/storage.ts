import {
  HABIT_PALETTE,
  type DaymarkBackup,
  type DaymarkSnapshot,
  type GoalItem
} from "../core/domainModels";
import { encodeBackup } from "../core/backupCodec";
import { addingDays, todayDateKey } from "../core/localDateKey";

const DB_NAME = "daymark-db";
const DB_VERSION = 1;
const STORE_STATE = "state";
const STORE_BACKUPS = "auto_backups";
const SNAPSHOT_KEY = "primary_snapshot";
const PREFS_STORAGE_KEY = "daymark.preferences.v1";
const MAX_AUTO_BACKUPS = 10;

export type ThemeMode = "dark" | "light" | "system";
export type FontPreset = "rounded" | "sans" | "serif" | "mono" | "humanist" | "book";
export type HapticIntensity = "none" | "subtle" | "crisp";
export type AppLockGrace = "immediately" | "oneMinute" | "fiveMinutes";

export interface AppPreferences {
  themeMode: ThemeMode;
  fontPreset: FontPreset;
  firstWeekday: 1 | 2; // 1 = Sunday, 2 = Monday
  haptics: HapticIntensity;
  language: string; // "auto" or locale code
  displayName: string;
  showDailyQuote: boolean;
  appLockEnabled: boolean;
  appLockPinHash: string | null;
  appLockGrace: AppLockGrace;
  lastSeenVersion: string | null;
}

export interface AutoBackupEntry {
  id: string;
  createdAt: string;
  habitCount: number;
  logCount: number;
  sizeBytes: number;
  json: string;
  fingerprint: string;
}

export const DEFAULT_PREFERENCES: AppPreferences = {
  themeMode: "dark",
  fontPreset: "rounded",
  firstWeekday: 2,
  haptics: "subtle",
  language: "auto",
  displayName: "Akash",
  showDailyQuote: true,
  appLockEnabled: false,
  appLockPinHash: null,
  appLockGrace: "immediately",
  lastSeenVersion: null
};

export function loadPreferences(): AppPreferences {
  try {
    const raw = localStorage.getItem(PREFS_STORAGE_KEY);
    if (!raw) return DEFAULT_PREFERENCES;
    return { ...DEFAULT_PREFERENCES, ...(JSON.parse(raw) as Partial<AppPreferences>) };
  } catch {
    return DEFAULT_PREFERENCES;
  }
}

export function savePreferences(prefs: AppPreferences): void {
  try {
    localStorage.setItem(PREFS_STORAGE_KEY, JSON.stringify(prefs));
  } catch {
    // Ignore storage quota issues gracefully
  }
}

export function emptySnapshot(): DaymarkSnapshot {
  return {
    categories: [],
    habits: [],
    schedulesByHabit: {},
    logsByHabit: {},
    remindersByHabit: {},
    goals: [],
    settings: {}
  };
}

function openDB(): Promise<IDBDatabase> {
  return new Promise((resolve, reject) => {
    const request = indexedDB.open(DB_NAME, DB_VERSION);
    request.onupgradeneeded = () => {
      const db = request.result;
      if (!db.objectStoreNames.contains(STORE_STATE)) {
        db.createObjectStore(STORE_STATE);
      }
      if (!db.objectStoreNames.contains(STORE_BACKUPS)) {
        db.createObjectStore(STORE_BACKUPS, { keyPath: "id" });
      }
    };
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });
}

export async function loadSnapshot(): Promise<DaymarkSnapshot> {
  try {
    const db = await openDB();
    return await new Promise((resolve, reject) => {
      const tx = db.transaction(STORE_STATE, "readonly");
      const req = tx.objectStore(STORE_STATE).get(SNAPSHOT_KEY);
      req.onsuccess = () => {
        const val = req.result as DaymarkSnapshot | undefined;
        resolve(val ? { ...emptySnapshot(), ...val } : emptySnapshot());
      };
      req.onerror = () => reject(req.error);
    });
  } catch {
    return emptySnapshot();
  }
}

export async function saveSnapshot(snapshot: DaymarkSnapshot): Promise<void> {
  const db = await openDB();
  await new Promise<void>((resolve, reject) => {
    const tx = db.transaction(STORE_STATE, "readwrite");
    tx.objectStore(STORE_STATE).put(snapshot, SNAPSHOT_KEY);
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
  });
}

export async function eraseStoredData(): Promise<void> {
  const db = await openDB();
  await new Promise<void>((resolve, reject) => {
    const tx = db.transaction([STORE_STATE, STORE_BACKUPS], "readwrite");
    tx.objectStore(STORE_STATE).clear();
    tx.objectStore(STORE_BACKUPS).clear();
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
  });
}

async function computeFingerprint(payload: string): Promise<string> {
  if (typeof crypto !== "undefined" && crypto.subtle) {
    const bytes = new TextEncoder().encode(payload);
    const digest = await crypto.subtle.digest("SHA-256", bytes);
    return Array.from(new Uint8Array(digest))
      .map((b) => b.toString(16).padStart(2, "0"))
      .join("");
  }
  return `${payload.length}-${payload.slice(0, 48)}`;
}

export async function hashPin(pin: string): Promise<string> {
  return computeFingerprint(`daymark.pin:${pin}`);
}

export async function listAutoBackups(): Promise<AutoBackupEntry[]> {
  try {
    const db = await openDB();
    const entries = await new Promise<AutoBackupEntry[]>((resolve, reject) => {
      const tx = db.transaction(STORE_BACKUPS, "readonly");
      const req = tx.objectStore(STORE_BACKUPS).getAll();
      req.onsuccess = () => resolve((req.result as AutoBackupEntry[]) ?? []);
      req.onerror = () => reject(req.error);
    });
    return entries.sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  } catch {
    return [];
  }
}

export async function writeAutoBackupSnapshot(
  snapshot: DaymarkSnapshot,
  force: boolean = false
): Promise<AutoBackupEntry | null> {
  if (snapshot.habits.length === 0 && !force) return null;
  const nowISO = new Date().toISOString();
  const json = encodeBackup(snapshot, nowISO);
  const parsed = JSON.parse(json) as DaymarkBackup;
  // Fingerprint excludes volatile exportedAt timestamp so unchanged data isn't duplicated
  const contentFingerprint = await computeFingerprint(
    JSON.stringify({
      habits: parsed.habits,
      schedules: parsed.schedules,
      logs: parsed.logs,
      reminders: parsed.reminders
    })
  );

  const existing = await listAutoBackups();
  if (!force && existing[0]?.fingerprint === contentFingerprint) {
    return null;
  }

  const entry: AutoBackupEntry = {
    id: `backup-${Date.now()}`,
    createdAt: nowISO,
    habitCount: parsed.habits.length,
    logCount: parsed.logs.length,
    sizeBytes: new Blob([json]).size,
    json,
    fingerprint: contentFingerprint
  };

  const db = await openDB();
  await new Promise<void>((resolve, reject) => {
    const tx = db.transaction(STORE_BACKUPS, "readwrite");
    const store = tx.objectStore(STORE_BACKUPS);
    store.put(entry);
    const all = [entry, ...existing];
    for (const stale of all.slice(MAX_AUTO_BACKUPS)) {
      store.delete(stale.id);
    }
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
  });

  return entry;
}

export function buildSampleSnapshot(): DaymarkSnapshot {
  const today = todayDateKey();
  const startDate = addingDays(today, -29);
  const nowISO = new Date().toISOString();

  const specs = [
    {
      id: "11111111-1111-4111-8111-111111111101",
      name: "Drink 3L water",
      trackingType: "numeric" as const,
      targetValue: 3,
      defaultIncrement: 0.25,
      unit: "L",
      colorHex: HABIT_PALETTE[0],
      symbolName: "drop.fill",
      scheduleType: "daily" as const,
      daysOfWeek: [1, 2, 3, 4, 5, 6, 7],
      reminder: {
        mode: "interval" as const,
        intervalMinutes: 45,
        windowStart: "08:00",
        windowEnd: "20:00",
        enabled: true,
        isTimeSensitive: true
      }
    },
    {
      id: "11111111-1111-4111-8111-111111111102",
      name: "Morning Vitamins",
      trackingType: "checkbox" as const,
      targetValue: 1,
      defaultIncrement: null,
      unit: "",
      colorHex: HABIT_PALETTE[5],
      symbolName: "pills.fill",
      scheduleType: "daily" as const,
      daysOfWeek: [1, 2, 3, 4, 5, 6, 7],
      reminder: {
        mode: "fixed_time" as const,
        reminderTime: "08:30",
        enabled: true,
        isTimeSensitive: false
      }
    },
    {
      id: "11111111-1111-4111-8111-111111111103",
      name: "Deep Focus Sprint",
      trackingType: "duration" as const,
      targetValue: 45,
      defaultIncrement: 15,
      unit: "min",
      colorHex: HABIT_PALETTE[4],
      symbolName: "laptopcomputer",
      scheduleType: "weekdays" as const,
      daysOfWeek: [1, 2, 3, 4, 5],
      reminder: null
    },
    {
      id: "11111111-1111-4111-8111-111111111104",
      name: "Read 20 Pages",
      trackingType: "numeric" as const,
      targetValue: 20,
      defaultIncrement: 5,
      unit: "pages",
      colorHex: HABIT_PALETTE[12],
      symbolName: "book.fill",
      scheduleType: "daily" as const,
      daysOfWeek: [1, 2, 3, 4, 5, 6, 7],
      reminder: {
        mode: "fixed_time" as const,
        reminderTime: "21:30",
        enabled: false,
        isTimeSensitive: false
      }
    },
    {
      id: "11111111-1111-4111-8111-111111111105",
      name: "Strength & Cardio",
      trackingType: "duration" as const,
      targetValue: 40,
      defaultIncrement: 10,
      unit: "min",
      colorHex: HABIT_PALETTE[8],
      symbolName: "dumbbell.fill",
      scheduleType: "weekly_quota" as const,
      daysOfWeek: [1, 2, 3, 4, 5, 6, 7],
      weeklyTarget: 4,
      reminder: null
    }
  ];

  const snapshot = emptySnapshot();

  specs.forEach((spec, idx) => {
    snapshot.habits.push({
      id: spec.id,
      name: spec.name,
      categoryId: null,
      trackingType: spec.trackingType,
      targetValue: spec.targetValue,
      defaultIncrement: spec.defaultIncrement,
      unit: spec.unit,
      colorHex: spec.colorHex,
      symbolName: spec.symbolName,
      startDate,
      status: "active",
      sortOrder: idx,
      pinnedForWidget: true,
      createdAt: `${startDate}T08:00:00Z`,
      updatedAt: nowISO
    });

    snapshot.schedulesByHabit[spec.id] = {
      id: `22222222-2222-4222-8222-22222222220${idx + 1}`,
      habitId: spec.id,
      scheduleType: spec.scheduleType,
      daysOfWeek: spec.daysOfWeek,
      weeklyTarget: spec.weeklyTarget ?? null
    };

    if (spec.reminder) {
      snapshot.remindersByHabit[spec.id] = {
        id: `33333333-3333-4333-8333-33333333330${idx + 1}`,
        habitId: spec.id,
        mode: spec.reminder.mode,
        reminderTime: spec.reminder.reminderTime ?? null,
        intervalMinutes: spec.reminder.intervalMinutes ?? null,
        windowStart: spec.reminder.windowStart ?? null,
        windowEnd: spec.reminder.windowEnd ?? null,
        enabled: spec.reminder.enabled,
        isTimeSensitive: spec.reminder.isTimeSensitive,
        notificationIds: []
      };
    }

    const habitLogs: Record<string, any> = {};
    for (let d = 0; d < 29; d += 1) {
      const dateKey = addingDays(startDate, d);
      const pseudoHit = (d * 7 + idx * 3) % 10;
      if (pseudoHit < 7) {
        habitLogs[dateKey] = {
          id: `44444444-4444-4444-8444-${String(idx).padStart(4, "0")}${String(d).padStart(8, "0")}`,
          habitId: spec.id,
          logDate: dateKey,
          value: spec.targetValue,
          status: "completed",
          completedAt: `${dateKey}T20:00:00Z`,
          updatedAt: `${dateKey}T20:00:00Z`
        };
      } else if (pseudoHit === 7 && spec.trackingType !== "checkbox") {
        habitLogs[dateKey] = {
          id: `44444444-4444-4444-8444-${String(idx).padStart(4, "0")}${String(d).padStart(8, "0")}`,
          habitId: spec.id,
          logDate: dateKey,
          value: Math.round(spec.targetValue * 0.5 * 100) / 100,
          status: "partial",
          completedAt: null,
          updatedAt: `${dateKey}T15:00:00Z`
        };
      }
    }

    // Leave some realistic live progress for today on Water
    if (idx === 0) {
      habitLogs[today] = {
        id: `44444444-4444-4444-8444-today0000000`,
        habitId: spec.id,
        logDate: today,
        value: 1.25,
        status: "partial",
        completedAt: null,
        updatedAt: nowISO
      };
    }

    snapshot.logsByHabit[spec.id] = habitLogs;
  });

  const sampleGoals: GoalItem[] = [
    {
      id: "55555555-5555-4555-8555-555555555501",
      title: "Launch My Portfolio",
      coverStyle: "workspace",
      targetDate: addingDays(today, 30),
      steps: [
        { id: "g1-s1", title: "Design wireframes", completed: true },
        { id: "g1-s2", title: "Build core pages", completed: true },
        { id: "g1-s3", title: "Write the “About Me” section", completed: false },
        { id: "g1-s4", title: "Add responsive project case studies", completed: false }
      ],
      createdAt: `${startDate}T08:00:00Z`,
      updatedAt: nowISO
    },
    {
      id: "55555555-5555-4555-8555-555555555502",
      title: "Run a Half Marathon",
      coverStyle: "runner",
      targetDate: addingDays(today, 60),
      steps: [
        { id: "g2-s1", title: "Run 5k consistently", completed: true },
        { id: "g2-s2", title: "Complete 10k tempo run", completed: false },
        { id: "g2-s3", title: "Build weekend long run to 16k", completed: false }
      ],
      createdAt: `${startDate}T08:00:00Z`,
      updatedAt: nowISO
    }
  ];

  snapshot.goals = sampleGoals;
  return snapshot;
}
