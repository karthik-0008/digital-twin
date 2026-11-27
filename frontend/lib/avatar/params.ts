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
}

export interface AvatarParams {
  schema_version: 1;
  body: BodyParams;
  appearance: { skin_tone: string };
}

export const DEFAULT_PARAMS: AvatarParams = {
  schema_version: 1,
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
  },
  appearance: { skin_tone: "#C68642" },
};

export const BODY_LIMITS: Record<
  keyof BodyParams,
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

export function clamp(v: number, min: number, max: number) {
  return Math.min(max, Math.max(min, v));
}

export function clampBody(b: BodyParams): BodyParams {
  const out = { ...b };
  (Object.keys(BODY_LIMITS) as (keyof BodyParams)[]).forEach((k) => {
    out[k] = clamp(b[k], BODY_LIMITS[k].min, BODY_LIMITS[k].max);
  });
  return out;
}

// BMI = weight (kg) / height (m)^2. Display only, never used alone for styling.
export function calcBmi(weightKg: number, heightCm: number): number {
  const h = heightCm / 100;
  return weightKg / (h * h);
}