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