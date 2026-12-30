import { useState } from "react";
import { Plus, Trash2, X } from "lucide-react";
import type { GoalCoverStyle, GoalItem, GoalStep } from "../core/domainModels";

const COVER_OPTIONS: Array<{ id: GoalCoverStyle; label: string }> = [
  { id: "workspace", label: "Focus" },
  { id: "runner", label: "Endurance" },
  { id: "summit", label: "Summit" },
  { id: "books", label: "Study" },
  { id: "minimal", label: "Minimal" }
];

export function GoalEditorSheet({
  goalToEdit,
  onSave,
  onDelete,
  onClose
}: {
  goalToEdit?: GoalItem;
  onSave: (goal: GoalItem) => void;
  onDelete?: (goalId: string) => void;
  onClose: () => void;
}) {
  const [title, setTitle] = useState(goalToEdit?.title ?? "");
  const [coverStyle, setCoverStyle] = useState<GoalCoverStyle>(goalToEdit?.coverStyle ?? "workspace");
  const [targetDate, setTargetDate] = useState(goalToEdit?.targetDate ?? "");
  const [steps, setSteps] = useState<GoalStep[]>(
    goalToEdit?.steps.length
      ? goalToEdit.steps
      : [{ id: crypto.randomUUID(), title: "", completed: false }]
  );

  const addStepRow = () => {
    setSteps((prev) => [...prev, { id: crypto.randomUUID(), title: "", completed: false }]);
  };

  const updateStepTitle = (id: string, nextTitle: string) => {
    setSteps((prev) => prev.map((s) => (s.id === id ? { ...s, title: nextTitle } : s)));
  };

  const removeStepRow = (id: string) => {
    setSteps((prev) => (prev.length > 1 ? prev.filter((s) => s.id !== id) : prev));
  };

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const trimmed = title.trim();
    if (!trimmed) return;
    const cleanedSteps = steps
      .map((s) => ({ ...s, title: s.title.trim() }))
      .filter((s) => s.title.length > 0);
    const nowISO = new Date().toISOString();

    onSave({
      id: goalToEdit?.id ?? crypto.randomUUID(),
      title: trimmed,
      coverStyle,
      targetDate: targetDate || null,
      steps: cleanedSteps,
      createdAt: goalToEdit?.createdAt ?? nowISO,
      updatedAt: nowISO
    });
    onClose();
  };

  return (
    <div className="dm-sheet-backdrop" onClick={onClose}>
      <form className="dm-sheet" onClick={(e) => e.stopPropagation()} onSubmit={handleSubmit}>
        <div className="dm-sheet-handle" />
        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 16 }}>
          <h2 style={{ margin: 0, fontSize: 19, fontWeight: 800 }}>
            {goalToEdit ? "Edit Goal" : "New Goal"}
          </h2>
          <button type="button" className="dm-icon-circle" onClick={onClose} aria-label="Close">
            <X size={16} />
          </button>
        </div>

        <label className="dm-eyebrow" style={{ display: "block", marginBottom: 6 }}>
          GOAL TITLE
        </label>
        <input
          type="text"
          value={title}
          onChange={(e) => setTitle(e.target.value)}
          placeholder="e.g. Launch My Portfolio"
          autoFocus
          required
          style={{
            width: "100%",
            padding: "12px 14px",
            borderRadius: 12,
            border: "1px solid var(--outline)",
            background: "var(--bg-tertiary)",
            color: "var(--text-primary)",
            fontSize: 15,
            fontWeight: 600,
            marginBottom: 14
          }}
        />

        <div className="dm-eyebrow" style={{ marginBottom: 6 }}>COVER STYLE</div>
        <div style={{ display: "flex", flexWrap: "wrap", gap: 6, marginBottom: 14 }}>
          {COVER_OPTIONS.map((opt) => {
            const active = coverStyle === opt.id;
            return (
              <button
                key={opt.id}
                type="button"
                className="dm-pill-btn"
                onClick={() => setCoverStyle(opt.id)}
                style={{
                  background: active ? "var(--pill-active-bg)" : "var(--bg-tertiary)",
                  color: active ? "var(--pill-active-ink)" : "var(--text-primary)",
                  borderColor: active ? "transparent" : "var(--outline)"
                }}
              >
                {opt.label}
              </button>
            );
          })}
        </div>

        <label className="dm-eyebrow" style={{ display: "block", marginBottom: 6 }}>
          TARGET DATE (OPTIONAL)
        </label>
        <input
          type="date"
          value={targetDate}
          onChange={(e) => setTargetDate(e.target.value)}
          style={{
            width: "100%",
            padding: "10px 12px",
            borderRadius: 12,
            border: "1px solid var(--outline)",
            background: "var(--bg-tertiary)",
            color: "var(--text-primary)",
            marginBottom: 16
          }}
        />

        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 8 }}>
          <span className="dm-eyebrow">STEPS</span>
          <button type="button" className="dm-pill-btn" onClick={addStepRow} style={{ padding: "4px 10px" }}>
            <Plus size={13} />
            Add Step
          </button>
        </div>

        <div style={{ display: "grid", gap: 8, marginBottom: 18 }}>
          {steps.map((step, idx) => (
            <div key={step.id} style={{ display: "flex", gap: 8, alignItems: "center" }}>
              <input
                type="text"
                value={step.title}
                onChange={(e) => updateStepTitle(step.id, e.target.value)}
                placeholder={`Step ${idx + 1}`}
                style={{
                  flex: 1,
                  padding: "10px 12px",
                  borderRadius: 11,
                  border: "1px solid var(--outline)",
                  background: "var(--bg-secondary)",
                  color: "var(--text-primary)",
                  fontSize: 13.5
                }}
              />
              {steps.length > 1 && (
                <button
                  type="button"
                  className="dm-icon-circle"
                  onClick={() => removeStepRow(step.id)}
                  aria-label="Remove step"
                >
                  <X size={14} />
                </button>
              )}
            </div>
          ))}
        </div>

        <button type="submit" className="dm-primary-cta">
          Save Goal
        </button>

        {goalToEdit && onDelete && (
          <button
            type="button"
            onClick={() => {
              onDelete(goalToEdit.id);
              onClose();
            }}
            style={{
              width: "100%",
              marginTop: 10,
              padding: "11px 14px",
              borderRadius: 12,
              border: "1px solid rgba(254, 71, 58, 0.35)",
              background: "rgba(254, 71, 58, 0.10)",
              color: "var(--alert-red)",
              fontWeight: 700,
              fontSize: 14,
              display: "inline-flex",
              alignItems: "center",
              justifyContent: "center",
              gap: 6,
              cursor: "pointer"
            }}
          >
            <Trash2 size={15} />
            Delete Goal
          </button>
        )}
      </form>
    </div>
  );
}
