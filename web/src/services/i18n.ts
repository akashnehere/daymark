import { dateKeyToLocalDate, type LocalDateKey } from "../core/localDateKey";

export interface LanguageOption {
  code: string;
  label: string;
  nativeName: string;
}

export const SUPPORTED_LANGUAGES: LanguageOption[] = [
  { code: "auto", label: "Device Language", nativeName: "Auto" },
  { code: "en", label: "English", nativeName: "English" },
  { code: "hi", label: "Hindi", nativeName: "हिन्दी" },
  { code: "mr", label: "Marathi", nativeName: "मराठी" },
  { code: "es", label: "Spanish", nativeName: "Español" },
  { code: "fr", label: "French", nativeName: "Français" },
  { code: "de", label: "German", nativeName: "Deutsch" },
  { code: "ja", label: "Japanese", nativeName: "日本語" },
  { code: "zh-Hans", label: "Chinese (Simplified)", nativeName: "简体中文" }
];

const TRANSLATIONS: Record<string, Record<string, string>> = {
  en: {},
  hi: {
    "Today.": "आज।",
    "Insights.": "विश्लेषण।",
    "History.": "इतिहास।",
    "Settings.": "सेटिंग्स।",
    Today: "आज",
    Insights: "विश्लेषण",
    History: "इतिहास",
    Settings: "सेटिंग्स",
    "Add Habit": "नई आदत",
    "Daily Progress": "दैनिक प्रगति",
    "Completed": "पूर्ण",
    "Skipped": "छोड़ा गया",
    "Pending": "बाकी",
    "Save": "सहेजें",
    "Cancel": "रद्द करें",
    "Delete": "हटाएँ",
    "Edit": "संपादित करें",
    "Skip Today": "आज छोड़ें",
    "Reset": "रीसेट",
    "Mark Complete": "पूर्ण चिह्नित करें",
    "Load Sample Habits": "नमूना आदतें लोड करें",
    "Consistency": "निरंतरता",
    "Best Streak": "सर्वश्रेष्ठ स्ट्रीक",
    "Total Completed": "कुल पूर्ण",
    "Completion Heatmap": "पूर्णता हीटमैप",
    "Appearance": "दिखावट",
    "Language": "भाषा",
    "Week Starts On": "सप्ताह की शुरुआत",
    "Notifications": "सूचनाएँ",
    "Backups & Sync": "बैकअप और सिंक",
    "Erase All Data": "सारा डेटा मिटाएँ"
  },
  mr: {
    "Today.": "आज.",
    "Insights.": "विश्लेषण.",
    "History.": "इतिहास.",
    "Settings.": "सेटिंग्ज.",
    Today: "आज",
    Insights: "विश्लेषण",
    History: "इतिहास",
    Settings: "सेटिंग्ज",
    "Add Habit": "नवीन सवय",
    "Daily Progress": "दैनिक प्रगती",
    Completed: "पूर्ण",
    Skipped: "वगळले",
    Pending: "प्रलंबित",
    Save: "जतन करा",
    Cancel: "रद्द करा",
    Delete: "हटवा",
    Edit: "संपादित करा",
    "Skip Today": "आज वगळा",
    Reset: "रीसेट",
    "Mark Complete": "पूर्ण चिन्हांकित करा",
    "Load Sample Habits": "नमुना सवयी लोड करा",
    Consistency: "सातत्य",
    "Best Streak": "सर्वोत्तम स्ट्रीक",
    "Total Completed": "एकूण पूर्ण",
    "Completion Heatmap": "पूर्णता हीटमॅप",
    Appearance: "स्वरूप",
    Language: "भाषा",
    "Week Starts On": "आठवड्याची सुरुवात",
    Notifications: "सूचना",
    "Backups & Sync": "बॅकअप आणि सिंक",
    "Erase All Data": "सर्व डेटा पुसून टाका"
  },
  es: {
    "Today.": "Hoy.",
    "Insights.": "Estadísticas.",
    "History.": "Historial.",
    "Settings.": "Ajustes.",
    Today: "Hoy",
    Insights: "Estadísticas",
    History: "Historial",
    Settings: "Ajustes",
    "Add Habit": "Añadir hábito",
    "Daily Progress": "Progreso diario",
    Completed: "Completado",
    Skipped: "Omitido",
    Pending: "Pendiente",
    Save: "Guardar",
    Cancel: "Cancelar",
    Delete: "Eliminar",
    Edit: "Editar",
    "Skip Today": "Omitir hoy",
    Reset: "Restablecer",
    "Mark Complete": "Marcar completo",
    "Load Sample Habits": "Cargar hábitos de ejemplo",
    Consistency: "Constancia",
    "Best Streak": "Mejor racha",
    "Total Completed": "Total completados",
    "Completion Heatmap": "Mapa de calor",
    Appearance: "Apariencia",
    Language: "Idioma",
    "Week Starts On": "La semana empieza el",
    Notifications: "Notificaciones",
    "Backups & Sync": "Copias y sincronización",
    "Erase All Data": "Borrar todos los datos"
  },
  fr: {
    "Today.": "Aujourd’hui.",
    "Insights.": "Statistiques.",
    "History.": "Historique.",
    "Settings.": "Réglages.",
    Today: "Aujourd’hui",
    Insights: "Statistiques",
    History: "Historique",
    Settings: "Réglages",
    "Add Habit": "Ajouter une habitude",
    "Daily Progress": "Progression du jour",
    Completed: "Terminé",
    Skipped: "Ignoré",
    Pending: "En attente",
    Save: "Enregistrer",
    Cancel: "Annuler",
    Delete: "Supprimer",
    Edit: "Modifier",
    "Skip Today": "Ignorer aujourd’hui",
    Reset: "Réinitialiser",
    "Mark Complete": "Tout terminer",
    "Load Sample Habits": "Charger des exemples",
    Consistency: "Régularité",
    "Best Streak": "Meilleure série",
    "Total Completed": "Total complété",
    "Completion Heatmap": "Carte thermique",
    Appearance: "Apparence",
    Language: "Langue",
    "Week Starts On": "Début de semaine",
    Notifications: "Notifications",
    "Backups & Sync": "Sauvegardes et synchro",
    "Erase All Data": "Effacer toutes les données"
  },
  de: {
    "Today.": "Heute.",
    "Insights.": "Einblicke.",
    "History.": "Verlauf.",
    "Settings.": "Einstellungen.",
    Today: "Heute",
    Insights: "Einblicke",
    History: "Verlauf",
    Settings: "Einstellungen",
    "Add Habit": "Gewohnheit hinzufügen",
    "Daily Progress": "Tagesfortschritt",
    Completed: "Erledigt",
    Skipped: "Übersprungen",
    Pending: "Offen",
    Save: "Speichern",
    Cancel: "Abbrechen",
    Delete: "Löschen",
    Edit: "Bearbeiten",
    "Skip Today": "Heute überspringen",
    Reset: "Zurücksetzen",
    "Mark Complete": "Als erledigt markieren",
    "Load Sample Habits": "Beispielgewohnheiten laden",
    Consistency: "Beständigkeit",
    "Best Streak": "Beste Serie",
    "Total Completed": "Gesamt erledigt",
    "Completion Heatmap": "Aktivitäts-Heatmap",
    Appearance: "Darstellung",
    Language: "Sprache",
    "Week Starts On": "Wochenbeginn",
    Notifications: "Mitteilungen",
    "Backups & Sync": "Backups & Sync",
    "Erase All Data": "Alle Daten löschen"
  },
  ja: {
    "Today.": "今日。",
    "Insights.": "インサイト。",
    "History.": "履歴。",
    "Settings.": "設定。",
    Today: "今日",
    Insights: "インサイト",
    History: "履歴",
    Settings: "設定",
    "Add Habit": "習慣を追加",
    "Daily Progress": "今日の進捗",
    Completed: "完了",
    Skipped: "スキップ",
    Pending: "未完了",
    Save: "保存",
    Cancel: "キャンセル",
    Delete: "削除",
    Edit: "編集",
    "Skip Today": "今日はスキップ",
    Reset: "リセット",
    "Mark Complete": "完了にする",
    "Load Sample Habits": "サンプル習慣を読み込む",
    Consistency: "継続率",
    "Best Streak": "最長連続記録",
    "Total Completed": "合計達成数",
    "Completion Heatmap": "達成ヒートマップ",
    Appearance: "外観",
    Language: "言語",
    "Week Starts On": "週の開始曜日",
    Notifications: "通知",
    "Backups & Sync": "バックアップと同期",
    "Erase All Data": "すべてのデータを消去"
  },
  "zh-Hans": {
    "Today.": "今天。",
    "Insights.": "统计。",
    "History.": "历史。",
    "Settings.": "设置。",
    Today: "今天",
    Insights: "统计",
    History: "历史",
    Settings: "设置",
    "Add Habit": "添加习惯",
    "Daily Progress": "今日进度",
    Completed: "已完成",
    Skipped: "已跳过",
    Pending: "待完成",
    Save: "保存",
    Cancel: "取消",
    Delete: "删除",
    Edit: "编辑",
    "Skip Today": "今天跳过",
    Reset: "重置",
    "Mark Complete": "标记完成",
    "Load Sample Habits": "加载示例习惯",
    Consistency: "坚持率",
    "Best Streak": "最长连续",
    "Total Completed": "累计完成",
    "Completion Heatmap": "完成热力图",
    Appearance: "外观",
    Language: "语言",
    "Week Starts On": "每周起始日",
    Notifications: "通知",
    "Backups & Sync": "备份与同步",
    "Erase All Data": "抹掉所有数据"
  }
};

export function resolveLocale(languageSetting: string): string {
  if (languageSetting !== "auto") return languageSetting;
  const navLang = typeof navigator !== "undefined" ? navigator.language : "en";
  const lower = navLang.toLowerCase();
  if (lower.startsWith("zh")) return "zh-Hans";
  const match = SUPPORTED_LANGUAGES.find((l) => l.code !== "auto" && lower.startsWith(l.code.toLowerCase()));
  return match?.code ?? "en";
}

export function t(key: string, locale: string): string {
  return TRANSLATIONS[locale]?.[key] ?? key;
}

export function formatNum(value: number, locale: string, maxFractionDigits: number = 2): string {
  return new Intl.NumberFormat(locale, {
    maximumFractionDigits: maxFractionDigits
  }).format(value);
}

export function formatHeaderDate(key: LocalDateKey, locale: string): string {
  const date = dateKeyToLocalDate(key);
  return new Intl.DateTimeFormat(locale, {
    weekday: "long",
    month: "long",
    day: "numeric"
  })
    .format(date)
    .toUpperCase();
}

export function formatMonthYear(date: Date, locale: string): string {
  return new Intl.DateTimeFormat(locale, {
    month: "long",
    year: "numeric"
  }).format(date);
}

export function formatShortDateTime(iso: string, locale: string): string {
  return new Intl.DateTimeFormat(locale, {
    dateStyle: "medium",
    timeStyle: "short"
  }).format(new Date(iso));
}

export function getWeekdayLabels(locale: string, firstWeekday: 1 | 2): Array<{ iso: number; narrow: string; short: string }> {
  // Base ISO Monday = 2026-12-14 ... Sunday = 2026-12-20
  const baseISO = Array.from({ length: 7 }, (_, i) => {
    const iso = i + 1;
    const d = new Date(2026, 11, 14 + i);
    return {
      iso,
      narrow: new Intl.DateTimeFormat(locale, { weekday: "narrow" }).format(d),
      short: new Intl.DateTimeFormat(locale, { weekday: "short" }).format(d)
    };
  });
  if (firstWeekday === 1) {
    return [baseISO[6], ...baseISO.slice(0, 6)];
  }
  return baseISO;
}
