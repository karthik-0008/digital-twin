export const BODY_SHAPES = [
  "custom",
  "rectangle",
  "hourglass",
  "pear",
  "apple",
  "inverted_triangle",
  "athletic",
] as const;
export const FACE_SHAPES = ["custom", "oval", "round", "square", "heart", "long"] as const;
export const EYE_SHAPES = ["round", "almond", "narrow"] as const;
export const BROW_SHAPES = ["straight", "soft_arch", "angled"] as const;
export const NOSE_SHAPES = ["straight", "rounded", "pointed"] as const;
export const LIP_SHAPES = ["balanced", "full", "thin"] as const;
export const HAIR_STYLES = ["bald", "buzz", "short", "medium", "long"] as const;
export const FACIAL_HAIR_STYLES = ["none", "stubble", "moustache", "goatee", "beard"] as const;

export type BodyShape = (typeof BODY_SHAPES)[number];
export type FaceShape = (typeof FACE_SHAPES)[number];
export type EyeShape = (typeof EYE_SHAPES)[number];
export type BrowShape = (typeof BROW_SHAPES)[number];
export type NoseShape = (typeof NOSE_SHAPES)[number];
export type LipShape = (typeof LIP_SHAPES)[number];
export type HairStyle = (typeof HAIR_STYLES)[number];
export type FacialHair = (typeof FACIAL_HAIR_STYLES)[number];

export interface BodyParams {
  height_cm: number;
  weight_kg: number;
  shoulder_cm: number;
  chest_cm: number;
  waist_cm: number;
  hip_cm: number;
  arm_ratio: number;
  leg_ratio: number;
  torso_ratio: number;
  body_shape: BodyShape;
}
export type NumericBodyKey = Exclude<keyof BodyParams, "body_shape">;

export interface FaceParams {
  face_shape: FaceShape;
  face_width: number;
  face_length: number;
  forehead: number;
  jaw: number;
  chin: number;
  eye_shape: EyeShape;
  eye_size: number;
  eye_spacing: number;
  eyebrow_shape: BrowShape;
  nose_shape: NoseShape;
  nose_width: number;
  lip_shape: LipShape;
  lip_size: number;
}
export type NumericFaceKey =
  | "face_width"
  | "face_length"
  | "forehead"
  | "jaw"
  | "chin"
  | "eye_size"
  | "eye_spacing"
  | "nose_width"
  | "lip_size";
export type EnumFaceKey = "eye_shape" | "eyebrow_shape" | "nose_shape" | "lip_shape";

export interface AppearanceParams {
  skin_tone: string;
  hair_style: HairStyle;
  hair_length: number;
  hair_color: string;
  facial_hair: FacialHair;
}

export interface AvatarParams {
  schema_version: 2;
  body: BodyParams;
  face: FaceParams;
  appearance: AppearanceParams;
}

export const DEFAULT_PARAMS: AvatarParams = {
  schema_version: 2,
  body: {
    height_cm: 172,
    weight_kg: 68,
    shoulder_cm: 44,
    chest_cm: 94,
    waist_cm: 80,
    hip_cm: 96,
    arm_ratio: 0.5,
    leg_ratio: 0.5,
    torso_ratio: 0.5,
    body_shape: "custom",
  },
  face: {
    face_shape: "custom",
    face_width: 0.5,
    face_length: 0.5,
    forehead: 0.5,
    jaw: 0.5,
    chin: 0.5,
    eye_shape: "round",
    eye_size: 0.5,
    eye_spacing: 0.5,
    eyebrow_shape: "straight",
    nose_shape: "straight",
    nose_width: 0.5,
    lip_shape: "balanced",
    lip_size: 0.5,
  },
  appearance: {
    skin_tone: "#C68642",
    hair_style: "short",
    hair_length: 0.5,
    hair_color: "#2B1B12",
    facial_hair: "none",
  },
};

export const BODY_LIMITS: Record<
  NumericBodyKey,
  { min: number; max: number; step: number; label: string; unit: string }
> = {
  height_cm: { min: 140, max: 210, step: 1, label: "Height", unit: "cm" },
  weight_kg: { min: 35, max: 160, step: 1, label: "Weight", unit: "kg" },
  shoulder_cm: { min: 34, max: 60, step: 1, label: "Shoulder width", unit: "cm" },
  chest_cm: { min: 70, max: 140, step: 1, label: "Chest", unit: "cm" },
  waist_cm: { min: 55, max: 130, step: 1, label: "Waist", unit: "cm" },
  hip_cm: { min: 70, max: 145, step: 1, label: "Hips", unit: "cm" },
  arm_ratio: { min: 0, max: 1, step: 0.01, label: "Arm length", unit: "" },
  leg_ratio: { min: 0, max: 1, step: 0.01, label: "Leg length", unit: "" },
  torso_ratio: { min: 0, max: 1, step: 0.01, label: "Torso length", unit: "" },
};

export const FACE_LIMITS: Record<
  NumericFaceKey,
  { min: number; max: number; step: number; label: string }
> = {
  face_width: { min: 0, max: 1, step: 0.01, label: "Face width" },
  face_length: { min: 0, max: 1, step: 0.01, label: "Face length" },
  forehead: { min: 0, max: 1, step: 0.01, label: "Forehead size" },
  jaw: { min: 0, max: 1, step: 0.01, label: "Jawline width" },
  chin: { min: 0, max: 1, step: 0.01, label: "Chin length" },
  eye_size: { min: 0, max: 1, step: 0.01, label: "Eye size" },
  eye_spacing: { min: 0, max: 1, step: 0.01, label: "Eye spacing" },
  nose_width: { min: 0, max: 1, step: 0.01, label: "Nose width" },
  lip_size: { min: 0, max: 1, step: 0.01, label: "Lip size" },
};

export const HAIR_LENGTH_LIMIT = { min: 0, max: 1, step: 0.01, label: "Hair length" };

export function clamp(v: number, min: number, max: number): number {
  return Math.min(max, Math.max(min, v));
}

export function clampBody(b: BodyParams): BodyParams {
  const out: BodyParams = { ...b };
  for (const k of Object.keys(BODY_LIMITS) as NumericBodyKey[]) {
    out[k] = clamp(b[k], BODY_LIMITS[k].min, BODY_LIMITS[k].max);
  }
  return out;
}

// BMI = weight (kg) / height (m)^2. Display only, never used alone for styling.
export function calcBmi(weightKg: number, heightCm: number): number {
  const h = heightCm / 100;
  return weightKg / (h * h);
}

// ---------- reading saved or untrusted avatar data (also upgrades version 1) ----------

function isRecord(v: unknown): v is Record<string, unknown> {
  return typeof v === "object" && v !== null && !Array.isArray(v);
}

function num(v: unknown, fallback: number, min: number, max: number): number {
  return typeof v === "number" && Number.isFinite(v) ? clamp(v, min, max) : fallback;
}

function oneOf<T extends string>(v: unknown, allowed: readonly T[], fallback: T): T {
  return typeof v === "string" && (allowed as readonly string[]).includes(v) ? (v as T) : fallback;
}

const HEX = /^#[0-9a-fA-F]{6}$/;
function hex(v: unknown, fallback: string): string {
  return typeof v === "string" && HEX.test(v) ? v : fallback;
}

export function migrateParams(input: unknown): AvatarParams {
  const d: AvatarParams = JSON.parse(JSON.stringify(DEFAULT_PARAMS));
  if (!isRecord(input)) return d;
  const b = isRecord(input.body) ? input.body : {};
  const f = isRecord(input.face) ? input.face : {};
  const a = isRecord(input.appearance) ? input.appearance : {};

  const body: BodyParams = { ...d.body };
  for (const k of Object.keys(BODY_LIMITS) as NumericBodyKey[]) {
    body[k] = num(b[k], d.body[k], BODY_LIMITS[k].min, BODY_LIMITS[k].max);
  }
  body.body_shape = oneOf(b.body_shape, BODY_SHAPES, d.body.body_shape);

  const face: FaceParams = {
    face_shape: oneOf(f.face_shape, FACE_SHAPES, d.face.face_shape),
    face_width: num(f.face_width, d.face.face_width, 0, 1),
    face_length: num(f.face_length, d.face.face_length, 0, 1),
    forehead: num(f.forehead, d.face.forehead, 0, 1),
    jaw: num(f.jaw, d.face.jaw, 0, 1),
    chin: num(f.chin, d.face.chin, 0, 1),
    eye_shape: oneOf(f.eye_shape, EYE_SHAPES, d.face.eye_shape),
    eye_size: num(f.eye_size, d.face.eye_size, 0, 1),
    eye_spacing: num(f.eye_spacing, d.face.eye_spacing, 0, 1),
    eyebrow_shape: oneOf(f.eyebrow_shape, BROW_SHAPES, d.face.eyebrow_shape),
    nose_shape: oneOf(f.nose_shape, NOSE_SHAPES, d.face.nose_shape),
    nose_width: num(f.nose_width, d.face.nose_width, 0, 1),
    lip_shape: oneOf(f.lip_shape, LIP_SHAPES, d.face.lip_shape),
    lip_size: num(f.lip_size, d.face.lip_size, 0, 1),
  };

  const appearance: AppearanceParams = {
    skin_tone: hex(a.skin_tone, d.appearance.skin_tone),
    hair_style: oneOf(a.hair_style, HAIR_STYLES, d.appearance.hair_style),
    hair_length: num(a.hair_length, d.appearance.hair_length, 0, 1),
    hair_color: hex(a.hair_color, d.appearance.hair_color),
    facial_hair: oneOf(a.facial_hair, FACIAL_HAIR_STYLES, d.appearance.facial_hair),
  };

  return { schema_version: 2, body, face, appearance };
}