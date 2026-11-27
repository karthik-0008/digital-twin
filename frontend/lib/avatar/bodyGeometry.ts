import * as THREE from "three";
import type { BodyParams } from "./params";
import { clampBody } from "./params";

export const RINGS = 24;
export const SEGMENTS = 32;
const DEPTH_RATIO = 0.6;

// Convert a circumference (cm) to ellipse half-width (a) and half-depth (b) in metres.
export function circToRadii(circCm: number) {
  const mean = circCm / 100 / (2 * Math.PI);
  const a = mean / Math.sqrt((1 + DEPTH_RATIO ** 2) / 2);
  return { a, b: a * DEPTH_RATIO };
}

interface Key {
  t: number;
  a: number;
  b: number;
}

export function computeLayout(input: BodyParams) {
  const p = clampBody(input);
  const H = p.height_cm / 100;
  const s = H / 1.72;
  const hipFrac = 0.47 + (p.leg_ratio - 0.5) * 0.08;
  const T = 0.33 + (p.torso_ratio - 0.5) * 0.06;
  const hipY = hipFrac * H;
  const torsoH = T * H;
  const shY = hipY + torsoH;
  const neckBaseY = hipY + torsoH * 1.1;

  const hip = circToRadii(p.hip_cm);
  const waist = circToRadii(p.waist_cm);
  const chest = circToRadii(p.chest_cm);
  const sh = { a: p.shoulder_cm / 200, b: chest.b * 0.85 };
  const neck = { a: 0.05 * s, b: 0.045 * s };

  const keys: Key[] = [
    { t: 0, a: hip.a * 0.95, b: hip.b * 0.95 },
    { t: 0.12, a: hip.a, b: hip.b },
    { t: 0.5, a: waist.a, b: waist.b },
    { t: 0.78, a: chest.a, b: chest.b },
    { t: 1.0, a: sh.a, b: sh.b },
    { t: 1.05, a: sh.a * 0.45, b: sh.b * 0.65 },
    { t: 1.1, a: neck.a, b: neck.b },
  ];

  return { p, H, s, hipY, shY, neckBaseY, torsoH, keys, hip, sh, neck };
}

function sampleKeys(keys: Key[], i: number) {
  const t = keys[0].t + (keys[keys.length - 1].t - keys[0].t) * (i / (RINGS - 1));
  let k = 0;
  while (k < keys.length - 2 && t > keys[k + 1].t) k++;
  const k0 = keys[k];
  const k1 = keys[k + 1];
  const u = (t - k0.t) / (k1.t - k0.t);
  const e = u * u * (3 - 2 * u);
  return {
    t,
    a: k0.a + (k1.a - k0.a) * e,
    b: k0.b + (k1.b - k0.b) * e,
  };
}

// Creates the torso mesh ONCE with a fixed vertex count.
export function createBodyGeometry(): THREE.BufferGeometry {
  const geo = new THREE.BufferGeometry();
  const vertCount = RINGS * (SEGMENTS + 1);
  geo.setAttribute(
    "position",
    new THREE.BufferAttribute(new Float32Array(vertCount * 3), 3)
  );
  const indices: number[] = [];
  for (let i = 0; i < RINGS - 1; i++) {
    for (let j = 0; j < SEGMENTS; j++) {
      const a = i * (SEGMENTS + 1) + j;
      const b = a + SEGMENTS + 1;
      indices.push(a, b, a + 1, b, b + 1, a + 1);
    }
  }
  geo.setIndex(indices);
  return geo;
}

// Moves existing vertices in place (no new geometry is created).
export function updateBodyGeometry(geo: THREE.BufferGeometry, body: BodyParams) {
  const { keys, hipY, torsoH } = computeLayout(body);
  const pos = geo.getAttribute("position") as THREE.BufferAttribute;
  for (let i = 0; i < RINGS; i++) {
    const r = sampleKeys(keys, i);
    const y = hipY + r.t * torsoH;
    for (let j = 0; j <= SEGMENTS; j++) {
      const phi = (j / SEGMENTS) * Math.PI * 2;
      pos.setXYZ(i * (SEGMENTS + 1) + j, r.a * Math.sin(phi), y, r.b * Math.cos(phi));
    }
  }
  pos.needsUpdate = true;
  geo.computeVertexNormals();
  geo.computeBoundingSphere();
}