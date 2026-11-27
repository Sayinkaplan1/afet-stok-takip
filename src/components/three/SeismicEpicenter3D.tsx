import { useEffect, useRef } from 'react';
import * as THREE from 'three';
import { useFrame } from '@react-three/fiber';
import { BASE_DEPTH, svgToWorldXZ } from './turkeyGeometry';

interface SeismicEpicenter3DProps {
  /** SVG centroid of the epicenter province */
  centroid: { x: number; y: number };
  /** Whether the earthquake has been triggered and waves should radiate */
  active: boolean;
}

const noopRaycast = () => null;

/**
 * Tasteful editorial 3D seismic shockwave rings radiating outward from the epicenter
 * across surrounding affected provinces inside the Three.js scene.
 */
export function SeismicEpicenter3D({ centroid, active }: SeismicEpicenter3DProps) {
  const rootRef = useRef<THREE.Group>(null);
  const ringRefs = useRef<(THREE.Mesh | null)[]>([]);
  const beaconRef = useRef<THREE.Mesh>(null);

  const [ex, ez] = svgToWorldXZ(centroid.x, centroid.y);

  useEffect(() => {
    if (!rootRef.current) return;
    // Keep on Layer 0 so it stays naturally part of the map landscape (and respects selective blur)
    rootRef.current.layers.set(0);
    rootRef.current.traverse((obj) => obj.layers.set(0));
  }, []);

  useFrame(({ clock }) => {
    if (!active) return;
    const t = clock.getElapsedTime();

    ringRefs.current.forEach((mesh, idx) => {
      if (!mesh) return;
      const phase = ((t * 0.38 + idx * 0.333) % 1);
      // Expand smoothly across Kahramanmaras + surrounding 11 provinces (~5.2 world units)
      const scale = 0.25 + phase * 4.9;
      mesh.scale.set(scale, scale, 1);
      const mat = mesh.material as THREE.MeshBasicMaterial;
      mat.opacity = Math.pow(1 - phase, 1.55) * 0.62;
    });

    if (beaconRef.current) {
      const pulse = 1 + Math.sin(t * 4.2) * 0.18;
      beaconRef.current.scale.setScalar(pulse);
    }
  });

  if (!active) return null;

  return (
    <group ref={rootRef} position={[ex, BASE_DEPTH + 0.09, ez]}>
      {/* 3 staggered expanding seismic rings */}
      {[0, 1, 2].map((idx) => (
        <mesh
          key={idx}
          ref={(el) => {
            ringRefs.current[idx] = el;
          }}
          rotation={[-Math.PI / 2, 0, 0]}
          raycast={noopRaycast}
        >
          <ringGeometry args={[0.93, 1.0, 48]} />
          <meshBasicMaterial
            color="#AE242A"
            transparent
            opacity={0.45}
            depthWrite={false}
          />
        </mesh>
      ))}

      {/* Epicenter marker pin */}
      <mesh
        ref={beaconRef}
        rotation={[-Math.PI / 2, 0, 0]}
        position={[0, 0.02, 0]}
        raycast={noopRaycast}
      >
        <circleGeometry args={[0.16, 24]} />
        <meshBasicMaterial color="#AE242A" transparent opacity={0.9} depthWrite={false} />
      </mesh>
      <mesh
        rotation={[-Math.PI / 2, 0, 0]}
        position={[0, 0.025, 0]}
        raycast={noopRaycast}
      >
        <ringGeometry args={[0.16, 0.24, 24]} />
        <meshBasicMaterial color="#F5F2EB" transparent opacity={0.92} depthWrite={false} />
      </mesh>
    </group>
  );
}
