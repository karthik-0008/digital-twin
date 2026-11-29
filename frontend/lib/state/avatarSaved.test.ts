import { beforeEach, describe, expect, it } from "vitest";
import { DEFAULT_PARAMS } from "../avatar/params";
import { hasUnsavedChanges, useAvatarStore } from "./avatarStore";

const state = () => useAvatarStore.getState();
const status = () => hasUnsavedChanges(state());

beforeEach(() => {
  state().newAvatar();
});

function savedAvatar() {
  const p = JSON.parse(JSON.stringify(DEFAULT_PARAMS));
  p.body.height_cm = 185;
  p.face.face_shape = "heart";
  p.appearance.hair_style = "long";
  return p;
}

describe("saved avatar tracking", () => {
  it("starts as a new avatar with nothing to save", () => {
    expect(state().avatarId).toBeNull();
    expect(state().avatarName).toBe("");
    expect(status()).toBe(false);
  });

  it("counts edits to a new avatar as unsaved", () => {
    state().setBody("height_cm", 180);
    expect(status()).toBe(true);
  });

  it("loads a saved avatar as saved, with its name", () => {
    state().loadAvatar("id-1", "My twin", savedAvatar());
    expect(state().avatarId).toBe("id-1");
    expect(state().avatarName).toBe("My twin");
    expect(state().params.body.height_cm).toBe(185);
    expect(state().params.face.face_shape).toBe("heart");
    expect(status()).toBe(false);
  });

  it("repairs bad data when loading", () => {
    state().loadAvatar("id-1", "Odd", { body: { height_cm: 9999 }, appearance: { hair_style: "mohawk" } });
    expect(state().params.body.height_cm).toBe(210);
    expect(state().params.appearance.hair_style).toBe("short");
  });

  it("notices changes to a loaded avatar, and a changed name", () => {
    state().loadAvatar("id-1", "My twin", savedAvatar());
    state().setFaceNumber("eye_size", 0.9);
    expect(status()).toBe(true);
    state().revertToSaved();
    expect(status()).toBe(false);
    state().setAvatarName("Renamed");
    expect(status()).toBe(true);
    state().setAvatarName("  My twin ");
    expect(status()).toBe(false);
  });

  it("revert puts the saved numbers and name back", () => {
    state().loadAvatar("id-1", "My twin", savedAvatar());
    state().setBody("height_cm", 150);
    state().setAvatarName("Other");
    state().revertToSaved();
    expect(state().params.body.height_cm).toBe(185);
    expect(state().avatarName).toBe("My twin");
    expect(state().dirty).toBe(false);
  });

  it("revert does nothing for an avatar that was never saved", () => {
    state().setBody("height_cm", 150);
    state().revertToSaved();
    expect(state().params.body.height_cm).toBe(150);
  });

  it("marks the current numbers as saved after a save", () => {
    state().setBody("height_cm", 190);
    state().setAvatarName("Fresh");
    state().markSaved("id-9", "Fresh", state().params);
    expect(state().avatarId).toBe("id-9");
    expect(status()).toBe(false);
    state().setBody("height_cm", 191);
    expect(status()).toBe(true);
  });

  it("reset keeps the open avatar but shows the default look as unsaved", () => {
    state().loadAvatar("id-1", "My twin", savedAvatar());
    state().reset();
    expect(state().avatarId).toBe("id-1");
    expect(state().params).toEqual(DEFAULT_PARAMS);
    expect(status()).toBe(true);
  });

  it("a new avatar clears everything", () => {
    state().loadAvatar("id-1", "My twin", savedAvatar());
    state().newAvatar();
    expect(state().avatarId).toBeNull();
    expect(state().avatarName).toBe("");
    expect(state().params).toEqual(DEFAULT_PARAMS);
    expect(status()).toBe(false);
  });
});