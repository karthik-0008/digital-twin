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