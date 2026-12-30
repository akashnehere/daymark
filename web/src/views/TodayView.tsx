import { useMemo, useState } from "react";
import { Calendar, Check, Droplet, Forward, ListChecks, Pencil, Plus, Sparkles, Sun } from "lucide-react";
import { dailySummary, habitPerformances, type TodayHabitItem } from "../core/analyticsEngine";
import type { Habit } from "../core/domainModels";
import { addingDays, startOfWeek, type LocalDateKey } from "../core/localDateKey";
import { useDaymark } from "../store/DaymarkContext";
import { formatHeaderDate, formatNum, getWeekdayLabels, t } from "../services/i18n";
import { HabitIcon } from "../components/HabitIcon";
import { CheckpointButton, LinearProgressBar } from "../components/ProgressVisuals";

type TodaySegment = "statistic" | "habits";

const DAILY_QUOTES: Array<{ text: string; author: string }> = [
  { text: "The secret of getting ahead is getting started.", author: "Mark Twain" },
  { text: "Small daily improvements over time lead to stunning results.", author: "Robin Sharma" },
  { text: "Discipline is choosing between what you want now and what you want most.", author: "Abraham Lincoln" },
  { text: "We are what we repeatedly do. Excellence is not an act, but a habit.", author: "Will Durant" }
];

export function TodayView({
  onOpenCatalog,
  onOpenHistory,
  onOpenSettings,
  onAddHabit,
  onOpenStepper,
  onEditHabit
}: {
  onOpenCatalog: () => void;
  onOpenHistory: () => void;
  onOpenSettings: () => void;
  onAddHabit: () => void;
  onOpenStepper: (item: TodayHabitItem, date: LocalDateKey) => void;
  onEditHabit: (habit: Habit) => void;
}) {
  const {
    snapshot,
    preferences,
    resolvedLocale,
    todayKey,
    toggleCheckbox,
    toggleGoalStep,
    applyQuickAction,
    loadSampleData
  } = useDaymark();

  const [selectedDay, setSelectedDay] = useState<LocalDateKey>(todayKey);
  const [segment, setSegment] = useState<TodaySegment>("habits");

  const weekStartKey = useMemo(
    () => startOfWeek(todayKey, preferences.firstWeekday),
    [todayKey, preferences.firstWeekday]
  );

  const weekdayLabels = useMemo(
    () => getWeekdayLabels(resolvedLocale, preferences.firstWeekday),
    [resolvedLocale, preferences.firstWeekday]
  );

  const weekDays = useMemo(
    () =>
      Array.from({ length: 7 }, (_, i) => {
        const key = addingDays(weekStartKey, i);
        return {
          key,
          dayNum: Number(key.slice(8, 10)),
          label: weekdayLabels[i]?.short ?? "",
          isFuture: key > todayKey,
          isToday: key === todayKey
        };
      }),
    [weekStartKey, weekdayLabels, todayKey]
  );

  const summary = useMemo(
    () =>
      dailySummary(
        snapshot,
        selectedDay,
        todayKey,
        preferences.firstWeekday,
        selectedDay < todayKey
      ),
    [snapshot, selectedDay, todayKey, preferences.firstWeekday]
  );

  const allPerformances = useMemo(
    () =>
      habitPerformances(
        snapshot,
        addingDays(todayKey, -364),
        todayKey,
        todayKey,
        preferences.firstWeekday
      ),
    [snapshot, todayKey, preferences.firstWeekday]
  );

  const topStreakPerf = useMemo(() => {
    if (allPerformances.length === 0) return null;
    return [...allPerformances].sort(
      (a, b) => b.streak.longestStreak - a.streak.longestStreak
    )[0];
  }, [allPerformances]);

  const quote = useMemo(() => {
    const dayNum = Number(todayKey.slice(8, 10)) || 1;
    return DAILY_QUOTES[(dayNum - 1) % DAILY_QUOTES.length];
  }, [todayKey]);

  const initials = useMemo(() => {
    const words = preferences.displayName.trim().split(/\s+/).filter(Boolean);
    if (words.length === 0) return "DM";
    if (words.length === 1) return words[0].slice(0, 2).toUpperCase();
    return `${words[0][0]}${words[1][0]}`.toUpperCase();
  }, [preferences.displayName]);

  const greetingHeading = preferences.displayName.trim()
    ? `Hello, ${preferences.displayName.trim()}!`
    : "Do More.";

  const nextGoalStep = useMemo(() => {
    for (const goal of snapshot.goals ?? []) {
      const pending = goal.steps.find((s) => !s.completed);
      if (pending) return { goal, step: pending };
    }
    return null;
  }, [snapshot.goals]);

  const ringProgress = useMemo(() => {
    if (summary.scheduledCount > 0 && segment === "statistic" && (topStreakPerf?.streak.longestStreak ?? 0) === 0) {
      return summary.completionRatio;
    }
    const streakVal = topStreakPerf?.streak.longestStreak ?? 0;
    if (streakVal > 0) return Math.min(1, Math.max(0.25, summary.completionRatio || 0.72));
    return summary.completionRatio;
  }, [summary, segment, topStreakPerf]);

  const ringSize = 204;
  const ringStroke = 16;
  const radius = (ringSize - ringStroke) / 2;
  const circumference = 2 * Math.PI * radius;
  const dashOffset = circumference * (1 - Math.min(1, Math.max(0, ringProgress)));

  return (
    <div className="daymark-page">
      {/* Header */}
      <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 14 }}>
        <div>
          <h1 className="dm-large-title">{greetingHeading}</h1>
          <div className="dm-header-date" style={{ marginTop: 3 }}>
            {formatHeaderDate(selectedDay, resolvedLocale)}
          </div>
        </div>

        <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
          <button
            type="button"
            className="dm-icon-circle"
            onClick={onOpenCatalog}
            aria-label="Manage Habits"
          >
            <ListChecks size={16} />
          </button>
          <button
            type="button"
            className="dm-icon-circle tabular"
            onClick={onOpenSettings}
            aria-label="Profile & Settings"
            style={{
              background: "var(--bg-secondary)",
              fontWeight: 800,
              fontSize: 12
            }}
          >
            {initials}
          </button>
        </div>
      </div>

      {/* Repeat days / Interactive 7-Day Week Strip */}
      <div className="dm-card" style={{ padding: "14px 14px 12px", marginBottom: 14 }}>
        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 10 }}>
          <span style={{ fontSize: 14, fontWeight: 700 }}>Repeat days</span>
          <button
            type="button"
            onClick={onOpenHistory}
            aria-label="Open History Calendar"
            style={{
              border: "none",
              background: "transparent",
              color: "var(--text-subtitle)",
              display: "inline-flex",
              alignItems: "center",
              cursor: "pointer",
              padding: 2
            }}
          >
            <Calendar size={16} />
          </button>
        </div>

        <div className="dm-week-strip">
          {weekDays.map((day) => {
            const isSelected = day.key === selectedDay;
            return (
              <button
                key={day.key}
                type="button"
                disabled={day.isFuture}
                onClick={() => setSelectedDay(day.key)}
                className={`dm-week-day-btn${isSelected ? " selected" : ""}${day.isToday ? " today" : ""}`}
                style={{ opacity: day.isFuture ? 0.38 : 1 }}
              >
                <span style={{ fontSize: 11, fontWeight: 600 }}>{day.label}</span>
                <span className="dm-week-day-circle tabular">{day.dayNum}</span>
              </button>
            );
          })}
        </div>
      </div>

      {/* Editorial Daily Quote */}
      {preferences.showDailyQuote && (
        <div className="dm-quote-serif" style={{ marginBottom: 14, paddingLeft: 2 }}>
          “{quote.text}” — {quote.author}
        </div>
      )}

      {snapshot.habits.length === 0 ? (
        <div className="dm-card" style={{ padding: 26, textAlign: "center" }}>
          <div
            style={{
              width: 56,
              height: 56,
              borderRadius: 16,
              background: "rgba(34, 197, 94, 0.16)",
              display: "flex",
              alignItems: "center",
              justifyContent: "center",
              margin: "0 auto 14px"
            }}
          >
            <Sparkles size={26} color="var(--accent-lime-text)" />
          </div>
          <h2 style={{ margin: "0 0 6px", fontSize: 19, fontWeight: 800 }}>Build your everyday</h2>
          <p style={{ margin: "0 0 18px", fontSize: 13, color: "var(--text-subtitle)", lineHeight: 1.5 }}>
            Track daily routines, hydration intervals, and goals with zero servers or tracking.
          </p>
          <div style={{ display: "grid", gap: 10, maxWidth: 320, margin: "0 auto" }}>
            <button type="button" className="dm-primary-cta" onClick={onAddHabit}>
              <Plus size={17} />
              {t("Add Habit", resolvedLocale)}
            </button>
            <button
              type="button"
              className="dm-pill-btn"
              style={{ justifyContent: "center", padding: "11px 14px" }}
              onClick={loadSampleData}
            >
              {t("Load Sample Habits", resolvedLocale)}
            </button>
          </div>
        </div>
      ) : (
        <>
          {/* Mobile Segmented Pill Switcher (Statistic | Habits) */}
          <div className="dm-mobile-seg-wrap" style={{ marginBottom: 14 }}>
            <div className="dm-seg-pill">
              <button
                type="button"
                className={`dm-seg-btn${segment === "statistic" ? " active" : ""}`}
                onClick={() => setSegment("statistic")}
              >
                Statistic
              </button>
              <button
                type="button"
                className={`dm-seg-btn${segment === "habits" ? " active" : ""}`}
                onClick={() => setSegment("habits")}
              >
                Habits
              </button>
            </div>
          </div>

          <div className="dm-today-layout">
            {/* Statistic Hero Card (Always visible on >= 960px landscape/desktop, or when Statistic tab selected on mobile) */}
            <div
              className="dm-hero-streak-card dm-today-panel-hidden-mobile"
              style={{ display: segment === "statistic" ? "block" : "none" }}
            >
              <div className="dm-hero-aura" />

              <div style={{ position: "relative", zIndex: 1 }}>
                <div style={{ fontSize: 19, fontWeight: 800 }}>Longest Streak</div>
                <div style={{ fontSize: 13, color: "var(--text-subtitle)", marginTop: 2 }}>
                  {topStreakPerf?.habit.name ?? t("Daily Progress", resolvedLocale)}
                </div>

                <div className="dm-hero-ring-wrap">
                  <svg
                    width={ringSize}
                    height={ringSize}
                    viewBox={`0 0 ${ringSize} ${ringSize}`}
                    style={{ position: "absolute", inset: 0, transform: "rotate(-90deg)" }}
                  >
                    <defs>
                      <linearGradient id="dmHeroGradient" x1="0%" y1="0%" x2="100%" y2="100%">
                        <stop offset="0%" stopColor="#38BDF8" />
                        <stop offset="55%" stopColor="#22C55E" />
                        <stop offset="100%" stopColor="#A3E635" />
                      </linearGradient>
                    </defs>
                    <circle
                      cx={ringSize / 2}
                      cy={ringSize / 2}
                      r={radius}
                      fill="none"
                      stroke="rgba(255,255,255,0.10)"
                      strokeWidth={ringStroke}
                    />
                    <circle
                      cx={ringSize / 2}
                      cy={ringSize / 2}
                      r={radius}
                      fill="none"
                      stroke="url(#dmHeroGradient)"
                      strokeWidth={ringStroke}
                      strokeLinecap="round"
                      strokeDasharray={circumference}
                      strokeDashoffset={dashOffset}
                      style={{
                        transition: "stroke-dashoffset 520ms cubic-bezier(0.22, 1, 0.36, 1)"
                      }}
                    />
                  </svg>

                  <div className="dm-hero-ring-core">
                    <div className="tabular" style={{ fontSize: 42, fontWeight: 800, lineHeight: 1 }}>
                      {topStreakPerf?.streak.longestStreak ?? 0}
                    </div>
                    <div style={{ fontSize: 14, fontWeight: 600, color: "#64748B", marginTop: 3 }}>
                      {topStreakPerf?.streak.unit === "weeks" ? "weeks" : "days"}
                    </div>
                  </div>
                </div>

                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                    paddingTop: 10,
                    borderTop: "1px solid var(--outline)",
                    fontSize: 12
                  }}
                >
                  <span style={{ color: "var(--text-subtitle)", fontWeight: 600 }}>Today Completed</span>
                  <span className="tabular" style={{ fontWeight: 800 }}>
                    {summary.completedCount}/{summary.scheduledCount} ({summary.percentageInt}%)
                  </span>
                </div>
              </div>
            </div>

            {/* Habits List Panel */}
            <div
              className="dm-today-panel-hidden-mobile"
              style={{ display: segment === "habits" ? "block" : "none" }}
            >
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 10 }}>
                <span className="dm-eyebrow">
                  UP NEXT · {summary.items.length} ITEMS
                </span>
                <span className="tabular" style={{ fontSize: 12, fontWeight: 700, color: "var(--accent-lime-text)" }}>
                  {summary.completedCount}/{summary.scheduledCount} done
                </span>
              </div>

              {summary.items.length === 0 ? (
                <div className="dm-card" style={{ padding: 24, textAlign: "center" }}>
                  <Sun size={26} color="var(--accent-lime-text)" style={{ marginBottom: 8 }} />
                  <div style={{ fontSize: 16, fontWeight: 700 }}>Rest day</div>
                  <div style={{ fontSize: 13, color: "var(--text-subtitle)", marginTop: 4 }}>
                    No habits scheduled for this date.
                  </div>
                </div>
              ) : (
                <div className="dm-today-habits-grid">
                  {summary.items.map((item) => {
                    const { habit, log, streak } = item;
                    const isSkipped = log?.status === "skipped";
                    const targetLabel =
                      habit.trackingType === "checkbox"
                        ? ""
                        : `${formatNum(habit.targetValue, resolvedLocale)}${habit.unit ? ` ${habit.unit}` : ""}`;

                    return (
                      <div
                        key={habit.id}
                        className="dm-card"
                        style={{
                          padding: "12px 14px",
                          display: "flex",
                          flexDirection: "column",
                          gap: 9,
                          opacity: isSkipped ? 0.65 : 1
                        }}
                      >
                        <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                          <div
                            className="dm-habit-icon-tile"
                            onClick={() =>
                              habit.trackingType === "checkbox"
                                ? toggleCheckbox(habit.id, selectedDay)
                                : onOpenStepper(item, selectedDay)
                            }
                          >
                            <HabitIcon symbolName={habit.symbolName} size={18} color={habit.colorHex} />
                            {targetLabel && (
                              <span
                                className="tabular"
                                style={{ fontSize: 10, fontWeight: 700, color: "var(--text-subtitle)", lineHeight: 1 }}
                              >
                                {targetLabel}
                              </span>
                            )}
                          </div>

                          <div
                            onClick={() =>
                              habit.trackingType === "checkbox"
                                ? toggleCheckbox(habit.id, selectedDay)
                                : onOpenStepper(item, selectedDay)
                            }
                            style={{ flex: 1, minWidth: 0, cursor: "pointer" }}
                          >
                            <div
                              style={{
                                fontSize: 15,
                                fontWeight: 700,
                                whiteSpace: "nowrap",
                                overflow: "hidden",
                                textOverflow: "ellipsis",
                                color: item.isCompleted ? "var(--text-subtitle)" : "var(--text-primary)",
                                textDecoration: item.isCompleted ? "line-through" : "none"
                              }}
                            >
                              {habit.name}
                            </div>

                            <div
                              className="tabular"
                              style={{
                                fontSize: 12,
                                color: "var(--text-subtitle)",
                                marginTop: 3,
                                display: "flex",
                                alignItems: "center",
                                gap: 6
                              }}
                            >
                              <span style={{ display: "inline-flex", alignItems: "center", gap: 3 }}>
                                <Droplet size={12} color="var(--text-subtitle)" />
                                {streak.currentStreak} {streak.unit}
                              </span>
                              {habit.trackingType !== "checkbox" && !isSkipped && (
                                <span>
                                  · {formatNum(item.currentValue, resolvedLocale)}/{targetLabel}
                                </span>
                              )}
                              {isSkipped && <span>· {t("Skipped", resolvedLocale)}</span>}
                            </div>
                          </div>

                          <div style={{ display: "flex", alignItems: "center", gap: 6 }}>
                            <button
                              type="button"
                              className="dm-icon-circle"
                              style={{ width: 28, height: 28 }}
                              onClick={() => onEditHabit(habit)}
                              aria-label={`Edit ${habit.name}`}
                            >
                              <Pencil size={12} />
                            </button>

                            <CheckpointButton
                              completed={item.isCompleted}
                              skipped={isSkipped}
                              accentColor="var(--accent-emerald)"
                              ariaLabel={
                                habit.trackingType === "checkbox"
                                  ? `Toggle ${habit.name}`
                                  : `Log ${habit.name}`
                              }
                              onClick={() =>
                                habit.trackingType === "checkbox"
                                  ? toggleCheckbox(habit.id, selectedDay)
                                  : onOpenStepper(item, selectedDay)
                              }
                            />
                          </div>
                        </div>

                        {habit.trackingType !== "checkbox" && (
                          <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                            <div style={{ flex: 1 }}>
                              <LinearProgressBar
                                percent={isSkipped ? 0 : item.progressRatio}
                                height={4}
                                activeColor={item.isCompleted ? "var(--accent-emerald)" : habit.colorHex}
                              />
                            </div>
                            {!isSkipped && (
                              <button
                                type="button"
                                onClick={() => applyQuickAction(habit.id, { type: "skip_today" }, selectedDay)}
                                style={{
                                  border: "none",
                                  background: "transparent",
                                  color: "var(--text-subtitle)",
                                  fontSize: 11,
                                  fontWeight: 600,
                                  display: "inline-flex",
                                  alignItems: "center",
                                  gap: 3,
                                  cursor: "pointer",
                                  padding: 0
                                }}
                              >
                                <Forward size={11} />
                                Skip
                              </button>
                            )}
                          </div>
                        )}
                      </div>
                    );
                  })}

                  {/* Priority Next Goal Step Card (Image 2 touch!) */}
                  {nextGoalStep && (
                    <div
                      className="dm-card"
                      onClick={() => toggleGoalStep(nextGoalStep.goal.id, nextGoalStep.step.id)}
                      style={{
                        padding: "13px 15px",
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "space-between",
                        gap: 12,
                        cursor: "pointer"
                      }}
                    >
                      <div style={{ minWidth: 0 }}>
                        <div className="dm-eyebrow" style={{ marginBottom: 3 }}>
                          PRIORITY GOAL · {nextGoalStep.goal.title}
                        </div>
                        <div style={{ fontSize: 14, fontWeight: 700 }}>
                          {nextGoalStep.step.title}
                        </div>
                      </div>
                      <span
                        style={{
                          width: 28,
                          height: 28,
                          borderRadius: 999,
                          border: "1.6px solid var(--outline-strong)",
                          display: "inline-flex",
                          alignItems: "center",
                          justifyContent: "center",
                          flexShrink: 0
                        }}
                      >
                        <Check size={14} style={{ opacity: 0.2 }} />
                      </span>
                    </div>
                  )}
                </div>
              )}
            </div>
          </div>
        </>
      )}
    </div>
  );
}
