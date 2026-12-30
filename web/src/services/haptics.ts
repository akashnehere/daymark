import { Capacitor } from "@capacitor/core";
import { Haptics, ImpactStyle, NotificationType } from "@capacitor/haptics";
import type { HapticIntensity } from "./storage";

export async function triggerImpact(intensity: HapticIntensity, style: "light" | "medium" = "light"): Promise<void> {
  if (intensity === "none") return;

  if (Capacitor.isNativePlatform()) {
    try {
      const resolved =
        intensity === "crisp"
          ? (style === "light" ? ImpactStyle.Medium : ImpactStyle.Heavy)
          : ImpactStyle.Light;
      await Haptics.impact({ style: resolved });
      return;
    } catch {
      // Fallback below
    }
  }

  if (typeof navigator !== "undefined" && typeof navigator.vibrate === "function") {
    navigator.vibrate(intensity === "crisp" ? 20 : 10);
  }
}

export async function triggerSuccessHaptic(intensity: HapticIntensity): Promise<void> {
  if (intensity === "none") return;

  if (Capacitor.isNativePlatform()) {
    try {
      await Haptics.notification({ type: NotificationType.Success });
      return;
    } catch {
      // Fallback below
    }
  }

  if (typeof navigator !== "undefined" && typeof navigator.vibrate === "function") {
    navigator.vibrate([12, 40, 18]);
  }
}
