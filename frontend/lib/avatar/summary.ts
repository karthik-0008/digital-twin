import { BODY_SHAPE_OPTIONS, HAIR_STYLE_OPTIONS, type Option } from "./options";
import { migrateParams } from "./params";

const labelOf = (options: Option[], value: string) =>
  options.find((o) => o.value === value)?.label ?? value;

// One short line describing a saved avatar, for the dashboard. Accepts untrusted data.
export function summarizeAvatar(raw: unknown): string {
  const p = migrateParams(raw);
  const body =
    p.body.body_shape === "custom"
      ? "Custom body"
      : `${labelOf(BODY_SHAPE_OPTIONS, p.body.body_shape)} body`;
  const hair =
    p.appearance.hair_style === "bald"
      ? "Bald"
      : `${labelOf(HAIR_STYLE_OPTIONS, p.appearance.hair_style)} hair`;
  return `${Math.round(p.body.height_cm)} cm, ${body}, ${hair}`;
}