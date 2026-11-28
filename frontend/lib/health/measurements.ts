import type { MeasurementsInput } from "../api/account";

export const HEIGHT_RANGE = { min: 100, max: 250 };
export const WEIGHT_RANGE = { min: 20, max: 300 };

export const BMI_NOTE =
  "BMI is a general screening number. It does not describe your body shape, and we never use it " +
  "on its own for style advice.";

// BMI = weight (kg) / height (m)^2, one decimal. Same formula as the backend.
export function calculateBmi(weightKg: number, heightCm: number): number | null {
  if (!(weightKg > 0) || !(heightCm > 0)) return null;
  const metres = heightCm / 100;
  return Math.round((weightKg / (metres * metres)) * 10) / 10;
}

export interface MeasurementFormValues {
  height: string;
  weight: string;
}

export type MeasurementErrors = Partial<Record<keyof MeasurementFormValues, string>>;

export type MeasurementParse =
  | { ok: true; value: MeasurementsInput }
  | { ok: false; errors: MeasurementErrors };

function toNumber(text: string): number {
  const cleaned = text.trim().replace(",", ".");
  if (cleaned === "") return Number.NaN;
  return Number(cleaned);
}

const round1 = (n: number) => Math.round(n * 10) / 10;

export function parseMeasurements(values: MeasurementFormValues): MeasurementParse {
  const errors: MeasurementErrors = {};
  const height = toNumber(values.height);
  const weight = toNumber(values.weight);

  if (!Number.isFinite(height) || height < HEIGHT_RANGE.min || height > HEIGHT_RANGE.max) {
    errors.height = `Height must be between ${HEIGHT_RANGE.min} and ${HEIGHT_RANGE.max} cm.`;
  }
  if (!Number.isFinite(weight) || weight < WEIGHT_RANGE.min || weight > WEIGHT_RANGE.max) {
    errors.weight = `Weight must be between ${WEIGHT_RANGE.min} and ${WEIGHT_RANGE.max} kg.`;
  }
  if (Object.keys(errors).length > 0) return { ok: false, errors };
  return { ok: true, value: { height_cm: round1(height), weight_kg: round1(weight) } };
}