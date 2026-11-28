import { describe, expect, it } from "vitest";
import { parsePreferences } from "./options";

const base = {
  styles: ["formal", "casual"],
  categories: ["jeans"],
  budgetMin: "500",
  budgetMax: "3000",
  currency: "INR",
};

describe("parsePreferences", () => {
  it("parses valid values", () => {
    const r = parsePreferences(base);
    expect(r.ok).toBe(true);
    if (r.ok) {
      expect(r.value.clothing_styles).toEqual(["casual", "formal"]);
      expect(r.value.categories).toEqual(["jeans"]);
      expect(r.value.budget_min).toBe(500);
      expect(r.value.budget_max).toBe(3000);
    }
  });

  it("treats empty budget fields as not set", () => {
    const r = parsePreferences({ ...base, budgetMin: "", budgetMax: "" });
    expect(r.ok && r.value.budget_min).toBeNull();
    expect(r.ok && r.value.budget_max).toBeNull();
  });

  it("rejects negative, decimal or text budgets", () => {
    for (const v of ["-1", "10.5", "abc"]) {
      expect(parsePreferences({ ...base, budgetMin: v }).ok).toBe(false);
    }
  });

  it("rejects a maximum below the minimum but allows equal values", () => {
    expect(parsePreferences({ ...base, budgetMin: "5000", budgetMax: "1000" }).ok).toBe(false);
    expect(parsePreferences({ ...base, budgetMin: "1000", budgetMax: "1000" }).ok).toBe(true);
  });

  it("rejects an unknown currency and drops unknown styles", () => {
    expect(parsePreferences({ ...base, currency: "XYZ" }).ok).toBe(false);
    const r = parsePreferences({ ...base, styles: ["casual", "pirate"] });
    expect(r.ok && r.value.clothing_styles).toEqual(["casual"]);
  });
});