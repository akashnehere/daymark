import { useMemo, useState } from "react";
import { Award, CheckCircle2, Flame } from "lucide-react";
import {
  computeHeatmap,
  consistencyRate,
  habitPerformances,
  trendSeries
} from "../core/analyticsEngine";
import { addingDays } from "../core/localDateKey";
import { useDaymark } from "../store/DaymarkContext";
import { formatNum, t } from "../services/i18n";
import { HabitIcon } from "../components/HabitIcon";
import { LinearProgressBar } from "../components/ProgressVisuals";

type InsightsTimeframe = "7D" | "30D" | "90D" | "All";
type HeatmapRange = "7D" | "30D" | "90D";

export function InsightsView() {
  const { snapshot, preferences, resolvedLocale, todayKey } = useDaymark();
  const [timeframe, setTimeframe] = useState<InsightsTimeframe>("7D");
  const [heatmapRange, setHeatmapRange] = useState<HeatmapRange>("30D");

  const startKey = useMemo(() => {
    if (timeframe === "7D") return addingDays(todayKey, -6);
    if (timeframe === "30D") return addingDays(todayKey, -29);
    if (timeframe === "90D") return addingDays(todayKey, -89);
    const earliest = snapshot.habits.reduce<string>(
      (min, h) => (h.startDate < min ? h.startDate : min),
      todayKey
    );
    return earliest;
  }, [timeframe, todayKey, snapshot.habits]);

  const consistencyPct = useMemo(() => {
    const ratio = consistencyRate(snapshot, startKey, todayKey, preferences.firstWeekday);
    return Math.round(ratio * 100);
  }, [snapshot, startKey, todayKey, preferences.firstWeekday]);

  const perfs = useMemo(
    () => habitPerformances(snapshot, startKey, todayKey, todayKey, preferences.firstWeekday),
    [snapshot, startKey, todayKey, preferences.firstWeekday]
  );

  const bestStreak = useMemo(
    () => perfs.reduce((max, p) => Math.max(max, p.streak.longestStreak), 0),
    [perfs]
  );

  const totalCompleted = useMemo(
    () => perfs.reduce((sum, p) => sum + p.completedCount, 0),
    [perfs]
  );

  const heatmapCells = useMemo(() => {
    const days = heatmapRange === "7D" ? 7 : heatmapRange === "30D" ? 30 : 90;
    return computeHeatmap(snapshot, addingDays(todayKey, -(days - 1)), todayKey, preferences.firstWeekday);
  }, [snapshot, heatmapRange, todayKey, preferences.firstWeekday]);

  const points = useMemo(
    () => trendSeries(snapshot, addingDays(todayKey, -13), todayKey, preferences.firstWeekday),
    [snapshot, todayKey, preferences.firstWeekday]
  );

  const heatColor = (level: number): string => {
    switch (level) {
      case 1:
        return "color-mix(in srgb, var(--accent-lime) 24%, var(--bg-secondary))";
      case 2:
        return "color-mix(in srgb, var(--accent-lime) 48%, var(--bg-secondary))";
      case 3:
        return "color-mix(in srgb, var(--accent-lime) 74%, var(--bg-secondary))";
      case 4:
        return "var(--accent-lime)";
      default:
        return "var(--bg-secondary)";
    }
  };

  // Build polyline path for 14-day trend
  const svgW = 320;
  const svgH = 92;
  const linePoints = points
    .map((pt, i) => {
      const x = points.length > 1 ? (i / (points.length - 1)) * (svgW - 16) + 8 : svgW / 2;
      const y = svgH - 12 - (pt.percentage / 100) * (svgH - 24);
      return `${x.toFixed(1)},${y.toFixed(1)}`;
    })
    .join(" ");

  return (
    <div className="daymark-page">
      <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 18 }}>
        <h1 className="dm-large-title">{t("Insights.", resolvedLocale)}</h1>

        <div
          style={{
            display: "flex",
            gap: 2,
            padding: 3,
            borderRadius: 10,
            background: "var(--bg-tertiary)",
            border: "1px solid var(--outline)"
          }}
        >
          {(["7D", "30D", "90D", "All"] as InsightsTimeframe[]).map((tf) => {
            const selected = timeframe === tf;
            return (
              <button
                key={tf}
                type="button"
                onClick={() => setTimeframe(tf)}
                style={{
                  border: "none",
                  borderRadius: 7,
                  padding: "5px 9px",
                  fontSize: 11,
                  fontWeight: 700,
                  cursor: "pointer",
                  background: selected ? "var(--accent-lime)" : "transparent",
                  color: selected ? "var(--accent-lime-ink)" : "var(--text-subtitle)"
                }}
              >
                {tf}
              </button>
            );
          })}
        </div>
      </div>

      {snapshot.habits.length === 0 ? (
        <div className="dm-card" style={{ padding: 24, textAlign: "center", color: "var(--text-subtitle)" }}>
          Add habits on Today to unlock consistency insights and heatmaps.
        </div>
      ) : (
        <div style={{ display: "grid", gap: 14 }}>
          <div className="dm-insights-top-grid">
            {/* Summary Stats */}
            <div className="dm-insights-stats">
              <div className="dm-card" style={{ padding: 13 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 5, fontSize: 11, color: "var(--text-subtitle)", fontWeight: 700 }}>
                  <CheckCircle2 size={13} color="var(--accent-lime-text)" />
                  <span>{t("Consistency", resolvedLocale)}</span>
                </div>
                <div className="tabular" style={{ fontSize: 22, fontWeight: 800, marginTop: 6 }}>
                  {consistencyPct}%
                </div>
              </div>

              <div className="dm-card" style={{ padding: 13 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 5, fontSize: 11, color: "var(--text-subtitle)", fontWeight: 700 }}>
                  <Flame size={13} color="var(--warning-amber)" />
                  <span>{t("Best Streak", resolvedLocale)}</span>
                </div>
                <div className="tabular" style={{ fontSize: 22, fontWeight: 800, marginTop: 6 }}>
                  {formatNum(bestStreak, resolvedLocale)}
                </div>
              </div>

              <div className="dm-card" style={{ padding: 13 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 5, fontSize: 11, color: "var(--text-subtitle)", fontWeight: 700 }}>
                  <Award size={13} color="#279AF4" />
                  <span>Done</span>
                </div>
                <div className="tabular" style={{ fontSize: 22, fontWeight: 800, marginTop: 6 }}>
                  {formatNum(totalCompleted, resolvedLocale)}
                </div>
              </div>
            </div>

            {/* 7D / 30D / 90D Heatmap */}
            <div className="dm-card" style={{ padding: 16 }}>
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 12 }}>
                <div style={{ fontSize: 14, fontWeight: 700 }}>{t("Completion Heatmap", resolvedLocale)}</div>
                <div style={{ display: "flex", gap: 4 }}>
                  {(["7D", "30D", "90D"] as HeatmapRange[]).map((range) => {
                    const selected = heatmapRange === range;
                    return (
                      <button
                        key={range}
                        type="button"
                        onClick={() => setHeatmapRange(range)}
                        style={{
                          border: "none",
                          borderRadius: 7,
                          padding: "4px 8px",
                          fontSize: 11,
                          fontWeight: 700,
                          cursor: "pointer",
                          background: selected ? "var(--accent-lime)" : "var(--bg-secondary)",
                          color: selected ? "var(--accent-lime-ink)" : "var(--text-subtitle)"
                        }}
                      >
                        {range}
                      </button>
                    );
                  })}
                </div>
              </div>

              <div
                style={{
                  display: "grid",
                  gridTemplateColumns:
                    heatmapRange === "7D"
                      ? "repeat(7, 1fr)"
                      : heatmapRange === "30D"
                      ? "repeat(10, 1fr)"
                      : "repeat(15, 1fr)",
                  gap: heatmapRange === "90D" ? 4 : 6
                }}
              >
                {heatmapCells.map((cell) => (
                  <div
                    key={cell.date}
                    title={`${cell.date}: ${cell.completedCount}/${cell.scheduledCount}`}
                    style={{
                      aspectRatio: "1 / 1",
                      borderRadius: heatmapRange === "90D" ? 4 : 7,
                      background: heatColor(cell.level),
                      transition: "background-color 220ms ease"
                    }}
                  />
                ))}
              </div>
            </div>
          </div>

          <div className="dm-insights-bottom-grid">
            {/* 14-Day Completion Trend */}
            <div className="dm-card" style={{ padding: 16 }}>
              <div style={{ fontSize: 14, fontWeight: 700, marginBottom: 10 }}>14-Day Trend</div>
              <svg viewBox={`0 0 ${svgW} ${svgH}`} style={{ width: "100%", height: "auto", display: "block" }}>
                <line x1="8" y1="12" x2={svgW - 8} y2="12" stroke="var(--outline)" strokeDasharray="3 3" />
                <line x1="8" y1={svgH / 2} x2={svgW - 8} y2={svgH / 2} stroke="var(--outline)" strokeDasharray="3 3" />
                <polyline
                  fill="none"
                  stroke="var(--accent-lime)"
                  strokeWidth="2.6"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  points={linePoints}
                />
              </svg>
            </div>

            {/* Per Habit Breakdown */}
            <div className="dm-card" style={{ padding: 16 }}>
              <div style={{ fontSize: 14, fontWeight: 700, marginBottom: 12 }}>Habit Breakdown</div>
              <div style={{ display: "grid", gap: 12 }}>
                {perfs.map((perf) => (
                  <div key={perf.habit.id}>
                    <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 6 }}>
                      <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                        <HabitIcon symbolName={perf.habit.symbolName} size={15} color={perf.habit.colorHex} />
                        <span style={{ fontSize: 13, fontWeight: 700 }}>{perf.habit.name}</span>
                      </div>
                      <span className="tabular" style={{ fontSize: 12, fontWeight: 700, color: "var(--text-subtitle)" }}>
                        {perf.consistencyPercent}% · {perf.streak.currentStreak}d
                      </span>
                    </div>
                    <LinearProgressBar percent={perf.consistencyRatio} height={5} activeColor={perf.habit.colorHex} />
                  </div>
                ))}
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
