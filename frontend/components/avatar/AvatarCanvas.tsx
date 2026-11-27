"use client";
import { Canvas, useThree } from "@react-three/fiber";
import { OrbitControls } from "@react-three/drei";
import { useEffect, useMemo, useRef } from "react";
import type { OrbitControls as OrbitControlsImpl } from "three-stdlib";
import { useAvatarStore } from "@/lib/state/avatarStore";
import {
  computeLayout,
  createBodyGeometry,
  updateBodyGeometry,
} from "@/lib/avatar/bodyGeometry";

function Body() {
  const body = useAvatarStore((s) => s.params.body);
  const skin = useAvatarStore((s) => s.params.appearance.skin_tone);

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
  const legR = L.hip.a * 0.48;
  const legLen = L.hipY;
  const armR = 0.038 * L.s;
  const armLen = 0.34 * L.H * (0.8 + 0.4 * L.p.arm_ratio);
  const headRy = 0.065 * L.H;
  const headY = L.neckBaseY + 0.02 * L.H + headRy;

  return (
    <group>
      <mesh geometry={geo}>
        <meshStandardMaterial color={skin} side={2} />
      </mesh>

      {[-1, 1].map((side) => (
        <mesh key={`leg${side}`} position={[side * legR, legLen / 2, 0]}>
          <capsuleGeometry args={[legR, Math.max(0.01, legLen - 2 * legR), 6, 16]} />
          <meshStandardMaterial color={skin} />
        </mesh>
      ))}

      {[-1, 1].map((side) => (
        <mesh
          key={`arm${side}`}
          position={[side * (L.sh.a + armR), L.shY - armLen / 2 - 0.01, 0]}
        >
          <capsuleGeometry args={[armR, Math.max(0.01, armLen - 2 * armR), 6, 12]} />
          <meshStandardMaterial color={skin} />
        </mesh>
      ))}

      <mesh position={[0, L.neckBaseY + 0.01 * L.H, 0]}>
        <cylinderGeometry args={[L.neck.a, L.neck.a, 0.04 * L.H, 16]} />
        <meshStandardMaterial color={skin} />
      </mesh>

      <mesh position={[0, headY, 0]} scale={[0.85, 1, 0.95]}>
        <sphereGeometry args={[headRy, 24, 24]} />
        <meshStandardMaterial color={skin} />
      </mesh>
    </group>
  );
}

function CameraRig() {
  const view = useAvatarStore((s) => s.view);
  const height = useAvatarStore((s) => s.params.body.height_cm) / 100;
  const { camera } = useThree();
  const controls = useRef<OrbitControlsImpl>(null);

  useEffect(() => {
    const d = 3.2;
    const y = height * 0.55;
    const pos: Record<string, [number, number, number]> = {
      front: [0, y, d],
      side: [d, y, 0],
      back: [0, y, -d],
    };
    camera.position.set(...pos[view]);
    controls.current?.target.set(0, height * 0.5, 0);
    controls.current?.update();
  }, [view, height, camera]);

  return (
    <OrbitControls
      ref={controls}
      makeDefault
      enablePan={false}
      minDistance={1.5}
      maxDistance={6}
      target={[0, height * 0.5, 0]}
    />
  );
}

export default function AvatarCanvas() {
  return (
    <Canvas dpr={[1, 1.5]} camera={{ fov: 40, position: [0, 1, 3.2] }}>
      <color attach="background" args={["#0b0f1a"]} />
      <ambientLight intensity={0.7} />
      <directionalLight position={[3, 4, 3]} intensity={1.1} />
      <directionalLight position={[-3, 2, -3]} intensity={0.4} />
      <Body />
      <mesh rotation-x={-Math.PI / 2} position={[0, -0.001, 0]}>
        <circleGeometry args={[1.4, 48]} />
        <meshStandardMaterial color="#141a2b" />
      </mesh>
      <CameraRig />
    </Canvas>
  );
}