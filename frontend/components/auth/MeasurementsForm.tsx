"use client";

import { type FormEvent, useState } from "react";
import type { Measurements, MeasurementsInput } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import {
  BMI_NOTE,
  type MeasurementErrors,
  calculateBmi,
  parseMeasurements,
} from "@/lib/health/measurements";
import {
  buttonClass,
  errorClass,
  inputClass,
  labelClass,
  secondaryButtonClass,
} from "./styles";

interface Props {
  initial?: Measurements | null;
  submitLabel: string;
  onSubmit: (value: MeasurementsInput) => Promise<void>;
  onSkip?: () => void;
  onCancel?: () => void;
}

export default function MeasurementsForm({ initial, submitLabel, onSubmit, onSkip, onCancel }: Props) {
  const [height, setHeight] = useState(initial?.height_cm != null ? String(initial.height_cm) : "");
  const [weight, setWeight] = useState(initial?.weight_kg != null ? String(initial.weight_kg) : "");
  const [errors, setErrors] = useState<MeasurementErrors>({});
  const [formError, setFormError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  const parsed = parseMeasurements({ height, weight });
  const bmi = parsed.ok ? calculateBmi(parsed.value.weight_kg, parsed.value.height_cm) : null;

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setFormError(null);
    const result = parseMeasurements({ height, weight });
    if (!result.ok) {
      setErrors(result.errors);
      return;
    }
    setErrors({});
    setBusy(true);
    try {
      await onSubmit(result.value);
    } catch (err) {
      setFormError(errorMessage(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <form onSubmit={handleSubmit} className="space-y-4" noValidate>
      {formError && <div className={errorClass}>{formError}</div>}

      <div>
        <label className={labelClass} htmlFor="height">Height (cm)</label>
        <input id="height" inputMode="decimal" className={inputClass} value={height} onChange={(e) => setHeight(e.target.value)} />
        {errors.height && <p className="mt-1 text-xs text-red-300">{errors.height}</p>}
      </div>

      <div>
        <label className={labelClass} htmlFor="weight">Weight (kg)</label>
        <input id="weight" inputMode="decimal" className={inputClass} value={weight} onChange={(e) => setWeight(e.target.value)} />
        {errors.weight && <p className="mt-1 text-xs text-red-300">{errors.weight}</p>}
      </div>

      {bmi !== null && (
        <div className="rounded-md bg-white/5 p-3 text-sm">
          BMI: <b>{bmi.toFixed(1)}</b>
          <p className="mt-1 text-xs text-white/50">{BMI_NOTE}</p>
        </div>
      )}

      <button type="submit" className={buttonClass} disabled={busy}>
        {busy ? "Saving..." : submitLabel}
      </button>
      {onSkip && (
        <button type="button" className={secondaryButtonClass} onClick={onSkip} disabled={busy}>
          Skip for now
        </button>
      )}
      {onCancel && (
        <button type="button" className={secondaryButtonClass} onClick={onCancel} disabled={busy}>
          Cancel
        </button>
      )}
    </form>
  );
}