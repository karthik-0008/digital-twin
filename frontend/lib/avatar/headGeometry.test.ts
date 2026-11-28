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