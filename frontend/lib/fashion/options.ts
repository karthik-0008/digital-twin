import type { Focus, Occasion, Weather } from "../api/fashion";

export const OCCASION_OPTIONS: { value: Occasion; label: string }[] = [
  { value: "casual", label: "Casual" },
  { value: "work", label: "Work" },
  { value: "party", label: "Party" },
  { value: "wedding", label: "Wedding or festive" },
  { value: "sports", label: "Sports" },
];

export const WEATHER_OPTIONS: { value: Weather; label: string }[] = [
  { value: "hot", label: "Hot" },
  { value: "mild", label: "Mild" },
  { value: "cold", label: "Cold" },
];

export const FOCUS_OPTIONS: { value: Focus; label: string }[] = [
  { value: "all", label: "Everything" },
  { value: "womenswear", label: "Womenswear" },
  { value: "menswear", label: "Menswear" },
];

export const UNDERTONE_LABELS = { cool: "Cool", warm: "Warm", neutral: "Neutral" } as const;