import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from "react";
import { todayDateKey, type LocalDateKey } from "../core/localDateKey";
import type { GoalItem, Habit, HabitSchedule, HabitStatus, LogStatus, Reminder, DaymarkSnapshot } from "../core/domainModels";
import { applyQuickRecordToSnapshot, type QuickRecordAction } from "../core/quickRecorder";
import { decodeAndValidateBackup, backupToSnapshot, encodeBackup } from "../core/backupCodec";
import { resolvedDefaultIncrement } from "../core/domainModels";
import { triggerImpact, triggerSuccessHaptic } from "../services/haptics";
import { resolveLocale } from "../services/i18n";
import {
  registerNotificationHandlers,
  syncHabitReminders
} from "../services/notifications";
import {
  buildSampleSnapshot,
  emptySnapshot,
  eraseStoredData,
  hashPin,
  listAutoBackups,
  loadPreferences,
  loadSnapshot,
  savePreferences,
  saveSnapshot,
  writeAutoBackupSnapshot,
  type AppPreferences,
  type AutoBackupEntry
} from "../services/storage";

interface ToastState {
  message: string;
  tone: "done" | "problem";
}

interface DaymarkContextValue {
  snapshot: DaymarkSnapshot;
  preferences: AppPreferences;
  resolvedLocale: string;
  todayKey: LocalDateKey;
  autoBackups: AutoBackupEntry[];
  toast: ToastState | null;
  deepLinkedHabitId: string | null;
  clearDeepLinkedHabit: () => void;
  showToast: (message: string, tone?: "done" | "problem") => void;
  updatePreferences: (patch: Partial<AppPreferences>) => void;
  toggleCheckbox: (habitId: string, date: LocalDateKey) => void;
  updateProgress: (habitId: string, date: LocalDateKey, value: number, status?: LogStatus) => void;
  applyQuickAction: (habitId: string, action: QuickRecordAction, date?: LocalDateKey) => void;
  saveHabit: (habit: Habit, schedule: HabitSchedule, reminder: Reminder | null) => void;
  setHabitStatus: (habitId: string, status: HabitStatus) => void;
  deleteHabit: (habitId: string) => void;
  saveGoal: (goal: GoalItem) => void;
  toggleGoalStep: (goalId: string, stepId: string) => void;
  deleteGoal: (goalId: string) => void;
  loadSampleData: () => void;
  exportBackupJSON: () => string;
  importBackupJSON: (raw: string) => void;
  restoreAutoBackup: (entry: AutoBackupEntry) => void;
  triggerManualBackup: () => Promise<void>;
  eraseAllData: () => Promise<void>;
  setPinLock: (pin: string | null) => Promise<void>;
}

const DaymarkContext = createContext<DaymarkContextValue | null>(null);

export function DaymarkProvider({ children }: { children: React.ReactNode }) {
  const [snapshot, setSnapshot] = useState<DaymarkSnapshot>(emptySnapshot);
  const [preferences, setPreferences] = useState<AppPreferences>(loadPreferences);
  const [autoBackups, setAutoBackups] = useState<AutoBackupEntry[]>([]);
  const [toast, setToast] = useState<ToastState | null>(null);
  const [deepLinkedHabitId, setDeepLinkedHabitId] = useState<string | null>(null);
  const [hydrated, setHydrated] = useState(false);

  const backupTimerRef = useRef<number | null>(null);
  const toastTimerRef = useRef<number | null>(null);
  const todayKey = todayDateKey();
  const resolvedLocale = useMemo(() => resolveLocale(preferences.language), [preferences.language]);

  const showToast = useCallback((message: string, tone: "done" | "problem" = "done") => {
    setToast({ message, tone });
    if (toastTimerRef.current) window.clearTimeout(toastTimerRef.current);
    toastTimerRef.current = window.setTimeout(() => setToast(null), 2600);
  }, []);

  const persistSnapshot = useCallback((next: DaymarkSnapshot) => {
    setSnapshot(next);
    void saveSnapshot(next);
    void syncHabitReminders(next);
    if (backupTimerRef.current) window.clearTimeout(backupTimerRef.current);
    backupTimerRef.current = window.setTimeout(() => {
      void writeAutoBackupSnapshot(next, false).then(() => listAutoBackups().then(setAutoBackups));
    }, 1200);
  }, []);

  useEffect(() => {
    void loadSnapshot().then((loaded) => {
      setSnapshot(loaded);
      setHydrated(true);
      void syncHabitReminders(loaded);
    });
    void listAutoBackups().then(setAutoBackups);
  }, []);

  // Apply theme & typography attributes on <html>
  useEffect(() => {
    const root = document.documentElement;
    const applyTheme = () => {
      const darkPreferred = window.matchMedia("(prefers-color-scheme: dark)").matches;
      const effective =
        preferences.themeMode === "system" ? (darkPreferred ? "dark" : "light") : preferences.themeMode;
      root.setAttribute("data-theme", effective);
    };
    applyTheme();
    root.setAttribute("data-font", preferences.fontPreset);
    const media = window.matchMedia("(prefers-color-scheme: dark)");
    media.addEventListener("change", applyTheme);
    return () => media.removeEventListener("change", applyTheme);
  }, [preferences.themeMode, preferences.fontPreset]);

  // URL deep-link (?habit=...&action=...) + Service Worker / Capacitor notification listeners
  useEffect(() => {
    if (!hydrated) return;

    const params = new URLSearchParams(window.location.search);
    const urlHabit = params.get("habit");
    const urlAction = params.get("action");
    if (urlHabit) {
      if (urlAction === "mark_complete") {
        const applied = applyQuickRecordToSnapshot(snapshot, urlHabit, { type: "mark_complete" }, todayKey);
        if (applied) {
          persistSnapshot(applied.snapshot);
          showToast(`${applied.result.habit.name} completed`);
        }
      } else if (urlAction === "add_default") {
        const applied = applyQuickRecordToSnapshot(snapshot, urlHabit, { type: "add_default" }, todayKey);
        if (applied) {
          persistSnapshot(applied.snapshot);
          showToast(`+${resolvedDefaultIncrement(applied.result.habit)} recorded`);
        }
      } else if (urlAction === "skip_today") {
        const applied = applyQuickRecordToSnapshot(snapshot, urlHabit, { type: "skip_today" }, todayKey);
        if (applied) {
          persistSnapshot(applied.snapshot);
          showToast(`${applied.result.habit.name} skipped`);
        }
      } else {
        setDeepLinkedHabitId(urlHabit);
      }
      window.history.replaceState({}, "", window.location.pathname);
    }
  }, [hydrated]);

  useEffect(() => {
    let cleanup: (() => void) | undefined;
    void registerNotificationHandlers((habitId, action) => {
      if (action === "open") {
        setDeepLinkedHabitId(habitId);
        return;
      }
      setSnapshot((prev) => {
        const applied = applyQuickRecordToSnapshot(prev, habitId, action, todayDateKey());
        if (!applied) return prev;
        void saveSnapshot(applied.snapshot);
        void syncHabitReminders(applied.snapshot);
        showToast(`${applied.result.habit.name} updated`);
        return applied.snapshot;
      });
    }).then((fn) => {
      cleanup = fn;
    });
    return () => {
      cleanup?.();
    };
  }, [showToast]);

  const updatePreferences = useCallback((patch: Partial<AppPreferences>) => {
    setPreferences((prev) => {
      const next = { ...prev, ...patch };
      savePreferences(next);
      return next;
    });
  }, []);

  const toggleCheckbox = useCallback(
    (habitId: string, date: LocalDateKey) => {
      const applied = applyQuickRecordToSnapshot(snapshot, habitId, { type: "toggle_checkbox" }, date);
      if (!applied) return;
      persistSnapshot(applied.snapshot);
      if (applied.result.log.status === "completed") {
        void triggerSuccessHaptic(preferences.haptics);
      } else {
        void triggerImpact(preferences.haptics, "light");
      }
    },
    [snapshot, persistSnapshot, preferences.haptics]
  );

  const updateProgress = useCallback(
    (habitId: string, date: LocalDateKey, value: number, status?: LogStatus) => {
      const applied = applyQuickRecordToSnapshot(
        snapshot,
        habitId,
        { type: "set_value", value, explicitStatus: status },
        date
      );
      if (!applied) return;
      persistSnapshot(applied.snapshot);
      if (applied.result.log.status === "completed") {
        void triggerSuccessHaptic(preferences.haptics);
        showToast(`${applied.result.habit.name} completed`);
      } else {
        void triggerImpact(preferences.haptics, "light");
      }
    },
    [snapshot, persistSnapshot, preferences.haptics, showToast]
  );

  const applyQuickAction = useCallback(
    (habitId: string, action: QuickRecordAction, date: LocalDateKey = todayDateKey()) => {
      const applied = applyQuickRecordToSnapshot(snapshot, habitId, action, date);
      if (!applied) return;
      persistSnapshot(applied.snapshot);
      void triggerImpact(preferences.haptics, "light");
    },
    [snapshot, persistSnapshot, preferences.haptics]
  );

  const saveHabit = useCallback(
    (habit: Habit, schedule: HabitSchedule, reminder: Reminder | null) => {
      const exists = snapshot.habits.some((h) => h.id === habit.id);
      const nextHabits = exists
        ? snapshot.habits.map((h) => (h.id === habit.id ? habit : h))
        : [...snapshot.habits, { ...habit, sortOrder: snapshot.habits.length }];
      const nextReminders = { ...snapshot.remindersByHabit };
      if (reminder) {
        nextReminders[habit.id] = reminder;
      } else {
        delete nextReminders[habit.id];
      }
      persistSnapshot({
        ...snapshot,
        habits: nextHabits,
        schedulesByHabit: { ...snapshot.schedulesByHabit, [habit.id]: schedule },
        remindersByHabit: nextReminders
      });
      void triggerImpact(preferences.haptics, "medium");
      showToast(exists ? "Habit saved" : "Habit added");
    },
    [snapshot, persistSnapshot, preferences.haptics, showToast]
  );

  const setHabitStatus = useCallback(
    (habitId: string, status: HabitStatus) => {
      const nextHabits = snapshot.habits.map((h) =>
        h.id === habitId ? { ...h, status, updatedAt: new Date().toISOString() } : h
      );
      persistSnapshot({ ...snapshot, habits: nextHabits });
    },
    [snapshot, persistSnapshot]
  );

  const deleteHabit = useCallback(
    (habitId: string) => {
      const nextSchedules = { ...snapshot.schedulesByHabit };
      const nextLogs = { ...snapshot.logsByHabit };
      const nextReminders = { ...snapshot.remindersByHabit };
      delete nextSchedules[habitId];
      delete nextLogs[habitId];
      delete nextReminders[habitId];
      persistSnapshot({
        ...snapshot,
        habits: snapshot.habits.filter((h) => h.id !== habitId),
        schedulesByHabit: nextSchedules,
        logsByHabit: nextLogs,
        remindersByHabit: nextReminders
      });
      showToast("Habit deleted");
    },
    [snapshot, persistSnapshot, showToast]
  );

  const saveGoal = useCallback(
    (goal: GoalItem) => {
      const existing = snapshot.goals ?? [];
      const exists = existing.some((g) => g.id === goal.id);
      const nextGoals = exists ? existing.map((g) => (g.id === goal.id ? goal : g)) : [...existing, goal];
      persistSnapshot({ ...snapshot, goals: nextGoals });
      void triggerImpact(preferences.haptics, "medium");
      showToast(exists ? "Goal saved" : "Goal added");
    },
    [snapshot, persistSnapshot, preferences.haptics, showToast]
  );

  const toggleGoalStep = useCallback(
    (goalId: string, stepId: string) => {
      const existing = snapshot.goals ?? [];
      let completedGoal = false;
      const nextGoals = existing.map((goal) => {
        if (goal.id !== goalId) return goal;
        const steps = goal.steps.map((s) => (s.id === stepId ? { ...s, completed: !s.completed } : s));
        completedGoal = steps.length > 0 && steps.every((s) => s.completed);
        return { ...goal, steps, updatedAt: new Date().toISOString() };
      });
      persistSnapshot({ ...snapshot, goals: nextGoals });
      if (completedGoal) {
        void triggerSuccessHaptic(preferences.haptics);
      } else {
        void triggerImpact(preferences.haptics, "light");
      }
    },
    [snapshot, persistSnapshot, preferences.haptics]
  );

  const deleteGoal = useCallback(
    (goalId: string) => {
      const existing = snapshot.goals ?? [];
      persistSnapshot({ ...snapshot, goals: existing.filter((g) => g.id !== goalId) });
      showToast("Goal deleted");
    },
    [snapshot, persistSnapshot, showToast]
  );

  const loadSampleData = useCallback(() => {
    const sample = buildSampleSnapshot();
    persistSnapshot(sample);
    showToast("Sample habits loaded");
  }, [persistSnapshot, showToast]);

  const exportBackupJSON = useCallback(() => encodeBackup(snapshot), [snapshot]);

  const importBackupJSON = useCallback(
    (raw: string) => {
      const parsed = decodeAndValidateBackup(raw);
      const restored = backupToSnapshot(parsed, snapshot.settings);
      persistSnapshot(restored);
      showToast("Backup restored");
    },
    [snapshot.settings, persistSnapshot, showToast]
  );

  const restoreAutoBackup = useCallback(
    (entry: AutoBackupEntry) => {
      importBackupJSON(entry.json);
    },
    [importBackupJSON]
  );

  const triggerManualBackup = useCallback(async () => {
    await writeAutoBackupSnapshot(snapshot, true);
    setAutoBackups(await listAutoBackups());
    showToast("Snapshot saved on device");
  }, [snapshot, showToast]);

  const eraseAllData = useCallback(async () => {
    await eraseStoredData();
    const blank = emptySnapshot();
    setSnapshot(blank);
    setAutoBackups([]);
    await syncHabitReminders(blank);
    showToast("All data erased");
  }, [showToast]);

  const setPinLock = useCallback(
    async (pin: string | null) => {
      if (!pin) {
        updatePreferences({ appLockEnabled: false, appLockPinHash: null });
        showToast("App Lock disabled");
        return;
      }
      const digest = await hashPin(pin);
      updatePreferences({ appLockEnabled: true, appLockPinHash: digest });
      showToast("App Lock enabled");
    },
    [updatePreferences, showToast]
  );

  return (
    <DaymarkContext.Provider
      value={{
        snapshot,
        preferences,
        resolvedLocale,
        todayKey,
        autoBackups,
        toast,
        deepLinkedHabitId,
        clearDeepLinkedHabit: () => setDeepLinkedHabitId(null),
        showToast,
        updatePreferences,
        toggleCheckbox,
        updateProgress,
        applyQuickAction,
        saveHabit,
        setHabitStatus,
        deleteHabit,
        saveGoal,
        toggleGoalStep,
        deleteGoal,
        loadSampleData,
        exportBackupJSON,
        importBackupJSON,
        restoreAutoBackup,
        triggerManualBackup,
        eraseAllData,
        setPinLock
      }}
    >
      {children}
    </DaymarkContext.Provider>
  );
}

export function useDaymark(): DaymarkContextValue {
  const ctx = useContext(DaymarkContext);
  if (!ctx) throw new Error("useDaymark must be used within DaymarkProvider");
  return ctx;
}
