export interface Option {
  value: string;
  label: string;
}

export const BODY_SHAPE_OPTIONS: Option[] = [
  { value: "rectangle", label: "Rectangle" },
  { value: "hourglass", label: "Hourglass" },
  { value: "pear", label: "Pear" },
  { value: "apple", label: "Apple" },
  { value: "inverted_triangle", label: "Inverted triangle" },
  { value: "athletic", label: "Athletic" },
];

export const FACE_SHAPE_OPTIONS: Option[] = [
  { value: "oval", label: "Oval" },
  { value: "round", label: "Round" },
  { value: "square", label: "Square" },
  { value: "heart", label: "Heart" },
  { value: "long", label: "Long" },
];

export const EYE_SHAPE_OPTIONS: Option[] = [
  { value: "round", label: "Round" },
  { value: "almond", label: "Almond" },
  { value: "narrow", label: "Narrow" },
];

export const BROW_SHAPE_OPTIONS: Option[] = [
  { value: "straight", label: "Straight" },
  { value: "soft_arch", label: "Soft arch" },
  { value: "angled", label: "Angled" },
];

export const NOSE_SHAPE_OPTIONS: Option[] = [
  { value: "straight", label: "Straight" },
  { value: "rounded", label: "Rounded" },
  { value: "pointed", label: "Pointed" },
];

export const LIP_SHAPE_OPTIONS: Option[] = [
  { value: "balanced", label: "Balanced" },
  { value: "full", label: "Full" },
  { value: "thin", label: "Thin" },
];

export const HAIR_STYLE_OPTIONS: Option[] = [
  { value: "bald", label: "Bald" },
  { value: "buzz", label: "Buzz cut" },
  { value: "short", label: "Short" },
  { value: "medium", label: "Medium" },
  { value: "long", label: "Long" },
];

export const FACIAL_HAIR_OPTIONS: Option[] = [
  { value: "none", label: "None" },
  { value: "stubble", label: "Stubble" },
  { value: "moustache", label: "Moustache" },
  { value: "goatee", label: "Goatee" },
  { value: "beard", label: "Beard" },
];

export const SKIN_TONES = ["#F1D3BC", "#E0B48F", "#C68642", "#A0693F", "#7A4A2A", "#4B2E1E"];
export const HAIR_COLORS = ["#0E0A08", "#2B1B12", "#5A3825", "#8A5A2B", "#C9A15A", "#8E8E8E", "#B5472F"];