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