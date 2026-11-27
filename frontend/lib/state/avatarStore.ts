import { create } from "zustand";
import {
  AvatarParams,
  BodyParams,
  DEFAULT_PARAMS,
  BODY_LIMITS,
  clamp,
} from "../avatar/params";

export type ViewName = "front" | "side" | "back";

interface AvatarState {
  params: AvatarParams;
  view: ViewName;
  setBody: (key: keyof BodyParams, value: number) => void;
  setSkinTone: (hex: string) => void;
  setView: (v: ViewName) => void;
  reset: () => void;
}

export const useAvatarStore = create<AvatarState>((set) => ({
  params: DEFAULT_PARAMS,
  view: "front",
  setBody: (key, value) =>
    set((s) => ({
      params: {
        ...s.params,
        body: {
          ...s.params.body,
          [key]: clamp(value, BODY_LIMITS[key].min, BODY_LIMITS[key].max),
        },
      },
    })),
  setSkinTone: (hex) =>
    set((s) => ({ params: { ...s.params, appearance: { skin_tone: hex } } })),
  setView: (view) => set({ view }),
  reset: () => set({ params: DEFAULT_PARAMS, view: "front" }),
}));