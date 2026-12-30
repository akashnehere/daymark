import { useState } from "react";
import { Lock } from "lucide-react";

export function AppLockOverlay({
  onUnlockAttempt
}: {
  onUnlockAttempt: (pin: string) => Promise<boolean>;
}) {
  const [pin, setPin] = useState("");
  const [error, setError] = useState<string | null>(null);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!pin) return;
    const ok = await onUnlockAttempt(pin);
    if (!ok) {
      setError("Incorrect PIN. Try again.");
      setPin("");
    }
  };

  return (
    <div
      style={{
        position: "fixed",
        inset: 0,
        zIndex: 90,
        background: "var(--bg-primary)",
        display: "flex",
        flexDirection: "column",
        alignItems: "center",
        justifyContent: "center",
        padding: 24
      }}
    >
      <div
        style={{
          width: 60,
          height: 60,
          borderRadius: 18,
          background: "color-mix(in srgb, var(--accent-lime) 18%, transparent)",
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          marginBottom: 16
        }}
      >
        <Lock size={28} color="var(--accent-lime-text)" />
      </div>

      <h1 style={{ margin: "0 0 6px", fontSize: 22, fontWeight: 800 }}>DayMark Locked</h1>
      <p style={{ margin: "0 0 22px", fontSize: 13, color: "var(--text-subtitle)", textAlign: "center" }}>
        Enter your device PIN to access your habit log.
      </p>

      <form onSubmit={handleSubmit} style={{ width: "100%", maxWidth: 280, display: "grid", gap: 12 }}>
        <input
          type="password"
          inputMode="numeric"
          pattern="[0-9]*"
          maxLength={8}
          value={pin}
          onChange={(e) => {
            setPin(e.target.value);
            setError(null);
          }}
          placeholder="••••"
          autoFocus
          style={{
            width: "100%",
            padding: "13px 16px",
            borderRadius: 14,
            border: "1px solid var(--outline)",
            background: "var(--bg-tertiary)",
            color: "var(--text-primary)",
            fontSize: 20,
            letterSpacing: "0.3em",
            textAlign: "center"
          }}
        />
        {error && (
          <div style={{ color: "var(--alert-red)", fontSize: 12, fontWeight: 600, textAlign: "center" }}>
            {error}
          </div>
        )}
        <button type="submit" className="dm-primary-cta">
          Unlock
        </button>
      </form>
    </div>
  );
}
