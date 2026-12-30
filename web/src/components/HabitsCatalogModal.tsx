import { Archive, Pause, Play, Plus, Trash2, X } from "lucide-react";
import type { Habit, HabitStatus } from "../core/domainModels";
import { t } from "../services/i18n";
import { HabitIcon } from "./HabitIcon";

export function HabitsCatalogModal({
  habits,
  locale,
  onEdit,
  onAddNew,
  onSetStatus,
  onDelete,
  onClose
}: {
  habits: Habit[];
  locale: string;
  onEdit: (habit: Habit) => void;
  onAddNew: () => void;
  onSetStatus: (habitId: string, status: HabitStatus) => void;
  onDelete: (habitId: string) => void;
  onClose: () => void;
}) {
  const active = habits.filter((h) => h.status === "active");
  const inactive = habits.filter((h) => h.status !== "active");

  const renderGroup = (title: string, list: Habit[]) => (
    <div style={{ marginBottom: 16 }}>
      <div style={{ fontSize: 11, fontWeight: 700, color: "var(--text-subtitle)", letterSpacing: "0.08em", marginBottom: 8 }}>
        {title}
      </div>
      <div className="dm-card" style={{ overflow: "hidden" }}>
        {list.map((habit, i) => (
          <div
            key={habit.id}
            style={{
              display: "flex",
              alignItems: "center",
              gap: 12,
              padding: "11px 14px",
              borderTop: i === 0 ? "none" : "1px solid var(--outline)"
            }}
          >
            <button
              type="button"
              onClick={() => onEdit(habit)}
              style={{
                flex: 1,
                background: "transparent",
                border: "none",
                color: "var(--text-primary)",
                display: "flex",
                alignItems: "center",
                gap: 10,
                textAlign: "left",
                cursor: "pointer",
                padding: 0
              }}
            >
              <div
                style={{
                  width: 32,
                  height: 32,
                  borderRadius: 9,
                  background: `${habit.colorHex}28`,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center"
                }}
              >
                <HabitIcon symbolName={habit.symbolName} size={16} color={habit.colorHex} />
              </div>
              <div>
                <div style={{ fontSize: 14, fontWeight: 700 }}>{habit.name}</div>
                <div style={{ fontSize: 12, color: "var(--text-subtitle)", textTransform: "capitalize" }}>
                  {habit.trackingType} · {habit.status}
                </div>
              </div>
            </button>

            <button
              type="button"
              className="dm-icon-circle"
              onClick={() => onSetStatus(habit.id, habit.status === "active" ? "paused" : "active")}
              aria-label={habit.status === "active" ? "Pause" : "Resume"}
            >
              {habit.status === "active" ? <Pause size={14} /> : <Play size={14} />}
            </button>
            {habit.status !== "archived" && (
              <button
                type="button"
                className="dm-icon-circle"
                onClick={() => onSetStatus(habit.id, "archived")}
                aria-label="Archive"
              >
                <Archive size={14} />
              </button>
            )}
            <button
              type="button"
              className="dm-icon-circle"
              onClick={() => onDelete(habit.id)}
              aria-label="Delete"
              style={{ color: "var(--alert-red)" }}
            >
              <Trash2 size={14} />
            </button>
          </div>
        ))}
      </div>
    </div>
  );

  return (
    <div className="dm-sheet-backdrop" onClick={onClose}>
      <div className="dm-sheet" onClick={(e) => e.stopPropagation()}>
        <div className="dm-sheet-handle" />
        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 16 }}>
          <h2 style={{ margin: 0, fontSize: 19, fontWeight: 800 }}>Habits</h2>
          <div style={{ display: "flex", gap: 8 }}>
            <button type="button" className="dm-icon-circle" onClick={onAddNew} aria-label={t("Add Habit", locale)}>
              <Plus size={16} />
            </button>
            <button type="button" className="dm-icon-circle" onClick={onClose} aria-label="Close">
              <X size={16} />
            </button>
          </div>
        </div>

        {habits.length === 0 ? (
          <div style={{ padding: "24px 0", textAlign: "center", color: "var(--text-subtitle)", fontSize: 14 }}>
            No habits yet. Tap + to create your first habit.
          </div>
        ) : (
          <>
            {active.length > 0 && renderGroup("ACTIVE HABITS", active)}
            {inactive.length > 0 && renderGroup("PAUSED & ARCHIVED", inactive)}
          </>
        )}
      </div>
    </div>
  );
}
