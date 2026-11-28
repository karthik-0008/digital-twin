import { create } from "zustand";
import { applyBodyShape, applyFaceShape } from "../avatar/presets";
import {
  type AppearanceParams,
  type AvatarParams,
  BODY_LIMITS,
  type BodyShape,
  DEFAULT_PARAMS,
  type EnumFaceKey,
  FACE_LIMITS,
  type FaceParams,
  type FaceShape,
  type NumericBodyKey,
  type NumericFaceKey,
  clamp,
} from "../avatar/params";

export type ViewName = "front" | "side" | "back" | "face";

// Sliders that define the overall body / face shape. Moving one makes the shape "custom".
const SHAPE_BODY_KEYS: NumericBodyKey[] = ["shoulder_cm", "chest_cm", "waist_cm", "hip_cm"];
const SHAPE_FACE_KEYS: NumericFaceKey[] = ["face_width", "face_length", "forehead", "jaw", "chin"];

interface AvatarState {
  params: AvatarParams;
  view: ViewName;
  dirty: boolean; // true once the user has changed something
  setBody: (key: NumericBodyKey, value: number) => void;
  setBodyShape: (shape: Exclude<BodyShape, "custom">) => void;
  setFaceNumber: (key: NumericFaceKey, value: number) => void;
  setFaceShape: (shape: Exclude<FaceShape, "custom">) => void;
  setFaceOption: <K extends EnumFaceKey>(key: K, value: FaceParams[K]) => void;
  setAppearance: (patch: Partial<AppearanceParams>) => void;
  setView: (v: ViewName) => void;
  loadFromProfile: (heightCm: number, weightKg: number) => void;
  reset: () => void;
}

export const useAvatarStore = create<AvatarState>((set) => ({
  params: DEFAULT_PARAMS,
  view: "front",
  dirty: false,

  setBody: (key, value) =>
    set((s) => ({
      dirty: true,
      params: {
        ...s.params,
        body: {
          ...s.params.body,
          [key]: clamp(value, BODY_LIMITS[key].min, BODY_LIMITS[key].max),
          body_shape: SHAPE_BODY_KEYS.includes(key) ? "custom" : s.params.body.body_shape,
        },
      },
    })),

  setBodyShape: (shape) =>
    set((s) => ({
      dirty: true,
      params: {
        ...s.params,
        body: {
          ...s.params.body,
          ...applyBodyShape(shape, s.params.body.weight_kg, s.params.body.height_cm),
          body_shape: shape,
        },
      },
    })),

  setFaceNumber: (key, value) =>
    set((s) => ({
      dirty: true,
      params: {
        ...s.params,
        face: {
          ...s.params.face,
          [key]: clamp(value, FACE_LIMITS[key].min, FACE_LIMITS[key].max),
          face_shape: SHAPE_FACE_KEYS.includes(key) ? "custom" : s.params.face.face_shape,
        } as FaceParams,
      },
    })),

  setFaceShape: (shape) =>
    set((s) => ({
      dirty: true,
      params: {
        ...s.params,
        face: { ...s.params.face, ...applyFaceShape(shape), face_shape: shape },
      },
    })),

  setFaceOption: (key, value) =>
    set((s) => ({
      dirty: true,
      params: { ...s.params, face: { ...s.params.face, [key]: value } as FaceParams },
    })),

  setAppearance: (patch) =>
    set((s) => ({
      dirty: true,
      params: { ...s.params, appearance: { ...s.params.appearance, ...patch } },
    })),

  setView: (view) => set({ view }),

  // Start from the person's saved height and weight. Does not count as a user edit.
  loadFromProfile: (heightCm, weightKg) =>
    set((s) => {
      const height_cm = clamp(heightCm, BODY_LIMITS.height_cm.min, BODY_LIMITS.height_cm.max);
      const weight_kg = clamp(weightKg, BODY_LIMITS.weight_kg.min, BODY_LIMITS.weight_kg.max);
      return {
        dirty: false,
        params: {
          ...s.params,
          body: {
            ...s.params.body,
            height_cm,
            weight_kg,
            ...applyBodyShape("rectangle", weight_kg, height_cm),
            body_shape: "rectangle",
          },
        },
      };
    }),

  reset: () => set({ params: DEFAULT_PARAMS, view: "front", dirty: false }),
}));