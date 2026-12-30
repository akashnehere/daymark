import { useEffect, useRef, useState } from "react";
import {
  Bell,
  Calendar,
  CalendarPlus,
  ChevronLeft,
  ChevronRight,
  Database,
  Download,
  Globe,
  HardDrive,
  Lock,
  Palette,
  Share2,
  ShieldAlert,
  ShieldCheck,
  Smartphone,
  Sparkles,
  Trash2,
  Upload,
  Vibrate
} from "lucide-react";
import { useDaymark } from "../store/DaymarkContext";
import { formatShortDateTime, SUPPORTED_LANGUAGES, t } from "../services/i18n";
import {
  dispatchWebNotification,
  downloadReminderCalendarICS,
  getNotificationPermissionState,
  isNativeCapacitor,
  isStandalonePWA,
  requestNotificationPermission
} from "../services/notifications";
import type { AppLockGrace, FontPreset, HapticIntensity, ThemeMode } from "../services/storage";

type SettingsRoute =
  | "root"
  | "appearance"
  | "language"
  | "weekStart"
  | "haptics"
  | "appLock"
  | "notifications"
  | "backups"
  | "erase";

export function SettingsView({
  onOpenCatalog,
  onOpenWhatsNew,
  onRouteDepthChange
}: {
  onOpenCatalog: () => void;
  onOpenWhatsNew: () => void;
  onRouteDepthChange: (isRoot: boolean) => void;
}) {
  const {
    snapshot,
    preferences,
    resolvedLocale,
    autoBackups,
    updatePreferences,
    loadSampleData,
    exportBackupJSON,
    importBackupJSON,
    restoreAutoBackup,
    triggerManualBackup,
    eraseAllData,
    setPinLock,
    showToast
  } = useDaymark();

  const [route, setRoute] = useState<SettingsRoute>("root");
  const [notifPerm, setNotifPerm] = useState<"granted" | "denied" | "prompt" | "unsupported">("prompt");
  const [newPin, setNewPin] = useState("");
  const [confirmEraseOpen, setConfirmEraseOpen] = useState(false);
  const fileInputRef = useRef<HTMLInputElement | null>(null);

  useEffect(() => {
    onRouteDepthChange(route === "root");
  }, [route, onRouteDepthChange]);

  useEffect(() => {
    void getNotificationPermissionState().then(setNotifPerm);
  }, [route]);

  const handleExportDownload = () => {
    try {
      const json = exportBackupJSON();
      const blob = new Blob([json], { type: "application/json" });
      const url = URL.createObjectURL(blob);
      const a = document.createElement("a");
      a.href = url;
      a.download = `daymark-backup-${new Date().toISOString().slice(0, 10)}.json`;
      document.body.appendChild(a);
      a.click();
      a.remove();
      URL.revokeObjectURL(url);
      showToast("Backup exported");
    } catch {
      showToast("Export failed", "problem");
    }
  };

  const handleImportFile = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    e.target.value = "";
    if (!file) return;
    try {
      const text = await file.text();
      importBackupJSON(text);
    } catch {
      showToast("Invalid backup file", "problem");
    }
  };

  const renderSubHeader = (title: string) => (
    <div style={{ display: "flex", alignItems: "center", gap: 10, marginBottom: 18 }}>
      <button type="button" className="dm-icon-circle" onClick={() => setRoute("root")} aria-label="Back">
        <ChevronLeft size={18} />
      </button>
      <h1 style={{ margin: 0, fontSize: 21, fontWeight: 800 }}>{title}</h1>
    </div>
  );

  if (route === "appearance") {
    return (
      <div className="daymark-page dm-settings-subview">
        {renderSubHeader(t("Appearance", resolvedLocale))}
        <div style={{ fontSize: 11, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 8 }}>PROFILE & GREETING</div>
        <div className="dm-card" style={{ padding: 14, marginBottom: 18, display: "grid", gap: 12 }}>
          <div>
            <div style={{ fontSize: 12, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 6 }}>
              Display Name (Greeting Header)
            </div>
            <input
              type="text"
              value={preferences.displayName}
              onChange={(e) => updatePreferences({ displayName: e.target.value })}
              placeholder="Leave empty for “Do More.”"
              style={{
                width: "100%",
                padding: "10px 12px",
                borderRadius: 10,
                border: "1px solid var(--outline)",
                background: "var(--bg-secondary)",
                color: "var(--text-primary)",
                fontSize: 14,
                fontWeight: 600
              }}
            />
          </div>

          <label style={{ display: "flex", alignItems: "center", justifyContent: "space-between", fontSize: 14, fontWeight: 600 }}>
            <span>Show Daily Editorial Quote</span>
            <input
              type="checkbox"
              checked={preferences.showDailyQuote}
              onChange={(e) => updatePreferences({ showDailyQuote: e.target.checked })}
              style={{ width: 18, height: 18, accentColor: "var(--accent-emerald)" }}
            />
          </label>
        </div>

        <div style={{ fontSize: 11, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 8 }}>THEME</div>
        <div className="dm-card" style={{ overflow: "hidden", marginBottom: 18 }}>
          {(["dark", "light", "system"] as ThemeMode[]).map((mode, idx) => (
            <button
              key={mode}
              type="button"
              onClick={() => updatePreferences({ themeMode: mode })}
              style={{
                width: "100%",
                padding: "13px 16px",
                background: "transparent",
                border: "none",
                borderTop: idx === 0 ? "none" : "1px solid var(--outline)",
                color: "var(--text-primary)",
                display: "flex",
                justifyContent: "space-between",
                fontWeight: 600,
                fontSize: 14,
                cursor: "pointer",
                textTransform: "capitalize"
              }}
            >
              <span>{mode}</span>
              {preferences.themeMode === mode && <span style={{ color: "var(--accent-lime-text)" }}>Selected</span>}
            </button>
          ))}
        </div>

        <div style={{ fontSize: 11, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 8 }}>TYPOGRAPHY</div>
        <div className="dm-card" style={{ overflow: "hidden" }}>
          {(
            [
              { id: "rounded", label: "SF Pro Rounded" },
              { id: "sans", label: "SF Pro / System Sans" },
              { id: "serif", label: "New York Editorial" },
              { id: "mono", label: "SF Mono" },
              { id: "humanist", label: "Avenir Next Humanist" },
              { id: "book", label: "Georgia Book" }
            ] as Array<{ id: FontPreset; label: string }>
          ).map((font, idx) => (
            <button
              key={font.id}
              type="button"
              onClick={() => updatePreferences({ fontPreset: font.id })}
              style={{
                width: "100%",
                padding: "13px 16px",
                background: "transparent",
                border: "none",
                borderTop: idx === 0 ? "none" : "1px solid var(--outline)",
                color: "var(--text-primary)",
                display: "flex",
                justifyContent: "space-between",
                fontWeight: 600,
                fontSize: 14,
                cursor: "pointer"
              }}
            >
              <span>{font.label}</span>
              {preferences.fontPreset === font.id && <span style={{ color: "var(--accent-lime-text)" }}>Active</span>}
            </button>
          ))}
        </div>
      </div>
    );
  }

  if (route === "language") {
    return (
      <div className="daymark-page dm-settings-subview">
        {renderSubHeader(t("Language", resolvedLocale))}
        <div className="dm-card" style={{ overflow: "hidden" }}>
          {SUPPORTED_LANGUAGES.map((lang, idx) => (
            <button
              key={lang.code}
              type="button"
              onClick={() => updatePreferences({ language: lang.code })}
              style={{
                width: "100%",
                padding: "13px 16px",
                background: "transparent",
                border: "none",
                borderTop: idx === 0 ? "none" : "1px solid var(--outline)",
                color: "var(--text-primary)",
                display: "flex",
                justifyContent: "space-between",
                alignItems: "center",
                fontWeight: 600,
                fontSize: 14,
                cursor: "pointer"
              }}
            >
              <div style={{ textAlign: "left" }}>
                <div>{lang.nativeName}</div>
                <div style={{ fontSize: 11, color: "var(--text-subtitle)" }}>{lang.label}</div>
              </div>
              {preferences.language === lang.code && <span style={{ color: "var(--accent-lime-text)" }}>Selected</span>}
            </button>
          ))}
        </div>
      </div>
    );
  }

  if (route === "weekStart") {
    return (
      <div className="daymark-page dm-settings-subview">
        {renderSubHeader(t("Week Starts On", resolvedLocale))}
        <div className="dm-card" style={{ overflow: "hidden" }}>
          {(
            [
              { val: 2 as const, label: "Monday" },
              { val: 1 as const, label: "Sunday" }
            ]
          ).map((opt, idx) => (
            <button
              key={opt.val}
              type="button"
              onClick={() => updatePreferences({ firstWeekday: opt.val })}
              style={{
                width: "100%",
                padding: "14px 16px",
                background: "transparent",
                border: "none",
                borderTop: idx === 0 ? "none" : "1px solid var(--outline)",
                color: "var(--text-primary)",
                display: "flex",
                justifyContent: "space-between",
                fontWeight: 600,
                fontSize: 14,
                cursor: "pointer"
              }}
            >
              <span>{opt.label}</span>
              {preferences.firstWeekday === opt.val && <span style={{ color: "var(--accent-lime-text)" }}>Selected</span>}
            </button>
          ))}
        </div>
      </div>
    );
  }

  if (route === "haptics") {
    return (
      <div className="daymark-page dm-settings-subview">
        {renderSubHeader("Haptics")}
        <div className="dm-card" style={{ overflow: "hidden" }}>
          {(["none", "subtle", "crisp"] as HapticIntensity[]).map((lvl, idx) => (
            <button
              key={lvl}
              type="button"
              onClick={() => updatePreferences({ haptics: lvl })}
              style={{
                width: "100%",
                padding: "14px 16px",
                background: "transparent",
                border: "none",
                borderTop: idx === 0 ? "none" : "1px solid var(--outline)",
                color: "var(--text-primary)",
                display: "flex",
                justifyContent: "space-between",
                fontWeight: 600,
                fontSize: 14,
                textTransform: "capitalize",
                cursor: "pointer"
              }}
            >
              <span>{lvl}</span>
              {preferences.haptics === lvl && <span style={{ color: "var(--accent-lime-text)" }}>Selected</span>}
            </button>
          ))}
        </div>
        <p style={{ fontSize: 12, color: "var(--text-subtitle)", marginTop: 10 }}>
          Tactile vibration runs natively on Capacitor Android / iOS apps and Android Chrome. iOS Safari does not expose web vibration APIs.
        </p>
      </div>
    );
  }

  if (route === "appLock") {
    return (
      <div className="daymark-page dm-settings-subview">
        {renderSubHeader("App Lock")}
        <div className="dm-card" style={{ padding: 16, marginBottom: 14 }}>
          <div style={{ fontSize: 14, fontWeight: 700, marginBottom: 6 }}>
            Status: {preferences.appLockEnabled ? "Enabled" : "Disabled"}
          </div>
          <p style={{ margin: "0 0 12px", fontSize: 12, color: "var(--text-subtitle)" }}>
            Protect your habit log on this device with a local hashed PIN (zero server involvement).
          </p>

          {preferences.appLockEnabled ? (
            <button
              type="button"
              className="dm-pill-btn"
              style={{ color: "var(--alert-red)", borderColor: "rgba(254,71,58,0.4)" }}
              onClick={() => void setPinLock(null)}
            >
              Disable PIN Lock
            </button>
          ) : (
            <div style={{ display: "flex", gap: 8 }}>
              <input
                type="password"
                inputMode="numeric"
                pattern="[0-9]*"
                maxLength={8}
                placeholder="4-8 digit PIN"
                value={newPin}
                onChange={(e) => setNewPin(e.target.value)}
                style={{
                  flex: 1,
                  padding: "10px 12px",
                  borderRadius: 10,
                  border: "1px solid var(--outline)",
                  background: "var(--bg-secondary)",
                  color: "var(--text-primary)"
                }}
              />
              <button
                type="button"
                className="dm-pill-btn"
                disabled={newPin.length < 4}
                onClick={() => {
                  void setPinLock(newPin);
                  setNewPin("");
                }}
                style={{
                  background: "var(--accent-lime)",
                  color: "var(--accent-lime-ink)",
                  borderColor: "transparent"
                }}
              >
                Enable
              </button>
            </div>
          )}
        </div>

        <div style={{ fontSize: 11, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 8 }}>GRACE PERIOD</div>
        <div className="dm-card" style={{ overflow: "hidden" }}>
          {(
            [
              { id: "immediately" as AppLockGrace, label: "Immediately" },
              { id: "oneMinute" as AppLockGrace, label: "After 1 Minute" },
              { id: "fiveMinutes" as AppLockGrace, label: "After 5 Minutes" }
            ]
          ).map((g, idx) => (
            <button
              key={g.id}
              type="button"
              onClick={() => updatePreferences({ appLockGrace: g.id })}
              style={{
                width: "100%",
                padding: "13px 16px",
                background: "transparent",
                border: "none",
                borderTop: idx === 0 ? "none" : "1px solid var(--outline)",
                color: "var(--text-primary)",
                display: "flex",
                justifyContent: "space-between",
                fontWeight: 600,
                fontSize: 14,
                cursor: "pointer"
              }}
            >
              <span>{g.label}</span>
              {preferences.appLockGrace === g.id && <span style={{ color: "var(--accent-lime-text)" }}>Selected</span>}
            </button>
          ))}
        </div>
      </div>
    );
  }

  if (route === "notifications") {
    const activeRemindersCount = snapshot.habits.filter((h) => snapshot.remindersByHabit[h.id]?.enabled).length;
    return (
      <div className="daymark-page dm-settings-subview">
        {renderSubHeader(t("Notifications", resolvedLocale))}
        <div className="dm-card" style={{ padding: 16, marginBottom: 14 }}>
          <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 10 }}>
            <div>
              <div style={{ fontSize: 14, fontWeight: 700 }}>Runtime</div>
              <div style={{ fontSize: 12, color: "var(--text-subtitle)" }}>
                {isNativeCapacitor()
                  ? "Native Capacitor Local Notifications (Offline)"
                  : isStandalonePWA()
                  ? "Installed Home Screen PWA"
                  : "Web Browser Mode"}
              </div>
            </div>
            <span className="dm-pill-btn" style={{ cursor: "default", textTransform: "capitalize" }}>
              {notifPerm}
            </span>
          </div>

          <div style={{ display: "grid", gap: 8 }}>
            {notifPerm !== "granted" && notifPerm !== "unsupported" && (
              <button
                type="button"
                className="dm-primary-cta"
                onClick={async () => {
                  const granted = await requestNotificationPermission();
                  setNotifPerm(granted ? "granted" : "denied");
                }}
              >
                Enable Notifications
              </button>
            )}

            {notifPerm === "granted" && snapshot.habits[0] && (
              <button
                type="button"
                className="dm-pill-btn"
                style={{ justifyContent: "center", padding: "11px 14px" }}
                onClick={() => void dispatchWebNotification(snapshot.habits[0])}
              >
                Send Test Notification
              </button>
            )}

            <button
              type="button"
              className="dm-pill-btn"
              style={{ justifyContent: "center", padding: "11px 14px" }}
              disabled={activeRemindersCount === 0}
              onClick={() => {
                const count = downloadReminderCalendarICS(snapshot);
                showToast(`Exported ${count} reminder schedule(s)`);
              }}
            >
              <CalendarPlus size={15} />
              Download Calendar Reminders (.ics)
            </button>
          </div>
        </div>

        <div className="dm-card" style={{ padding: 14 }}>
          <div style={{ display: "flex", alignItems: "center", gap: 8, marginBottom: 6 }}>
            <Smartphone size={16} color="var(--accent-lime-text)" />
            <span style={{ fontSize: 13, fontWeight: 700 }}>Add to Home Screen (iOS / Android)</span>
          </div>
          <p style={{ margin: 0, fontSize: 12, color: "var(--text-subtitle)", lineHeight: 1.5 }}>
            On iPhone Safari, tap Share <Share2 size={11} style={{ display: "inline" }} /> and choose{" "}
            <strong>Add to Home Screen</strong> for a full-screen offline DayMark app without App Store fees. Use{" "}
            <strong>Download Calendar Reminders (.ics)</strong> for zero-server background alerts on iOS, or build the Android Capacitor app for offline system notification actions.
          </p>
        </div>
      </div>
    );
  }

  if (route === "backups") {
    return (
      <div className="daymark-page dm-settings-subview">
        {renderSubHeader(t("Backups & Sync", resolvedLocale))}
        <div className="dm-card" style={{ padding: 15, marginBottom: 14, display: "flex", gap: 10 }}>
          <ShieldCheck size={20} color="var(--accent-lime-text)" style={{ flexShrink: 0 }} />
          <div style={{ fontSize: 12, color: "var(--text-subtitle)", lineHeight: 1.45 }}>
            <strong style={{ color: "var(--text-primary)" }}>Zero-Server Privacy:</strong> DayMark has no backend servers. Everything is stored strictly in your device’s IndexedDB, and exported JSON files are 100% compatible with the native iOS app.
          </div>
        </div>

        <div className="dm-card" style={{ padding: 14, display: "grid", gap: 8, marginBottom: 16 }}>
          <button type="button" className="dm-primary-cta" onClick={() => void triggerManualBackup()}>
            Save Snapshot Now
          </button>
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 8 }}>
            <button type="button" className="dm-pill-btn" style={{ justifyContent: "center", padding: "10px 8px" }} onClick={handleExportDownload}>
              <Download size={14} />
              Export JSON
            </button>
            <button
              type="button"
              className="dm-pill-btn"
              style={{ justifyContent: "center", padding: "10px 8px" }}
              onClick={() => fileInputRef.current?.click()}
            >
              <Upload size={14} />
              Import JSON
            </button>
          </div>
        </div>

        <div style={{ fontSize: 11, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 8 }}>
          AUTO SNAPSHOTS ({autoBackups.length}/10)
        </div>
        <div className="dm-card" style={{ overflow: "hidden" }}>
          {autoBackups.length === 0 ? (
            <div style={{ padding: 16, fontSize: 13, color: "var(--text-subtitle)", textAlign: "center" }}>
              Automatic local snapshots will appear after you log or edit habits.
            </div>
          ) : (
            autoBackups.map((entry, idx) => (
              <div
                key={entry.id}
                style={{
                  padding: "12px 14px",
                  borderTop: idx === 0 ? "none" : "1px solid var(--outline)",
                  display: "flex",
                  justifyContent: "space-between",
                  alignItems: "center"
                }}
              >
                <div>
                  <div style={{ fontSize: 13, fontWeight: 700 }}>
                    {formatShortDateTime(entry.createdAt, resolvedLocale)}
                  </div>
                  <div style={{ fontSize: 11, color: "var(--text-subtitle)" }}>
                    {entry.habitCount} habits · {entry.logCount} logs · {Math.max(1, Math.round(entry.sizeBytes / 1024))} KB
                  </div>
                </div>
                <button
                  type="button"
                  className="dm-pill-btn"
                  onClick={() => restoreAutoBackup(entry)}
                >
                  Restore
                </button>
              </div>
            ))
          )}
        </div>
        <input ref={fileInputRef} type="file" accept="application/json" style={{ display: "none" }} onChange={handleImportFile} />
      </div>
    );
  }

  if (route === "erase") {
    return (
      <div className="daymark-page dm-settings-subview">
        {renderSubHeader(t("Erase All Data", resolvedLocale))}
        <div className="dm-card" style={{ padding: 20, textAlign: "center" }}>
          <ShieldAlert size={36} color="var(--alert-red)" style={{ marginBottom: 10 }} />
          <h2 style={{ margin: "0 0 8px", fontSize: 18, fontWeight: 800 }}>Permanently Erase Data?</h2>
          <p style={{ margin: "0 0 18px", fontSize: 13, color: "var(--text-subtitle)", lineHeight: 1.5 }}>
            This deletes all habits, schedules, logs, and rolling snapshots stored on this device. Export a JSON backup first if you want to keep a copy.
          </p>
          {!confirmEraseOpen ? (
            <button
              type="button"
              onClick={() => setConfirmEraseOpen(true)}
              style={{
                width: "100%",
                padding: "13px 16px",
                borderRadius: 14,
                border: "none",
                background: "var(--alert-red)",
                color: "#FFFFFF",
                fontWeight: 700,
                fontSize: 15,
                cursor: "pointer"
              }}
            >
              {t("Erase All Data", resolvedLocale)}
            </button>
          ) : (
            <div style={{ display: "grid", gap: 8 }}>
              <button
                type="button"
                onClick={() => {
                  void eraseAllData();
                  setConfirmEraseOpen(false);
                  setRoute("root");
                }}
                style={{
                  width: "100%",
                  padding: "13px 16px",
                  borderRadius: 14,
                  border: "none",
                  background: "var(--alert-red)",
                  color: "#FFFFFF",
                  fontWeight: 700,
                  fontSize: 15,
                  cursor: "pointer"
                }}
              >
                Confirm Erase Everything
              </button>
              <button type="button" className="dm-pill-btn" style={{ justifyContent: "center", padding: 12 }} onClick={() => setConfirmEraseOpen(false)}>
                {t("Cancel", resolvedLocale)}
              </button>
            </div>
          )}
        </div>
      </div>
    );
  }

  const row = (
    icon: React.ReactNode,
    bg: string,
    title: string,
    trailing: string | undefined,
    onClick: () => void,
    danger: boolean = false
  ) => (
    <button
      type="button"
      onClick={onClick}
      style={{
        width: "100%",
        padding: "12px 14px",
        background: "transparent",
        border: "none",
        color: danger ? "var(--alert-red)" : "var(--text-primary)",
        display: "flex",
        alignItems: "center",
        gap: 12,
        cursor: "pointer",
        textAlign: "left"
      }}
    >
      <div
        style={{
          width: 28,
          height: 28,
          borderRadius: 7,
          background: bg,
          color: "#FFFFFF",
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          flexShrink: 0
        }}
      >
        {icon}
      </div>
      <span style={{ flex: 1, fontSize: 14, fontWeight: 600 }}>{title}</span>
      {trailing && <span style={{ fontSize: 13, color: "var(--text-subtitle)" }}>{trailing}</span>}
      <ChevronRight size={15} color="var(--text-lighter)" />
    </button>
  );

  return (
    <div className="daymark-page">
      <h1 className="dm-large-title" style={{ marginBottom: 18 }}>
        {t("Settings.", resolvedLocale)}
      </h1>

      <div className="dm-settings-layout">
        <div>
          <div style={{ fontSize: 11, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 6, paddingLeft: 4 }}>
            HABITS
          </div>
          <div className="dm-card" style={{ overflow: "hidden" }}>
            {row(<Database size={14} />, "#279AF4", "Manage Habits", String(snapshot.habits.length), onOpenCatalog)}
            <div style={{ height: 1, background: "var(--outline)", marginLeft: 54 }} />
            {row(
              <Calendar size={14} />,
              "#6E7BF1",
              t("Week Starts On", resolvedLocale),
              preferences.firstWeekday === 1 ? "Sunday" : "Monday",
              () => setRoute("weekStart")
            )}
          </div>
        </div>

        <div>
          <div style={{ fontSize: 11, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 6, paddingLeft: 4 }}>
            EXPERIENCE
          </div>
          <div className="dm-card" style={{ overflow: "hidden" }}>
            {row(<Palette size={14} />, "#EC7A58", t("Appearance", resolvedLocale), preferences.themeMode, () => setRoute("appearance"))}
            <div style={{ height: 1, background: "var(--outline)", marginLeft: 54 }} />
            {row(<Globe size={14} />, "#2D4B7B", t("Language", resolvedLocale), preferences.language, () => setRoute("language"))}
            <div style={{ height: 1, background: "var(--outline)", marginLeft: 54 }} />
            {row(<Vibrate size={14} />, "#5FAF9F", "Haptics", preferences.haptics, () => setRoute("haptics"))}
            <div style={{ height: 1, background: "var(--outline)", marginLeft: 54 }} />
            {row(<Lock size={14} />, "#7014F5", "App Lock", preferences.appLockEnabled ? "On" : "Off", () => setRoute("appLock"))}
            <div style={{ height: 1, background: "var(--outline)", marginLeft: 54 }} />
            {row(<Bell size={14} />, "#F59E0B", t("Notifications", resolvedLocale), notifPerm, () => setRoute("notifications"))}
          </div>
        </div>

        <div>
          <div style={{ fontSize: 11, fontWeight: 700, color: "var(--text-subtitle)", marginBottom: 6, paddingLeft: 4 }}>
            DATA & RELEASE
          </div>
          <div className="dm-card" style={{ overflow: "hidden" }}>
            {row(<HardDrive size={14} />, "#4088AD", t("Backups & Sync", resolvedLocale), `${autoBackups.length} local`, () => setRoute("backups"))}
            <div style={{ height: 1, background: "var(--outline)", marginLeft: 54 }} />
            {row(<Sparkles size={14} />, "#5B8F00", "What’s New", "v1.0", onOpenWhatsNew)}
            <div style={{ height: 1, background: "var(--outline)", marginLeft: 54 }} />
            {row(<Database size={14} />, "#84B4EB", t("Load Sample Habits", resolvedLocale), undefined, loadSampleData)}
            <div style={{ height: 1, background: "var(--outline)", marginLeft: 54 }} />
            {row(<Trash2 size={14} />, "#FE473A", t("Erase All Data", resolvedLocale), undefined, () => setRoute("erase"), true)}
          </div>
        </div>

        {/* Footer Motto & Privacy */}
        <div className="dm-settings-footer" style={{ textAlign: "center", padding: "12px 8px 6px" }}>
          <div style={{ fontSize: 12, fontWeight: 700, color: "var(--text-primary)", marginBottom: 4 }}>
            DayMark v1.0
          </div>
          <div style={{ fontSize: 12, color: "var(--text-subtitle)", marginBottom: 4 }}>
            Made with ❤️ by Akash from 🇮🇳
          </div>
          <div style={{ fontSize: 11, fontWeight: 800, letterSpacing: "0.08em", color: "var(--accent-lime-text)", marginBottom: 6 }}>
            BUILD YOUR EVERYDAY. Your daily habits and routines.
          </div>
          <div style={{ fontSize: 11, color: "var(--text-lighter)", lineHeight: 1.45 }}>
            No servers, no tracking. Saved only on your device — inaccessible to the developer.
          </div>
        </div>
      </div>
    </div>
  );
}
