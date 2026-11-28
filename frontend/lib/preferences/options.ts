import type { PreferencesInput } from "../api/account";

export const STYLE_OPTIONS = [
  { value: "casual", label: "Casual" },
  { value: "smart_casual", label: "Smart casual" },
  { value: "formal", label: "Formal" },
  { value: "streetwear", label: "Streetwear" },
  { value: "ethnic", label: "Ethnic" },
  { value: "sporty", label: "Sporty" },
  { value: "minimalist", label: "Minimalist" },
  { value: "party", label: "Party" },
];

export const CATEGORY_OPTIONS = [
  { value: "shirts", label: "Shirts" },
  { value: "t_shirts", label: "T-shirts" },
  { value: "trousers", label: "Trousers" },
  { value: "jeans", label: "Jeans" },
  { value: "jackets", label: "Jackets" },
  { value: "dresses", label: "Dresses" },
  { value: "ethnic_wear", label: "Ethnic wear" },
  { value: "western_wear", label: "Western wear" },
  { value: "footwear", label: "Footwear" },
  { value: "accessories", label: "Accessories" },
];

export const CURRENCY_OPTIONS = ["INR", "USD", "EUR", "GBP"];

export const MAX_BUDGET = 10_000_000;

export function labelFor(options: { value: string; label: string }[], value: string): string {
  return options.find((o) => o.value === value)?.label ?? value;
}

export interface PreferencesFormValues {
  styles: string[];
  categories: string[];
  budgetMin: string;
  budgetMax: string;
  currency: string;
}

export type PreferencesErrors = Partial<Record<"budgetMin" | "budgetMax" | "currency", string>>;

export type PreferencesParse =
  | { ok: true; value: PreferencesInput }
  | { ok: false; errors: PreferencesErrors };

function parseBudget(text: string): number | null | "invalid" {
  const trimmed = text.trim();
  if (trimmed === "") return null;
  const n = Number(trimmed);
  if (!Number.isInteger(n) || n < 0 || n > MAX_BUDGET) return "invalid";
  return n;
}

export function parsePreferences(values: PreferencesFormValues): PreferencesParse {
  const errors: PreferencesErrors = {};
  const min = parseBudget(values.budgetMin);
  const max = parseBudget(values.budgetMax);

  if (min === "invalid") errors.budgetMin = "Enter a whole number, 0 or more.";
  if (max === "invalid") errors.budgetMax = "Enter a whole number, 0 or more.";
  if (typeof min === "number" && typeof max === "number" && max < min) {
    errors.budgetMax = "Maximum must be at least the minimum.";
  }
  if (!CURRENCY_OPTIONS.includes(values.currency)) errors.currency = "Choose a currency.";

  if (Object.keys(errors).length > 0) return { ok: false, errors };

  const known = (options: { value: string }[], picked: string[]) =>
    options.map((o) => o.value).filter((v) => picked.includes(v));

  return {
    ok: true,
    value: {
      clothing_styles: known(STYLE_OPTIONS, values.styles),
      categories: known(CATEGORY_OPTIONS, values.categories),
      budget_min: min as number | null,
      budget_max: max as number | null,
      currency: values.currency,
    },
  };
}