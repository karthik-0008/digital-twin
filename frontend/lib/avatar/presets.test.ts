import { describe, expect, it } from "vitest";
import { BODY_LIMITS, BODY_SHAPES, type BodyShape } from "./params";
import { FACE_SHAPE_PRESETS, applyBodyShape, applyFaceShape, sizeFactor } from "./presets";

const NAMED = BODY_SHAPES.filter((s): s is Exclude<BodyShape, "custom"> => s !== "custom");

describe("applyBodyShape", () => {
  it("always stays inside the slider limits, even for extreme weight and height", () => {
    for (const shape of NAMED) {
      for (const [w, h] of [
        [35, 210],
        [160, 140],
        [68, 172],
        [0, 0],
        [Number.NaN, 170],
      ]) {
        const v = applyBodyShape(shape, w, h);
        for (const key of ["shoulder_cm", "chest_cm", "waist_cm", "hip_cm"] as const) {
          expect(v[key]).toBeGreaterThanOrEqual(BODY_LIMITS[key].min);
          expect(v[key]).toBeLessThanOrEqual(BODY_LIMITS[key].max);
          expect(Number.isInteger(v[key])).toBe(true);
        }
      }
    }
  });

  it("gives an hourglass a waist well below chest and hips", () => {
    const v = applyBodyShape("hourglass", 68, 172);
    expect(v.waist_cm).toBeLessThan(v.chest_cm - 10);
    expect(v.waist_cm).toBeLessThan(v.hip_cm - 10);
  });

  it("gives a pear hips wider than the chest", () => {
    const v = applyBodyShape("pear", 68, 172);
    expect(v.hip_cm).toBeGreaterThan(v.chest_cm + 8);
  });

  it("gives an inverted triangle broader shoulders than a pear", () => {
    const a = applyBodyShape("inverted_triangle", 68, 172);
    const b = applyBodyShape("pear", 68, 172);
    expect(a.shoulder_cm).toBeGreaterThan(b.shoulder_cm);
    expect(a.chest_cm).toBeGreaterThan(a.hip_cm);
  });

  it("gives an apple a waist close to or above the hips", () => {
    const v = applyBodyShape("apple", 68, 172);
    expect(v.waist_cm).toBeGreaterThanOrEqual(v.hip_cm - 14);
  });

  it("makes a heavier person larger overall, with the same proportions", () => {
    const light = applyBodyShape("rectangle", 55, 172);
    const heavy = applyBodyShape("rectangle", 95, 172);
    expect(heavy.chest_cm).toBeGreaterThan(light.chest_cm);
    expect(heavy.waist_cm).toBeGreaterThan(light.waist_cm);
    expect(heavy.hip_cm).toBeGreaterThan(light.hip_cm);
  });
});

describe("sizeFactor", () => {
  it("is 1 for invalid input and stays within limits otherwise", () => {
    expect(sizeFactor(0, 0)).toBe(1);
    expect(sizeFactor(35, 210)).toBeGreaterThanOrEqual(0.85);
    expect(sizeFactor(160, 140)).toBeLessThanOrEqual(1.35);
  });
});

describe("applyFaceShape", () => {
  it("returns values between 0 and 1 for every shape", () => {
    for (const shape of Object.keys(FACE_SHAPE_PRESETS) as (keyof typeof FACE_SHAPE_PRESETS)[]) {
      const v = applyFaceShape(shape);
      for (const n of Object.values(v)) {
        expect(n).toBeGreaterThanOrEqual(0);
        expect(n).toBeLessThanOrEqual(1);
      }
    }
  });

  it("makes a long face longer than a round one, and a square jaw wider than a heart", () => {
    expect(applyFaceShape("long").face_length).toBeGreaterThan(applyFaceShape("round").face_length);
    expect(applyFaceShape("square").jaw).toBeGreaterThan(applyFaceShape("heart").jaw);
  });

  it("returns a copy, not the shared preset", () => {
    const v = applyFaceShape("oval");
    v.jaw = 0.99;
    expect(FACE_SHAPE_PRESETS.oval.jaw).toBe(0.45);
  });
});