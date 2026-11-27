import { describe, it, expect } from "vitest";
import { calcBmi, clampBody, DEFAULT_PARAMS } from "./params";
import {
  computeLayout,
  createBodyGeometry,
  updateBodyGeometry,
  RINGS,
  SEGMENTS,
} from "./bodyGeometry";

describe("params", () => {
  it("calculates BMI", () => {
    expect(calcBmi(70, 175)).toBeCloseTo(22.86, 1);
  });
  it("clamps out-of-range values", () => {
    const b = clampBody({ ...DEFAULT_PARAMS.body, waist_cm: 500, height_cm: 10 });
    expect(b.waist_cm).toBe(130);
    expect(b.height_cm).toBe(140);
  });
});

describe("body geometry", () => {
  it("wider waist gives wider waist ring", () => {
    const a = computeLayout({ ...DEFAULT_PARAMS.body, waist_cm: 70 });
    const b = computeLayout({ ...DEFAULT_PARAMS.body, waist_cm: 100 });
    expect(b.keys[2].a).toBeGreaterThan(a.keys[2].a);
  });
  it("updates vertices in place without changing vertex count", () => {
    const g = createBodyGeometry();
    updateBodyGeometry(g, DEFAULT_PARAMS.body);
    const count = g.getAttribute("position").count;
    updateBodyGeometry(g, { ...DEFAULT_PARAMS.body, hip_cm: 120 });
    expect(g.getAttribute("position").count).toBe(count);
    expect(count).toBe(RINGS * (SEGMENTS + 1));
  });
  it("produces no NaN values", () => {
    const g = createBodyGeometry();
    updateBodyGeometry(g, DEFAULT_PARAMS.body);
    const arr = g.getAttribute("position").array as Float32Array;
    expect(Array.from(arr).every(Number.isFinite)).toBe(true);
  });
});