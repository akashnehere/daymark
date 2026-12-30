import { BarChart3, Calendar, Home, Plus, Settings, ShieldCheck, Target } from "lucide-react";
import { t } from "../services/i18n";

export type DaymarkTab = "today" | "goals" | "insights" | "history" | "settings";

const TAB_ITEMS: Array<{ id: DaymarkTab; labelKey: string; icon: (size: number) => React.ReactNode }> = [
  { id: "today", labelKey: "Today", icon: (size) => <Home size={size} strokeWidth={2.2} /> },
  { id: "goals", labelKey: "Goals", icon: (size) => <Target size={size} strokeWidth={2.2} /> },
  { id: "insights", labelKey: "Insights", icon: (size) => <BarChart3 size={size} strokeWidth={2.2} /> },
  { id: "history", labelKey: "History", icon: (size) => <Calendar size={size} strokeWidth={2.2} /> },
  { id: "settings", labelKey: "Settings", icon: (size) => <Settings size={size} strokeWidth={2.2} /> }
];

export function FloatingTabBar({
  currentTab,
  locale,
  onSelectTab,
  onTapPlus
}: {
  currentTab: DaymarkTab;
  locale: string;
  onSelectTab: (tab: DaymarkTab) => void;
  onTapPlus: () => void;
}) {
  return (
    <div className="dm-tabbar-wrap">
      <nav className="dm-dock-pill" aria-label="Primary Navigation">
        {TAB_ITEMS.map((item) => {
          const active = currentTab === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => onSelectTab(item.id)}
              className={`dm-dock-btn${active ? " active" : ""}`}
              aria-label={t(item.labelKey, locale)}
              aria-current={active ? "page" : undefined}
            >
              {item.icon(20)}
            </button>
          );
        })}

        <button
          type="button"
          className="dm-dock-plus"
          onClick={onTapPlus}
          aria-label={currentTab === "goals" ? "Add Goal" : t("Add Habit", locale)}
        >
          <Plus size={20} strokeWidth={2.5} />
        </button>
      </nav>
    </div>
  );
}

export function DesktopSideRail({
  currentTab,
  locale,
  onSelectTab,
  onTapPlus
}: {
  currentTab: DaymarkTab;
  locale: string;
  onSelectTab: (tab: DaymarkTab) => void;
  onTapPlus: () => void;
}) {
  return (
    <aside className="dm-sidebar" aria-label="Sidebar Navigation">
      <div style={{ display: "flex", alignItems: "center", gap: 10, padding: "2px 4px" }}>
        <img
          src="/icons/icon-192.png"
          alt="DayMark"
          style={{ width: 34, height: 34, borderRadius: 9 }}
        />
        <div>
          <div style={{ fontSize: 17, fontWeight: 800, letterSpacing: "-0.01em" }}>DayMark</div>
          <div style={{ fontSize: 10, fontWeight: 700, color: "var(--accent-lime-text)", letterSpacing: "0.06em" }}>
            BUILD YOUR EVERYDAY
          </div>
        </div>
      </div>

      <button type="button" className="dm-primary-cta" onClick={onTapPlus} style={{ padding: "11px 14px", fontSize: 14 }}>
        <Plus size={17} strokeWidth={2.6} />
        {currentTab === "goals" ? "New Goal" : t("Add Habit", locale)}
      </button>

      <nav style={{ display: "grid", gap: 4 }}>
        {TAB_ITEMS.map((item) => {
          const active = currentTab === item.id;
          return (
            <button
              key={item.id}
              type="button"
              onClick={() => onSelectTab(item.id)}
              className={`dm-nav-rail-btn${active ? " active" : ""}`}
              aria-current={active ? "page" : undefined}
            >
              {item.icon(18)}
              <span>{t(item.labelKey, locale)}</span>
            </button>
          );
        })}
      </nav>

      <div style={{ marginTop: "auto" }} className="dm-card">
        <div style={{ padding: "10px 12px", display: "flex", alignItems: "flex-start", gap: 8 }}>
          <ShieldCheck size={15} color="var(--accent-lime-text)" style={{ flexShrink: 0, marginTop: 1 }} />
          <span style={{ fontSize: 11, color: "var(--text-subtitle)", lineHeight: 1.4 }}>
            Local-first privacy. Zero servers.
          </span>
        </div>
      </div>
    </aside>
  );
}
