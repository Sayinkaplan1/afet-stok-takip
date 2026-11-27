import { useEffect, useMemo, useRef } from 'react';
import * as THREE from 'three';
import { useFrame, useThree } from '@react-three/fiber';
import { BASE_DEPTH, svgToWorldXZ } from './turkeyGeometry';
import type { AidShipment, ProvinceDisasterData } from '../../types/disaster';

export interface ActiveConvoyPose {
  position: THREE.Vector3;
  tangent: THREE.Vector3;
  progress: number;
}

interface ShipmentConvoys3DProps {
  shipments: AidShipment[];
  provincesById: Map<string, ProvinceDisasterData>;
  visible: boolean;
  dimmed: boolean;
  followedShipmentId: string | null;
  followedPoseRef: React.MutableRefObject<ActiveConvoyPose | null>;
  onSelectShipment: (shipmentId: string) => void;
  onHoverShipment: (
    shipment: AidShipment | null,
    screenPos?: { x: number; y: number },
  ) => void;
}

const noopRaycast = () => null;

function setLayerRecursive(obj: THREE.Object3D | null, layer: number) {
  if (!obj) return;
  obj.layers.set(layer);
  obj.traverse((child) => {
    child.layers.set(layer);
  });
}

/**
 * Miniature Architectural 3D Humanitarian Relief Semi-Truck (facing +Z for `lookAt`):
 * Matte ivory cargo trailer with red humanitarian stripe & roof cross + terracotta cab + wheels + warm headlights.
 */
function ReliefTruckModel({ isFollowed }: { isFollowed: boolean }) {
  return (
    <group>
      {/* Dark metallic chassis */}
      <mesh position={[0, 0.032, -0.015]} castShadow>
        <boxGeometry args={[0.092, 0.022, 0.43]} />
        <meshStandardMaterial color="#292524" roughness={0.65} metalness={0.35} />
      </mesh>

      {/* Matte warm-ivory cargo trailer (Dorse) */}
      <mesh position={[0, 0.104, -0.075]} castShadow receiveShadow>
        <boxGeometry args={[0.118, 0.118, 0.295]} />
        <meshStandardMaterial color="#F5F2EB" roughness={0.52} metalness={0.04} />
      </mesh>

      {/* Red humanitarian stripe along trailer sides */}
      <mesh position={[0, 0.102, -0.075]}>
        <boxGeometry args={[0.122, 0.024, 0.285]} />
        <meshStandardMaterial color="#AE242A" roughness={0.48} metalness={0.06} />
      </mesh>

      {/* Red relief cross on trailer roof (crisp from bird's-eye & 3D follow angles) */}
      <mesh position={[0, 0.165, -0.075]}>
        <boxGeometry args={[0.062, 0.008, 0.02]} />
        <meshStandardMaterial color="#AE242A" roughness={0.45} />
      </mesh>
      <mesh position={[0, 0.165, -0.075]}>
        <boxGeometry args={[0.02, 0.008, 0.062]} />
        <meshStandardMaterial color="#AE242A" roughness={0.45} />
      </mesh>

      {/* Tractor Cab (Çekici Kupa) */}
      <mesh position={[0, 0.09, 0.145]} castShadow receiveShadow>
        <boxGeometry args={[0.108, 0.1, 0.108]} />
        <meshStandardMaterial
          color={isFollowed ? '#C0262D' : '#AE242A'}
          roughness={0.45}
          metalness={0.1}
        />
      </mesh>

      {/* Cab Roof Spoiler */}
      <mesh position={[0, 0.146, 0.125]}>
        <boxGeometry args={[0.098, 0.016, 0.065]} />
        <meshStandardMaterial color="#F5F2EB" roughness={0.55} />
      </mesh>

      {/* Tinted Windshield */}
      <mesh position={[0, 0.108, 0.197]}>
        <boxGeometry args={[0.094, 0.038, 0.012]} />
        <meshStandardMaterial color="#1F242A" roughness={0.22} metalness={0.4} />
      </mesh>

      {/* Warm Headlights */}
      <mesh position={[-0.034, 0.058, 0.201]}>
        <boxGeometry args={[0.02, 0.015, 0.008]} />
        <meshBasicMaterial color="#FEF3C7" />
      </mesh>
      <mesh position={[0.034, 0.058, 0.201]}>
        <boxGeometry args={[0.02, 0.015, 0.008]} />
        <meshBasicMaterial color="#FEF3C7" />
      </mesh>

      {/* 3 Pairs of Miniature Wheels (Rear Tandem Trailer + Front Cab Axle) */}
      {[-0.175, -0.105, 0.15].map((zPos) => (
        <group key={zPos}>
          <mesh position={[-0.056, 0.026, zPos]} rotation={[0, 0, Math.PI / 2]}>
            <cylinderGeometry args={[0.026, 0.026, 0.022, 12]} />
            <meshStandardMaterial color="#1C1917" roughness={0.85} />
          </mesh>
          <mesh position={[0.056, 0.026, zPos]} rotation={[0, 0, Math.PI / 2]}>
            <cylinderGeometry args={[0.026, 0.026, 0.022, 12]} />
            <meshStandardMaterial color="#1C1917" roughness={0.85} />
          </mesh>
        </group>
      ))}
    </group>
  );
}

interface ConvoyArcData {
  shipment: AidShipment;
  curve: THREE.QuadraticBezierCurve3;
  roadGeo: THREE.TubeGeometry;
  startPos: [number, number, number];
  endPos: [number, number, number];
  speed: number;
  phaseOffset: number;
}

function SingleConvoy3D({
  data,
  isFollowed,
  dimmed,
  followedPoseRef,
  onSelect,
  onHover,
}: {
  data: ConvoyArcData;
  isFollowed: boolean;
  dimmed: boolean;
  followedPoseRef: React.MutableRefObject<ActiveConvoyPose | null>;
  onSelect: (shipmentId: string) => void;
  onHover: (shipment: AidShipment | null, screenPos?: { x: number; y: number }) => void;
}) {
  const { camera, gl } = useThree();
  const rootRef = useRef<THREE.Group>(null);
  const truckRef = useRef<THREE.Group>(null);
  const currentScale = useRef(1.0);

  const curPos = useMemo(() => new THREE.Vector3(), []);
  const nextPos = useMemo(() => new THREE.Vector3(), []);
  const tangent = useMemo(() => new THREE.Vector3(), []);
  const projVec = useMemo(() => new THREE.Vector3(), []);

  useEffect(() => {
    setLayerRecursive(rootRef.current, isFollowed ? 1 : 0);
  }, [isFollowed]);

  useFrame(({ clock }, rawDelta) => {
    const truck = truckRef.current;
    if (!truck) return;
    const dt = Math.min(rawDelta, 0.05);

    const t = (clock.getElapsedTime() * data.speed + data.phaseOffset) % 1;
    const lookT = Math.min(0.999, t + 0.012);

    data.curve.getPoint(t, curPos);
    data.curve.getPoint(lookT, nextPos);
    data.curve.getTangent(t, tangent).normalize();

    truck.position.copy(curPos);
    truck.lookAt(nextPos);

    const targetScale = isFollowed ? 1.55 : 1.08;
    currentScale.current = THREE.MathUtils.lerp(
      currentScale.current,
      targetScale,
      1 - Math.exp(-8 * dt),
    );
    truck.scale.setScalar(currentScale.current);

    if (isFollowed) {
      if (!followedPoseRef.current) {
        followedPoseRef.current = {
          position: curPos.clone(),
          tangent: tangent.clone(),
          progress: t,
        };
      } else {
        followedPoseRef.current.position.copy(curPos);
        followedPoseRef.current.tangent.copy(tangent);
        followedPoseRef.current.progress = t;
      }
    }
  });

  const projectTruckScreen = () => {
    const rect = gl.domElement.getBoundingClientRect();
    projVec.copy(curPos);
    projVec.y += 0.25;
    projVec.project(camera);
    return {
      x: Math.round(rect.left + (projVec.x * 0.5 + 0.5) * rect.width),
      y: Math.round(rect.top + (-projVec.y * 0.5 + 0.5) * rect.height),
    };
  };

  return (
    <group ref={rootRef}>
      {/* Elevated 3D Logistics Route Corridor */}
      <mesh geometry={data.roadGeo} raycast={noopRaycast}>
        <meshStandardMaterial
          color={isFollowed ? '#1F4B99' : '#2E5699'}
          roughness={0.6}
          transparent
          opacity={isFollowed ? 0.92 : dimmed ? 0.22 : 0.68}
        />
      </mesh>

      {/* Origin & Destination Route Rings */}
      <mesh
        position={data.startPos}
        rotation={[-Math.PI / 2, 0, 0]}
        raycast={noopRaycast}
      >
        <ringGeometry args={[0.075, 0.115, 20]} />
        <meshBasicMaterial
          color="#24529E"
          transparent
          opacity={isFollowed ? 0.95 : dimmed ? 0.25 : 0.72}
        />
      </mesh>
      <mesh
        position={data.endPos}
        rotation={[-Math.PI / 2, 0, 0]}
        raycast={noopRaycast}
      >
        <ringGeometry args={[0.085, 0.13, 20]} />
        <meshBasicMaterial
          color="#AE242A"
          transparent
          opacity={isFollowed ? 0.95 : dimmed ? 0.25 : 0.78}
        />
      </mesh>

      {/* Moving 3D Humanitarian Semi-Truck */}
      <group
        ref={truckRef}
        onPointerOver={(e) => {
          e.stopPropagation();
          document.body.style.cursor = 'pointer';
          onHover(data.shipment, projectTruckScreen());
        }}
        onPointerOut={(e) => {
          e.stopPropagation();
          document.body.style.cursor = 'auto';
          onHover(null);
        }}
        onClick={(e) => {
          e.stopPropagation();
          onHover(null);
          onSelect(data.shipment.id);
        }}
      >
        <ReliefTruckModel isFollowed={isFollowed} />
      </group>
    </group>
  );
}

export function ShipmentConvoys3D({
  shipments,
  provincesById,
  visible,
  dimmed,
  followedShipmentId,
  followedPoseRef,
  onSelectShipment,
  onHoverShipment,
}: ShipmentConvoys3DProps) {
  const convoys = useMemo<ConvoyArcData[]>(() => {
    return shipments
      .filter((s) => s.status === 'Yolda')
      .slice(0, 8)
      .flatMap((shipment, idx) => {
        const from = provincesById.get(shipment.fromCityId);
        const to = provincesById.get(shipment.toCityId);
        if (!from || !to) return [];

        const [fx, fz] = svgToWorldXZ(from.centroid.x, from.centroid.y);
        const [tx, tz] = svgToWorldXZ(to.centroid.x, to.centroid.y);
        const dist = Math.hypot(tx - fx, tz - fz);
        const startY = BASE_DEPTH + 0.085;
        // Graceful shallow logistics corridor hovering smoothly above the 3D provinces
        const apexY = BASE_DEPTH + 0.28 + Math.min(0.88, dist * 0.12);

        const curve = new THREE.QuadraticBezierCurve3(
          new THREE.Vector3(fx, startY, fz),
          new THREE.Vector3((fx + tx) / 2, apexY, (fz + tz) / 2),
          new THREE.Vector3(tx, startY, tz),
        );
        const roadGeo = new THREE.TubeGeometry(curve, 44, 0.026, 8, false);

        // Realistic consistent speed normalized by distance so short & long trips glide smoothly
        const speed = THREE.MathUtils.clamp(0.42 / Math.max(dist, 2.2), 0.055, 0.14);

        return [
          {
            shipment,
            curve,
            roadGeo,
            startPos: [fx, startY + 0.005, fz] as [number, number, number],
            endPos: [tx, startY + 0.005, tz] as [number, number, number],
            speed,
            phaseOffset: (idx * 0.21) % 1,
          },
        ];
      });
  }, [shipments, provincesById]);

  useEffect(() => {
    return () => {
      convoys.forEach((c) => c.roadGeo.dispose());
    };
  }, [convoys]);

  useEffect(() => {
    if (!followedShipmentId) {
      followedPoseRef.current = null;
    }
  }, [followedShipmentId, followedPoseRef]);

  if (!visible) return null;

  return (
    <group>
      {convoys.map((convoy) => (
        <SingleConvoy3D
          key={convoy.shipment.id}
          data={convoy}
          isFollowed={followedShipmentId === convoy.shipment.id}
          dimmed={dimmed && followedShipmentId !== convoy.shipment.id}
          followedPoseRef={followedPoseRef}
          onSelect={onSelectShipment}
          onHover={onHoverShipment}
        />
      ))}
    </group>
  );
}
