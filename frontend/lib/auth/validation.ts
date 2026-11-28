import type { Gender, ProfileInput } from "../api/account";

export const MIN_AGE = 18;
export const MAX_AGE = 120;

export const GENDER_OPTIONS: { value: Gender; label: string }[] = [
  { value: "female", label: "Female" },
  { value: "male", label: "Male" },
  { value: "other", label: "Other" },
  { value: "prefer_not_to_say", label: "Prefer not to say" },
];

export function validateEmail(email: string): boolean {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim());
}

export function validatePassword(password: string): string | null {
  if (password.length < 8) return "Password must be at least 8 characters.";
  return null;
}

export interface ProfileFormValues {
  name: string;
  age: string;
  gender: string;
  country: string;
}

export type ProfileErrors = Partial<Record<keyof ProfileFormValues, string>>;

export type ParseResult =
  | { ok: true; value: ProfileInput }
  | { ok: false; errors: ProfileErrors };

export function parseProfile(values: ProfileFormValues): ParseResult {
  const errors: ProfileErrors = {};

  const name = values.name.trim();
  if (name.length < 1 || name.length > 80) errors.name = "Enter your name (1-80 characters).";

  const ageText = values.age.trim();
  const age = Number(ageText);
  if (ageText === "" || !Number.isInteger(age) || age < MIN_AGE || age > MAX_AGE) {
    errors.age = `Age must be a whole number from ${MIN_AGE} to ${MAX_AGE}.`;
  }

  const country = values.country.trim();
  if (country.length < 2 || country.length > 60) {
    errors.country = "Enter your country (2-60 characters).";
  }

  let gender: Gender | null = null;
  if (values.gender !== "") {
    const match = GENDER_OPTIONS.find((o) => o.value === values.gender);
    if (!match) errors.gender = "Choose a valid option.";
    else gender = match.value;
  }

  if (Object.keys(errors).length > 0) return { ok: false, errors };
  return { ok: true, value: { name, age, gender, country } };
}