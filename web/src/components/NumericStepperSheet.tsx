import { useState } from "react";
import { Check, Forward, Minus, Plus, RotateCcw, X } from "lucide-react";
import {
  quickIncrementOptions,
  resolvedDefaultIncrement,
  type Habit,
  type LogStatus
} from "../core/domainModels";
import { formatNum, t } from "../services/i18n";
import { HabitIcon } from "./HabitIcon";
import { LinearProgressBar } from "./ProgressVisuals";

export function NumericStepperSheet({
  habit,
  initialValue,
  locale,
  onSave,
  onClose
}: {
  habit: Habit;
  initialValue: number;
  locale: string;
  onSave: (value: number, explicitStatus?: LogStatus) => void;
  onClose: () => void;
}) {
  const [currentValue, setCurrentValue] = useState<number>(initialValue);
  const step = resolvedDefaultIncrement(habit);
  const quickChips = quickIncrementOptions(habit);
  const ratio = habit.targetValue > 0 ? Math.min(1, Math.max(0, currentValue / habit.targetValue)) : 0;
  const pct = Math.round(ratio * 100);
  const unitSuffix = habit.unit ? ` ${habit.unit}` : "";

  const adjust = (delta: number) => {
    setCurrentValue((prev) => Math.max(0, Math.round((prev + delta) * 100) / 100));
  };

  const derivedStatus: LogStatus =
    currentValue >= habit.targetValue ? "completed" : currentValue > 0 ? "partial" : "pending";

  return (
    <div className="dm-sheet-backdrop" onClick={onClose}>
      <div className="dm-sheet" onClick={(e) => e.stopPropagation()}>
        <div className="dm-sheet-handle" />

        <div style={{ display: "flex", alignItems: "center", gap: 12, marginBottom: 16 }}>
          <div
            style={{
              width: 38,
              height: 38,
              borderRadius: 11,
              background: `${habit.colorHex}33`,
              display: "flex",
              alignItems: "center",
              justifyContent: "center"
            }}
          >
            <HabitIcon symbolName={habit.symbolName} size={18} color={habit.colorHex} />
          </div>

          <div style={{ flex: 1, minWidth: 0 }}>
            <div style={{ fontSize: 16, fontWeight: 700 }}>{habit.name}</div>
            <div style={{ fontSize: 12, color: "var(--text-subtitle)" }}>
              Target: {formatNum(habit.targetValue, locale)}
              {unitSuffix} · Default: +{formatNum(step, locale)}
              {unitSuffix}
            </div>
          </div>

          <button type="button" className="dm-icon-circle" onClick={onClose} aria-label="Close">
            <X size={16} />
          </button>
        </div>

        <div style={{ display: "flex", alignItems: "center", justifyContent: "center", gap: 16, marginBottom: 14 }}>
          <button
            type="button"
            className="dm-icon-circle"
            disabled={currentValue <= 0}
            onClick={() => adjust(-step)}
            aria-label="Decrease"
            style={{ opacity: currentValue <= 0 ? 0.4 : 1 }}
          >
            <Minus size={16} />
          </button>

          <div className="tabular" style={{ display: "flex", alignItems: "baseline", gap: 6 }}>
            <span style={{ fontSize: 40, fontWeight: 800 }}>{formatNum(currentValue, locale)}</span>
            <span style={{ fontSize: 16, fontWeight: 600, color: "var(--text-subtitle)" }}>
              / {formatNum(habit.targetValue, locale)}
              {unitSuffix}
            </span>
          </div>

          <button
            type="button"
            className="dm-icon-circle"
            onClick={() => adjust(step)}
            aria-label="Increase"
            style={{
              background: "color-mix(in srgb, var(--accent-lime) 18%, transparent)",
              color: "var(--accent-lime-text)",
              borderColor: "transparent"
            }}
          >
            <Plus size={16} />
          </button>
        </div>

        <div style={{ marginBottom: 14 }}>
          <LinearProgressBar
            percent={ratio}
            height={7}
            activeColor={ratio >= 1 ? "var(--accent-lime)" : habit.colorHex}
          />
          <div
            className="tabular"
            style={{
              marginTop: 6,
              display: "flex",
              justifyContent: "space-between",
              fontSize: 12,
              color: "var(--text-subtitle)"
            }}
          >
            <span>{pct}%</span>
            <span>{derivedStatus === "completed" ? t("Completed", locale) : t("Pending", locale)}</span>
          </div>
        </div>

        <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 8, marginBottom: 12 }}>
          {quickChips.map((chip) => {
            const isDefault = Math.abs(chip - step) < 0.0001;
            return (
              <button
                key={chip}
                type="button"
                onClick={() => adjust(chip)}
                className="dm-pill-btn tabular"
                style={{
                  justifyContent: "center",
                  padding: "10px 8px",
                  background: isDefault
                    ? "color-mix(in srgb, var(--accent-lime) 16%, transparent)"
                    : "var(--bg-secondary)",
                  color: isDefault ? "var(--accent-lime-text)" : "var(--text-primary)",
                  borderColor: isDefault ? "var(--accent-lime)" : "var(--outline)"
                }}
              >
                +{formatNum(chip, locale)}
                {unitSuffix}
              </button>
            );
          })}
        </div>

        <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr auto", gap: 8, marginBottom: 16 }}>
          <button
            type="button"
            className="dm-pill-btn"
            style={{ justifyContent: "center", padding: "9px 10px" }}
            onClick={() => {
              onSave(0, "skipped");
              onClose();
            }}
          >
            <Forward size={14} color="var(--warning-amber)" />
            {t("Skip Today", locale)}
          </button>

          <button
            type="button"
            className="dm-pill-btn"
            style={{ justifyContent: "center", padding: "9px 10px" }}
            onClick={() => {
              const targetVal = Math.max(currentValue, habit.targetValue);
              onSave(targetVal, "completed");
              onClose();
            }}
          >
            <Check size={14} color="var(--accent-lime-text)" />
            {t("Mark Complete", locale)}
          </button>

          <button
            type="button"
            className="dm-pill-btn"
            style={{ justifyContent: "center", padding: "9px 12px" }}
            onClick={() => setCurrentValue(0)}
          >
            <RotateCcw size={13} />
            {t("Reset", locale)}
          </button>
        </div>

        <button
          type="button"
          className="dm-primary-cta tabular"
          onClick={() => {
            onSave(currentValue, derivedStatus);
            onClose();
          }}
        >
          {t("Save", locale)} ({formatNum(currentValue, locale)}
          {unitSuffix})
        </button>
      </div>
    </div>
  );
}
