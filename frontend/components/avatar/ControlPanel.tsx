"use client";

import { type ReactNode, useState } from "react";
import {
  BODY_LIMITS,
  type BodyShape,
  FACE_LIMITS,
  type FaceShape,
  HAIR_LENGTH_LIMIT,
  type NumericBodyKey,
  type NumericFaceKey,
  calcBmi,
} from "@/lib/avatar/params";
import {
  BODY_SHAPE_OPTIONS,
  BROW_SHAPE_OPTIONS,
  EYE_SHAPE_OPTIONS,
  FACE_SHAPE_OPTIONS,
  FACIAL_HAIR_OPTIONS,
  HAIR_COLORS,
  HAIR_STYLE_OPTIONS,
  LIP_SHAPE_OPTIONS,
  NOSE_SHAPE_OPTIONS,
  type Option,
  SKIN_TONES,
} from "@/lib/avatar/options";
import { type ViewName, useAvatarStore } from "@/lib/state/avatarStore";

const VIEWS: ViewName[] = ["front", "side", "back", "face"];
type Tab = "face" | "body" | "style";

function SliderRow(props: {
  label: string;
  value: number;
  min: number;
  max: number;
  step: number;
  display: string;
  onChange: (v: number) => void;
}) {
  return (
    <label className="mb-4 block">
      <div className="mb-1 flex justify-between">
        <span>{props.label}</span>
        <span className="text-white/60">{props.display}</span>
      </div>
      <input
        type="range"
        className="w-full"
        min={props.min}
        max={props.max}
        step={props.step}
        value={props.value}
        onChange={(e) => props.onChange(Number(e.target.value))}
      />
    </label>
  );
}

function OptionRow(props: {
  label: string;
  options: Option[];
  value: string;
  onChange: (v: string) => void;
}) {
  return (
    <div className="mb-4">
      <div className="mb-1 text-white/70">{props.label}</div>
      <div className="flex flex-wrap gap-1.5">
        {props.options.map((o) => (
          <button
            key={o.value}
            type="button"
            aria-pressed={props.value === o.value}
            onClick={() => props.onChange(o.value)}
            className={`rounded-md border px-2 py-1 text-xs ${
              props.value === o.value ? "border-white bg-white/10" : "border-white/15"
            }`}
          >
            {o.label}
          </button>
        ))}
      </div>
    </div>
  );
}

function Swatches(props: {
  label: string;
  colors: string[];
  value: string;
  onChange: (c: string) => void;
  children?: ReactNode;
}) {
  return (
    <div className="mb-4">
      <div className="mb-2 text-white/70">{props.label}</div>
      <div className="flex flex-wrap items-center gap-2">
        {props.colors.map((c) => (
          <button
            key={c}
            type="button"
            aria-label={`${props.label} ${c}`}
            onClick={() => props.onChange(c)}
            style={{ background: c }}
            className={`h-7 w-7 rounded-full border-2 ${
              props.value.toLowerCase() === c.toLowerCase() ? "border-white" : "border-transparent"
            }`}
          />
        ))}
        {props.children}
      </div>
    </div>
  );
}

export default function ControlPanel() {
  const store = useAvatarStore();
  const { params, view } = store;
  const { body, face, appearance } = params;
  const [tab, setTab] = useState<Tab>("face");

  const bodySlider = (key: NumericBodyKey) => {
    const l = BODY_LIMITS[key];
    const val = body[key];
    return (
      <SliderRow
        key={key}
        label={l.label}
        value={val}
        min={l.min}
        max={l.max}
        step={l.step}
        display={l.unit ? `${val} ${l.unit}` : val.toFixed(2)}
        onChange={(v) => store.setBody(key, v)}
      />
    );
  };

  const faceSlider = (key: NumericFaceKey) => {
    const l = FACE_LIMITS[key];
    return (
      <SliderRow
        key={key}
        label={l.label}
        value={face[key]}
        min={l.min}
        max={l.max}
        step={l.step}
        display={face[key].toFixed(2)}
        onChange={(v) => store.setFaceNumber(key, v)}
      />
    );
  };

  const bmi = calcBmi(body.weight_kg, body.height_cm);
  const hairHasLength = appearance.hair_style !== "bald" && appearance.hair_style !== "buzz";

  return (
    <aside className="w-80 shrink-0 overflow-y-auto border-r border-white/10 bg-[#0f1424] p-5 text-sm text-white">
      <h1 className="mb-1 text-lg font-semibold">Digital Twin Studio</h1>
      <p className="mb-4 text-xs text-white/50">Your changes are not saved yet (coming in Sprint 5).</p>

      <div className="mb-4 flex gap-2">
        {VIEWS.map((v) => (
          <button
            key={v}
            onClick={() => store.setView(v)}
            className={`flex-1 rounded-md border px-2 py-1.5 capitalize ${
              view === v ? "border-white bg-white/10" : "border-white/15"
            }`}
          >
            {v}
          </button>
        ))}
      </div>

      <div className="mb-5 grid grid-cols-3 gap-1 rounded-md bg-white/5 p-1">
        {(["face", "body", "style"] as Tab[]).map((t) => (
          <button
            key={t}
            onClick={() => setTab(t)}
            className={`rounded px-2 py-1.5 text-xs capitalize ${tab === t ? "bg-white text-black" : "text-white/70"}`}
          >
            {t === "style" ? "Hair & skin" : t}
          </button>
        ))}
      </div>

      {tab === "face" && (
        <div>
          <OptionRow
            label="Face shape"
            options={FACE_SHAPE_OPTIONS}
            value={face.face_shape}
            onChange={(v) => store.setFaceShape(v as Exclude<FaceShape, "custom">)}
          />
          {(["face_width", "face_length", "forehead", "jaw", "chin"] as NumericFaceKey[]).map(faceSlider)}

          <OptionRow label="Eye shape" options={EYE_SHAPE_OPTIONS} value={face.eye_shape} onChange={(v) => store.setFaceOption("eye_shape", v as typeof face.eye_shape)} />
          {(["eye_size", "eye_spacing"] as NumericFaceKey[]).map(faceSlider)}

          <OptionRow label="Eyebrow shape" options={BROW_SHAPE_OPTIONS} value={face.eyebrow_shape} onChange={(v) => store.setFaceOption("eyebrow_shape", v as typeof face.eyebrow_shape)} />

          <OptionRow label="Nose shape" options={NOSE_SHAPE_OPTIONS} value={face.nose_shape} onChange={(v) => store.setFaceOption("nose_shape", v as typeof face.nose_shape)} />
          {faceSlider("nose_width")}

          <OptionRow label="Lip shape" options={LIP_SHAPE_OPTIONS} value={face.lip_shape} onChange={(v) => store.setFaceOption("lip_shape", v as typeof face.lip_shape)} />
          {faceSlider("lip_size")}
        </div>
      )}

      {tab === "body" && (
        <div>
          <OptionRow
            label="Body shape"
            options={BODY_SHAPE_OPTIONS}
            value={body.body_shape}
            onChange={(v) => store.setBodyShape(v as Exclude<BodyShape, "custom">)}
          />
          {body.body_shape === "custom" && (
            <p className="-mt-2 mb-4 text-xs text-white/50">Custom: you changed a shape slider.</p>
          )}
          {(
            [
              "height_cm",
              "weight_kg",
              "shoulder_cm",
              "chest_cm",
              "waist_cm",
              "hip_cm",
              "arm_ratio",
              "leg_ratio",
              "torso_ratio",
            ] as NumericBodyKey[]
          ).map(bodySlider)}
          <div className="mt-2 rounded-md bg-white/5 p-3">
            BMI: <b>{bmi.toFixed(1)}</b>
            <div className="mt-1 text-xs text-white/50">
              For information only. It does not drive styling advice.
            </div>
          </div>
        </div>
      )}

      {tab === "style" && (
        <div>
          <Swatches label="Skin tone" colors={SKIN_TONES} value={appearance.skin_tone} onChange={(c) => store.setAppearance({ skin_tone: c })} />

          <OptionRow label="Hair style" options={HAIR_STYLE_OPTIONS} value={appearance.hair_style} onChange={(v) => store.setAppearance({ hair_style: v as typeof appearance.hair_style })} />
          {hairHasLength && (
            <SliderRow
              label={HAIR_LENGTH_LIMIT.label}
              value={appearance.hair_length}
              min={HAIR_LENGTH_LIMIT.min}
              max={HAIR_LENGTH_LIMIT.max}
              step={HAIR_LENGTH_LIMIT.step}
              display={appearance.hair_length.toFixed(2)}
              onChange={(v) => store.setAppearance({ hair_length: v })}
            />
          )}
          <Swatches label="Hair colour" colors={HAIR_COLORS} value={appearance.hair_color} onChange={(c) => store.setAppearance({ hair_color: c })}>
            <input
              type="color"
              aria-label="Custom hair colour"
              value={appearance.hair_color}
              onChange={(e) => store.setAppearance({ hair_color: e.target.value })}
              className="h-7 w-9 cursor-pointer rounded border border-white/20 bg-transparent"
            />
          </Swatches>

          <OptionRow label="Facial hair (optional)" options={FACIAL_HAIR_OPTIONS} value={appearance.facial_hair} onChange={(v) => store.setAppearance({ facial_hair: v as typeof appearance.facial_hair })} />
        </div>
      )}

      <button onClick={store.reset} className="mt-2 w-full rounded-md border border-white/15 py-2">
        Reset avatar
      </button>
    </aside>
  );
}