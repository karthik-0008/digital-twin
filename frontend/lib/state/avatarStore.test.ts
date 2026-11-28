import { beforeEach, describe, expect, it } from "vitest";
import { DEFAULT_PARAMS } from "../avatar/params";
import { useAvatarStore } from "./avatarStore";

const state = () => useAvatarStore.getState();

beforeEach(() => {
  state().reset();
});

describe("avatar store", () => {
  it("starts with the defaults and no edits", () => {
    expect(state().params).toEqual(DEFAULT_PARAMS);
    expect(state().dirty).toBe(false);
    expect(state().view).toBe("front");
  });

  it("clamps body values and marks the avatar as edited", () => {
    state().setBody("height_cm", 999);
    expect(state().params.body.height_cm).toBe(210);
    expect(state().dirty).toBe(true);
  });

  it("switches the body shape to custom when a shape slider moves, but not for other sliders", () => {
    state().setBodyShape("pear");
    expect(state().params.body.body_shape).toBe("pear");
    state().setBody("height_cm", 180);
    expect(state().params.body.body_shape).toBe("pear");
    state().setBody("waist_cm", 90);
    expect(state().params.body.body_shape).toBe("custom");
  });

  it("applies a body shape preset using the current weight and height", () => {
    state().setBodyShape("hourglass");
    const b = state().params.body;
    expect(b.body_shape).toBe("hourglass");
    expect(b.waist_cm).toBeLessThan(b.hip_cm - 10);
  });

  it("switches the face shape to custom only when a face-shape slider moves", () => {
    state().setFaceShape("round");
    expect(state().params.face.face_shape).toBe("round");
    expect(state().params.face.face_width).toBe(0.7);
    state().setFaceNumber("eye_size", 0.9);
    expect(state().params.face.face_shape).toBe("round");
    state().setFaceNumber("jaw", 0.9);
    expect(state().params.face.face_shape).toBe("custom");
  });

  it("clamps face sliders to 0..1", () => {
    state().setFaceNumber("lip_size", 5);
    expect(state().params.face.lip_size).toBe(1);
    state().setFaceNumber("lip_size", -5);
    expect(state().params.face.lip_size).toBe(0);
  });

  it("sets face options and appearance", () => {
    state().setFaceOption("eye_shape", "almond");
    state().setFaceOption("lip_shape", "full");
    state().setAppearance({ hair_style: "long", facial_hair: "beard", hair_color: "#123456" });
    const p = state().params;
    expect(p.face.eye_shape).toBe("almond");
    expect(p.face.lip_shape).toBe("full");
    expect(p.appearance.hair_style).toBe("long");
    expect(p.appearance.facial_hair).toBe("beard");
    expect(p.appearance.hair_color).toBe("#123456");
    expect(p.appearance.skin_tone).toBe(DEFAULT_PARAMS.appearance.skin_tone);
  });

  it("loads height and weight from the profile without counting as an edit", () => {
    state().loadFromProfile(180, 75);
    const b = state().params.body;
    expect(b.height_cm).toBe(180);
    expect(b.weight_kg).toBe(75);
    expect(b.body_shape).toBe("rectangle");
    expect(state().dirty).toBe(false);
  });

  it("keeps profile values inside the slider limits", () => {
    state().loadFromProfile(250, 300);
    expect(state().params.body.height_cm).toBe(210);
    expect(state().params.body.weight_kg).toBe(160);
  });

  it("resets everything", () => {
    state().setBodyShape("apple");
    state().setFaceShape("heart");
    state().setView("face");
    state().reset();
    expect(state().params).toEqual(DEFAULT_PARAMS);
    expect(state().view).toBe("front");
    expect(state().dirty).toBe(false);
  });

  it("does not change the shared defaults when editing", () => {
    state().setBody("waist_cm", 100);
    state().setFaceNumber("jaw", 0.9);
    expect(DEFAULT_PARAMS.body.waist_cm).toBe(80);
    expect(DEFAULT_PARAMS.face.jaw).toBe(0.5);
  });
});