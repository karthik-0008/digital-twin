import {
  BODY_LIMITS,
  type BodyParams,
  type BodyShape,
  type FaceParams,
  type FaceShape,
  calcBmi,
  clamp,
} from "./params";

type NamedBodyShape = Exclude<BodyShape, "custom">;
type NamedFaceShape = Exclude<FaceShape, "custom">;

// Typical measurements at BMI 22; presets scale these.
const BASE = { shoulder: 42, chest: 92, waist: 78, hip: 94 };

const BODY_SHAPE_FACTORS: Record<
  NamedBodyShape,
  { shoulder: number; chest: number; waist: number; hip: number }
> = {
  rectangle: { shoulder: 1.0, chest: 1.0, waist: 0.97, hip: 1.0 },
  hourglass: { shoulder: 0.98, chest: 1.04, waist: 0.8, hip: 1.06 },
  pear: { shoulder: 0.92, chest: 0.94, waist: 0.85, hip: 1.14 },
  apple: { shoulder: 1.0, chest: 1.04, waist: 1.06, hip: 0.98 },
  inverted_triangle: { shoulder: 1.12, chest: 1.12, waist: 0.88, hip: 0.92 },
  athletic: { shoulder: 1.1, chest: 1.08, waist: 0.84, hip: 0.98 },
};

export function sizeFactor(weightKg: number, heightCm: number): number {
  const bmi = calcBmi(weightKg, heightCm);
  if (!Number.isFinite(bmi) || bmi <= 0) return 1;
  return clamp(Math.sqrt(bmi / 22), 0.85, 1.35);
}

export type BodyShapeValues = Pick<BodyParams, "shoulder_cm" | "chest_cm" | "waist_cm" | "hip_cm">;

// Circumferences for a named body shape, sized from the person's weight and height.
// BMI is only used to scale overall size; the shape comes from the preset ratios.
export function applyBodyShape(
  shape: NamedBodyShape,
  weightKg: number,
  heightCm: number,
): BodyShapeValues {
  const s = sizeFactor(weightKg, heightCm);
  const f = BODY_SHAPE_FACTORS[shape];
  const fit = (value: number, key: "shoulder_cm" | "chest_cm" | "waist_cm" | "hip_cm") =>
    Math.round(clamp(value, BODY_LIMITS[key].min, BODY_LIMITS[key].max));
  return {
    shoulder_cm: fit(BASE.shoulder * s * f.shoulder, "shoulder_cm"),
    chest_cm: fit(BASE.chest * s * f.chest, "chest_cm"),
    waist_cm: fit(BASE.waist * s * f.waist, "waist_cm"),
    hip_cm: fit(BASE.hip * s * f.hip, "hip_cm"),
  };
}

export type FaceShapeValues = Pick<
  FaceParams,
  "face_width" | "face_length" | "jaw" | "chin" | "forehead"
>;

export const FACE_SHAPE_PRESETS: Record<NamedFaceShape, FaceShapeValues> = {
  oval: { face_width: 0.5, face_length: 0.55, jaw: 0.45, chin: 0.5, forehead: 0.5 },
  round: { face_width: 0.7, face_length: 0.4, jaw: 0.35, chin: 0.35, forehead: 0.5 },
  square: { face_width: 0.65, face_length: 0.45, jaw: 0.85, chin: 0.55, forehead: 0.55 },
  heart: { face_width: 0.55, face_length: 0.55, jaw: 0.2, chin: 0.7, forehead: 0.7 },
  long: { face_width: 0.35, face_length: 0.8, jaw: 0.5, chin: 0.6, forehead: 0.55 },
};

export function applyFaceShape(shape: NamedFaceShape): FaceShapeValues {
  return { ...FACE_SHAPE_PRESETS[shape] };
}