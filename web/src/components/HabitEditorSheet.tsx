import { useState } from "react";
import { Bell, Trash2, X } from "lucide-react";
import {
  findNumericUnitPreset,
  HABIT_PALETTE,
  NUMERIC_UNIT_PRESETS,
  nextHabitColor,
  resolvedDefaultIncrement,
  type Habit,
  type HabitSchedule,
  type Reminder,
  type ReminderMode,
  type ScheduleType,
  type TrackingType
} from "../core/domainModels";
import { todayDateKey } from "../core/localDateKey";
import { getWeekdayLabels, t } from "../services/i18n";
import { HABIT_ICON_OPTIONS, HabitIcon } from "./HabitIcon";

const INTERVAL_PRESETS = [15, 30, 45, 60, 120];

export function HabitEditorSheet({
  habitToEdit,
  existingSchedule,
  existingReminder,
  usedColors,
  firstWeekday,
  locale,
  onSave,
  onDelete,
  onClose
}: {
  habitToEdit?: Habit;
  existingSchedule?: HabitSchedule;
  existingReminder?: Reminder;
  usedColors: string[];
  firstWeekday: 1 | 2;
  locale: string;
  onSave: (habit: Habit, schedule: HabitSchedule, reminder: Reminder | null) => void;
  onDelete?: (habitId: string) => void;
  onClose: () => void;
}) {
  const initialTracking: TrackingType = habitToEdit?.trackingType ?? "checkbox";
  const initialUnit = habitToEdit?.unit ?? (initialTracking === "duration" ? "min" : "");
  const initialIsPreset = Boolean(findNumericUnitPreset(initialUnit));

  const [name, setName] = useState(habitToEdit?.name ?? "");
  const [symbolName, setSymbolName] = useState(habitToEdit?.symbolName ?? "checkmark.circle.fill");
  const [colorHex, setColorHex] = useState(habitToEdit?.colorHex ?? nextHabitColor(usedColors));
  const [trackingType, setTrackingType] = useState<TrackingType>(initialTracking);
  const [unit, setUnit] = useState(initialUnit || "L");
  const [useCustomUnit, setUseCustomUnit] = useState(initialTracking === "numeric" && Boolean(initialUnit) && !initialIsPreset);
  const [customUnitText, setCustomUnitText] = useState(initialIsPreset ? "" : initialUnit);
  const [targetValueText, setTargetValueText] = useState(String(habitToEdit?.targetValue ?? (initialTracking === "checkbox" ? 1 : 3)));
  const [defaultIncrementText, setDefaultIncrementText] = useState(
    String(habitToEdit ? resolvedDefaultIncrement(habitToEdit) : 0.25)
  );

  const [scheduleType, setScheduleType] = useState<ScheduleType>(existingSchedule?.scheduleType ?? "daily");
  const [daysOfWeek, setDaysOfWeek] = useState<number[]>(existingSchedule?.daysOfWeek ?? [1, 2, 3, 4, 5]);
  const [intervalDays, setIntervalDays] = useState<number>(existingSchedule?.intervalDays ?? 2);
  const [weeklyTarget, setWeeklyTarget] = useState<number>(existingSchedule?.weeklyTarget ?? 3);

  const [reminderEnabled, setReminderEnabled] = useState<boolean>(existingReminder?.enabled ?? false);
  const [reminderMode, setReminderMode] = useState<ReminderMode>(existingReminder?.mode ?? "fixed_time");
  const [reminderTime, setReminderTime] = useState<string>(existingReminder?.reminderTime ?? "08:00");
  const [intervalMinutes, setIntervalMinutes] = useState<number>(existingReminder?.intervalMinutes ?? 45);
  const [windowStart, setWindowStart] = useState<string>(existingReminder?.windowStart ?? "08:00");
  const [windowEnd, setWindowEnd] = useState<string>(existingReminder?.windowEnd ?? "20:00");
  const [isTimeSensitive, setIsTimeSensitive] = useState<boolean>(Boolean(existingReminder?.isTimeSensitive));

  const weekdays = getWeekdayLabels(locale, firstWeekday);

  const handleTrackingChange = (next: TrackingType) => {
    setTrackingType(next);
    if (next === "checkbox") {
      setTargetValueText("1");
      setUnit("");
    } else if (next === "duration") {
      setUnit("min");
      setUseCustomUnit(false);
      if (Number(targetValueText) <= 1) setTargetValueText("30");
      setDefaultIncrementText("5");
    } else {
      const first = NUMERIC_UNIT_PRESETS[0];
      if (!findNumericUnitPreset(unit) && !useCustomUnit) {
        setUnit(first.symbol);
      }
      if (!habitToEdit) {
        setTargetValueText(String(first.defaultTarget));
        setDefaultIncrementText(String(first.defaultIncrement));
      }
    }
  };

  const toggleWeekday = (iso: number) => {
    setDaysOfWeek((prev) => {
      if (prev.includes(iso)) {
        return prev.length > 1 ? prev.filter((d) => d !== iso) : prev;
      }
      return [...prev, iso].sort((a, b) => a - b);
    });
  };

  const handleSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    const trimmedName = name.trim();
    if (!trimmedName) return;

    const parsedTarget = Math.max(0.01, Number(targetValueText.replace(",", ".")) || 1);
    const parsedStep = Math.max(0.01, Number(defaultIncrementText.replace(",", ".")) || 0.25);
    const resolvedUnit =
      trackingType === "checkbox"
        ? ""
        : trackingType === "duration"
        ? (unit.trim() || "min")
        : (useCustomUnit ? customUnitText.trim() : unit.trim());

    const nowISO = new Date().toISOString();
    const habitId = habitToEdit?.id ?? crypto.randomUUID();
    const habit: Habit = {
      id: habitId,
      name: trimmedName,
      categoryId: habitToEdit?.categoryId ?? null,
      trackingType,
      targetValue: trackingType === "checkbox" ? 1 : parsedTarget,
      defaultIncrement: trackingType === "checkbox" ? null : parsedStep,
      unit: resolvedUnit,
      colorHex,
      symbolName,
      startDate: habitToEdit?.startDate ?? todayDateKey(),
      status: habitToEdit?.status ?? "active",
      sortOrder: habitToEdit?.sortOrder ?? 99,
      pinnedForWidget: habitToEdit?.pinnedForWidget ?? true,
      createdAt: habitToEdit?.createdAt ?? nowISO,
      updatedAt: nowISO
    };

    const schedule: HabitSchedule = {
      id: existingSchedule?.id ?? crypto.randomUUID(),
      habitId,
      scheduleType,
      daysOfWeek: scheduleType === "weekdays" ? daysOfWeek : [1, 2, 3, 4, 5, 6, 7],
      intervalDays: scheduleType === "interval" ? Math.max(2, intervalDays) : null,
      weeklyTarget: scheduleType === "weekly_quota" ? Math.min(7, Math.max(1, weeklyTarget)) : null
    };

    const reminder: Reminder | null = reminderEnabled || existingReminder
      ? {
          id: existingReminder?.id ?? crypto.randomUUID(),
          habitId,
          mode: reminderMode,
          reminderTime: reminderMode === "fixed_time" ? reminderTime : null,
          intervalMinutes: reminderMode === "interval" ? intervalMinutes : null,
          windowStart: reminderMode === "interval" ? windowStart : null,
          windowEnd: reminderMode === "interval" ? windowEnd : null,
          enabled: reminderEnabled,
          isTimeSensitive,
          notificationIds: []
        }
      : null;

    onSave(habit, schedule, reminder);
    onClose();
  };

  return (
    <div className="dm-sheet-backdrop" onClick={onClose}>
      <form className="dm-sheet" onClick={(e) => e.stopPropagation()} onSubmit={handleSubmit}>
        <div className="dm-sheet-handle" />

        <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 16 }}>
          <h2 style={{ margin: 0, fontSize: 19, fontWeight: 800 }}>
            {habitToEdit ? t("Edit", locale) : t("Add Habit", locale)}
          </h2>
          <button type="button" className="dm-icon-circle" onClick={onClose} aria-label="Close">
            <X size={16} />
          </button>
        </div>

        {/* Name */}
        <label style={{ display: "block", fontSize: 12, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 6 }}>
          HABIT NAME
        </label>
        <input
          type="text"
          value={name}
          onChange={(e) => setName(e.target.value)}
          placeholder="e.g. Drink 3L water"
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

        {/* Icon Picker */}
        <div style={{ fontSize: 12, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 6 }}>ICON</div>
        <div style={{ display: "grid", gridTemplateColumns: "repeat(7, 1fr)", gap: 8, marginBottom: 14 }}>
          {HABIT_ICON_OPTIONS.map((item) => {
            const active = symbolName === item.symbolName;
            return (
              <button
                key={item.symbolName}
                type="button"
                onClick={() => setSymbolName(item.symbolName)}
                aria-label={item.label}
                style={{
                  height: 40,
                  borderRadius: 10,
                  border: active ? `2px solid ${colorHex}` : "1px solid var(--outline)",
                  background: active ? `${colorHex}28` : "var(--bg-tertiary)",
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  cursor: "pointer"
                }}
              >
                <HabitIcon symbolName={item.symbolName} size={18} color={active ? colorHex : "var(--text-subtitle)"} />
              </button>
            );
          })}
        </div>

        {/* Palette */}
        <div style={{ fontSize: 12, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 6 }}>COLOR</div>
        <div style={{ display: "flex", flexWrap: "wrap", gap: 8, marginBottom: 16 }}>
          {HABIT_PALETTE.map((hex) => {
            const active = colorHex.toUpperCase() === hex.toUpperCase();
            return (
              <button
                key={hex}
                type="button"
                onClick={() => setColorHex(hex)}
                aria-label={hex}
                style={{
                  width: 26,
                  height: 26,
                  borderRadius: 999,
                  background: hex,
                  border: active ? "2.5px solid var(--text-primary)" : "none",
                  transform: active ? "scale(1.12)" : "scale(1)",
                  cursor: "pointer"
                }}
              />
            );
          })}
        </div>

        {/* Tracking Type */}
        <div style={{ fontSize: 12, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 6 }}>TRACKING TYPE</div>
        <div style={{ display: "grid", gridTemplateColumns: "repeat(3, 1fr)", gap: 6, marginBottom: 12 }}>
          {(["checkbox", "numeric", "duration"] as TrackingType[]).map((type) => {
            const selected = trackingType === type;
            return (
              <button
                key={type}
                type="button"
                className="dm-pill-btn"
                onClick={() => handleTrackingChange(type)}
                style={{
                  justifyContent: "center",
                  padding: "9px 6px",
                  background: selected ? "var(--accent-lime)" : "var(--bg-tertiary)",
                  color: selected ? "var(--accent-lime-ink)" : "var(--text-primary)",
                  borderColor: selected ? "transparent" : "var(--outline)",
                  textTransform: "capitalize"
                }}
              >
                {type}
              </button>
            );
          })}
        </div>

        {trackingType !== "checkbox" && (
          <div className="dm-card" style={{ padding: 12, marginBottom: 14 }}>
            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 10, marginBottom: trackingType === "numeric" ? 12 : 0 }}>
              <div>
                <div style={{ fontSize: 11, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 4 }}>DAILY TARGET</div>
                <input
                  type="number"
                  step="any"
                  min="0.01"
                  value={targetValueText}
                  onChange={(e) => setTargetValueText(e.target.value)}
                  style={{
                    width: "100%",
                    padding: "8px 10px",
                    borderRadius: 10,
                    border: "1px solid var(--outline)",
                    background: "var(--bg-secondary)",
                    color: "var(--text-primary)",
                    fontWeight: 700
                  }}
                />
              </div>
              <div>
                <div style={{ fontSize: 11, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 4 }}>DEFAULT LOG STEP</div>
                <input
                  type="number"
                  step="any"
                  min="0.01"
                  value={defaultIncrementText}
                  onChange={(e) => setDefaultIncrementText(e.target.value)}
                  style={{
                    width: "100%",
                    padding: "8px 10px",
                    borderRadius: 10,
                    border: "1px solid var(--outline)",
                    background: "var(--bg-secondary)",
                    color: "var(--text-primary)",
                    fontWeight: 700
                  }}
                />
              </div>
            </div>

            {trackingType === "numeric" && (
              <>
                <div style={{ fontSize: 11, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 6 }}>UNIT</div>
                <div style={{ display: "flex", flexWrap: "wrap", gap: 6 }}>
                  {NUMERIC_UNIT_PRESETS.map((opt) => {
                    const selected = !useCustomUnit && unit.toLowerCase() === opt.symbol.toLowerCase();
                    return (
                      <button
                        key={opt.symbol}
                        type="button"
                        className="dm-pill-btn"
                        onClick={() => {
                          setUseCustomUnit(false);
                          setUnit(opt.symbol);
                          if (!habitToEdit) {
                            setTargetValueText(String(opt.defaultTarget));
                            setDefaultIncrementText(String(opt.defaultIncrement));
                          }
                        }}
                        style={{
                          padding: "6px 10px",
                          background: selected ? "var(--accent-lime)" : "var(--bg-secondary)",
                          color: selected ? "var(--accent-lime-ink)" : "var(--text-primary)",
                          borderColor: selected ? "transparent" : "var(--outline)"
                        }}
                      >
                        {opt.symbol}
                      </button>
                    );
                  })}
                  <button
                    type="button"
                    className="dm-pill-btn"
                    onClick={() => setUseCustomUnit(true)}
                    style={{
                      padding: "6px 10px",
                      background: useCustomUnit ? "var(--accent-lime)" : "var(--bg-secondary)",
                      color: useCustomUnit ? "var(--accent-lime-ink)" : "var(--text-primary)",
                      borderColor: useCustomUnit ? "transparent" : "var(--outline)"
                    }}
                  >
                    Custom
                  </button>
                </div>
                {useCustomUnit && (
                  <input
                    type="text"
                    value={customUnitText}
                    onChange={(e) => setCustomUnitText(e.target.value)}
                    placeholder="e.g. cups, sets"
                    style={{
                      marginTop: 8,
                      width: "100%",
                      padding: "8px 10px",
                      borderRadius: 10,
                      border: "1px solid var(--outline)",
                      background: "var(--bg-secondary)",
                      color: "var(--text-primary)",
                      fontSize: 13
                    }}
                  />
                )}
              </>
            )}
          </div>
        )}

        {/* Schedule */}
        <div style={{ fontSize: 12, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 6 }}>SCHEDULE</div>
        <div style={{ display: "grid", gridTemplateColumns: "repeat(4, 1fr)", gap: 6, marginBottom: 10 }}>
          {(
            [
              { id: "daily", label: "Daily" },
              { id: "weekdays", label: "Days" },
              { id: "weekly_quota", label: "Quota" },
              { id: "interval", label: "Every N" }
            ] as const
          ).map((opt) => {
            const selected = scheduleType === opt.id;
            return (
              <button
                key={opt.id}
                type="button"
                className="dm-pill-btn"
                onClick={() => setScheduleType(opt.id)}
                style={{
                  justifyContent: "center",
                  padding: "8px 4px",
                  background: selected ? "var(--accent-lime)" : "var(--bg-tertiary)",
                  color: selected ? "var(--accent-lime-ink)" : "var(--text-primary)",
                  borderColor: selected ? "transparent" : "var(--outline)"
                }}
              >
                {opt.label}
              </button>
            );
          })}
        </div>

        {scheduleType === "weekdays" && (
          <div style={{ display: "grid", gridTemplateColumns: "repeat(7, 1fr)", gap: 6, marginBottom: 14 }}>
            {weekdays.map((wd) => {
              const selected = daysOfWeek.includes(wd.iso);
              return (
                <button
                  key={wd.iso}
                  type="button"
                  onClick={() => toggleWeekday(wd.iso)}
                  style={{
                    height: 36,
                    borderRadius: 10,
                    border: selected ? "none" : "1px solid var(--outline)",
                    background: selected ? "var(--accent-lime)" : "var(--bg-tertiary)",
                    color: selected ? "var(--accent-lime-ink)" : "var(--text-subtitle)",
                    fontWeight: 700,
                    fontSize: 12,
                    cursor: "pointer"
                  }}
                >
                  {wd.narrow}
                </button>
              );
            })}
          </div>
        )}

        {scheduleType === "weekly_quota" && (
          <div className="dm-card" style={{ padding: 10, marginBottom: 14, display: "flex", alignItems: "center", justifyContent: "space-between" }}>
            <span style={{ fontSize: 13, fontWeight: 600 }}>Days per week</span>
            <div style={{ display: "flex", gap: 6 }}>
              {[1, 2, 3, 4, 5, 6].map((n) => (
                <button
                  key={n}
                  type="button"
                  className="dm-pill-btn tabular"
                  onClick={() => setWeeklyTarget(n)}
                  style={{
                    padding: "5px 10px",
                    background: weeklyTarget === n ? "var(--accent-lime)" : "var(--bg-secondary)",
                    color: weeklyTarget === n ? "var(--accent-lime-ink)" : "var(--text-primary)"
                  }}
                >
                  {n}
                </button>
              ))}
            </div>
          </div>
        )}

        {scheduleType === "interval" && (
          <div className="dm-card" style={{ padding: 10, marginBottom: 14, display: "flex", alignItems: "center", justifyContent: "space-between" }}>
            <span style={{ fontSize: 13, fontWeight: 600 }}>Repeat every N days</span>
            <input
              type="number"
              min={2}
              max={60}
              value={intervalDays}
              onChange={(e) => setIntervalDays(Math.max(2, Number(e.target.value) || 2))}
              style={{
                width: 68,
                padding: "6px 8px",
                borderRadius: 8,
                border: "1px solid var(--outline)",
                background: "var(--bg-secondary)",
                color: "var(--text-primary)",
                textAlign: "center",
                fontWeight: 700
              }}
            />
          </div>
        )}

        {/* Reminder */}
        <div className="dm-card" style={{ padding: 12, marginBottom: 16 }}>
          <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
            <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
              <Bell size={16} color="var(--accent-lime-text)" />
              <span style={{ fontSize: 14, fontWeight: 700 }}>Reminder</span>
            </div>
            <input
              type="checkbox"
              checked={reminderEnabled}
              onChange={(e) => setReminderEnabled(e.target.checked)}
              style={{ width: 20, height: 20, accentColor: "var(--accent-lime)" }}
            />
          </div>

          {reminderEnabled && (
            <div style={{ marginTop: 12, display: "grid", gap: 10 }}>
              <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 6 }}>
                <button
                  type="button"
                  className="dm-pill-btn"
                  onClick={() => setReminderMode("fixed_time")}
                  style={{
                    justifyContent: "center",
                    background: reminderMode === "fixed_time" ? "var(--accent-lime)" : "var(--bg-secondary)",
                    color: reminderMode === "fixed_time" ? "var(--accent-lime-ink)" : "var(--text-primary)"
                  }}
                >
                  Fixed Time
                </button>
                <button
                  type="button"
                  className="dm-pill-btn"
                  onClick={() => setReminderMode("interval")}
                  style={{
                    justifyContent: "center",
                    background: reminderMode === "interval" ? "var(--accent-lime)" : "var(--bg-secondary)",
                    color: reminderMode === "interval" ? "var(--accent-lime-ink)" : "var(--text-primary)"
                  }}
                >
                  Repeating Window
                </button>
              </div>

              {reminderMode === "fixed_time" ? (
                <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between" }}>
                  <span style={{ fontSize: 13, color: "var(--text-subtitle)" }}>Time</span>
                  <input
                    type="time"
                    value={reminderTime}
                    onChange={(e) => setReminderTime(e.target.value)}
                    style={{
                      padding: "6px 10px",
                      borderRadius: 8,
                      border: "1px solid var(--outline)",
                      background: "var(--bg-secondary)",
                      color: "var(--text-primary)"
                    }}
                  />
                </div>
              ) : (
                <>
                  <div style={{ display: "flex", flexWrap: "wrap", gap: 6 }}>
                    {INTERVAL_PRESETS.map((mins) => (
                      <button
                        key={mins}
                        type="button"
                        className="dm-pill-btn tabular"
                        onClick={() => setIntervalMinutes(mins)}
                        style={{
                          padding: "5px 10px",
                          background: intervalMinutes === mins ? "var(--accent-lime)" : "var(--bg-secondary)",
                          color: intervalMinutes === mins ? "var(--accent-lime-ink)" : "var(--text-primary)"
                        }}
                      >
                        {mins < 60 ? `${mins}m` : `${mins / 60}h`}
                      </button>
                    ))}
                  </div>
                  <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 8 }}>
                    <div>
                      <div style={{ fontSize: 11, color: "var(--text-subtitle)", marginBottom: 4 }}>START</div>
                      <input
                        type="time"
                        value={windowStart}
                        onChange={(e) => setWindowStart(e.target.value)}
                        style={{
                          width: "100%",
                          padding: "6px 8px",
                          borderRadius: 8,
                          border: "1px solid var(--outline)",
                          background: "var(--bg-secondary)",
                          color: "var(--text-primary)"
                        }}
                      />
                    </div>
                    <div>
                      <div style={{ fontSize: 11, color: "var(--text-subtitle)", marginBottom: 4 }}>END</div>
                      <input
                        type="time"
                        value={windowEnd}
                        onChange={(e) => setWindowEnd(e.target.value)}
                        style={{
                          width: "100%",
                          padding: "6px 8px",
                          borderRadius: 8,
                          border: "1px solid var(--outline)",
                          background: "var(--bg-secondary)",
                          color: "var(--text-primary)"
                        }}
                      />
                    </div>
                  </div>
                </>
              )}

              <label style={{ display: "flex", alignItems: "center", justifyContent: "space-between", fontSize: 13 }}>
                <span>Important / High-Priority Alert</span>
                <input
                  type="checkbox"
                  checked={isTimeSensitive}
                  onChange={(e) => setIsTimeSensitive(e.target.checked)}
                  style={{ width: 18, height: 18, accentColor: "var(--accent-lime)" }}
                />
              </label>
            </div>
          )}
        </div>

        <button type="submit" className="dm-primary-cta">
          {t("Save", locale)}
        </button>

        {habitToEdit && onDelete && (
          <button
            type="button"
            onClick={() => {
              onDelete(habitToEdit.id);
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
            {t("Delete", locale)}
          </button>
        )}
      </form>
    </div>
  );
}
