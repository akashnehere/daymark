import { Check, Forward } from "lucide-react";

export function RingView({
  percent,
  size = 64,
  lineWidth = 6,
  activeColor = "var(--accent-lime)",
  trackColor = "var(--outline)"
}: {
  percent: number;
  size?: number;
  lineWidth?: number;
  activeColor?: string;
  trackColor?: string;
}) {
  const clamped = Math.min(1, Math.max(0, percent));
  const radius = (size - lineWidth) / 2;
  const circumference = 2 * Math.PI * radius;
  const dashOffset = circumference * (1 - clamped);

  return (
    <svg width={size} height={size} viewBox={`0 0 ${size} ${size}`} style={{ transform: "rotate(-90deg)" }}>
      <circle
        cx={size / 2}
        cy={size / 2}
        r={radius}
        fill="none"
        stroke={trackColor}
        strokeWidth={lineWidth}
      />
      <circle
        cx={size / 2}
        cy={size / 2}
        r={radius}
        fill="none"
        stroke={activeColor}
        strokeWidth={lineWidth}
        strokeLinecap="round"
        strokeDasharray={circumference}
        strokeDashoffset={dashOffset}
        style={{
          opacity: clamped > 0.001 ? 1 : 0,
          transition: "stroke-dashoffset 450ms cubic-bezier(0.22, 1, 0.36, 1), opacity 200ms ease"
        }}
      />
    </svg>
  );
}

export function LinearProgressBar({
  percent,
  height = 5,
  activeColor = "var(--accent-lime)",
  trackColor = "var(--bg-secondary)"
}: {
  percent: number;
  height?: number;
  activeColor?: string;
  trackColor?: string;
}) {
  const clamped = Math.min(1, Math.max(0, percent));
  return (
    <div
      style={{
        width: "100%",
        height,
        borderRadius: 999,
        background: trackColor,
        overflow: "hidden"
      }}
    >
      <div
        style={{
          width: `${clamped * 100}%`,
          height: "100%",
          borderRadius: 999,
          background: activeColor,
          opacity: clamped > 0.001 ? 1 : 0,
          transition: "width 400ms cubic-bezier(0.22, 1, 0.36, 1), opacity 180ms ease"
        }}
      />
    </div>
  );
}

export function CheckpointButton({
  completed,
  skipped,
  accentColor,
  onClick,
  ariaLabel
}: {
  completed: boolean;
  skipped?: boolean;
  accentColor: string;
  onClick: () => void;
  ariaLabel: string;
}) {
  return (
    <button
      type="button"
      onClick={onClick}
      aria-label={ariaLabel}
      className={completed ? "dm-checkpoint-done" : undefined}
      style={{
        width: 30,
        height: 30,
        borderRadius: 999,
        border: completed || skipped ? "none" : "1.8px solid var(--outline)",
        background: completed ? accentColor : skipped ? "rgba(245, 158, 11, 0.18)" : "transparent",
        color: completed ? "#08090B" : skipped ? "var(--warning-amber)" : "transparent",
        display: "inline-flex",
        alignItems: "center",
        justifyContent: "center",
        cursor: "pointer",
        flexShrink: 0,
        transition: "background-color 200ms ease, border-color 200ms ease, transform 120ms ease"
      }}
    >
      {completed ? <Check size={16} strokeWidth={3} /> : skipped ? <Forward size={13} strokeWidth={2.5} /> : null}
    </button>
  );
}
