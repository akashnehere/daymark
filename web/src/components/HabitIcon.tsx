import {
  Activity,
  BedDouble,
  BookOpen,
  Brain,
  BriefcaseMedical,
  CheckCircle2,
  Droplet,
  Dumbbell,
  Footprints,
  Laptop,
  Leaf,
  Music,
  Pill,
  Sun
} from "lucide-react";

export const HABIT_ICON_OPTIONS: Array<{ symbolName: string; label: string }> = [
  { symbolName: "checkmark.circle.fill", label: "Checkmark" },
  { symbolName: "pills.fill", label: "Medicine" },
  { symbolName: "cross.case.fill", label: "Health" },
  { symbolName: "drop.fill", label: "Water" },
  { symbolName: "figure.run", label: "Run" },
  { symbolName: "book.fill", label: "Read" },
  { symbolName: "figure.walk", label: "Walk" },
  { symbolName: "brain.head.profile", label: "Mind" },
  { symbolName: "bed.double.fill", label: "Sleep" },
  { symbolName: "dumbbell.fill", label: "Workout" },
  { symbolName: "leaf.fill", label: "Wellness" },
  { symbolName: "sun.max.fill", label: "Morning" },
  { symbolName: "music.note", label: "Music" },
  { symbolName: "laptopcomputer", label: "Focus" }
];

export function HabitIcon({
  symbolName,
  size = 18,
  color
}: {
  symbolName: string;
  size?: number;
  color?: string;
}) {
  const props = { size, strokeWidth: 2.2, color };
  switch (symbolName) {
    case "pills.fill":
      return <Pill {...props} />;
    case "cross.case.fill":
      return <BriefcaseMedical {...props} />;
    case "drop.fill":
      return <Droplet {...props} />;
    case "figure.run":
      return <Activity {...props} />;
    case "book.fill":
      return <BookOpen {...props} />;
    case "figure.walk":
      return <Footprints {...props} />;
    case "brain.head.profile":
      return <Brain {...props} />;
    case "bed.double.fill":
      return <BedDouble {...props} />;
    case "dumbbell.fill":
      return <Dumbbell {...props} />;
    case "leaf.fill":
      return <Leaf {...props} />;
    case "sun.max.fill":
      return <Sun {...props} />;
    case "music.note":
      return <Music {...props} />;
    case "laptopcomputer":
      return <Laptop {...props} />;
    case "checkmark.circle.fill":
    default:
      return <CheckCircle2 {...props} />;
  }
}
