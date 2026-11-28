import { describe, expect, it } from "vitest";
import { calculateBmi, parseMeasurements } from "./measurements";

describe("calculateBmi", () => {
  it("matches the backend for known values", () => {
    expect(calculateBmi(68, 172)).toBe(23.0);
    expect(calculateBmi(70, 175)).toBe(22.9);
    expect(calculateBmi(100, 180)).toBe(30.9);
  });

  it("returns null for missing or zero values", () => {
    expect(calculateBmi(0, 170)).toBeNull();
    expect(calculateBmi(70, 0)).toBeNull();
    expect(calculateBmi(Number.NaN, 170)).toBeNull();
  });
});

describe("parseMeasurements", () => {
  it("parses valid values and rounds to one decimal", () => {
    expect(parseMeasurements({ height: "172.46", weight: "68" })).toEqual({
      ok: true,
      value: { height_cm: 172.5, weight_kg: 68 },
    });
  });

  it("accepts a comma as the decimal mark", () => {
    const r = parseMeasurements({ height: "172,5", weight: "68,2" });
    expect(r.ok && r.value).toEqual({ height_cm: 172.5, weight_kg: 68.2 });
  });

  it("rejects empty, text and out-of-range values", () => {
    for (const values of [
      { height: "", weight: "68" },
      { height: "tall", weight: "68" },
      { height: "99", weight: "68" },
      { height: "251", weight: "68" },
      { height: "172", weight: "19" },
      { height: "172", weight: "301" },
    ]) {
      expect(parseMeasurements(values).ok).toBe(false);
    }
  });

  it("reports which field is wrong", () => {
    const r = parseMeasurements({ height: "172", weight: "5" });
    expect(r.ok).toBe(false);
    if (!r.ok) expect(Object.keys(r.errors)).toEqual(["weight"]);
  });
});