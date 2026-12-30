import { useMemo, useState } from "react";
import { BookOpen, Check, Footprints, Laptop, Mountain, Pencil, Plus, Sparkles, Target } from "lucide-react";
import type { GoalCoverStyle, GoalItem } from "../core/domainModels";
import { useDaymark } from "../store/DaymarkContext";
import { LinearProgressBar } from "../components/ProgressVisuals";

type GoalFilter = "all" | "active" | "completed";

function GoalCoverArtwork({ style }: { style: GoalCoverStyle }) {
  const iconProps = { size: 78, strokeWidth: 1.2, style: { opacity: 0.16 } };
  return (
    <div
      style={{
        position: "absolute",
        right: 14,
        top: 10,
        pointerEvents: "none",
        color: "var(--text-primary)"
      }}
    >
      {style === "workspace" && <Laptop {...iconProps} />}
      {style === "runner" && <Footprints {...iconProps} />}
      {style === "summit" && <Mountain {...iconProps} />}
      {style === "books" && <BookOpen {...iconProps} />}
      {style === "minimal" && <Target {...iconProps} />}
    </div>
  );
}

export function GoalsView({
  onAddGoal,
  onEditGoal
}: {
  onAddGoal: () => void;
  onEditGoal: (goal: GoalItem) => void;
}) {
  const { snapshot, toggleGoalStep, loadSampleData } = useDaymark();
  const [filter, setFilter] = useState<GoalFilter>("all");
  const [expandedIds, setExpandedIds] = useState<Record<string, boolean>>({});

  const goals = snapshot.goals ?? [];

  const filtered = useMemo(() => {
    return goals.filter((goal) => {
      const done = goal.steps.length > 0 && goal.steps.every((s) => s.completed);
      if (filter === "active") return !done;
      if (filter === "completed") return done;
      return true;
    });
  }, [goals, filter]);

  const cycleFilter = () => {
    setFilter((prev) => (prev === "all" ? "active" : prev === "active" ? "completed" : "all"));
  };

  return (
    <div className="daymark-page">
      <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 18 }}>
        <h1 className="dm-large-title">Goals</h1>

        <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
          <button type="button" className="dm-pill-btn" onClick={cycleFilter}>
            {filter === "all" ? "Filter" : filter === "active" ? "In Progress" : "Completed"}
          </button>
          <button type="button" className="dm-icon-circle" onClick={onAddGoal} aria-label="New Goal">
            <Plus size={17} />
          </button>
        </div>
      </div>

      {goals.length === 0 ? (
        <div className="dm-card" style={{ padding: 26, textAlign: "center" }}>
          <Sparkles size={28} color="var(--accent-lime-text)" style={{ marginBottom: 10 }} />
          <div style={{ fontSize: 18, fontWeight: 800, marginBottom: 6 }}>Add your first long-term goal</div>
          <p style={{ margin: "0 0 18px", fontSize: 13, color: "var(--text-subtitle)" }}>
            Break big milestones into checkable steps and track progress alongside your daily habits.
          </p>
          <div style={{ display: "flex", gap: 10, justifyContent: "center", flexWrap: "wrap" }}>
            <button type="button" className="dm-primary-cta" style={{ maxWidth: 220 }} onClick={onAddGoal}>
              <Plus size={16} />
              New Goal
            </button>
            <button type="button" className="dm-pill-btn" onClick={loadSampleData}>
              Load Samples
            </button>
          </div>
        </div>
      ) : (
        <div className="dm-goals-grid">
          {filtered.map((goal) => {
            const total = goal.steps.length;
            const completed = goal.steps.filter((s) => s.completed).length;
            const ratio = total > 0 ? completed / total : 0;
            const expanded = Boolean(expandedIds[goal.id]);
            const visibleSteps = expanded ? goal.steps : goal.steps.slice(0, 3);
            const remainingCount = Math.max(0, total - 3);

            return (
              <div key={goal.id} className="dm-goal-card">
                <div className="dm-goal-banner">
                  <GoalCoverArtwork style={goal.coverStyle} />
                  <div style={{ position: "relative", zIndex: 1 }}>
                    <div style={{ fontSize: 21, fontWeight: 800, lineHeight: 1.15 }}>{goal.title}</div>
                    {goal.targetDate && (
                      <div style={{ fontSize: 11, color: "var(--text-subtitle)", marginTop: 4 }}>
                        Target: {goal.targetDate}
                      </div>
                    )}
                  </div>

                  <button
                    type="button"
                    className="dm-icon-circle"
                    style={{ position: "relative", zIndex: 1, width: 32, height: 32 }}
                    onClick={() => onEditGoal(goal)}
                    aria-label={`Edit ${goal.title}`}
                  >
                    <Pencil size={13} />
                  </button>
                </div>

                <div style={{ padding: 16 }}>
                  <div style={{ marginBottom: 14 }}>
                    <LinearProgressBar
                      percent={ratio}
                      height={5}
                      activeColor={ratio >= 1 ? "var(--accent-emerald)" : "var(--text-primary)"}
                    />
                  </div>

                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 10 }}>
                    <span className="dm-eyebrow">STEPS</span>
                    <span className="tabular" style={{ fontSize: 11, fontWeight: 700, color: "var(--text-subtitle)" }}>
                      {completed}/{total}
                    </span>
                  </div>

                  <div style={{ display: "grid", gap: 9 }}>
                    {visibleSteps.map((step) => (
                      <button
                        key={step.id}
                        type="button"
                        onClick={() => toggleGoalStep(goal.id, step.id)}
                        style={{
                          width: "100%",
                          padding: 0,
                          border: "none",
                          background: "transparent",
                          color: step.completed ? "var(--text-subtitle)" : "var(--text-primary)",
                          display: "flex",
                          alignItems: "center",
                          gap: 10,
                          cursor: "pointer",
                          textAlign: "left"
                        }}
                      >
                        <span
                          className={step.completed ? "dm-checkpoint-done" : undefined}
                          style={{
                            width: 21,
                            height: 21,
                            borderRadius: 999,
                            border: step.completed ? "none" : "1.6px solid var(--outline-strong)",
                            background: step.completed ? "var(--pill-active-bg)" : "transparent",
                            color: step.completed ? "var(--pill-active-ink)" : "transparent",
                            display: "inline-flex",
                            alignItems: "center",
                            justifyContent: "center",
                            flexShrink: 0
                          }}
                        >
                          {step.completed && <Check size={12} strokeWidth={3} />}
                        </span>
                        <span
                          style={{
                            fontSize: 13.5,
                            fontWeight: 600,
                            textDecoration: step.completed ? "line-through" : "none"
                          }}
                        >
                          {step.title}
                        </span>
                      </button>
                    ))}
                  </div>

                  {remainingCount > 0 && (
                    <button
                      type="button"
                      onClick={() =>
                        setExpandedIds((prev) => ({ ...prev, [goal.id]: !prev[goal.id] }))
                      }
                      style={{
                        marginTop: 10,
                        padding: 0,
                        border: "none",
                        background: "transparent",
                        color: "var(--text-subtitle)",
                        fontSize: 12,
                        fontWeight: 600,
                        cursor: "pointer"
                      }}
                    >
                      {expanded ? "Show fewer steps" : `+${remainingCount} more steps`}
                    </button>
                  )}
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}
