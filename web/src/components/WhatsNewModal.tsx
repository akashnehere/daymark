import { Bell, CalendarDays, ShieldCheck, Smartphone, Sparkles, X } from "lucide-react";

export function WhatsNewModal({ onClose }: { onClose: () => void }) {
  const highlights = [
    {
      icon: <Smartphone size={18} color="var(--accent-lime-text)" />,
      title: "Cross-Platform PWA + Android",
      detail: "Install DayMark directly to your iPhone, Android, or desktop Home Screen for $0 with full offline support."
    },
    {
      icon: <Bell size={18} color="#279AF4" />,
      title: "Sub-Hour Reminders & Quick Logging",
      detail: "Repeating window reminders, preset numeric units, configurable default increments, and .ics calendar alerts."
    },
    {
      icon: <CalendarDays size={18} color="#F59E0B" />,
      title: "7D / 30D / 90D Heatmaps & Insights",
      detail: "Switchable heatmaps, trend charts, and retroactive history calendar."
    },
    {
      icon: <ShieldCheck size={18} color="#C4F36B" />,
      title: "Zero-Server Privacy",
      detail: "No servers, no accounts, no tracking. All habits live on your device with portable iOS-compatible JSON backups."
    }
  ];

  return (
    <div className="dm-sheet-backdrop" onClick={onClose}>
      <div className="dm-sheet" onClick={(e) => e.stopPropagation()}>
        <div className="dm-sheet-handle" />
        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 14 }}>
          <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
            <Sparkles size={18} color="var(--accent-lime-text)" />
            <span style={{ fontSize: 12, fontWeight: 800, color: "var(--accent-lime-text)", letterSpacing: "0.08em" }}>
              DAYMARK V1.0
            </span>
          </div>
          <button type="button" className="dm-icon-circle" onClick={onClose} aria-label="Close">
            <X size={16} />
          </button>
        </div>

        <h2 style={{ margin: "0 0 16px", fontSize: 24, fontWeight: 800 }}>What’s New in DayMark</h2>

        <div style={{ display: "grid", gap: 10, marginBottom: 18 }}>
          {highlights.map((item) => (
            <div key={item.title} className="dm-card" style={{ padding: 13, display: "flex", gap: 12, alignItems: "flex-start" }}>
              <div
                style={{
                  width: 34,
                  height: 34,
                  borderRadius: 10,
                  background: "var(--bg-secondary)",
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  flexShrink: 0
                }}
              >
                {item.icon}
              </div>
              <div>
                <div style={{ fontSize: 14, fontWeight: 700, marginBottom: 2 }}>{item.title}</div>
                <div style={{ fontSize: 12, color: "var(--text-subtitle)", lineHeight: 1.45 }}>{item.detail}</div>
              </div>
            </div>
          ))}
        </div>

        <button type="button" className="dm-primary-cta" onClick={onClose}>
          Continue
        </button>
      </div>
    </div>
  );
}
