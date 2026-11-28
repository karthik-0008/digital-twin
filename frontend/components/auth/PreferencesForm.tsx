"use client";

import { type FormEvent, useState } from "react";
import type { Preferences, PreferencesInput } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import {
  CATEGORY_OPTIONS,
  CURRENCY_OPTIONS,
  type PreferencesErrors,
  STYLE_OPTIONS,
  parsePreferences,
} from "@/lib/preferences/options";
import {
  buttonClass,
  errorClass,
  inputClass,
  labelClass,
  secondaryButtonClass,
} from "./styles";

interface Props {
  initial?: Preferences | null;
  submitLabel: string;
  onSubmit: (value: PreferencesInput) => Promise<void>;
  onSkip?: () => void;
  onCancel?: () => void;
}

function toggle(list: string[], value: string): string[] {
  return list.includes(value) ? list.filter((v) => v !== value) : [...list, value];
}

function Chips({
  options,
  selected,
  onToggle,
}: {
  options: { value: string; label: string }[];
  selected: string[];
  onToggle: (value: string) => void;
}) {
  return (
    <div className="flex flex-wrap gap-2">
      {options.map((o) => {
        const on = selected.includes(o.value);
        return (
          <button
            key={o.value}
            type="button"
            aria-pressed={on}
            onClick={() => onToggle(o.value)}
            className={`rounded-full border px-3 py-1 text-xs ${
              on ? "border-white bg-white text-black" : "border-white/20 text-white/80"
            }`}
          >
            {o.label}
          </button>
        );
      })}
    </div>
  );
}

export default function PreferencesForm({ initial, submitLabel, onSubmit, onSkip, onCancel }: Props) {
  const [styles, setStyles] = useState<string[]>(initial?.clothing_styles ?? []);
  const [categories, setCategories] = useState<string[]>(initial?.categories ?? []);
  const [budgetMin, setBudgetMin] = useState(initial?.budget_min != null ? String(initial.budget_min) : "");
  const [budgetMax, setBudgetMax] = useState(initial?.budget_max != null ? String(initial.budget_max) : "");
  const [currency, setCurrency] = useState(initial?.currency ?? "INR");
  const [errors, setErrors] = useState<PreferencesErrors>({});
  const [formError, setFormError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setFormError(null);
    const result = parsePreferences({ styles, categories, budgetMin, budgetMax, currency });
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
    <form onSubmit={handleSubmit} className="space-y-5" noValidate>
      {formError && <div className={errorClass}>{formError}</div>}

      <div>
        <div className={labelClass}>Styles you like</div>
        <Chips options={STYLE_OPTIONS} selected={styles} onToggle={(v) => setStyles(toggle(styles, v))} />
      </div>

      <div>
        <div className={labelClass}>Clothing you shop for</div>
        <Chips options={CATEGORY_OPTIONS} selected={categories} onToggle={(v) => setCategories(toggle(categories, v))} />
      </div>

      <div>
        <div className={labelClass}>Shopping budget per item (optional)</div>
        <div className="flex gap-2">
          <select aria-label="Currency" className={`${inputClass} w-24`} value={currency} onChange={(e) => setCurrency(e.target.value)}>
            {CURRENCY_OPTIONS.map((c) => (
              <option key={c} value={c}>{c}</option>
            ))}
          </select>
          <input aria-label="Minimum budget" placeholder="Min" inputMode="numeric" className={inputClass} value={budgetMin} onChange={(e) => setBudgetMin(e.target.value)} />
          <input aria-label="Maximum budget" placeholder="Max" inputMode="numeric" className={inputClass} value={budgetMax} onChange={(e) => setBudgetMax(e.target.value)} />
        </div>
        {errors.budgetMin && <p className="mt-1 text-xs text-red-300">{errors.budgetMin}</p>}
        {errors.budgetMax && <p className="mt-1 text-xs text-red-300">{errors.budgetMax}</p>}
        {errors.currency && <p className="mt-1 text-xs text-red-300">{errors.currency}</p>}
      </div>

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