import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { dailySummary, type TodayHabitItem } from "./core/analyticsEngine";
import type { GoalItem, Habit } from "./core/domainModels";
import type { LocalDateKey } from "./core/localDateKey";
import { AppLockOverlay } from "./components/AppLockOverlay";
import { DesktopSideRail, FloatingTabBar, type DaymarkTab } from "./components/FloatingTabBar";
import { GoalEditorSheet } from "./components/GoalEditorSheet";
import { HabitEditorSheet } from "./components/HabitEditorSheet";
import { HabitsCatalogModal } from "./components/HabitsCatalogModal";
import { NumericStepperSheet } from "./components/NumericStepperSheet";
import { WhatsNewModal } from "./components/WhatsNewModal";
import { hashPin } from "./services/storage";
import { DaymarkProvider, useDaymark } from "./store/DaymarkContext";
import { GoalsView } from "./views/GoalsView";
import { HistoryView } from "./views/HistoryView";
import { InsightsView } from "./views/InsightsView";
import { SettingsView } from "./views/SettingsView";
import { TodayView } from "./views/TodayView";

function DaymarkShell() {
  const {
    snapshot,
    preferences,
    resolvedLocale,
    todayKey,
    toast,
    deepLinkedHabitId,
    clearDeepLinkedHabit,
    updatePreferences,
    updateProgress,
    saveHabit,
    setHabitStatus,
    deleteHabit,
    saveGoal,
    deleteGoal
  } = useDaymark();

  const [tab, setTab] = useState<DaymarkTab>("today");
  const [settingsAtRoot, setSettingsAtRoot] = useState(true);
  const [showEditor, setShowEditor] = useState<{ habit?: Habit } | null>(null);
  const [showGoalEditor, setShowGoalEditor] = useState<{ goal?: GoalItem } | null>(null);
  const [showCatalog, setShowCatalog] = useState(false);
  const [stepperTarget, setStepperTarget] = useState<{ item: TodayHabitItem; date: LocalDateKey } | null>(null);
  const [showWhatsNew, setShowWhatsNew] = useState(() => preferences.lastSeenVersion !== "1.0");
  const [isLocked, setIsLocked] = useState(() => preferences.appLockEnabled && Boolean(preferences.appLockPinHash));
  const hiddenAtRef = useRef<number | null>(null);

  // App Lock background grace evaluation
  useEffect(() => {
    const onVisibility = () => {
      if (document.visibilityState === "hidden") {
        hiddenAtRef.current = Date.now();
      } else if (document.visibilityState === "visible") {
        if (preferences.appLockEnabled && preferences.appLockPinHash && hiddenAtRef.current) {
          const elapsedMs = Date.now() - hiddenAtRef.current;
          const threshold =
            preferences.appLockGrace === "immediately"
              ? 0
              : preferences.appLockGrace === "oneMinute"
              ? 60_000
              : 300_000;
          if (elapsedMs >= threshold) {
            setIsLocked(true);
          }
        }
        hiddenAtRef.current = null;
      }
    };
    document.addEventListener("visibilitychange", onVisibility);
    return () => document.removeEventListener("visibilitychange", onVisibility);
  }, [preferences.appLockEnabled, preferences.appLockPinHash, preferences.appLockGrace]);

  // Open stepper sheet cleanly on notification deep link (never jump to edit on dismiss)
  useEffect(() => {
    if (!deepLinkedHabitId || isLocked) return;
    const summary = dailySummary(snapshot, todayKey, todayKey, preferences.firstWeekday);
    const matched = summary.items.find((i) => i.habit.id === deepLinkedHabitId);
    clearDeepLinkedHabit();
    if (!matched) return;
    setTab("today");
    setShowCatalog(false);
    setShowEditor(null);
    if (matched.habit.trackingType !== "checkbox") {
      setStepperTarget({ item: matched, date: todayKey });
    }
  }, [deepLinkedHabitId, isLocked, snapshot, todayKey, preferences.firstWeekday, clearDeepLinkedHabit]);

  const handleSelectTab = useCallback(
    (next: DaymarkTab) => {
      if (next === tab) {
        window.scrollTo({ top: 0, behavior: "smooth" });
        return;
      }
      setTab(next);
      window.scrollTo({ top: 0, behavior: "instant" as ScrollBehavior });
    },
    [tab]
  );

  const usedColors = useMemo(() => snapshot.habits.map((h) => h.colorHex), [snapshot.habits]);
  const showTabBar = !(tab === "settings" && !settingsAtRoot);

  const handleTapPlus = useCallback(() => {
    if (tab === "goals") {
      setShowGoalEditor({});
    } else {
      setShowEditor({});
    }
  }, [tab]);

  return (
    <div className="daymark-shell">
      <DesktopSideRail
        currentTab={tab}
        locale={resolvedLocale}
        onSelectTab={handleSelectTab}
        onTapPlus={handleTapPlus}
      />

      <main className="daymark-main">
        {tab === "today" && (
          <TodayView
            onOpenCatalog={() => setShowCatalog(true)}
            onOpenHistory={() => setTab("history")}
            onOpenSettings={() => setTab("settings")}
            onAddHabit={() => setShowEditor({})}
            onOpenStepper={(item, date) => setStepperTarget({ item, date })}
            onEditHabit={(habit) => setShowEditor({ habit })}
          />
        )}

        {tab === "goals" && (
          <GoalsView
            onAddGoal={() => setShowGoalEditor({})}
            onEditGoal={(goal) => setShowGoalEditor({ goal })}
          />
        )}

        {tab === "insights" && <InsightsView />}

        {tab === "history" && (
          <HistoryView
            onOpenCatalog={() => setShowCatalog(true)}
            onOpenStepper={(item, date) => setStepperTarget({ item, date })}
          />
        )}

        {tab === "settings" && (
          <SettingsView
            onOpenCatalog={() => setShowCatalog(true)}
            onOpenWhatsNew={() => setShowWhatsNew(true)}
            onRouteDepthChange={setSettingsAtRoot}
          />
        )}
      </main>

      {showTabBar && (
        <FloatingTabBar
          currentTab={tab}
          locale={resolvedLocale}
          onSelectTab={handleSelectTab}
          onTapPlus={handleTapPlus}
        />
      )}

      {stepperTarget && (
        <NumericStepperSheet
          habit={stepperTarget.item.habit}
          initialValue={stepperTarget.item.currentValue}
          locale={resolvedLocale}
          onSave={(value, status) =>
            updateProgress(stepperTarget.item.habit.id, stepperTarget.date, value, status)
          }
          onClose={() => setStepperTarget(null)}
        />
      )}

      {showEditor && (
        <HabitEditorSheet
          habitToEdit={showEditor.habit}
          existingSchedule={showEditor.habit ? snapshot.schedulesByHabit[showEditor.habit.id] : undefined}
          existingReminder={showEditor.habit ? snapshot.remindersByHabit[showEditor.habit.id] : undefined}
          usedColors={usedColors}
          firstWeekday={preferences.firstWeekday}
          locale={resolvedLocale}
          onSave={saveHabit}
          onDelete={deleteHabit}
          onClose={() => setShowEditor(null)}
        />
      )}

      {showGoalEditor && (
        <GoalEditorSheet
          goalToEdit={showGoalEditor.goal}
          onSave={saveGoal}
          onDelete={deleteGoal}
          onClose={() => setShowGoalEditor(null)}
        />
      )}

      {showCatalog && (
        <HabitsCatalogModal
          habits={snapshot.habits}
          locale={resolvedLocale}
          onEdit={(habit) => {
            setShowCatalog(false);
            setShowEditor({ habit });
          }}
          onAddNew={() => {
            setShowCatalog(false);
            setShowEditor({});
          }}
          onSetStatus={setHabitStatus}
          onDelete={deleteHabit}
          onClose={() => setShowCatalog(false)}
        />
      )}

      {showWhatsNew && !isLocked && (
        <WhatsNewModal
          onClose={() => {
            setShowWhatsNew(false);
            updatePreferences({ lastSeenVersion: "1.0" });
          }}
        />
      )}

      {isLocked && (
        <AppLockOverlay
          onUnlockAttempt={async (pin) => {
            const digest = await hashPin(pin);
            if (digest === preferences.appLockPinHash) {
              setIsLocked(false);
              return true;
            }
            return false;
          }}
        />
      )}

      {toast && (
        <div
          style={{
            position: "fixed",
            top: "max(16px, env(safe-area-inset-top))",
            left: "50%",
            transform: "translateX(-50%)",
            zIndex: 80,
            padding: "9px 16px",
            borderRadius: 999,
            background: toast.tone === "problem" ? "var(--alert-red)" : "var(--bg-secondary)",
            color: toast.tone === "problem" ? "#FFFFFF" : "var(--text-primary)",
            border: "1px solid var(--outline)",
            fontSize: 13,
            fontWeight: 700,
            boxShadow: "var(--card-shadow)",
            whiteSpace: "nowrap"
          }}
        >
          {toast.message}
        </div>
      )}
    </div>
  );
}

export function App() {
  return (
    <DaymarkProvider>
      <DaymarkShell />
    </DaymarkProvider>
  );
}
