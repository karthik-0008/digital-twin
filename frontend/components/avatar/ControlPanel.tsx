"use client";
import { useAvatarStore } from "@/lib/state/avatarStore";
import { BODY_LIMITS, BodyParams, calcBmi } from "@/lib/avatar/params";

const SKIN_TONES = ["#F1D3BC", "#E0B48F", "#C68642", "#A0693F", "#7A4A2A", "#4B2E1E"];
const VIEWS = ["front", "side", "back"] as const;

export default function ControlPanel() {
  const { params, view, setBody, setSkinTone, setView, reset } = useAvatarStore();
  const keys = Object.keys(BODY_LIMITS) as (keyof BodyParams)[];
  const bmi = calcBmi(params.body.weight_kg, params.body.height_cm);

  return (
    <aside className="w-80 shrink-0 overflow-y-auto border-r border-white/10 bg-[#0f1424] p-5 text-sm text-white">
      <h1 className="mb-1 text-lg font-semibold">Digital Twin Studio</h1>
      <p className="mb-5 text-xs text-white/50">Sprint 0 prototype</p>

      <div className="mb-5 flex gap-2">
        {VIEWS.map((v) => (
          <button
            key={v}
            onClick={() => setView(v)}
            className={`flex-1 rounded-md border px-2 py-1.5 capitalize ${
              view === v ? "border-white bg-white/10" : "border-white/15"
            }`}
          >
            {v}
          </button>
        ))}
      </div>

      <div className="space-y-4">
        {keys.map((k) => {
          const l = BODY_LIMITS[k];
          const val = params.body[k];
          return (
            <label key={k} className="block">
              <div className="mb-1 flex justify-between">
                <span>{l.label}</span>
                <span className="text-white/60">
                  {l.unit ? `${val} ${l.unit}` : val.toFixed(2)}
                </span>
              </div>
              <input
                type="range"
                className="w-full"
                min={l.min}
                max={l.max}
                step={l.step}
                value={val}
                onChange={(e) => setBody(k, Number(e.target.value))}
              />
            </label>
          );
        })}
      </div>

      <div className="mt-6">
        <div className="mb-2">Skin tone</div>
        <div className="flex gap-2">
          {SKIN_TONES.map((c) => (
            <button
              key={c}
              aria-label={`Skin tone ${c}`}
              onClick={() => setSkinTone(c)}
              style={{ background: c }}
              className={`h-7 w-7 rounded-full border-2 ${
                params.appearance.skin_tone === c ? "border-white" : "border-transparent"
              }`}
            />
          ))}
        </div>
      </div>

      <div className="mt-6 rounded-md bg-white/5 p-3">
        BMI: <b>{bmi.toFixed(1)}</b>
        <div className="mt-1 text-xs text-white/50">
          Shown for information only. It does not drive styling advice.
        </div>
      </div>

      <button onClick={reset} className="mt-5 w-full rounded-md border border-white/15 py-2">
        Reset
      </button>
    </aside>
  );
}