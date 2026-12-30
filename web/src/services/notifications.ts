import { Capacitor } from "@capacitor/core";
import { LocalNotifications } from "@capacitor/local-notifications";
import type { DaymarkSnapshot, Habit, HabitSchedule, Reminder } from "../core/domainModels";
import { resolvedDefaultIncrement } from "../core/domainModels";
import { todayDateKey } from "../core/localDateKey";
import { buildReminderCalendarICS, planReminderTriggers } from "../core/reminderPlanner";
import type { QuickRecordAction } from "../core/quickRecorder";

export type NotificationActionCallback = (habitId: string, action: QuickRecordAction | "open") => void;

const CHECKBOX_TYPE_ID = "daymark.habit.checkbox";
const MEASURE_TYPE_ID = "daymark.habit.measure";

const activeTimers = new Map<string, number>();

export function isNativeCapacitor(): boolean {
  return Capacitor.isNativePlatform();
}

export function isStandalonePWA(): boolean {
  if (typeof window === "undefined") return false;
  const nav = window.navigator as Navigator & { standalone?: boolean };
  return window.matchMedia("(display-mode: standalone)").matches || nav.standalone === true;
}

export async function getNotificationPermissionState(): Promise<"granted" | "denied" | "prompt" | "unsupported"> {
  if (isNativeCapacitor()) {
    try {
      const status = await LocalNotifications.checkPermissions();
      if (status.display === "granted") return "granted";
      if (status.display === "denied") return "denied";
      return "prompt";
    } catch {
      return "unsupported";
    }
  }
  if (typeof Notification === "undefined") return "unsupported";
  if (Notification.permission === "granted") return "granted";
  if (Notification.permission === "denied") return "denied";
  return "prompt";
}

export async function requestNotificationPermission(): Promise<boolean> {
  if (isNativeCapacitor()) {
    const res = await LocalNotifications.requestPermissions();
    return res.display === "granted";
  }
  if (typeof Notification === "undefined") return false;
  const result = await Notification.requestPermission();
  return result === "granted";
}

export async function registerNotificationHandlers(onAction: NotificationActionCallback): Promise<() => void> {
  if (isNativeCapacitor()) {
    await LocalNotifications.registerActionTypes({
      types: [
        {
          id: CHECKBOX_TYPE_ID,
          actions: [
            { id: "mark_complete", title: "Mark Completed" },
            { id: "skip_today", title: "Skip Today" }
          ]
        },
        {
          id: MEASURE_TYPE_ID,
          actions: [
            { id: "add_default", title: "Add Default" },
            { id: "record_value", title: "Record Value", input: true, inputButtonTitle: "Record" },
            { id: "mark_complete", title: "Mark Completed" },
            { id: "skip_today", title: "Skip Today" }
          ]
        }
      ]
    }).catch(() => undefined);

    const handle = await LocalNotifications.addListener("localNotificationActionPerformed", (event) => {
      const habitId = String(event.notification.extra?.habitId ?? "");
      if (!habitId) return;
      switch (event.actionId) {
        case "mark_complete":
          onAction(habitId, { type: "mark_complete" });
          break;
        case "add_default":
          onAction(habitId, { type: "add_default" });
          break;
        case "skip_today":
          onAction(habitId, { type: "skip_today" });
          break;
        case "record_value": {
          const parsed = Number(String(event.inputValue ?? "").replace(",", "."));
          if (Number.isFinite(parsed) && parsed > 0) {
            onAction(habitId, { type: "add_amount", delta: parsed });
          } else {
            onAction(habitId, "open");
          }
          break;
        }
        default:
          onAction(habitId, "open");
          break;
      }
    });
    return () => {
      void handle.remove();
    };
  }

  const swListener = (event: MessageEvent) => {
    const data = event.data as { type?: string; habitId?: string; action?: string } | undefined;
    if (data?.type !== "DAYMARK_NOTIFICATION_ACTION" || !data.habitId) return;
    if (data.action === "mark_complete") onAction(data.habitId, { type: "mark_complete" });
    else if (data.action === "add_default") onAction(data.habitId, { type: "add_default" });
    else if (data.action === "skip_today") onAction(data.habitId, { type: "skip_today" });
    else onAction(data.habitId, "open");
  };

  if ("serviceWorker" in navigator) {
    navigator.serviceWorker.addEventListener("message", swListener);
    return () => navigator.serviceWorker.removeEventListener("message", swListener);
  }
  return () => undefined;
}

function formatBody(habit: Habit): string {
  if (habit.trackingType === "checkbox") {
    return habit.unit ? `Goal: ${habit.unit}` : "Time for your daily check-in.";
  }
  const step = resolvedDefaultIncrement(habit);
  const unit = habit.unit ? ` ${habit.unit}` : "";
  return `Target: ${habit.targetValue}${unit} · Default: +${step}${unit}`;
}

function stableNotificationIntId(identifier: string): number {
  let hash = 0;
  for (let i = 0; i < identifier.length; i += 1) {
    hash = (hash * 31 + identifier.charCodeAt(i)) | 0;
  }
  return Math.abs(hash) % 2_000_000_000;
}

export async function syncHabitReminders(snapshot: DaymarkSnapshot): Promise<void> {
  const activeItems: Array<{ habit: Habit; schedule: HabitSchedule; reminder: Reminder }> = [];
  for (const habit of snapshot.habits) {
    const reminder = snapshot.remindersByHabit[habit.id];
    const schedule = snapshot.schedulesByHabit[habit.id];
    if (habit.status === "active" && reminder?.enabled && schedule) {
      activeItems.push({ habit, schedule, reminder });
    }
  }

  const specs = planReminderTriggers(activeItems);

  if (isNativeCapacitor()) {
    try {
      const pending = await LocalNotifications.getPending();
      if (pending.notifications.length > 0) {
        await LocalNotifications.cancel({ notifications: pending.notifications.map((n) => ({ id: n.id })) });
      }
      if (specs.length === 0) return;

      const perm = await LocalNotifications.checkPermissions();
      if (perm.display !== "granted") return;

      const byId = new Map(snapshot.habits.map((h) => [h.id, h]));
      await LocalNotifications.schedule({
        notifications: specs.map((spec) => {
          const habit = byId.get(spec.habitId)!;
          return {
            id: stableNotificationIntId(spec.identifier),
            title: spec.title,
            body: formatBody(habit),
            actionTypeId: habit.trackingType === "checkbox" ? CHECKBOX_TYPE_ID : MEASURE_TYPE_ID,
            extra: { habitId: spec.habitId },
            schedule: {
              repeats: true,
              allowWhileIdle: spec.isTimeSensitive,
              on: {
                hour: spec.hour,
                minute: spec.minute,
                ...(spec.isoWeekday ? { weekday: spec.isoWeekday === 7 ? 1 : spec.isoWeekday + 1 } : {})
              }
            }
          };
        })
      });
    } catch {
      // Ignore if running in browser preview without native runtime
    }
    return;
  }

  // Web / PWA foreground timer fallback for next firing slots while tab/PWA stays active
  for (const timerId of activeTimers.values()) {
    window.clearTimeout(timerId);
  }
  activeTimers.clear();

  if (typeof Notification === "undefined" || Notification.permission !== "granted") return;

  const byId = new Map(snapshot.habits.map((h) => [h.id, h]));
  const now = new Date();
  for (const spec of specs) {
    const habit = byId.get(spec.habitId);
    if (!habit) continue;
    const nextFire = new Date(now);
    nextFire.setHours(spec.hour, spec.minute, 0, 0);
    if (nextFire.getTime() <= now.getTime()) {
      nextFire.setDate(nextFire.getDate() + 1);
    }
    const delayMs = nextFire.getTime() - now.getTime();
    if (delayMs > 0 && delayMs <= 86_400_000) {
      const timerId = window.setTimeout(() => {
        void dispatchWebNotification(habit);
      }, delayMs);
      activeTimers.set(spec.identifier, timerId);
    }
  }
}

export async function dispatchWebNotification(habit: Habit): Promise<void> {
  if (isNativeCapacitor()) {
    await LocalNotifications.schedule({
      notifications: [
        {
          id: Math.floor(Date.now() % 2_000_000_000),
          title: habit.name,
          body: formatBody(habit),
          actionTypeId: habit.trackingType === "checkbox" ? CHECKBOX_TYPE_ID : MEASURE_TYPE_ID,
          extra: { habitId: habit.id }
        }
      ]
    });
    return;
  }

  if (typeof Notification === "undefined" || Notification.permission !== "granted") return;
  const actions =
    habit.trackingType === "checkbox"
      ? [
          { action: "mark_complete", title: "Mark Completed" },
          { action: "skip_today", title: "Skip Today" }
        ]
      : [
          { action: "add_default", title: "Add Default" },
          { action: "mark_complete", title: "Mark Completed" }
        ];

  if ("serviceWorker" in navigator) {
    const reg = await navigator.serviceWorker.getRegistration();
    if (reg) {
      await reg.showNotification(habit.name, {
        body: formatBody(habit),
        icon: "/icons/icon-192.png",
        badge: "/icons/icon-192.png",
        tag: `daymark-habit-${habit.id}`,
        data: { habitId: habit.id },
        actions
      } as NotificationOptions);
      return;
    }
  }

  new Notification(habit.name, {
    body: formatBody(habit),
    icon: "/icons/icon-192.png",
    tag: `daymark-habit-${habit.id}`
  });
}

export function downloadReminderCalendarICS(snapshot: DaymarkSnapshot): number {
  const activeItems: Array<{ habit: Habit; schedule: HabitSchedule; reminder: Reminder }> = [];
  for (const habit of snapshot.habits) {
    const reminder = snapshot.remindersByHabit[habit.id];
    const schedule = snapshot.schedulesByHabit[habit.id];
    if (habit.status === "active" && reminder?.enabled && schedule) {
      activeItems.push({ habit, schedule, reminder });
    }
  }
  const ics = buildReminderCalendarICS(activeItems, todayDateKey());
  const blob = new Blob([ics], { type: "text/calendar;charset=utf-8" });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = "daymark-reminders.ics";
  document.body.appendChild(a);
  a.click();
  a.remove();
  URL.revokeObjectURL(url);
  return activeItems.length;
}
