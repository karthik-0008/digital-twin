"use client";

import { type FormEvent, useState } from "react";
import type { Profile, ProfileInput } from "@/lib/api/account";
import { errorMessage } from "@/lib/api/errors";
import { GENDER_OPTIONS, type ProfileErrors, parseProfile } from "@/lib/auth/validation";
import {
  buttonClass,
  errorClass,
  inputClass,
  labelClass,
  secondaryButtonClass,
} from "./styles";

interface Props {
  initial?: Profile | null;
  needsConsent: boolean;
  submitLabel: string;
  onSubmit: (value: ProfileInput, consentGiven: boolean) => Promise<void>;
  onCancel?: () => void;
}

export default function ProfileForm({ initial, needsConsent, submitLabel, onSubmit, onCancel }: Props) {
  const [name, setName] = useState(initial?.name ?? "");
  const [age, setAge] = useState(initial ? String(initial.age) : "");
  const [gender, setGender] = useState(initial?.gender ?? "");
  const [country, setCountry] = useState(initial?.country ?? "");
  const [consent, setConsent] = useState(false);
  const [errors, setErrors] = useState<ProfileErrors>({});
  const [formError, setFormError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setFormError(null);
    const parsed = parseProfile({ name, age, gender, country });
    if (!parsed.ok) {
      setErrors(parsed.errors);
      return;
    }
    setErrors({});
    if (needsConsent && !consent) {
      setFormError("Please tick the consent box to continue.");
      return;
    }
    setBusy(true);
    try {
      await onSubmit(parsed.value, consent);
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
        <label className={labelClass} htmlFor="name">Name</label>
        <input id="name" className={inputClass} value={name} onChange={(e) => setName(e.target.value)} />
        {errors.name && <p className="mt-1 text-xs text-red-300">{errors.name}</p>}
      </div>

      <div>
        <label className={labelClass} htmlFor="age">Age</label>
        <input id="age" inputMode="numeric" className={inputClass} value={age} onChange={(e) => setAge(e.target.value)} />
        {errors.age && <p className="mt-1 text-xs text-red-300">{errors.age}</p>}
      </div>

      <div>
        <label className={labelClass} htmlFor="gender">Gender (optional)</label>
        <select id="gender" className={inputClass} value={gender} onChange={(e) => setGender(e.target.value)}>
          <option value="">Not specified</option>
          {GENDER_OPTIONS.map((o) => (
            <option key={o.value} value={o.value}>{o.label}</option>
          ))}
        </select>
        {errors.gender && <p className="mt-1 text-xs text-red-300">{errors.gender}</p>}
      </div>

      <div>
        <label className={labelClass} htmlFor="country">Country</label>
        <input id="country" className={inputClass} value={country} onChange={(e) => setCountry(e.target.value)} />
        {errors.country && <p className="mt-1 text-xs text-red-300">{errors.country}</p>}
      </div>

      {needsConsent && (
        <label className="flex items-start gap-2 text-sm text-white/80">
          <input type="checkbox" className="mt-1" checked={consent} onChange={(e) => setConsent(e.target.checked)} />
          <span>
            I agree that my profile details are stored and processed to personalise my styling
            experience. I can delete my account and data at any time in Settings.
          </span>
        </label>
      )}

      <button type="submit" className={buttonClass} disabled={busy}>
        {busy ? "Saving..." : submitLabel}
      </button>
      {onCancel && (
        <button type="button" className={secondaryButtonClass} onClick={onCancel} disabled={busy}>
          Cancel
        </button>
      )}
    </form>
  );
}