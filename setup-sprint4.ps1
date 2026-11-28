# =====================================================================
# setup-sprint4.ps1
# Sprint 4: avatar studio with face, body, hair and facial hair customisation.
# Frontend only: no database change and no new libraries. It writes the files, checks the
# TypeScript types, and runs the frontend tests.
#
# HOW TO RUN (PowerShell, from the project root = folder containing backend and frontend):
#   powershell -ExecutionPolicy Bypass -File .\setup-sprint4.ps1
# Safe to run again: files are overwritten.
# =====================================================================
$ErrorActionPreference = "Stop"
$root = (Get-Location).Path
if (-not (Test-Path (Join-Path $root "backend")) -or -not (Test-Path (Join-Path $root "frontend"))) {
  throw "Run this from the project root (the folder that contains backend and frontend)."
}
if (-not (Test-Path (Join-Path $root "frontend\lib\health\measurements.ts"))) {
  throw "Sprint 3 files not found. Run setup-sprint3.ps1 first."
}
Write-Host "Project root: $root" -ForegroundColor Cyan

function W($p, $c) {
  $full = Join-Path $root $p
  New-Item -ItemType Directory -Force -Path (Split-Path $full) | Out-Null
  [System.IO.File]::WriteAllText($full, $c, (New-Object System.Text.UTF8Encoding $false))
}

Write-Host "[1/3] Writing project files..." -ForegroundColor Cyan
W "README.md" @'
# Digital Twin & Lifestyle Styling Platform

Status
- Sprint 0: procedural avatar prototype (done)
- Sprint 1: project setup (done)
- Sprint 2: registration, login, consent, profile, account deletion (done)
- Sprint 3: measurements, BMI, style preferences and budget (done)
- Sprint 4: avatar studio with face, body, hair and facial hair customisation (this sprint)
- Planned, not implemented: saving avatars, recommendations, skincare, try-on, shopping

Structure: frontend/ (Next.js, npm), backend/ (FastAPI), documentation/, .github/

Backend (from backend/):
  .venv\Scripts\Activate.ps1
  python -m alembic upgrade head
  python -m pytest
  uvicorn app.main:app --reload

Frontend (from frontend/):
  npm test
  npm run dev

Config: copy .env.example to .env in the project root. .env is git-ignored.
'@

W "documentation\ADR-0004-procedural-avatar.md" @'
# ADR-0004: Code-generated (procedural) avatar for the MVP

Status: accepted (Sprint 4). Decided by the product owner: option A now, option B later.

Decision: the avatar is built in code from simple deformable shapes. The head is one mesh with a
fixed number of vertices that is moved in place when a slider changes (nothing is rebuilt).
Eyes, brows, nose, lips, ears, hair and facial hair are small shapes placed from the same numbers.

Why: it runs on modest laptops and phones, needs no 3D modelling tools or paid assets, has no
licence risk, and every control from the spec maps directly to a number.

Cost: a stylised, semi-realistic look rather than a realistic human. Features sit on a simplified
head surface, so extreme slider combinations can look odd.

Avatar data: stored as plain numbers and option names (schema_version 2). A better model
can replace the drawing code later without touching saved data.

Switch to a licensed or commissioned model (option B) when there is budget and a team. Triggers:
user feedback on realism, or the start of realistic clothing try-on (Sprint 8).
'@

W "frontend\app\(app)\studio\page.tsx" @'
import AvatarCanvas from "@/components/avatar/AvatarCanvas";
import ControlPanel from "@/components/avatar/ControlPanel";
import ProfilePrefill from "@/components/avatar/ProfilePrefill";

export default function StudioPage() {
  return (
    <main className="flex h-screen w-screen">
      <ProfilePrefill />
      <ControlPanel />
      <div className="flex-1">
        <AvatarCanvas />
      </div>
    </main>
  );
}
'@

W "frontend\components\avatar\AvatarCanvas.tsx" @'
"use client";

import { OrbitControls } from "@react-three/drei";
import { Canvas, useThree } from "@react-three/fiber";
import { useEffect, useMemo, useRef } from "react";
import { DoubleSide } from "three";
import type { OrbitControls as OrbitControlsImpl } from "three-stdlib";
import {
  computeLayout,
  createBodyGeometry,
  updateBodyGeometry,
} from "@/lib/avatar/bodyGeometry";
import { computeHeadDims } from "@/lib/avatar/headGeometry";
import { useAvatarStore } from "@/lib/state/avatarStore";
import HeadGroup from "./HeadGroup";

function Sphere() {
  return <sphereGeometry args={[1, 14, 10]} />;
}

function Figure() {
  const params = useAvatarStore((s) => s.params);
  const { body, face, appearance } = params;
  const skin = appearance.skin_tone;

  const geo = useMemo(() => {
    const g = createBodyGeometry();
    updateBodyGeometry(g, useAvatarStore.getState().params.body);
    return g;
  }, []);

  useEffect(() => {
    updateBodyGeometry(geo, body);
  }, [geo, body]);

  useEffect(() => () => geo.dispose(), [geo]);

  const L = computeLayout(body);
  const dims = computeHeadDims(L.H, face);
  const legR = L.hip.a * 0.48;
  const legLen = L.hipY;
  const armR = 0.038 * L.s;
  const armLen = 0.34 * L.H * (0.8 + 0.4 * L.p.arm_ratio);
  const headY = L.neckBaseY + 0.02 * L.H + dims.ry;
  const armX = L.sh.a + armR;
  const handY = L.shY - 0.01 - armLen - armR * 0.3;

  return (
    <group>
      <mesh geometry={geo}>
        <meshStandardMaterial color={skin} side={DoubleSide} roughness={0.85} />
      </mesh>

      {/* pelvis hides the seam between torso and legs */}
      <mesh position={[0, L.hipY + 0.01 * L.H, 0]} scale={[L.hip.a, 0.075 * L.H, L.hip.b * 1.05]}>
        <Sphere />
        <meshStandardMaterial color={skin} roughness={0.85} />
      </mesh>

      {[-1, 1].map((side) => (
        <group key={`leg${side}`}>
          <mesh position={[side * legR, legLen / 2, 0]}>
            <capsuleGeometry args={[legR, Math.max(0.01, legLen - 2 * legR), 6, 16]} />
            <meshStandardMaterial color={skin} roughness={0.85} />
          </mesh>
          <mesh
            position={[side * legR, 0.03 * L.s, legR * 0.6]}
            scale={[legR * 0.9, 0.035 * L.s, legR * 2.0]}
          >
            <Sphere />
            <meshStandardMaterial color={skin} roughness={0.85} />
          </mesh>
        </group>
      ))}

      {[-1, 1].map((side) => (
        <group key={`arm${side}`}>
          <mesh position={[side * armX, L.shY - armLen / 2 - 0.01, 0]}>
            <capsuleGeometry args={[armR, Math.max(0.01, armLen - 2 * armR), 6, 12]} />
            <meshStandardMaterial color={skin} roughness={0.85} />
          </mesh>
          <mesh position={[side * (L.sh.a + armR * 0.9), L.shY - armR * 0.5, 0]} scale={[armR * 1.1, armR * 1.1, armR * 1.1]}>
            <Sphere />
            <meshStandardMaterial color={skin} roughness={0.85} />
          </mesh>
          <mesh position={[side * armX, handY, 0]} scale={[armR * 1.15, armR * 1.7, armR * 0.8]}>
            <Sphere />
            <meshStandardMaterial color={skin} roughness={0.85} />
          </mesh>
        </group>
      ))}

      <mesh position={[0, L.neckBaseY + 0.01 * L.H, 0]}>
        <cylinderGeometry args={[L.neck.a, L.neck.a, 0.04 * L.H, 16]} />
        <meshStandardMaterial color={skin} roughness={0.85} />
      </mesh>

      <HeadGroup dims={dims} face={face} appearance={appearance} position={[0, headY, 0]} />
    </group>
  );
}

function CameraRig() {
  const view = useAvatarStore((s) => s.view);
  const height = useAvatarStore((s) => s.params.body.height_cm) / 100;
  const heightRef = useRef(height);
  heightRef.current = height;
  const { camera } = useThree();
  const controls = useRef<OrbitControlsImpl>(null);

  // Only a change of view moves the camera; dragging the height slider keeps the person's angle.
  useEffect(() => {
    const height = heightRef.current;
    const headY = height * 0.93;
    const d = 3.2;
    const y = height * 0.55;
    const pos: Record<string, [number, number, number]> = {
      front: [0, y, d],
      side: [d, y, 0],
      back: [0, y, -d],
      face: [0, headY, 0.9],
    };
    camera.position.set(...pos[view]);
    controls.current?.target.set(0, view === "face" ? headY : height * 0.5, 0);
    controls.current?.update();
  }, [view, camera]);

  return <OrbitControls ref={controls} makeDefault enablePan={false} minDistance={0.5} maxDistance={6} />;
}

export default function AvatarCanvas() {
  return (
    <Canvas dpr={[1, 1.5]} camera={{ fov: 40, position: [0, 1, 3.2] }}>
      <color attach="background" args={["#0b0f1a"]} />
      <ambientLight intensity={0.7} />
      <directionalLight position={[3, 4, 3]} intensity={1.1} />
      <directionalLight position={[-3, 2, -3]} intensity={0.4} />
      <Figure />
      <mesh rotation-x={-Math.PI / 2} position={[0, -0.001, 0]}>
        <circleGeometry args={[1.4, 48]} />
        <meshStandardMaterial color="#141a2b" />
      </mesh>
      <CameraRig />
    </Canvas>
  );
}
'@

W "frontend\components\avatar\ControlPanel.tsx" @'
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
'@

W "frontend\components\avatar\HeadGroup.tsx" @'
"use client";

import { useEffect, useMemo } from "react";
import { Color, DoubleSide } from "three";
import {
  BEARD_REGION,
  HEAD_REGION,
  type HeadDims,
  STUBBLE_REGION,
  createRegionGeometry,
  featureLayout,
  surfaceZ,
  updateRegionGeometry,
} from "@/lib/avatar/headGeometry";
import type { AppearanceParams, FaceParams } from "@/lib/avatar/params";

interface Props {
  dims: HeadDims;
  face: FaceParams;
  appearance: AppearanceParams;
  position: [number, number, number];
}

const EYE_WHITE = "#f4f1ea";
const IRIS = "#2b1d14";

function Sphere({ segments = 12 }: { segments?: number }) {
  return <sphereGeometry args={[1, segments, Math.max(6, segments - 4)]} />;
}

function Hair({ dims, face, appearance }: Omit<Props, "position">) {
  const { hair_style: style, hair_length: len, hair_color: color } = appearance;
  if (style === "bald") return null;

  const capScale = style === "buzz" ? 1.035 : style === "short" ? 1.06 + len * 0.05 : 1.09;
  const capTheta = style === "medium" || style === "long" ? 0.5 : 0.47;
  const foreheadBoost = 1 + Math.max(0, (face.forehead - 0.5) * 0.25);
  const half =
    style === "medium" ? dims.ry * (0.25 + len * 0.45) : dims.ry * (0.55 + len * 0.75);

  return (
    <group>
      <group rotation={[-0.45, 0, 0]}>
        <mesh scale={[dims.rx * capScale * foreheadBoost, dims.ry * capScale * foreheadBoost, dims.rz * capScale]}>
          <sphereGeometry args={[1, 24, 16, 0, Math.PI * 2, 0, Math.PI * capTheta]} />
          <meshStandardMaterial color={color} side={DoubleSide} roughness={1} />
        </mesh>
      </group>
      {(style === "medium" || style === "long") && (
        <mesh position={[0, -dims.ry * 0.1 - half * 0.8, -dims.rz * 0.5]} scale={[dims.rx, half, dims.rz * 0.5]}>
          <Sphere segments={14} />
          <meshStandardMaterial color={color} roughness={1} />
        </mesh>
      )}
      {style === "long" &&
        [-1, 1].map((side) => (
          <mesh
            key={`lock${side}`}
            position={[side * dims.rx * 0.93, -dims.ry * 0.2 - half * 0.6, -dims.rz * 0.1]}
            scale={[dims.rx * 0.14, half * 0.9, dims.rz * 0.35]}
          >
            <Sphere segments={10} />
            <meshStandardMaterial color={color} roughness={1} />
          </mesh>
        ))}
    </group>
  );
}

export default function HeadGroup({ dims, face, appearance, position }: Props) {
  const skin = appearance.skin_tone;
  const L = featureLayout(face, dims);

  const headGeo = useMemo(() => {
    const g = createRegionGeometry(HEAD_REGION);
    updateRegionGeometry(g, dims, face, 1);
    return g;
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  const stubbleGeo = useMemo(() => {
    const g = createRegionGeometry(STUBBLE_REGION);
    updateRegionGeometry(g, dims, face, 1.015);
    return g;
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  const beardGeo = useMemo(() => {
    const g = createRegionGeometry(BEARD_REGION);
    updateRegionGeometry(g, dims, face, 1.07);
    return g;
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    updateRegionGeometry(headGeo, dims, face, 1);
    updateRegionGeometry(stubbleGeo, dims, face, 1.015);
    updateRegionGeometry(beardGeo, dims, face, 1.07);
  }, [headGeo, stubbleGeo, beardGeo, dims, face]);

  useEffect(
    () => () => {
      headGeo.dispose();
      stubbleGeo.dispose();
      beardGeo.dispose();
    },
    [headGeo, stubbleGeo, beardGeo],
  );

  const lipColor = useMemo(() => new Color(skin).lerp(new Color("#b5504a"), 0.5), [skin]);
  const hair = appearance.hair_color;
  const style = appearance.facial_hair;

  const goateeY = -dims.ry * (0.8 + (face.chin - 0.5) * 0.3);

  return (
    <group position={position}>
      <mesh geometry={headGeo}>
        <meshStandardMaterial color={skin} side={DoubleSide} roughness={0.85} />
      </mesh>

      {[-1, 1].map((side) => (
        <mesh
          key={`ear${side}`}
          position={[side * L.earX, L.earY, 0]}
          scale={[L.earR * 0.35, L.earR, L.earR * 0.7]}
        >
          <Sphere />
          <meshStandardMaterial color={skin} roughness={0.85} />
        </mesh>
      ))}

      {[-1, 1].map((side) => (
        <group key={`eye${side}`} position={[side * L.eyeX, L.eyeY, L.eyeZ]} rotation={[0, 0, side * L.eyeTilt]}>
          <mesh scale={[L.eyeW, L.eyeH, L.eyeW * 0.55]}>
            <Sphere segments={16} />
            <meshStandardMaterial color={EYE_WHITE} roughness={0.4} />
          </mesh>
          <mesh position={[0, 0, L.eyeW * 0.3]} scale={[1, 1, 0.4]}>
            <sphereGeometry args={[L.irisR, 12, 10]} />
            <meshStandardMaterial color={IRIS} roughness={0.3} />
          </mesh>
        </group>
      ))}

      {[-1, 1].map((side) =>
        L.browSegments.map((seg, i) => (
          <mesh
            key={`brow${side}${i}`}
            position={[side * (L.eyeX + seg.dx), L.browY + seg.dy, seg.z]}
            rotation={[0, 0, side * seg.rot]}
          >
            <boxGeometry args={[seg.len, L.browThick, L.browThick]} />
            <meshStandardMaterial color={hair} roughness={1} />
          </mesh>
        )),
      )}

      {face.nose_shape === "rounded" ? (
        <mesh
          position={[0, L.noseY, L.noseZ + L.noseLen * 0.45]}
          scale={[L.noseW, L.noseW * 1.15, L.noseW * 0.95]}
        >
          <Sphere segments={14} />
          <meshStandardMaterial color={skin} roughness={0.85} />
        </mesh>
      ) : (
        <mesh position={[0, L.noseY, L.noseZ + L.noseLen / 2 - 0.002]} rotation={[Math.PI / 2, 0, 0]}>
          <coneGeometry args={[L.noseW * (face.nose_shape === "pointed" ? 0.75 : 1), L.noseLen, 12]} />
          <meshStandardMaterial color={skin} roughness={0.85} />
        </mesh>
      )}
      {[-1, 1].map((side) => (
        <mesh
          key={`wing${side}`}
          position={[side * L.noseW * 0.75, L.noseY - L.noseLen * 0.25, L.noseZ + L.noseLen * 0.15]}
          scale={[L.noseW * 0.38, L.noseW * 0.38, L.noseW * 0.38]}
        >
          <Sphere />
          <meshStandardMaterial color={skin} roughness={0.85} />
        </mesh>
      ))}

      <mesh position={[0, L.mouthY + L.lowerLipT * 0.1 + L.upperLipT * 0.6, L.mouthZ]} scale={[L.mouthW / 2, L.upperLipT, L.upperLipT * 1.2]}>
        <Sphere segments={14} />
        <meshStandardMaterial color={lipColor} roughness={0.6} />
      </mesh>
      <mesh position={[0, L.mouthY - L.lowerLipT * 0.7, L.mouthZ]} scale={[L.mouthW / 2.1, L.lowerLipT, L.lowerLipT * 1.2]}>
        <Sphere segments={14} />
        <meshStandardMaterial color={lipColor} roughness={0.6} />
      </mesh>

      <Hair dims={dims} face={face} appearance={appearance} />

      {style === "stubble" && (
        <mesh geometry={stubbleGeo}>
          <meshStandardMaterial color={hair} transparent opacity={0.32} depthWrite={false} side={DoubleSide} />
        </mesh>
      )}
      {style === "beard" && (
        <mesh geometry={beardGeo}>
          <meshStandardMaterial color={hair} roughness={1} side={DoubleSide} />
        </mesh>
      )}
      {(style === "moustache" || style === "goatee" || style === "beard") && (
        <mesh
          position={[0, L.mouthY + L.upperLipT * 1.5 + dims.ry * 0.025, L.mouthZ + L.upperLipT * 0.4]}
          scale={[L.mouthW * 0.5, L.upperLipT * 0.7, L.upperLipT]}
        >
          <Sphere segments={12} />
          <meshStandardMaterial color={hair} roughness={1} />
        </mesh>
      )}
      {style === "goatee" && (
        <mesh
          position={[0, goateeY, surfaceZ(dims, 0, goateeY) * 0.97]}
          scale={[L.mouthW * 0.28, dims.ry * 0.12, dims.ry * 0.12]}
        >
          <Sphere segments={12} />
          <meshStandardMaterial color={hair} roughness={1} />
        </mesh>
      )}
    </group>
  );
}
'@

W "frontend\components\avatar\ProfilePrefill.tsx" @'
"use client";

import { useEffect } from "react";
import { getMe } from "@/lib/api/account";
import { useSession } from "@/lib/auth/useSession";
import { useAvatarStore } from "@/lib/state/avatarStore";

// Signed-in people start from their saved height and weight. Does nothing for guests, and never
// overwrites changes the person has already made in the studio.
export default function ProfilePrefill() {
  const { session } = useSession();
  const token = session?.access_token;

  useEffect(() => {
    if (!token) return;
    let cancelled = false;
    getMe(token)
      .then((me) => {
        if (cancelled) return;
        const { height_cm, weight_kg } = me.measurements;
        const store = useAvatarStore.getState();
        if (height_cm !== null && weight_kg !== null && !store.dirty) {
          store.loadFromProfile(height_cm, weight_kg);
        }
      })
      .catch(() => {
        /* the studio still works with the default avatar */
      });
    return () => {
      cancelled = true;
    };
  }, [token]);

  return null;
}
'@

W "frontend\lib\avatar\headGeometry.test.ts" @'
import type { BufferGeometry } from "three";
import { describe, expect, it } from "vitest";
import {
  BEARD_REGION,
  HEAD_REGION,
  STUBBLE_REGION,
  computeHeadDims,
  createRegionGeometry,
  featureLayout,
  surfaceZ,
  updateRegionGeometry,
} from "./headGeometry";
import { DEFAULT_PARAMS, type FaceParams } from "./params";

const face = (patch: Partial<FaceParams> = {}): FaceParams => ({ ...DEFAULT_PARAMS.face, ...patch });
const dimsFor = (f: FaceParams) => computeHeadDims(1.72, f);

function positions(geo: BufferGeometry): Float32Array {
  return geo.getAttribute("position").array as Float32Array;
}

function build(f: FaceParams, region = HEAD_REGION, scale = 1) {
  const geo = createRegionGeometry(region);
  updateRegionGeometry(geo, dimsFor(f), f, scale);
  return positions(geo);
}

describe("head geometry", () => {
  it("has a fixed vertex count that does not change when sliders move", () => {
    const geo = createRegionGeometry(HEAD_REGION);
    const count = geo.getAttribute("position").count;
    updateRegionGeometry(geo, dimsFor(face()), face());
    updateRegionGeometry(geo, dimsFor(face({ jaw: 1, chin: 1 })), face({ jaw: 1, chin: 1 }));
    expect(geo.getAttribute("position").count).toBe(count);
    expect(count).toBe((HEAD_REGION.lat + 1) * (HEAD_REGION.lon + 1));
  });

  it("never produces NaN, even with every slider at an extreme", () => {
    for (const v of [0, 1]) {
      const f = face({
        face_width: v,
        face_length: v,
        forehead: v,
        jaw: v,
        chin: v,
        eye_size: v,
        eye_spacing: v,
        nose_width: v,
        lip_size: v,
      });
      for (const region of [HEAD_REGION, STUBBLE_REGION, BEARD_REGION]) {
        expect(Array.from(build(f, region)).every(Number.isFinite)).toBe(true);
      }
    }
  });

  it("makes the lower face wider with a wider jaw", () => {
    const widest = (f: FaceParams) => {
      const dims = dimsFor(f);
      const p = build(f);
      let max = 0;
      for (let i = 0; i < p.length; i += 3) {
        if (p[i + 1] < -0.5 * dims.ry) max = Math.max(max, Math.abs(p[i]));
      }
      return max;
    };
    expect(widest(face({ jaw: 0.9 }))).toBeGreaterThan(widest(face({ jaw: 0.1 })));
  });

  it("makes the chin lower with a longer chin", () => {
    const lowest = (f: FaceParams) => {
      const p = build(f);
      let min = 0;
      for (let i = 1; i < p.length; i += 3) min = Math.min(min, p[i]);
      return min;
    };
    expect(lowest(face({ chin: 1 }))).toBeLessThan(lowest(face({ chin: 0 })));
  });

  it("makes the head taller with a bigger forehead", () => {
    const top = (f: FaceParams) => {
      const p = build(f);
      let max = 0;
      for (let i = 1; i < p.length; i += 3) max = Math.max(max, p[i]);
      return max;
    };
    expect(top(face({ forehead: 1 }))).toBeGreaterThan(top(face({ forehead: 0 })));
  });

  it("makes a shell larger when the scale is above 1", () => {
    const reach = (scale: number) => {
      const p = build(face(), STUBBLE_REGION, scale);
      let max = 0;
      for (let i = 0; i < p.length; i += 3) max = Math.max(max, Math.abs(p[i]), Math.abs(p[i + 2]));
      return max;
    };
    expect(reach(1.07)).toBeGreaterThan(reach(1));
  });

  it("keeps the stubble and beard patches on the front of the lower face", () => {
    for (const region of [STUBBLE_REGION, BEARD_REGION]) {
      const p = build(face(), region);
      const dims = dimsFor(face());
      for (let i = 0; i < p.length; i += 3) {
        expect(p[i + 1]).toBeLessThan(0);
        expect(p[i + 2]).toBeGreaterThan(-0.2 * dims.rz);
      }
    }
  });
});

describe("head size", () => {
  it("is wider and longer with the width and length sliders", () => {
    expect(dimsFor(face({ face_width: 1 })).rx).toBeGreaterThan(dimsFor(face({ face_width: 0 })).rx);
    expect(dimsFor(face({ face_length: 1 })).ry).toBeGreaterThan(dimsFor(face({ face_length: 0 })).ry);
  });

  it("scales with body height", () => {
    expect(computeHeadDims(1.9, face()).ry).toBeGreaterThan(computeHeadDims(1.5, face()).ry);
  });

  it("has a surface that is highest in the centre and zero at the edge", () => {
    const d = dimsFor(face());
    expect(surfaceZ(d, 0, 0)).toBeCloseTo(d.rz, 6);
    expect(surfaceZ(d, d.rx, 0)).toBeCloseTo(0, 6);
    expect(surfaceZ(d, d.rx * 2, 0)).toBe(0);
  });
});

describe("featureLayout", () => {
  it("moves the eyes apart with the spacing slider", () => {
    const near = featureLayout(face({ eye_spacing: 0 }), dimsFor(face({ eye_spacing: 0 })));
    const far = featureLayout(face({ eye_spacing: 1 }), dimsFor(face({ eye_spacing: 1 })));
    expect(far.eyeX).toBeGreaterThan(near.eyeX);
  });

  it("makes the eyes bigger with the size slider and narrower with the narrow shape", () => {
    const small = featureLayout(face({ eye_size: 0 }), dimsFor(face()));
    const big = featureLayout(face({ eye_size: 1 }), dimsFor(face()));
    expect(big.eyeW).toBeGreaterThan(small.eyeW);

    const round = featureLayout(face({ eye_shape: "round" }), dimsFor(face()));
    const narrow = featureLayout(face({ eye_shape: "narrow" }), dimsFor(face()));
    expect(narrow.eyeH).toBeLessThan(round.eyeH);
  });

  it("tilts almond eyes and not round ones", () => {
    expect(featureLayout(face({ eye_shape: "almond" }), dimsFor(face())).eyeTilt).toBeGreaterThan(0);
    expect(featureLayout(face({ eye_shape: "round" }), dimsFor(face())).eyeTilt).toBe(0);
  });

  it("makes the nose wider with the width slider and longer when pointed", () => {
    const thin = featureLayout(face({ nose_width: 0 }), dimsFor(face()));
    const wide = featureLayout(face({ nose_width: 1 }), dimsFor(face()));
    expect(wide.noseW).toBeGreaterThan(thin.noseW);
    const pointed = featureLayout(face({ nose_shape: "pointed" }), dimsFor(face()));
    const rounded = featureLayout(face({ nose_shape: "rounded" }), dimsFor(face()));
    expect(pointed.noseLen).toBeGreaterThan(rounded.noseLen);
  });

  it("makes full lips thicker than thin lips, and bigger with the size slider", () => {
    const full = featureLayout(face({ lip_shape: "full" }), dimsFor(face()));
    const thin = featureLayout(face({ lip_shape: "thin" }), dimsFor(face()));
    expect(full.lowerLipT).toBeGreaterThan(thin.lowerLipT);
    const small = featureLayout(face({ lip_size: 0 }), dimsFor(face()));
    const big = featureLayout(face({ lip_size: 1 }), dimsFor(face()));
    expect(big.lowerLipT).toBeGreaterThan(small.lowerLipT);
  });

  it("keeps every feature inside the head and in front of it", () => {
    for (const v of [0, 0.5, 1]) {
      const f = face({ eye_spacing: v, eye_size: v, nose_width: v, lip_size: v, face_width: v });
      const d = dimsFor(f);
      const L = featureLayout(f, d);
      expect(L.eyeX + L.eyeW).toBeLessThan(d.rx);
      expect(L.eyeZ).toBeGreaterThan(0);
      expect(L.mouthZ).toBeGreaterThan(0);
      expect(L.noseZ).toBeGreaterThan(0);
      expect(L.mouthW / 2).toBeLessThan(d.rx);
      for (const seg of L.browSegments) expect(seg.z).toBeGreaterThan(0);
    }
  });

  it("places the features in order from top to bottom: brows, eyes, nose, mouth", () => {
    const L = featureLayout(face(), dimsFor(face()));
    expect(L.browY).toBeGreaterThan(L.eyeY);
    expect(L.eyeY).toBeGreaterThan(L.noseY);
    expect(L.noseY).toBeGreaterThan(L.mouthY);
  });

  it("places the two brow segments side by side, symmetric for straight and arched brows", () => {
    for (const shape of ["straight", "soft_arch"] as const) {
      const L = featureLayout(face({ eyebrow_shape: shape }), dimsFor(face()));
      const [a, b] = L.browSegments;
      expect(b.dx).toBeGreaterThan(a.dx);
      expect(a.dx + b.dx).toBeCloseTo(0, 2);
    }
    const flat = featureLayout(face({ eyebrow_shape: "straight" }), dimsFor(face())).browSegments;
    expect(flat[0].dy).toBe(0);
    expect(flat[1].dy).toBe(0);
    const arch = featureLayout(face({ eyebrow_shape: "soft_arch" }), dimsFor(face())).browSegments;
    expect(arch[0].dy).toBeGreaterThan(0);
    expect(arch[0].dy).toBeCloseTo(arch[1].dy, 6);
    const angled = featureLayout(face({ eyebrow_shape: "angled" }), dimsFor(face())).browSegments;
    expect(angled[1].dy).toBeGreaterThan(angled[0].dy);
    expect(angled[0].dy + angled[1].dy).toBeCloseTo(0, 6);
  });

  it("builds two brow segments that form an arch or a straight line", () => {
    const arch = featureLayout(face({ eyebrow_shape: "soft_arch" }), dimsFor(face()));
    expect(arch.browSegments).toHaveLength(2);
    expect(arch.browSegments[0].rot).toBeGreaterThan(0);
    expect(arch.browSegments[1].rot).toBeLessThan(0);
    const flat = featureLayout(face({ eyebrow_shape: "straight" }), dimsFor(face()));
    expect(flat.browSegments[0].rot).toBe(0);
    expect(flat.browSegments[1].rot).toBe(0);
  });
});
'@

W "frontend\lib\avatar\headGeometry.ts" @'
import * as THREE from "three";
import { type FaceParams, clamp } from "./params";

export interface HeadDims {
  rx: number;
  ry: number;
  rz: number;
}

// Head size in metres from the body height (metres) and the face width / length sliders.
export function computeHeadDims(heightM: number, face: FaceParams): HeadDims {
  return {
    rx: 0.055 * heightM * (1 + (face.face_width - 0.5) * 0.4),
    ry: 0.065 * heightM * (1 + (face.face_length - 0.5) * 0.4),
    rz: 0.062 * heightM,
  };
}

// Height of a point on the plain (undeformed) head surface in front of (x, y). Used to sit the
// facial features on the head.
export function surfaceZ(dims: HeadDims, x: number, y: number): number {
  const v = 1 - (x / dims.rx) ** 2 - (y / dims.ry) ** 2;
  return dims.rz * Math.sqrt(Math.max(0, v));
}

// ---------------- deformable sphere region ----------------

export interface RegionSpec {
  lat: number;
  lon: number;
  theta0: number; // polar angle from the top, radians
  theta1: number;
  phi0: number; // around the head; PI/2 is straight ahead (+z)
  phi1: number;
}

export const HEAD_REGION: RegionSpec = {
  lat: 24,
  lon: 32,
  theta0: 0,
  theta1: Math.PI,
  phi0: 0,
  phi1: Math.PI * 2,
};

// Lower-face patches used for stubble and beard. They are deformed exactly like the head, so
// they follow the jaw and chin sliders.
export const STUBBLE_REGION: RegionSpec = {
  lat: 10,
  lon: 20,
  theta0: Math.PI * 0.6,
  theta1: Math.PI * 0.97,
  phi0: Math.PI / 2 - 1.0,
  phi1: Math.PI / 2 + 1.0,
};

export const BEARD_REGION: RegionSpec = {
  lat: 12,
  lon: 24,
  theta0: Math.PI * 0.7,
  theta1: Math.PI * 0.99,
  phi0: Math.PI / 2 - 1.35,
  phi1: Math.PI / 2 + 1.35,
};

export function createRegionGeometry(spec: RegionSpec): THREE.BufferGeometry {
  const cols = spec.lon + 1;
  const verts = (spec.lat + 1) * cols;
  const unit = new Float32Array(verts * 3);
  let k = 0;
  for (let i = 0; i <= spec.lat; i++) {
    const theta = spec.theta0 + ((spec.theta1 - spec.theta0) * i) / spec.lat;
    for (let j = 0; j <= spec.lon; j++) {
      const phi = spec.phi0 + ((spec.phi1 - spec.phi0) * j) / spec.lon;
      unit[k++] = -Math.cos(phi) * Math.sin(theta);
      unit[k++] = Math.cos(theta);
      unit[k++] = Math.sin(phi) * Math.sin(theta);
    }
  }

  const geo = new THREE.BufferGeometry();
  geo.setAttribute("position", new THREE.BufferAttribute(new Float32Array(verts * 3), 3));
  const indices: number[] = [];
  for (let i = 0; i < spec.lat; i++) {
    for (let j = 0; j < spec.lon; j++) {
      const a = i * cols + j;
      const b = a + cols;
      indices.push(a, b, a + 1, b, b + 1, a + 1);
    }
  }
  geo.setIndex(indices);
  geo.userData.unit = unit;
  return geo;
}

const smooth = (t: number) => {
  const c = clamp(t, 0, 1);
  return c * c * (3 - 2 * c);
};

// Moves the existing vertices in place (nothing is rebuilt). `scale` > 1 makes a shell that sits
// just outside the head (stubble, beard).
export function updateRegionGeometry(
  geo: THREE.BufferGeometry,
  dims: HeadDims,
  face: FaceParams,
  scale = 1,
): void {
  const unit = geo.userData.unit as Float32Array;
  const pos = geo.getAttribute("position") as THREE.BufferAttribute;
  const jawMul = 0.72 + face.jaw * 0.5; // width of the lower face
  const chinExt = (face.chin - 0.5) * 0.3; // chin length, as a share of the head height
  const foreheadExt = (face.forehead - 0.5) * 0.25;

  for (let v = 0; v < pos.count; v++) {
    const nx = unit[v * 3];
    const ny = unit[v * 3 + 1];
    const nz = unit[v * 3 + 2];
    let x = nx * dims.rx;
    let y = ny * dims.ry;
    let z = nz * dims.rz;

    if (ny < 0) {
      const t = smooth((-ny - 0.25) / 0.75);
      x *= 1 + (jawMul - 1) * t;
    }
    if (ny < -0.55) {
      const t = smooth((-ny - 0.55) / 0.45);
      y -= chinExt * dims.ry * t;
      z += chinExt * dims.rz * 0.4 * t * Math.max(nz, 0);
    }
    if (ny > 0.3) {
      const t = smooth((ny - 0.3) / 0.7);
      y += foreheadExt * dims.ry * t;
      x *= 1 + foreheadExt * 0.5 * t;
    }
    pos.setXYZ(v, x * scale, y * scale, z * scale);
  }
  pos.needsUpdate = true;
  geo.computeVertexNormals();
  geo.computeBoundingSphere();
}

// ---------------- facial features ----------------

export interface BrowSegment {
  dx: number; // distance outward from the eye centre
  dy: number;
  rot: number; // radians, as seen on the right-hand side; mirrored for the left
  len: number;
  z: number;
}

export interface FeatureLayout {
  eyeX: number;
  eyeY: number;
  eyeZ: number;
  eyeW: number;
  eyeH: number;
  eyeTilt: number;
  irisR: number;
  browY: number;
  browThick: number;
  browSegments: BrowSegment[];
  noseY: number;
  noseZ: number;
  noseW: number;
  noseLen: number;
  mouthY: number;
  mouthZ: number;
  mouthW: number;
  upperLipT: number;
  lowerLipT: number;
  earX: number;
  earY: number;
  earR: number;
}

const EYE_HEIGHT = { round: 1.0, almond: 0.72, narrow: 0.5 } as const;
const EYE_TILT = { round: 0, almond: 0.14, narrow: 0.08 } as const;
const BROW_ANGLES = {
  straight: [0, 0],
  soft_arch: [0.22, -0.22],
  angled: [0.28, 0.28],
} as const;
const NOSE_LEN = { straight: 0.22, rounded: 0.2, pointed: 0.3 } as const;
const LIP_SCALE = { balanced: 1, full: 1.35, thin: 0.6 } as const;
const LIP_UPPER = { balanced: 0.75, full: 1.0, thin: 1.0 } as const;
const LIP_WIDTH = { balanced: 1, full: 0.95, thin: 1.1 } as const;

export function featureLayout(face: FaceParams, dims: HeadDims): FeatureLayout {
  const u = dims.ry;

  const eyeX = dims.rx * (0.3 + face.eye_spacing * 0.22);
  const eyeY = u * 0.1;
  const eyeW = u * (0.1 + 0.07 * face.eye_size);
  const eyeH = eyeW * EYE_HEIGHT[face.eye_shape];
  const eyeZ = surfaceZ(dims, eyeX, eyeY) - eyeW * 0.15;

  const browY = eyeY + eyeH + u * 0.1;
  const browW = eyeW * 1.7;
  const browThick = u * 0.035;
  const [a1, a2] = BROW_ANGLES[face.eyebrow_shape];
  const half = browW / 2;
  const p1x = -half + half * Math.cos(a1);
  const p1y = half * Math.sin(a1);
  const p2y = p1y + half * Math.sin(a2);
  const shift = -p2y / 2; // keep the brow centred on browY
  const browSegments: BrowSegment[] = [
    {
      dx: (-half + p1x) / 2,
      dy: p1y / 2 + shift,
      rot: a1,
      len: half,
      z: 0,
    },
    {
      dx: p1x + (half * Math.cos(a2)) / 2,
      dy: (p1y + p2y) / 2 + shift,
      rot: a2,
      len: half,
      z: 0,
    },
  ];
  for (const seg of browSegments) {
    seg.z = surfaceZ(dims, eyeX + seg.dx, browY + seg.dy) + browThick * 0.3;
  }

  const noseY = -u * 0.14;
  const noseW = u * (0.075 + 0.08 * face.nose_width);
  const noseLen = u * NOSE_LEN[face.nose_shape];
  const noseZ = surfaceZ(dims, 0, noseY);

  const mouthY = -u * 0.44;
  const lipT = u * (0.03 + 0.05 * face.lip_size) * LIP_SCALE[face.lip_shape];
  const mouthW = u * (0.2 + 0.06 * face.lip_size) * LIP_WIDTH[face.lip_shape];
  const mouthZ = surfaceZ(dims, 0, mouthY) - lipT * 0.2;

  return {
    eyeX,
    eyeY,
    eyeZ,
    eyeW,
    eyeH,
    eyeTilt: EYE_TILT[face.eye_shape],
    irisR: Math.min(eyeW, eyeH) * 0.62,
    browY,
    browThick,
    browSegments,
    noseY,
    noseZ,
    noseW,
    noseLen,
    mouthY,
    mouthZ,
    mouthW,
    upperLipT: lipT * LIP_UPPER[face.lip_shape],
    lowerLipT: lipT,
    earX: dims.rx * 0.97,
    earY: -u * 0.02,
    earR: u * 0.2,
  };
}
'@

W "frontend\lib\avatar\options.ts" @'
export interface Option {
  value: string;
  label: string;
}

export const BODY_SHAPE_OPTIONS: Option[] = [
  { value: "rectangle", label: "Rectangle" },
  { value: "hourglass", label: "Hourglass" },
  { value: "pear", label: "Pear" },
  { value: "apple", label: "Apple" },
  { value: "inverted_triangle", label: "Inverted triangle" },
  { value: "athletic", label: "Athletic" },
];

export const FACE_SHAPE_OPTIONS: Option[] = [
  { value: "oval", label: "Oval" },
  { value: "round", label: "Round" },
  { value: "square", label: "Square" },
  { value: "heart", label: "Heart" },
  { value: "long", label: "Long" },
];

export const EYE_SHAPE_OPTIONS: Option[] = [
  { value: "round", label: "Round" },
  { value: "almond", label: "Almond" },
  { value: "narrow", label: "Narrow" },
];

export const BROW_SHAPE_OPTIONS: Option[] = [
  { value: "straight", label: "Straight" },
  { value: "soft_arch", label: "Soft arch" },
  { value: "angled", label: "Angled" },
];

export const NOSE_SHAPE_OPTIONS: Option[] = [
  { value: "straight", label: "Straight" },
  { value: "rounded", label: "Rounded" },
  { value: "pointed", label: "Pointed" },
];

export const LIP_SHAPE_OPTIONS: Option[] = [
  { value: "balanced", label: "Balanced" },
  { value: "full", label: "Full" },
  { value: "thin", label: "Thin" },
];

export const HAIR_STYLE_OPTIONS: Option[] = [
  { value: "bald", label: "Bald" },
  { value: "buzz", label: "Buzz cut" },
  { value: "short", label: "Short" },
  { value: "medium", label: "Medium" },
  { value: "long", label: "Long" },
];

export const FACIAL_HAIR_OPTIONS: Option[] = [
  { value: "none", label: "None" },
  { value: "stubble", label: "Stubble" },
  { value: "moustache", label: "Moustache" },
  { value: "goatee", label: "Goatee" },
  { value: "beard", label: "Beard" },
];

export const SKIN_TONES = ["#F1D3BC", "#E0B48F", "#C68642", "#A0693F", "#7A4A2A", "#4B2E1E"];
export const HAIR_COLORS = ["#0E0A08", "#2B1B12", "#5A3825", "#8A5A2B", "#C9A15A", "#8E8E8E", "#B5472F"];
'@

W "frontend\lib\avatar\params.test.ts" @'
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
'@

W "frontend\lib\avatar\params.ts" @'
export const BODY_SHAPES = [
  "custom",
  "rectangle",
  "hourglass",
  "pear",
  "apple",
  "inverted_triangle",
  "athletic",
] as const;
export const FACE_SHAPES = ["custom", "oval", "round", "square", "heart", "long"] as const;
export const EYE_SHAPES = ["round", "almond", "narrow"] as const;
export const BROW_SHAPES = ["straight", "soft_arch", "angled"] as const;
export const NOSE_SHAPES = ["straight", "rounded", "pointed"] as const;
export const LIP_SHAPES = ["balanced", "full", "thin"] as const;
export const HAIR_STYLES = ["bald", "buzz", "short", "medium", "long"] as const;
export const FACIAL_HAIR_STYLES = ["none", "stubble", "moustache", "goatee", "beard"] as const;

export type BodyShape = (typeof BODY_SHAPES)[number];
export type FaceShape = (typeof FACE_SHAPES)[number];
export type EyeShape = (typeof EYE_SHAPES)[number];
export type BrowShape = (typeof BROW_SHAPES)[number];
export type NoseShape = (typeof NOSE_SHAPES)[number];
export type LipShape = (typeof LIP_SHAPES)[number];
export type HairStyle = (typeof HAIR_STYLES)[number];
export type FacialHair = (typeof FACIAL_HAIR_STYLES)[number];

export interface BodyParams {
  height_cm: number;
  weight_kg: number;
  shoulder_cm: number;
  chest_cm: number;
  waist_cm: number;
  hip_cm: number;
  arm_ratio: number;
  leg_ratio: number;
  torso_ratio: number;
  body_shape: BodyShape;
}
export type NumericBodyKey = Exclude<keyof BodyParams, "body_shape">;

export interface FaceParams {
  face_shape: FaceShape;
  face_width: number;
  face_length: number;
  forehead: number;
  jaw: number;
  chin: number;
  eye_shape: EyeShape;
  eye_size: number;
  eye_spacing: number;
  eyebrow_shape: BrowShape;
  nose_shape: NoseShape;
  nose_width: number;
  lip_shape: LipShape;
  lip_size: number;
}
export type NumericFaceKey =
  | "face_width"
  | "face_length"
  | "forehead"
  | "jaw"
  | "chin"
  | "eye_size"
  | "eye_spacing"
  | "nose_width"
  | "lip_size";
export type EnumFaceKey = "eye_shape" | "eyebrow_shape" | "nose_shape" | "lip_shape";

export interface AppearanceParams {
  skin_tone: string;
  hair_style: HairStyle;
  hair_length: number;
  hair_color: string;
  facial_hair: FacialHair;
}

export interface AvatarParams {
  schema_version: 2;
  body: BodyParams;
  face: FaceParams;
  appearance: AppearanceParams;
}

export const DEFAULT_PARAMS: AvatarParams = {
  schema_version: 2,
  body: {
    height_cm: 172,
    weight_kg: 68,
    shoulder_cm: 44,
    chest_cm: 94,
    waist_cm: 80,
    hip_cm: 96,
    arm_ratio: 0.5,
    leg_ratio: 0.5,
    torso_ratio: 0.5,
    body_shape: "custom",
  },
  face: {
    face_shape: "custom",
    face_width: 0.5,
    face_length: 0.5,
    forehead: 0.5,
    jaw: 0.5,
    chin: 0.5,
    eye_shape: "round",
    eye_size: 0.5,
    eye_spacing: 0.5,
    eyebrow_shape: "straight",
    nose_shape: "straight",
    nose_width: 0.5,
    lip_shape: "balanced",
    lip_size: 0.5,
  },
  appearance: {
    skin_tone: "#C68642",
    hair_style: "short",
    hair_length: 0.5,
    hair_color: "#2B1B12",
    facial_hair: "none",
  },
};

export const BODY_LIMITS: Record<
  NumericBodyKey,
  { min: number; max: number; step: number; label: string; unit: string }
> = {
  height_cm: { min: 140, max: 210, step: 1, label: "Height", unit: "cm" },
  weight_kg: { min: 35, max: 160, step: 1, label: "Weight", unit: "kg" },
  shoulder_cm: { min: 34, max: 60, step: 1, label: "Shoulder width", unit: "cm" },
  chest_cm: { min: 70, max: 140, step: 1, label: "Chest", unit: "cm" },
  waist_cm: { min: 55, max: 130, step: 1, label: "Waist", unit: "cm" },
  hip_cm: { min: 70, max: 145, step: 1, label: "Hips", unit: "cm" },
  arm_ratio: { min: 0, max: 1, step: 0.01, label: "Arm length", unit: "" },
  leg_ratio: { min: 0, max: 1, step: 0.01, label: "Leg length", unit: "" },
  torso_ratio: { min: 0, max: 1, step: 0.01, label: "Torso length", unit: "" },
};

export const FACE_LIMITS: Record<
  NumericFaceKey,
  { min: number; max: number; step: number; label: string }
> = {
  face_width: { min: 0, max: 1, step: 0.01, label: "Face width" },
  face_length: { min: 0, max: 1, step: 0.01, label: "Face length" },
  forehead: { min: 0, max: 1, step: 0.01, label: "Forehead size" },
  jaw: { min: 0, max: 1, step: 0.01, label: "Jawline width" },
  chin: { min: 0, max: 1, step: 0.01, label: "Chin length" },
  eye_size: { min: 0, max: 1, step: 0.01, label: "Eye size" },
  eye_spacing: { min: 0, max: 1, step: 0.01, label: "Eye spacing" },
  nose_width: { min: 0, max: 1, step: 0.01, label: "Nose width" },
  lip_size: { min: 0, max: 1, step: 0.01, label: "Lip size" },
};

export const HAIR_LENGTH_LIMIT = { min: 0, max: 1, step: 0.01, label: "Hair length" };

export function clamp(v: number, min: number, max: number): number {
  return Math.min(max, Math.max(min, v));
}

export function clampBody(b: BodyParams): BodyParams {
  const out: BodyParams = { ...b };
  for (const k of Object.keys(BODY_LIMITS) as NumericBodyKey[]) {
    out[k] = clamp(b[k], BODY_LIMITS[k].min, BODY_LIMITS[k].max);
  }
  return out;
}

// BMI = weight (kg) / height (m)^2. Display only, never used alone for styling.
export function calcBmi(weightKg: number, heightCm: number): number {
  const h = heightCm / 100;
  return weightKg / (h * h);
}

// ---------- reading saved or untrusted avatar data (also upgrades version 1) ----------

function isRecord(v: unknown): v is Record<string, unknown> {
  return typeof v === "object" && v !== null && !Array.isArray(v);
}

function num(v: unknown, fallback: number, min: number, max: number): number {
  return typeof v === "number" && Number.isFinite(v) ? clamp(v, min, max) : fallback;
}

function oneOf<T extends string>(v: unknown, allowed: readonly T[], fallback: T): T {
  return typeof v === "string" && (allowed as readonly string[]).includes(v) ? (v as T) : fallback;
}

const HEX = /^#[0-9a-fA-F]{6}$/;
function hex(v: unknown, fallback: string): string {
  return typeof v === "string" && HEX.test(v) ? v : fallback;
}

export function migrateParams(input: unknown): AvatarParams {
  const d: AvatarParams = JSON.parse(JSON.stringify(DEFAULT_PARAMS));
  if (!isRecord(input)) return d;
  const b = isRecord(input.body) ? input.body : {};
  const f = isRecord(input.face) ? input.face : {};
  const a = isRecord(input.appearance) ? input.appearance : {};

  const body: BodyParams = { ...d.body };
  for (const k of Object.keys(BODY_LIMITS) as NumericBodyKey[]) {
    body[k] = num(b[k], d.body[k], BODY_LIMITS[k].min, BODY_LIMITS[k].max);
  }
  body.body_shape = oneOf(b.body_shape, BODY_SHAPES, d.body.body_shape);

  const face: FaceParams = {
    face_shape: oneOf(f.face_shape, FACE_SHAPES, d.face.face_shape),
    face_width: num(f.face_width, d.face.face_width, 0, 1),
    face_length: num(f.face_length, d.face.face_length, 0, 1),
    forehead: num(f.forehead, d.face.forehead, 0, 1),
    jaw: num(f.jaw, d.face.jaw, 0, 1),
    chin: num(f.chin, d.face.chin, 0, 1),
    eye_shape: oneOf(f.eye_shape, EYE_SHAPES, d.face.eye_shape),
    eye_size: num(f.eye_size, d.face.eye_size, 0, 1),
    eye_spacing: num(f.eye_spacing, d.face.eye_spacing, 0, 1),
    eyebrow_shape: oneOf(f.eyebrow_shape, BROW_SHAPES, d.face.eyebrow_shape),
    nose_shape: oneOf(f.nose_shape, NOSE_SHAPES, d.face.nose_shape),
    nose_width: num(f.nose_width, d.face.nose_width, 0, 1),
    lip_shape: oneOf(f.lip_shape, LIP_SHAPES, d.face.lip_shape),
    lip_size: num(f.lip_size, d.face.lip_size, 0, 1),
  };

  const appearance: AppearanceParams = {
    skin_tone: hex(a.skin_tone, d.appearance.skin_tone),
    hair_style: oneOf(a.hair_style, HAIR_STYLES, d.appearance.hair_style),
    hair_length: num(a.hair_length, d.appearance.hair_length, 0, 1),
    hair_color: hex(a.hair_color, d.appearance.hair_color),
    facial_hair: oneOf(a.facial_hair, FACIAL_HAIR_STYLES, d.appearance.facial_hair),
  };

  return { schema_version: 2, body, face, appearance };
}
'@

W "frontend\lib\avatar\presets.test.ts" @'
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
'@

W "frontend\lib\avatar\presets.ts" @'
import {
  BODY_LIMITS,
  type BodyParams,
  type BodyShape,
  type FaceParams,
  type FaceShape,
  calcBmi,
  clamp,
} from "./params";

type NamedBodyShape = Exclude<BodyShape, "custom">;
type NamedFaceShape = Exclude<FaceShape, "custom">;

// Typical measurements at BMI 22; presets scale these.
const BASE = { shoulder: 42, chest: 92, waist: 78, hip: 94 };

const BODY_SHAPE_FACTORS: Record<
  NamedBodyShape,
  { shoulder: number; chest: number; waist: number; hip: number }
> = {
  rectangle: { shoulder: 1.0, chest: 1.0, waist: 0.97, hip: 1.0 },
  hourglass: { shoulder: 0.98, chest: 1.04, waist: 0.8, hip: 1.06 },
  pear: { shoulder: 0.92, chest: 0.94, waist: 0.85, hip: 1.14 },
  apple: { shoulder: 1.0, chest: 1.04, waist: 1.06, hip: 0.98 },
  inverted_triangle: { shoulder: 1.12, chest: 1.12, waist: 0.88, hip: 0.92 },
  athletic: { shoulder: 1.1, chest: 1.08, waist: 0.84, hip: 0.98 },
};

export function sizeFactor(weightKg: number, heightCm: number): number {
  const bmi = calcBmi(weightKg, heightCm);
  if (!Number.isFinite(bmi) || bmi <= 0) return 1;
  return clamp(Math.sqrt(bmi / 22), 0.85, 1.35);
}

export type BodyShapeValues = Pick<BodyParams, "shoulder_cm" | "chest_cm" | "waist_cm" | "hip_cm">;

// Circumferences for a named body shape, sized from the person's weight and height.
// BMI is only used to scale overall size; the shape comes from the preset ratios.
export function applyBodyShape(
  shape: NamedBodyShape,
  weightKg: number,
  heightCm: number,
): BodyShapeValues {
  const s = sizeFactor(weightKg, heightCm);
  const f = BODY_SHAPE_FACTORS[shape];
  const fit = (value: number, key: "shoulder_cm" | "chest_cm" | "waist_cm" | "hip_cm") =>
    Math.round(clamp(value, BODY_LIMITS[key].min, BODY_LIMITS[key].max));
  return {
    shoulder_cm: fit(BASE.shoulder * s * f.shoulder, "shoulder_cm"),
    chest_cm: fit(BASE.chest * s * f.chest, "chest_cm"),
    waist_cm: fit(BASE.waist * s * f.waist, "waist_cm"),
    hip_cm: fit(BASE.hip * s * f.hip, "hip_cm"),
  };
}

export type FaceShapeValues = Pick<
  FaceParams,
  "face_width" | "face_length" | "jaw" | "chin" | "forehead"
>;

export const FACE_SHAPE_PRESETS: Record<NamedFaceShape, FaceShapeValues> = {
  oval: { face_width: 0.5, face_length: 0.55, jaw: 0.45, chin: 0.5, forehead: 0.5 },
  round: { face_width: 0.7, face_length: 0.4, jaw: 0.35, chin: 0.35, forehead: 0.5 },
  square: { face_width: 0.65, face_length: 0.45, jaw: 0.85, chin: 0.55, forehead: 0.55 },
  heart: { face_width: 0.55, face_length: 0.55, jaw: 0.2, chin: 0.7, forehead: 0.7 },
  long: { face_width: 0.35, face_length: 0.8, jaw: 0.5, chin: 0.6, forehead: 0.55 },
};

export function applyFaceShape(shape: NamedFaceShape): FaceShapeValues {
  return { ...FACE_SHAPE_PRESETS[shape] };
}
'@

W "frontend\lib\state\avatarStore.test.ts" @'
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
'@

W "frontend\lib\state\avatarStore.ts" @'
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
'@

Push-Location (Join-Path $root "frontend")

Write-Host "[2/3] Checking TypeScript types (npx tsc --noEmit)..." -ForegroundColor Cyan
& npx.cmd tsc --noEmit
$typesOk = ($LASTEXITCODE -eq 0)

Write-Host "[3/3] Running frontend tests..." -ForegroundColor Cyan
& npm.cmd test
$testsOk = ($LASTEXITCODE -eq 0)
Pop-Location

function Show($label, $ok) { Write-Host ($label + ": " + $(if ($ok) { "PASSED" } else { "FAILED" })) }
Write-Host ""
Write-Host "================ RESULT ================" -ForegroundColor Cyan
Show "TypeScript type check " $typesOk
Show "Frontend tests       " $testsOk
Write-Host ""
Write-Host "NEXT STEPS" -ForegroundColor Yellow
Write-Host "1. Restart the frontend: cd frontend ; npm run dev   (the backend is unchanged)."
Write-Host "2. Open http://localhost:3000/studio and try the Face, Body and Hair & skin tabs."
Write-Host "3. Then: git add . ; git commit -m 'feat: sprint 4 avatar studio' ; git push"
