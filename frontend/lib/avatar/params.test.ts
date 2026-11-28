import { describe, expect, it } from "vitest";
import {
  BODY_SHAPES,
  BROW_SHAPES,
  DEFAULT_PARAMS,
  EYE_SHAPES,
  FACE_SHAPES,
  FACIAL_HAIR_STYLES,
  HAIR_STYLES,
  LIP_SHAPES,
  NOSE_SHAPES,
  clampBody,
  migrateParams,
} from "./params";
import {
  BODY_SHAPE_OPTIONS,
  BROW_SHAPE_OPTIONS,
  EYE_SHAPE_OPTIONS,
  FACE_SHAPE_OPTIONS,
  FACIAL_HAIR_OPTIONS,
  HAIR_STYLE_OPTIONS,
  LIP_SHAPE_OPTIONS,
  NOSE_SHAPE_OPTIONS,
} from "./options";

describe("option lists match the allowed values", () => {
  const pairs: [string[], readonly string[]][] = [
    [BODY_SHAPE_OPTIONS.map((o) => o.value), BODY_SHAPES],
    [FACE_SHAPE_OPTIONS.map((o) => o.value), FACE_SHAPES],
    [EYE_SHAPE_OPTIONS.map((o) => o.value), EYE_SHAPES],
    [BROW_SHAPE_OPTIONS.map((o) => o.value), BROW_SHAPES],
    [NOSE_SHAPE_OPTIONS.map((o) => o.value), NOSE_SHAPES],
    [LIP_SHAPE_OPTIONS.map((o) => o.value), LIP_SHAPES],
    [HAIR_STYLE_OPTIONS.map((o) => o.value), HAIR_STYLES],
    [FACIAL_HAIR_OPTIONS.map((o) => o.value), FACIAL_HAIR_STYLES],
  ];
  it("every option value is an allowed value", () => {
    for (const [options, allowed] of pairs) {
      for (const v of options) expect(allowed.includes(v)).toBe(true);
    }
  });
});

describe("migrateParams", () => {
  it("returns the defaults for garbage input", () => {
    expect(migrateParams(null)).toEqual(DEFAULT_PARAMS);
    expect(migrateParams("hello")).toEqual(DEFAULT_PARAMS);
    expect(migrateParams([1, 2])).toEqual(DEFAULT_PARAMS);
  });

  it("returns an independent copy of the defaults", () => {
    const a = migrateParams(undefined);
    a.body.height_cm = 200;
    expect(DEFAULT_PARAMS.body.height_cm).toBe(172);
  });

  it("upgrades a version 1 avatar and keeps its body and skin tone", () => {
    const v1 = {
      schema_version: 1,
      body: {
        height_cm: 180,
        weight_kg: 75,
        shoulder_cm: 48,
        chest_cm: 100,
        waist_cm: 85,
        hip_cm: 99,
        arm_ratio: 0.6,
        leg_ratio: 0.4,
        torso_ratio: 0.5,
      },
      appearance: { skin_tone: "#A0693F" },
    };
    const out = migrateParams(v1);
    expect(out.schema_version).toBe(2);
    expect(out.body.height_cm).toBe(180);
    expect(out.body.shoulder_cm).toBe(48);
    expect(out.body.body_shape).toBe("custom");
    expect(out.appearance.skin_tone).toBe("#A0693F");
    expect(out.face).toEqual(DEFAULT_PARAMS.face);
  });

  it("clamps numbers and rejects unknown names and bad colours", () => {
    const out = migrateParams({
      body: { height_cm: 9999, waist_cm: "wide", body_shape: "banana" },
      face: { jaw: 5, eye_shape: "square", nose_width: Number.NaN },
      appearance: { skin_tone: "red", hair_color: "#123456", hair_style: "mohawk" },
    });
    expect(out.body.height_cm).toBe(210);
    expect(out.body.waist_cm).toBe(DEFAULT_PARAMS.body.waist_cm);
    expect(out.body.body_shape).toBe("custom");
    expect(out.face.jaw).toBe(1);
    expect(out.face.eye_shape).toBe("round");
    expect(out.face.nose_width).toBe(0.5);
    expect(out.appearance.skin_tone).toBe(DEFAULT_PARAMS.appearance.skin_tone);
    expect(out.appearance.hair_color).toBe("#123456");
    expect(out.appearance.hair_style).toBe("short");
  });

  it("keeps a valid version 2 avatar unchanged", () => {
    const custom = JSON.parse(JSON.stringify(DEFAULT_PARAMS));
    custom.face.face_shape = "heart";
    custom.appearance.hair_style = "long";
    custom.appearance.facial_hair = "beard";
    expect(migrateParams(custom)).toEqual(custom);
  });
});

describe("clampBody", () => {
  it("keeps the body shape name and clamps numbers", () => {
    const b = clampBody({ ...DEFAULT_PARAMS.body, body_shape: "pear", waist_cm: 500, height_cm: 10 });
    expect(b.body_shape).toBe("pear");
    expect(b.waist_cm).toBe(130);
    expect(b.height_cm).toBe(140);
  });
});