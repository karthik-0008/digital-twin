import { apiFetch } from "./client";

export type Gender = "female" | "male" | "other" | "prefer_not_to_say";

export interface Profile {
  user_id: string;
  name: string;
  age: number;
  gender: string | null;
  country: string;
}

export interface ProfileInput {
  name: string;
  age: number;
  gender: Gender | null;
  country: string;
}

export interface Measurements {
  height_cm: number | null;
  weight_kg: number | null;
  bmi: number | null;
}

export interface MeasurementsInput {
  height_cm: number;
  weight_kg: number;
}

export interface Preferences {
  clothing_styles: string[];
  categories: string[];
  budget_min: number | null;
  budget_max: number | null;
  currency: string;
}

export type PreferencesInput = Preferences;

export interface Me {
  id: string;
  email: string | null;
  profile: Profile | null;
  data_processing_consent: boolean;
  measurements: Measurements;
  preferences: Preferences | null;
}

export const CONSENT_VERSION = "1.0";

const authHeaders = (token: string) => ({ Authorization: `Bearer ${token}` });

export const getMe = (token: string) => apiFetch<Me>("/me", { headers: authHeaders(token) });

export const saveProfile = (token: string, body: ProfileInput) =>
  apiFetch<Profile>("/profile", {
    method: "PUT",
    headers: authHeaders(token),
    body: JSON.stringify(body),
  });

export const saveMeasurements = (token: string, body: MeasurementsInput) =>
  apiFetch<Measurements>("/measurements", {
    method: "PUT",
    headers: authHeaders(token),
    body: JSON.stringify(body),
  });

export const savePreferences = (token: string, body: PreferencesInput) =>
  apiFetch<Preferences>("/preferences", {
    method: "PUT",
    headers: authHeaders(token),
    body: JSON.stringify(body),
  });

export const recordConsent = (token: string, granted: boolean) =>
  apiFetch<unknown>("/consents", {
    method: "POST",
    headers: authHeaders(token),
    body: JSON.stringify({ type: "data_processing", version: CONSENT_VERSION, granted }),
  });

export const deleteAccount = (token: string) =>
  apiFetch<{ status: string }>("/me", { method: "DELETE", headers: authHeaders(token) });