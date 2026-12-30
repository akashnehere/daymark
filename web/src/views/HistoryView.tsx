import { useMemo, useState } from "react";
import { ChevronLeft, ChevronRight, ListChecks } from "lucide-react";
import { dailySummary, type TodayHabitItem } from "../core/analyticsEngine";
import { dateKeyFromDate, makeDateKey, type LocalDateKey } from "../core/localDateKey";
import { useDaymark } from "../store/DaymarkContext";
import { formatHeaderDate, formatMonthYear, formatNum, getWeekdayLabels, t } from "../services/i18n";
import { HabitIcon } from "../components/HabitIcon";
import { CheckpointButton } from "../components/ProgressVisuals";

export function HistoryView({
  onOpenCatalog,
  onOpenStepper
}: {
  onOpenCatalog: () => void;
  onOpenStepper: (item: TodayHabitItem, date: LocalDateKey) => void;
}) {
  const { snapshot, preferences, resolvedLocale, todayKey, toggleCheckbox } = useDaymark();
  const [selectedDate, setSelectedDate] = useState<LocalDateKey>(todayKey);
  const [monthOffset, setMonthOffset] = useState<number>(0);

  const displayedMonthDate = useMemo(() => {
    const now = new Date();
    return new Date(now.getFullYear(), now.getMonth() + monthOffset, 1);
  }, [monthOffset]);

  const weekdays = useMemo(
    () => getWeekdayLabels(resolvedLocale, preferences.firstWeekday),
    [resolvedLocale, preferences.firstWeekday]
  );

  const monthCells = useMemo(() => {
    const year = displayedMonthDate.getFullYear();
    const monthIndex = displayedMonthDate.getMonth();
    const firstKey = makeDateKey(year, monthIndex + 1, 1)!;
    const firstDate = new Date(year, monthIndex, 1);
    const foundationDay = firstDate.getDay() + 1; // 1 = Sun ... 7 = Sat
    const leading = (foundationDay - preferences.firstWeekday + 7) % 7;
    const daysInMonth = new Date(year, monthIndex + 1, 0).getDate();

    const cells: Array<LocalDateKey | null> = Array(leading).fill(null);
    for (let d = 1; d <= daysInMonth; d += 1) {
      cells.push(makeDateKey(year, monthIndex + 1, d));
    }
    void firstKey;
    return cells;
  }, [displayedMonthDate, preferences.firstWeekday]);

  const selectedSummary = useMemo(
    () => dailySummary(snapshot, selectedDate, todayKey, preferences.firstWeekday, selectedDate < todayKey),
    [snapshot, selectedDate, todayKey, preferences.firstWeekday]
  );

  return (
    <div className="daymark-page">
      <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 18 }}>
        <h1 className="dm-large-title">{t("History.", resolvedLocale)}</h1>
        <button type="button" className="dm-icon-circle" onClick={onOpenCatalog} aria-label="Manage Habits">
          <ListChecks size={17} />
        </button>
      </div>

      <div className="dm-history-layout">
        {/* Month Calendar Card */}
        <div className="dm-card" style={{ padding: 16 }}>
        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 14 }}>
          <button
            type="button"
            className="dm-icon-circle"
            onClick={() => setMonthOffset((m) => m - 1)}
            aria-label="Previous Month"
          >
            <ChevronLeft size={16} />
          </button>
          <div style={{ fontSize: 15, fontWeight: 800, textTransform: "capitalize" }}>
            {formatMonthYear(displayedMonthDate, resolvedLocale)}
          </div>
          <button
            type="button"
            className="dm-icon-circle"
            onClick={() => setMonthOffset((m) => Math.min(0, m + 1))}
            disabled={monthOffset >= 0}
            aria-label="Next Month"
            style={{ opacity: monthOffset >= 0 ? 0.35 : 1 }}
          >
            <ChevronRight size={16} />
          </button>
        </div>

        <div style={{ display: "grid", gridTemplateColumns: "repeat(7, 1fr)", gap: 6, marginBottom: 6 }}>
          {weekdays.map((wd) => (
            <div key={wd.iso} style={{ textAlign: "center", fontSize: 11, fontWeight: 700, color: "var(--text-subtitle)" }}>
              {wd.narrow}
            </div>
          ))}
        </div>

        <div style={{ display: "grid", gridTemplateColumns: "repeat(7, 1fr)", gap: 6 }}>
          {monthCells.map((key, idx) => {
            if (!key) return <div key={`blank-${idx}`} />;
            const isSelected = key === selectedDate;
            const isFuture = key > todayKey;
            const daySum = isFuture
              ? null
              : dailySummary(snapshot, key, todayKey, preferences.firstWeekday, key < todayKey);
            const ratio = daySum?.completionRatio ?? 0;
            const dayNum = Number(key.slice(8, 10));

            return (
              <button
                key={key}
                type="button"
                disabled={isFuture}
                onClick={() => setSelectedDate(key)}
                className="tabular"
                style={{
                  aspectRatio: "1 / 1",
                  borderRadius: 11,
                  border: isSelected ? "2px solid var(--accent-lime)" : "1px solid transparent",
                  background:
                    isFuture
                      ? "transparent"
                      : ratio >= 1 && (daySum?.scheduledCount ?? 0) > 0
                      ? "color-mix(in srgb, var(--accent-lime) 24%, var(--bg-secondary))"
                      : ratio > 0
                      ? "color-mix(in srgb, var(--accent-lime) 10%, var(--bg-secondary))"
                      : "var(--bg-secondary)",
                  color: isFuture ? "var(--text-lighter)" : "var(--text-primary)",
                  fontSize: 13,
                  fontWeight: isSelected ? 800 : 600,
                  cursor: isFuture ? "default" : "pointer",
                  display: "flex",
                  flexDirection: "column",
                  alignItems: "center",
                  justifyContent: "center"
                }}
              >
                {dayNum}
              </button>
            );
          })}
        </div>
      </div>

      {/* Selected Day Log */}
      <div>
        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 10 }}>
        <div className="dm-header-date">
          {formatHeaderDate(selectedDate, resolvedLocale)}
          {selectedSummary.scheduledCount > 0 &&
            ` · ${selectedSummary.completedCount}/${selectedSummary.scheduledCount} (${selectedSummary.percentageInt}%)`}
        </div>
        {selectedDate !== todayKey && (
          <button
            type="button"
            className="dm-pill-btn"
            style={{ padding: "4px 10px" }}
            onClick={() => {
              setSelectedDate(dateKeyFromDate(new Date()));
              setMonthOffset(0);
            }}
          >
            Today
          </button>
        )}
      </div>

      {selectedSummary.items.length === 0 ? (
        <div className="dm-card" style={{ padding: 18, textAlign: "center", color: "var(--text-subtitle)", fontSize: 13 }}>
          No scheduled habits logged on this date.
        </div>
      ) : (
        <div style={{ display: "grid", gap: 8 }}>
          {selectedSummary.items.map((item) => (
            <div
              key={item.habit.id}
              className="dm-card"
              style={{ padding: 13, display: "flex", alignItems: "center", gap: 12 }}
            >
              <HabitIcon symbolName={item.habit.symbolName} size={18} color={item.habit.colorHex} />
              <div style={{ flex: 1, minWidth: 0 }}>
                <div style={{ fontSize: 14, fontWeight: 700 }}>{item.habit.name}</div>
                <div className="tabular" style={{ fontSize: 12, color: "var(--text-subtitle)" }}>
                  {item.log?.status === "skipped"
                    ? t("Skipped", resolvedLocale)
                    : item.habit.trackingType === "checkbox"
                    ? item.isCompleted
                      ? t("Completed", resolvedLocale)
                      : t("Pending", resolvedLocale)
                    : `${formatNum(item.currentValue, resolvedLocale)} / ${formatNum(item.habit.targetValue, resolvedLocale)} ${item.habit.unit}`}
                </div>
              </div>
              {item.habit.trackingType === "checkbox" ? (
                <CheckpointButton
                  completed={item.isCompleted}
                  skipped={item.log?.status === "skipped"}
                  accentColor={item.habit.colorHex}
                  ariaLabel={`Toggle ${item.habit.name}`}
                  onClick={() => toggleCheckbox(item.habit.id, selectedDate)}
                />
              ) : (
                <button
                  type="button"
                  className="dm-pill-btn"
                  onClick={() => onOpenStepper(item, selectedDate)}
                >
                  Edit
                </button>
              )}
            </div>
          ))}
        </div>
      )}
      </div>
      </div>
    </div>
  );
}
