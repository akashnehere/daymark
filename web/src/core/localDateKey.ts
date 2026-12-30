export type LocalDateKey = string; // YYYY-MM-DD

const KEY_RE = /^(\d{4})-(\d{2})-(\d{2})$/;

export function makeDateKey(year: number, month: number, day: number): LocalDateKey | null {
  if (!Number.isInteger(year) || !Number.isInteger(month) || !Number.isInteger(day)) return null;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  const d = new Date(Date.UTC(year, month - 1, day));
  if (
    d.getUTCFullYear() !== year ||
    d.getUTCMonth() + 1 !== month ||
    d.getUTCDate() !== day
  ) {
    return null;
  }
  return `${String(year).padStart(4, "0")}-${String(month).padStart(2, "0")}-${String(day).padStart(2, "0")}`;
}

export function isValidDateKey(raw: string): raw is LocalDateKey {
  const m = KEY_RE.exec(raw);
  if (!m) return false;
  return makeDateKey(Number(m[1]), Number(m[2]), Number(m[3])) !== null;
}

export function parseDateKeyParts(key: LocalDateKey): { year: number; month: number; day: number } {
  const m = KEY_RE.exec(key);
  if (!m) throw new Error(`Invalid LocalDateKey: ${key}`);
  return { year: Number(m[1]), month: Number(m[2]), day: Number(m[3]) };
}

export function todayDateKey(now: Date = new Date()): LocalDateKey {
  return makeDateKey(now.getFullYear(), now.getMonth() + 1, now.getDate())!;
}

export function dateKeyFromDate(date: Date): LocalDateKey {
  return makeDateKey(date.getFullYear(), date.getMonth() + 1, date.getDate())!;
}

export function dateKeyToLocalDate(key: LocalDateKey): Date {
  const { year, month, day } = parseDateKeyParts(key);
  return new Date(year, month - 1, day, 0, 0, 0, 0);
}

/** ISO weekday: 1 = Monday ... 7 = Sunday. */
export function isoWeekday(key: LocalDateKey): number {
  const { year, month, day } = parseDateKeyParts(key);
  const utcDay = new Date(Date.UTC(year, month - 1, day)).getUTCDay(); // 0 = Sun ... 6 = Sat
  return utcDay === 0 ? 7 : utcDay;
}

/** Foundation weekday: 1 = Sunday ... 7 = Saturday. */
export function foundationWeekday(key: LocalDateKey): number {
  const iso = isoWeekday(key);
  return iso === 7 ? 1 : iso + 1;
}

export function addingDays(key: LocalDateKey, deltaDays: number): LocalDateKey {
  const { year, month, day } = parseDateKeyParts(key);
  const next = new Date(Date.UTC(year, month - 1, day + deltaDays));
  return makeDateKey(next.getUTCFullYear(), next.getUTCMonth() + 1, next.getUTCDate())!;
}

export function daysBetween(from: LocalDateKey, to: LocalDateKey): number {
  const a = parseDateKeyParts(from);
  const b = parseDateKeyParts(to);
  const msA = Date.UTC(a.year, a.month - 1, a.day);
  const msB = Date.UTC(b.year, b.month - 1, b.day);
  return Math.round((msB - msA) / 86_400_000);
}

/** Start of week using Foundation numbering (1 = Sun ... 7 = Sat, default 2 = Mon). */
export function startOfWeek(key: LocalDateKey, firstWeekday: number = 2): LocalDateKey {
  const normalized = firstWeekday >= 1 && firstWeekday <= 7 ? firstWeekday : 2;
  const current = foundationWeekday(key);
  const diff = (current - normalized + 7) % 7;
  return addingDays(key, -diff);
}
