import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import * as THREE from 'three';
import { Canvas, useFrame, useThree } from '@react-three/fiber';
import { OrbitControls } from '@react-three/drei';
import type { OrbitControls as OrbitControlsImpl } from 'three-stdlib';
import { AnimatePresence, motion } from 'framer-motion';
import { Check, Map as MapIcon, Rotate3D, Truck, X } from 'lucide-react';
import { CityHoverCard } from '../CityHoverCard';
import { formatEta, STOCK_CATEGORIES } from '../../data/mockStockData';
import { SelectiveBlurRenderer } from './SelectiveBlurRenderer';
import { SeismicEpicenter3D } from './SeismicEpicenter3D';
import { ShipmentConvoys3D, type ActiveConvoyPose } from './ShipmentConvoys3D';
import {
  BASE_DEPTH,
  getProvince3DMeshData,
  svgToWorldXZ,
  type Province3DMeshData,
} from './turkeyGeometry';
import type { AidShipment, ProvinceDisasterData, StockStatus } from '../../types/disaster';

interface TurkeyMap3DProps {
  provinces: ProvinceDisasterData[];
  shipments: AidShipment[];
  selectedCityId: string | null;
  followedShipmentId: string | null;
  statusFilter: StockStatus | 'all';
  showLabels: boolean;
  showShipments: boolean;
  seismicEpicenter?: { centroid: { x: number; y: number }; active: boolean } | null;
  defaultCameraPos?: [number, number, number];
  defaultCameraTarget?: [number, number, number];
  onSelectCity: (cityId: string | null) => void;
  onFollowShipment: (shipmentId: string | null) => void;
  onCompleteShipment: (shipmentId: string) => void;
  onEnterStreetMap: (cityId: string) => void;
}

const COMPACT_CITY_IDS = new Set([
  'yalova',
  'kilis',
  'bartin',
  'duzce',
  'bayburt',
  'osmaniye',
  'igdir',
  'kocaeli',
  'sakarya',
  'zonguldak',
  'karabuk',
  'bilecik',
  'usak',
  'nevsehir',
  'kirikkale',
  'kirsehir',
  'aksaray',
  'amasya',
  'rize',
  'ardahan',
  'gumushane',
  'batman',
  'siirt',
  'hatay',
  'istanbul',
  'tekirdag',
]);

const PALETTE: Record<
  StockStatus,
  {
    top: string;
    topHero: string;
    side: string;
    sideHero: string;
    border: string;
    borderHero: string;
    pin: string;
    subText: string;
  }
> = {
  yeterli: {
    top: '#DCE7DF',
    topHero: '#EAF3EC',
    side: '#7D9E88',
    sideHero: '#567E65',
    border: '#9BB5A2',
    borderHero: '#1F6348',
    pin: '#1F6348',
    subText: '#1F6348',
  },
  dikkat: {
    top: '#EFE1C0',
    topHero: '#F7EED8',
    side: '#B89558',
    sideHero: '#9A6E29',
    border: '#C6AC78',
    borderHero: '#9A5410',
    pin: '#B45D0A',
    subText: '#8A480C',
  },
  kritik: {
    top: '#EED0CE',
    topHero: '#F8E6E5',
    side: '#B9726F',
    sideHero: '#963A3E',
    border: '#C9908C',
    borderHero: '#AE242A',
    pin: '#AE242A',
    subText: '#921C22',
  },
};

const PASSIVE_TOP = '#D5D1C8';
const PASSIVE_SIDE = '#B9B4A9';
const PASSIVE_BORDER = '#C1BCB0';

/**
 * Shared GPU Material Pool:
 * Reuses ~7 cached materials across all 81 provinces instead of allocating 162+ materials.
 * Mobile uses MeshLambertMaterial (much faster fragment shader on Mali/Adreno GPUs).
 */
const provinceMaterialPool = new Map<string, [THREE.Material, THREE.Material]>();
const borderMaterialPool = new Map<string, THREE.LineBasicMaterial>();

function getSharedProvinceMaterials(
  status: StockStatus,
  isActive: boolean,
  isHero: boolean,
  isMobile: boolean,
): [THREE.Material, THREE.Material] {
  const key = `${status}:${isActive ? 1 : 0}:${isHero ? 1 : 0}:${isMobile ? 'm' : 'd'}`;
  const cached = provinceMaterialPool.get(key);
  if (cached) return cached;

  const pal = PALETTE[status];
  const topColor = !isActive ? PASSIVE_TOP : isHero ? pal.topHero : pal.top;
  const sideColor = !isActive ? PASSIVE_SIDE : isHero ? pal.sideHero : pal.side;

  const pair: [THREE.Material, THREE.Material] = isMobile
    ? [
        new THREE.MeshLambertMaterial({ color: topColor }),
        new THREE.MeshLambertMaterial({ color: sideColor }),
      ]
    : [
        new THREE.MeshStandardMaterial({ color: topColor, roughness: 0.72, metalness: 0.03 }),
        new THREE.MeshStandardMaterial({ color: sideColor, roughness: 0.82, metalness: 0.04 }),
      ];

  provinceMaterialPool.set(key, pair);
  return pair;
}

function getSharedBorderMaterial(
  status: StockStatus,
  isActive: boolean,
  isHero: boolean,
): THREE.LineBasicMaterial {
  const key = `${status}:${isActive ? 1 : 0}:${isHero ? 1 : 0}`;
  const cached = borderMaterialPool.get(key);
  if (cached) return cached;

  const pal = PALETTE[status];
  const mat = new THREE.LineBasicMaterial({
    color: !isActive ? PASSIVE_BORDER : isHero ? pal.borderHero : pal.border,
    transparent: true,
    opacity: isHero ? 0.95 : isActive ? 0.85 : 0.45,
  });
  borderMaterialPool.set(key, mat);
  return mat;
}

const WATER_LABELS: Array<{ id: string; name: string; sx: number; sy: number; isLake?: boolean }> = [
  { id: 'karadeniz', name: 'KARADENİZ', sx: 485, sy: 148 },
  { id: 'marmara', name: 'Marmara', sx: 146, sy: 245, isLake: true },
  { id: 'ege', name: 'EGE DENİZİ', sx: 36, sy: 382 },
  { id: 'akdeniz', name: 'AKDENİZ', sx: 345, sy: 572 },
  { id: 'van-golu', name: 'Van Gölü', sx: 924, sy: 382, isLake: true },
  { id: 'tuz-golu', name: 'Tuz Gölü', sx: 414, sy: 365, isLake: true },
];

const noopRaycast = () => null;

function setObjectLayerRecursive(obj: THREE.Object3D | null, layer: number) {
  if (!obj) return;
  obj.layers.set(layer);
  obj.traverse((child) => {
    child.layers.set(layer);
  });
}

/** Enable all lights across both Layer 0 (blurred background) and Layer 1 (sharp 3D hero) */
function StudioLights({ isMobile }: { isMobile: boolean }) {
  const groupRef = useRef<THREE.Group>(null);

  useEffect(() => {
    groupRef.current?.traverse((obj) => {
      obj.layers.enableAll();
    });
  }, []);

  const shadowSize = isMobile ? 1024 : 2048;

  return (
    <group ref={groupRef}>
      <ambientLight intensity={isMobile ? 0.88 : 0.78} color="#FAF6EE" />
      <hemisphereLight args={['#FFFDF8', '#C9C2B3', isMobile ? 0.72 : 0.65]} />
      <directionalLight
        position={[11, 22, 13]}
        intensity={1.15}
        color="#FFF9EE"
        castShadow={!isMobile}
        shadow-mapSize={[shadowSize, shadowSize]}
        shadow-camera-left={-18}
        shadow-camera-right={18}
        shadow-camera-top={12}
        shadow-camera-bottom={-12}
        shadow-camera-near={1}
        shadow-camera-far={60}
        shadow-bias={-0.0005}
        shadow-radius={4}
      />
      <directionalLight position={[-12, 14, -10]} intensity={0.38} color="#DCE7F3" />
    </group>
  );
}

/**
 * Refined, delicate architectural micro-beacon for logistics depots on top of the zoomed 3D province
 * (slender hairline needle + petite satin-matte jewel head + whisper-thin breathing ring)
 */
function DepotPin3D({
  x,
  y,
  z,
  color,
  scale,
}: {
  x: number;
  y: number;
  z: number;
  color: string;
  scale: number;
}) {
  const groupRef = useRef<THREE.Group>(null);
  const ringRef = useRef<THREE.Mesh>(null);

  useEffect(() => {
    setObjectLayerRecursive(groupRef.current, 1);
  }, []);

  useFrame(({ clock }) => {
    if (!ringRef.current) return;
    const t = (clock.getElapsedTime() * 0.52) % 1;
    const s = 1 + t * 1.45;
    ringRef.current.scale.set(s, s, 1);
    const mat = ringRef.current.material as THREE.MeshBasicMaterial;
    mat.opacity = (1 - t) * 0.34;
  });

  // Deliberately slender, jewelry-grade architectural scale proportions
  const stemH = 0.19 * scale;
  const stemR = 0.0065 * scale;
  const headR = 0.036 * scale;

  return (
    <group ref={groupRef} position={[x, y, z]}>
      {/* Whisper-thin expanding surface ring */}
      <mesh
        ref={ringRef}
        rotation={[-Math.PI / 2, 0, 0]}
        position={[0, 0.008, 0]}
        raycast={noopRaycast}
      >
        <ringGeometry args={[headR * 1.25, headR * 1.5, 28]} />
        <meshBasicMaterial color={color} transparent opacity={0.3} depthWrite={false} />
      </mesh>
      {/* Crisp alabaster collar ring on surface */}
      <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, 0.01, 0]} raycast={noopRaycast}>
        <ringGeometry args={[headR * 0.65, headR * 1.05, 24]} />
        <meshBasicMaterial color="#F7F5F0" transparent opacity={0.92} />
      </mesh>
      {/* Tiny inner ground dot */}
      <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, 0.011, 0]} raycast={noopRaycast}>
        <circleGeometry args={[headR * 0.55, 18]} />
        <meshBasicMaterial color={color} transparent opacity={0.85} />
      </mesh>
      {/* Hairline satin-graphite vertical needle */}
      <mesh position={[0, stemH / 2, 0]} raycast={noopRaycast}>
        <cylinderGeometry args={[stemR, stemR, stemH, 8]} />
        <meshStandardMaterial color="#44403C" roughness={0.4} metalness={0.45} />
      </mesh>
      {/* Petite floating pearl/beacon head */}
      <mesh position={[0, stemH + headR * 0.5, 0]} raycast={noopRaycast}>
        <sphereGeometry args={[headR, 20, 20]} />
        <meshStandardMaterial color={color} roughness={0.28} metalness={0.12} />
      </mesh>
    </group>
  );
}

/**
 * Single 3D Extruded Province Block:
 * Uses a STATIONARY invisible hit-collider at y=0 for bird's-eye pointer events so when
 * the visual 3D block rises smoothly upward, it NEVER moves out from under the cursor
 * (100% eliminates hover/leave flickering!).
 */
function ProvinceBlock3D({
  city,
  meshData,
  isActive,
  isHovered,
  isSelected,
  isHero,
  isMobile,
  onHover,
  onLeave,
  onClick,
  onDoubleClick,
  onContextMenu,
}: {
  city: ProvinceDisasterData;
  meshData: Province3DMeshData;
  isActive: boolean;
  isHovered: boolean;
  isSelected: boolean;
  isHero: boolean;
  isMobile: boolean;
  onHover: (city: ProvinceDisasterData, screenPos: { x: number; y: number }) => void;
  onLeave: (cityId: string) => void;
  onClick: (city: ProvinceDisasterData) => void;
  onDoubleClick: (city: ProvinceDisasterData) => void;
  onContextMenu: (city: ProvinceDisasterData) => void;
}) {
  const { camera, gl } = useThree();
  const visualGroupRef = useRef<THREE.Group>(null);
  const currentY = useRef(0);
  const currentScaleY = useRef(1);
  const tmpVec = useMemo(() => new THREE.Vector3(), []);

  const pal = PALETTE[city.status];

  const materials = useMemo(
    () => getSharedProvinceMaterials(city.status, isActive, isHero, isMobile),
    [city.status, isActive, isHero, isMobile],
  );

  const borderMaterial = useMemo(
    () => getSharedBorderMaterial(city.status, isActive, isHero),
    [city.status, isActive, isHero],
  );

  useEffect(() => {
    setObjectLayerRecursive(visualGroupRef.current, isHero ? 1 : 0);
  }, [isHero]);

  useFrame((_, rawDelta) => {
    const group = visualGroupRef.current;
    if (!group) return;

    const targetY = isSelected ? 0.62 : isHovered ? 0.34 : !isActive ? -0.05 : 0;
    const targetScaleY = isSelected ? 2.1 : isHovered ? 1.32 : 1.0;

    // Short-circuit idle provinces so 80 stationary blocks do zero matrix updates per frame
    if (
      Math.abs(currentY.current - targetY) < 0.0005 &&
      Math.abs(currentScaleY.current - targetScaleY) < 0.0005
    ) {
      if (currentY.current !== targetY || currentScaleY.current !== targetScaleY) {
        currentY.current = targetY;
        currentScaleY.current = targetScaleY;
        group.position.y = targetY;
        group.scale.y = targetScaleY;
      }
      return;
    }

    const dt = Math.min(rawDelta, 0.05);
    const k = 1 - Math.exp(-9.5 * dt);

    currentY.current = THREE.MathUtils.lerp(currentY.current, targetY, k);
    currentScaleY.current = THREE.MathUtils.lerp(currentScaleY.current, targetScaleY, k);

    group.position.y = currentY.current;
    group.scale.y = currentScaleY.current;
  });

  const depotPinPositions = useMemo(() => {
    if (!isSelected) return [];
    const spreadX = Math.min(meshData.width * 0.2, 0.38);
    const spreadZ = Math.min(meshData.depth * 0.2, 0.28);
    const offsets = [
      { dx: -spreadX * 0.65, dz: -spreadZ * 0.4 },
      { dx: spreadX * 0.62, dz: spreadZ * 0.38 },
      { dx: 0, dz: -spreadZ * 0.75 },
    ];
    return city.depots.map((depot, i) => ({
      id: depot.id,
      x: meshData.centerX + (offsets[i]?.dx ?? 0),
      z: meshData.centerZ + (offsets[i]?.dz ?? 0),
    }));
  }, [isSelected, city.depots, meshData]);

  const pinScale = useMemo(() => {
    const span = Math.max(meshData.width, meshData.depth);
    return THREE.MathUtils.clamp(span * 0.42, 0.55, 1.15);
  }, [meshData.width, meshData.depth]);

  const projectCentroidToScreen = useCallback(() => {
    const rect = gl.domElement.getBoundingClientRect();
    const [cx, cz] = svgToWorldXZ(city.centroid.x, city.centroid.y);
    tmpVec.set(cx, BASE_DEPTH + 0.42, cz).project(camera);
    return {
      x: Math.round(rect.left + (tmpVec.x * 0.5 + 0.5) * rect.width),
      y: Math.round(rect.top + (-tmpVec.y * 0.5 + 0.5) * rect.height),
    };
  }, [camera, gl, city.centroid.x, city.centroid.y, tmpVec]);

  return (
    <group>
      {/* STATIONARY invisible hit-mesh at y=0 -> Zero pointer flicker while visual block rises! */}
      {isActive && !isSelected && (
        <mesh
          geometry={meshData.geometry}
          visible={false}
          onPointerOver={(e) => {
            e.stopPropagation();
            onHover(city, projectCentroidToScreen());
          }}
          onPointerOut={(e) => {
            e.stopPropagation();
            onLeave(city.id);
          }}
          onClick={(e) => {
            e.stopPropagation();
            onClick(city);
          }}
          onContextMenu={(e) => {
            e.stopPropagation();
            e.nativeEvent.preventDefault();
            onContextMenu(city);
          }}
        />
      )}

      {/* ANIMATED VISUAL 3D BLOCK (raycast disabled during bird's-eye hover so it never fights the cursor) */}
      <group ref={visualGroupRef}>
        <mesh
          geometry={meshData.geometry}
          material={materials}
          castShadow={!isMobile}
          receiveShadow={!isMobile}
          raycast={isSelected ? undefined : noopRaycast}
          onDoubleClick={
            isActive && isSelected
              ? (e) => {
                  e.stopPropagation();
                  onDoubleClick(city);
                }
              : undefined
          }
        />

        {/* Crisp top boundary outline */}
        <lineSegments
          geometry={meshData.borderGeometry}
          material={borderMaterial}
          raycast={noopRaycast}
        />

        {/* Refined 3D Standing Micro-Beacons on top of the selected 3D province */}
        {isSelected &&
          depotPinPositions.map((pin) => (
            <DepotPin3D
              key={pin.id}
              x={pin.x}
              y={BASE_DEPTH + 0.044}
              z={pin.z}
              color={pal.pin}
              scale={pinScale}
            />
          ))}
      </group>
    </group>
  );
}

/** Smooth 3D Camera Controller + 360° OrbitControls + Live 3D Convoy Tracking */
function CameraRig({
  selectedMesh,
  followedShipmentId,
  followedPoseRef,
  isWide,
  defaultCameraPos = [0, 17.8, 9.6],
  defaultCameraTarget = [0, 0, 0.25],
}: {
  selectedMesh: Province3DMeshData | null;
  followedShipmentId: string | null;
  followedPoseRef: React.MutableRefObject<ActiveConvoyPose | null>;
  isWide: boolean;
  defaultCameraPos?: [number, number, number];
  defaultCameraTarget?: [number, number, number];
}) {
  const { camera, size } = useThree();
  const controlsRef = useRef<OrbitControlsImpl | null>(null);
  const desiredPos = useRef(new THREE.Vector3(...defaultCameraPos));
  const desiredTarget = useRef(new THREE.Vector3(...defaultCameraTarget));
  const chaseOffsetRef = useRef(new THREE.Vector3());
  const isTransitioning = useRef(false);
  const userDragging = useRef(false);

  const aspect = size.width / Math.max(1, size.height);
  const defPosKey = defaultCameraPos.join(',');
  const defTargetKey = defaultCameraTarget.join(',');

  useEffect(() => {
    if (followedShipmentId) {
      userDragging.current = false;
      isTransitioning.current = false;
      return;
    }

    if (!selectedMesh) {
      // Pull camera back gracefully on portrait/narrow mobile screens so all 81 provinces fit cleanly
      const aspectBoost = aspect < 1.35 ? Math.min(2.05, 1.38 / Math.max(aspect, 0.45)) : 1;
      desiredPos.current.set(
        defaultCameraPos[0],
        defaultCameraPos[1] * aspectBoost,
        defaultCameraPos[2] * aspectBoost,
      );
      desiredTarget.current.set(
        defaultCameraTarget[0],
        defaultCameraTarget[1],
        defaultCameraTarget[2] + (aspect < 0.9 ? 1.1 : 0),
      );
      isTransitioning.current = true;
      return;
    }

    const span = Math.max(selectedMesh.width, selectedMesh.depth);
    const mobileDistFactor = aspect < 0.85 ? 1.32 : 1.0;
    const dist = THREE.MathUtils.clamp(span * 2.55 * mobileDistFactor, 2.85, 8.2);
    // Desktop: shift left of right-hand drawer; Mobile: shift upward into top half above bottom sheet
    const drawerShiftX = isWide ? dist * 0.24 : 0;
    const mobileShiftZ = !isWide ? dist * 0.28 : 0;

    desiredTarget.current.set(
      selectedMesh.centerX + drawerShiftX,
      0.95,
      selectedMesh.centerZ + mobileShiftZ,
    );
    desiredPos.current.set(
      selectedMesh.centerX + drawerShiftX - dist * 0.2,
      0.95 + dist * 0.86,
      selectedMesh.centerZ + mobileShiftZ + dist * 0.96,
    );
    isTransitioning.current = true;
  }, [selectedMesh, followedShipmentId, isWide, aspect, defPosKey, defTargetKey]);

  useFrame((_, rawDelta) => {
    const controls = controlsRef.current;
    if (!controls) return;
    const dt = Math.min(rawDelta, 0.05);

    // Cinematic 3D chase-camera smoothly tracking the moving relief semi-truck
    if (followedShipmentId && followedPoseRef.current) {
      const { position, tangent } = followedPoseRef.current;
      const k = 1 - Math.exp(-4.6 * dt);
      controls.target.lerp(position, k);

      if (!userDragging.current) {
        // Position camera slightly behind & to the side of the moving 3D truck
        chaseOffsetRef.current.set(
          -tangent.x * 2.1 + tangent.z * 1.15,
          2.05,
          -tangent.z * 2.1 - tangent.x * 1.15,
        );
        desiredPos.current.copy(position).add(chaseOffsetRef.current);
        camera.position.lerp(desiredPos.current, k);
      }

      controls.update();
      return;
    }

    if (isTransitioning.current) {
      const k = 1 - Math.exp(-5.4 * dt);

      camera.position.lerp(desiredPos.current, k);
      controls.target.lerp(desiredTarget.current, k);

      if (
        camera.position.distanceTo(desiredPos.current) < 0.035 &&
        controls.target.distanceTo(desiredTarget.current) < 0.035
      ) {
        isTransitioning.current = false;
      }
    }

    controls.update();
  });

  return (
    <OrbitControls
      ref={controlsRef}
      makeDefault
      enableDamping
      dampingFactor={0.08}
      enablePan={!selectedMesh && !followedShipmentId}
      minDistance={1.6}
      maxDistance={42}
      minPolarAngle={0.22}
      maxPolarAngle={Math.PI / 2.25}
      onStart={() => {
        isTransitioning.current = false;
        userDragging.current = true;
      }}
    />
  );
}

/** Projects 3D world centroids -> 2D screen coordinates into DOM refs only when camera or hover changes */
function ScreenProjector({
  provinces,
  meshById,
  hoveredCityId,
  showLabels,
  isZoomed,
  isMobile,
  labelRefs,
  waterLabelRefs,
}: {
  provinces: ProvinceDisasterData[];
  meshById: Map<string, Province3DMeshData>;
  hoveredCityId: string | null;
  showLabels: boolean;
  isZoomed: boolean;
  isMobile: boolean;
  labelRefs: React.MutableRefObject<Map<string, HTMLSpanElement>>;
  waterLabelRefs: React.MutableRefObject<Map<string, HTMLSpanElement>>;
}) {
  const { camera, size } = useThree();
  const vec = useMemo(() => new THREE.Vector3(), []);
  const lastSignatureRef = useRef('');

  useEffect(() => {
    lastSignatureRef.current = '';
  }, [showLabels, isZoomed, isMobile, size.width, size.height, provinces]);

  useFrame(() => {
    if (!showLabels || isZoomed) return;

    const p = camera.position;
    const q = camera.quaternion;
    const sig = `${p.x.toFixed(3)},${p.y.toFixed(3)},${p.z.toFixed(3)}|${q.x.toFixed(4)},${q.y.toFixed(4)},${q.z.toFixed(4)},${q.w.toFixed(4)}|${size.width}x${size.height}|${hoveredCityId ?? ''}`;
    if (sig === lastSignatureRef.current) return;
    lastSignatureRef.current = sig;

    const hideCompactOnMobile = isMobile && p.y > 22;

    for (const city of provinces) {
      const el = labelRefs.current.get(city.id);
      if (!el) continue;
      if (hideCompactOnMobile && COMPACT_CITY_IDS.has(city.id) && city.id !== hoveredCityId) {
        el.style.visibility = 'hidden';
        continue;
      }
      const m = meshById.get(city.id);
      if (!m) continue;
      const [cx, cz] = svgToWorldXZ(city.centroid.x, city.centroid.y);
      const yOff = city.id === hoveredCityId ? BASE_DEPTH + 0.5 : BASE_DEPTH + 0.08;
      vec.set(cx, yOff, cz).project(camera);

      if (vec.z > 1) {
        el.style.visibility = 'hidden';
        continue;
      }
      el.style.visibility = 'visible';
      const px = (vec.x * 0.5 + 0.5) * size.width;
      const py = (-vec.y * 0.5 + 0.5) * size.height;
      el.style.transform = `translate3d(${px.toFixed(1)}px, ${py.toFixed(1)}px, 0) translate(-50%, -50%)`;
    }

    for (const w of WATER_LABELS) {
      const el = waterLabelRefs.current.get(w.id);
      if (!el) continue;
      const [wx, wz] = svgToWorldXZ(w.sx, w.sy);
      vec.set(wx, 0.16, wz).project(camera);
      if (vec.z > 1) {
        el.style.visibility = 'hidden';
        continue;
      }
      el.style.visibility = 'visible';
      const px = (vec.x * 0.5 + 0.5) * size.width;
      const py = (-vec.y * 0.5 + 0.5) * size.height;
      el.style.transform = `translate3d(${px.toFixed(1)}px, ${py.toFixed(1)}px, 0) translate(-50%, -50%)`;
    }
  });

  return null;
}

/** Calm cartographic blue sea & lake water surface surrounding and filling Turkey's coastlines & lake basins */
function AtlasTablePlane({
  isMobile,
  onBackgroundClick,
}: {
  isMobile: boolean;
  onBackgroundClick: () => void;
}) {
  const seaRef = useRef<THREE.Mesh>(null);
  const lakePlaneRef = useRef<THREE.Mesh>(null);
  const gridRef = useRef<THREE.GridHelper>(null);

  useEffect(() => {
    setObjectLayerRecursive(seaRef.current, 0);
    setObjectLayerRecursive(lakePlaneRef.current, 0);
    setObjectLayerRecursive(gridRef.current, 0);
  }, []);

  return (
    <group>
      {/* Main calm cartographic blue sea floor */}
      <mesh
        ref={seaRef}
        rotation={[-Math.PI / 2, 0, 0]}
        position={[0, -0.02, 0]}
        receiveShadow={!isMobile}
        onClick={(e) => {
          e.stopPropagation();
          onBackgroundClick();
        }}
      >
        <planeGeometry args={[140, 140]} />
        {isMobile ? (
          <meshLambertMaterial color="#A2C6DE" />
        ) : (
          <meshStandardMaterial color="#A2C6DE" roughness={0.78} metalness={0.05} />
        )}
      </mesh>

      {/* Elevated glossy water level (y = 0.14) — laps naturally against 3D coastlines & fills Van, Tuz, Egirdir, Beysehir lake basins in clear blue! */}
      <mesh
        ref={lakePlaneRef}
        rotation={[-Math.PI / 2, 0, 0]}
        position={[0, 0.14, 0]}
        receiveShadow={!isMobile}
        raycast={noopRaycast}
      >
        <planeGeometry args={[140, 140]} />
        {isMobile ? (
          <meshLambertMaterial color="#8FBBD8" transparent opacity={0.82} />
        ) : (
          <meshStandardMaterial
            color="#8FBBD8"
            roughness={0.42}
            metalness={0.08}
            transparent
            opacity={0.82}
          />
        )}
      </mesh>

      {/* Delicate maritime latitude/longitude chart grid */}
      <gridHelper
        ref={gridRef}
        args={[48, 24, '#7CA7C6', '#8DB6D2']}
        position={[0, 0.145, 0]}
      />
    </group>
  );
}

export function TurkeyMap3D({
  provinces,
  shipments,
  selectedCityId,
  followedShipmentId,
  statusFilter,
  showLabels,
  showShipments,
  seismicEpicenter = null,
  defaultCameraPos,
  defaultCameraTarget,
  onSelectCity,
  onFollowShipment,
  onCompleteShipment,
  onEnterStreetMap,
}: TurkeyMap3DProps) {
  const [hoveredCityId, setHoveredCityId] = useState<string | null>(null);
  const [hoverAnchor, setHoverAnchor] = useState<{ x: number; y: number } | null>(null);
  const [hoveredShipment, setHoveredShipment] = useState<{
    shipment: AidShipment;
    pos: { x: number; y: number };
  } | null>(null);
  const [containerSize, setContainerSize] = useState(() =>
    typeof window !== 'undefined'
      ? { width: window.innerWidth, height: window.innerHeight }
      : { width: 1280, height: 800 },
  );
  const [isTouchDevice, setIsTouchDevice] = useState(() =>
    typeof window !== 'undefined'
      ? window.matchMedia('(pointer: coarse)').matches || navigator.maxTouchPoints > 0
      : false,
  );
  const labelRefs = useRef<Map<string, HTMLSpanElement>>(new Map());
  const waterLabelRefs = useRef<Map<string, HTMLSpanElement>>(new Map());
  const leaveTimerRef = useRef<number | null>(null);
  const followedPoseRef = useRef<ActiveConvoyPose | null>(null);

  useEffect(() => {
    const updateSize = () => {
      setContainerSize({ width: window.innerWidth, height: window.innerHeight });
      setIsTouchDevice(
        window.matchMedia('(pointer: coarse)').matches || navigator.maxTouchPoints > 0,
      );
    };
    updateSize();
    window.addEventListener('resize', updateSize);
    return () => window.removeEventListener('resize', updateSize);
  }, []);

  useEffect(() => {
    return () => {
      if (leaveTimerRef.current !== null) {
        window.clearTimeout(leaveTimerRef.current);
      }
    };
  }, []);

  const isMobileViewport = containerSize.width < 768;

  const meshById = useMemo(() => {
    const map = new Map<string, Province3DMeshData>();
    provinces.forEach((p) => map.set(p.id, getProvince3DMeshData(p, isMobileViewport)));
    return map;
  }, [provinces, isMobileViewport]);

  const provinceById = useMemo(() => {
    const map = new Map<string, ProvinceDisasterData>();
    provinces.forEach((p) => map.set(p.id, p));
    return map;
  }, [provinces]);

  const isCityActive = useCallback(
    (city: ProvinceDisasterData) => statusFilter === 'all' || city.status === statusFilter,
    [statusFilter],
  );

  useEffect(() => {
    if (leaveTimerRef.current !== null) {
      window.clearTimeout(leaveTimerRef.current);
      leaveTimerRef.current = null;
    }
    setHoveredCityId(null);
    setHoverAnchor(null);
  }, [statusFilter, selectedCityId]);

  const selectedCity = selectedCityId ? provinceById.get(selectedCityId) ?? null : null;
  const followedShipment = useMemo(
    () =>
      followedShipmentId
        ? shipments.find((s) => s.id === followedShipmentId && s.status === 'Yolda') ?? null
        : null,
    [shipments, followedShipmentId],
  );
  const rawHovered =
    !selectedCity && !followedShipment && hoveredCityId
      ? provinceById.get(hoveredCityId) ?? null
      : null;
  const hoveredCity = rawHovered && isCityActive(rawHovered) ? rawHovered : null;

  const heroCity = selectedCity ?? hoveredCity;
  const isZoomed = Boolean(selectedCity);
  const isTrackingConvoy = Boolean(followedShipment);
  const isWide = containerSize.width >= 1024;
  const selectedMesh = selectedCity ? meshById.get(selectedCity.id) ?? null : null;

  useEffect(() => {
    document.body.style.cursor = hoveredCity ? 'pointer' : 'auto';
    return () => {
      document.body.style.cursor = 'auto';
    };
  }, [hoveredCity]);

  // Instant, zero-obstruction hover switching across all 81 provinces (disabled on touch devices so taps open 3D directly)
  const handleHover = useCallback(
    (city: ProvinceDisasterData, screenPos: { x: number; y: number }) => {
      if (isTouchDevice || selectedCityId || !isCityActive(city)) return;
      if (leaveTimerRef.current !== null) {
        window.clearTimeout(leaveTimerRef.current);
        leaveTimerRef.current = null;
      }
      setHoveredCityId(city.id);
      setHoverAnchor(screenPos);
    },
    [isTouchDevice, selectedCityId, isCityActive],
  );

  // Brief 70ms grace timer eliminates any gap flash when moving seamlessly across borders
  const handleLeave = useCallback((cityId: string) => {
    if (leaveTimerRef.current !== null) {
      window.clearTimeout(leaveTimerRef.current);
    }
    leaveTimerRef.current = window.setTimeout(() => {
      setHoveredCityId((prev) => (prev === cityId ? null : prev));
      leaveTimerRef.current = null;
    }, 70);
  }, []);

  const handleClick = useCallback(
    (city: ProvinceDisasterData) => {
      if (!isCityActive(city)) return;
      if (leaveTimerRef.current !== null) {
        window.clearTimeout(leaveTimerRef.current);
        leaveTimerRef.current = null;
      }
      setHoveredCityId(null);
      setHoverAnchor(null);
      onSelectCity(city.id);
    },
    [isCityActive, onSelectCity],
  );

  const handleDoubleClick = useCallback(
    (city: ProvinceDisasterData) => {
      if (!isCityActive(city)) return;
      onEnterStreetMap(city.id);
    },
    [isCityActive, onEnterStreetMap],
  );

  return (
    <div
      className="relative h-full w-full touch-none overflow-hidden select-none"
      onContextMenu={(e) => e.preventDefault()}
      onMouseLeave={() => {
        if (leaveTimerRef.current !== null) {
          window.clearTimeout(leaveTimerRef.current);
          leaveTimerRef.current = null;
        }
        setHoveredCityId(null);
      }}
    >
      {/* Subtle Geographic Coordinate Ticks */}
      <div className="pointer-events-none fixed top-20 left-5 z-10 hidden flex-col gap-16 font-mono-num text-[10px] text-[#3B6280] lg:flex">
        <span>42°N</span>
        <span>39°N</span>
        <span>36°N</span>
      </div>

      {/* Real WebGL Three.js 3D Scene */}
      <Canvas
        shadows={!isMobileViewport}
        dpr={isMobileViewport ? [1, 1.25] : [1, 2]}
        camera={{ position: [0, 17.8, 9.6], fov: 36, near: 0.1, far: 160 }}
        gl={{ antialias: !isMobileViewport, powerPreference: 'high-performance' }}
        className="h-full w-full"
      >
        <color attach="background" args={['#B2D0E4']} />
        <fog attach="fog" args={['#B2D0E4', 30, 82]} />

        <StudioLights isMobile={isMobileViewport} />

        <AtlasTablePlane
          isMobile={isMobileViewport}
          onBackgroundClick={() => {
            if (followedShipmentId) onFollowShipment(null);
            else if (selectedCityId) onSelectCity(null);
          }}
        />

        {/* All 81 Real 3D Extruded Turkish Provinces */}
        <group>
          {provinces.map((city) => {
            const meshData = meshById.get(city.id);
            if (!meshData) return null;
            const active = isCityActive(city);
            const isSel = selectedCity?.id === city.id;
            const isHov = !selectedCity && !isTrackingConvoy && hoveredCity?.id === city.id;

            return (
              <ProvinceBlock3D
                key={city.id}
                city={city}
                meshData={meshData}
                isActive={active && !isTrackingConvoy}
                isHovered={isHov}
                isSelected={isSel}
                isHero={isSel || isHov}
                isMobile={isMobileViewport}
                onHover={handleHover}
                onLeave={handleLeave}
                onClick={handleClick}
                onDoubleClick={handleDoubleClick}
                onContextMenu={handleDoubleClick}
              />
            );
          })}
        </group>

        {/* 3D Seismic Epicenter Waves (Active during Earthquake Simulation) */}
        {seismicEpicenter && (
          <SeismicEpicenter3D
            centroid={seismicEpicenter.centroid}
            active={seismicEpicenter.active}
          />
        )}

        {/* 3D Animated Humanitarian Relief Semi-Trucks & Inter-City Corridors */}
        <ShipmentConvoys3D
          shipments={shipments}
          provincesById={provinceById}
          visible={(showShipments && !isZoomed) || isTrackingConvoy}
          dimmed={statusFilter !== 'all'}
          followedShipmentId={followedShipment?.id ?? null}
          followedPoseRef={followedPoseRef}
          onSelectShipment={(id) => {
            setHoveredCityId(null);
            setHoveredShipment(null);
            onFollowShipment(id);
          }}
          onHoverShipment={(shipment, pos) => {
            if (!shipment || !pos) {
              setHoveredShipment(null);
            } else {
              setHoveredCityId(null);
              setHoveredShipment({ shipment, pos });
            }
          }}
        />

        {/* Smooth 3D Camera Flight + 360° OrbitControls + 3D Convoy Tracking */}
        <CameraRig
          selectedMesh={selectedMesh}
          followedShipmentId={followedShipment?.id ?? null}
          followedPoseRef={followedPoseRef}
          isWide={isWide}
          defaultCameraPos={defaultCameraPos}
          defaultCameraTarget={defaultCameraTarget}
        />

        {/* 60fps 3D -> 2D Screen Label Projector */}
        <ScreenProjector
          provinces={provinces}
          meshById={meshById}
          hoveredCityId={hoveredCity?.id ?? null}
          showLabels={showLabels}
          isZoomed={isZoomed || isTrackingConvoy}
          isMobile={isMobileViewport}
          labelRefs={labelRefs}
          waterLabelRefs={waterLabelRefs}
        />

        {/* GPU Two-Pass Selective Gaussian Blur on Surrounding Provinces */}
        <SelectiveBlurRenderer
          targetBlur={isZoomed ? 1.0 : isTrackingConvoy ? 0.38 : hoveredCity ? 0.28 : 0}
          targetDim={isZoomed ? 0.85 : isTrackingConvoy ? 0.35 : hoveredCity ? 0.28 : 0}
          hasHero={Boolean(heroCity) || isTrackingConvoy}
          isMobile={isMobileViewport}
        />
      </Canvas>

      {/* Crisp Projected HTML Bird's-Eye Province & Sea/Lake Labels */}
      {showLabels && !isZoomed && !isTrackingConvoy && (
        <div className="pointer-events-none absolute inset-0 z-10 overflow-hidden">
          {/* Subtle Italicized Cartographic Sea & Major Lake Labels */}
          {WATER_LABELS.map((w) => (
            <span
              key={`wlbl-${w.id}`}
              ref={(el) => {
                if (el) waterLabelRefs.current.set(w.id, el);
                else waterLabelRefs.current.delete(w.id);
              }}
              className={`font-serif-display absolute top-0 left-0 italic whitespace-nowrap leading-none select-none ${
                w.isLake
                  ? 'text-[9px] font-semibold tracking-wide text-[#2A5373]/85'
                  : 'text-[11px] font-semibold tracking-[0.26em] text-[#2F5B7D]/70'
              }`}
            >
              {w.name}
            </span>
          ))}

          {provinces.map((city) => {
            const active = isCityActive(city);
            const isHov = hoveredCity?.id === city.id;
            const isCompact = COMPACT_CITY_IDS.has(city.id);

            return (
              <span
                key={`lbl-${city.id}`}
                ref={(el) => {
                  if (el) labelRefs.current.set(city.id, el);
                  else labelRefs.current.delete(city.id);
                }}
                style={{
                  textShadow:
                    '0 1px 2px rgba(242, 239, 232, 0.95), 0 0 4px rgba(242, 239, 232, 0.9)',
                }}
                className={`absolute top-0 left-0 whitespace-nowrap leading-none transition-opacity duration-200 ${
                  isHov
                    ? 'z-20 text-[11px] font-bold text-[#171614] opacity-100'
                    : active
                      ? isCompact
                        ? 'text-[8.5px] font-semibold text-[#292524] opacity-90'
                        : 'text-[9.5px] font-semibold text-[#23201C] opacity-95'
                      : 'text-[8px] font-medium text-[#8C867B] opacity-35'
                }`}
              >
                {city.name}
              </span>
            );
          })}
        </div>
      )}

      {/* Stage 1 -> Stage 2 Action Bar below the Focused 3D Province (Desktop only; mobile uses bottom sheet button) */}
      <AnimatePresence>
        {selectedCity && isWide && (
          <motion.div
            key={`3d-caption-${selectedCity.id}`}
            initial={{ opacity: 0, y: 12 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: 8 }}
            transition={{ duration: 0.36, delay: 0.12, ease: [0.22, 1, 0.36, 1] }}
            style={{
              left: isWide ? '34%' : '50%',
              bottom: '68px',
            }}
            className="fixed z-20 -translate-x-1/2"
          >
            <div className="flex flex-wrap items-center justify-center gap-3 rounded-lg border border-[#C6C0B4] bg-[#F3F0E9]/95 px-4 py-2.5 shadow-[0_14px_34px_rgba(23,22,20,0.16)] backdrop-blur-md">
              <div className="flex items-center gap-2.5">
                <span className="font-mono-num rounded bg-[#1B1A17] px-2 py-0.5 text-xs font-semibold text-[#F5F2EB]">
                  {String(selectedCity.plateNumber).padStart(2, '0')}
                </span>
                <div className="flex items-baseline gap-2">
                  <span className="font-serif-display text-lg font-bold tracking-tight text-[#1B1A17]">
                    {selectedCity.name}
                  </span>
                  <span
                    className="font-mono-num text-xs font-semibold"
                    style={{ color: PALETTE[selectedCity.status].subText }}
                  >
                    %{selectedCity.readinessScore} · {selectedCity.depots.length} Depo
                  </span>
                </div>
              </div>

              <div className="h-5 w-px bg-[#D4CEC2] hidden sm:block" />

              <button
                type="button"
                onClick={() => onEnterStreetMap(selectedCity.id)}
                className="inline-flex items-center gap-1.5 rounded-md bg-[#1B1A17] px-3 py-1.5 text-xs font-semibold text-[#F5F2EB] transition hover:bg-[#2F2D28] cursor-pointer"
              >
                <MapIcon className="h-3.5 w-3.5" />
                İlçe &amp; Yol Haritasına İn
              </button>
            </div>

            <div className="mt-1.5 flex items-center justify-center gap-1.5 text-[10px] font-medium text-[#666057]">
              <Rotate3D className="h-3 w-3" />
              <span>360° döndürmek için sürükle · Gerçek harita için çift tıkla</span>
            </div>
          </motion.div>
        )}
      </AnimatePresence>

      {/* Active 3D Convoy Follow HUD Bar */}
      <AnimatePresence>
        {followedShipment && (() => {
          const cat = STOCK_CATEGORIES.find((c) => c.id === followedShipment.categoryId);
          return (
            <motion.div
              key={`convoy-hud-${followedShipment.id}`}
              initial={{ opacity: 0, y: 14 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: 10 }}
              transition={{ duration: 0.3, ease: [0.22, 1, 0.36, 1] }}
              className="fixed bottom-6 left-1/2 z-30 -translate-x-1/2"
            >
              <div className="flex flex-wrap items-center justify-center gap-3 rounded-lg border border-[#C6C0B4] bg-[#F3F0E9]/96 px-4 py-2.5 shadow-[0_14px_34px_rgba(23,22,20,0.18)] backdrop-blur-md">
                <div className="flex items-center gap-2.5">
                  <span className="flex h-7 w-7 items-center justify-center rounded bg-[#AE242A] text-[#F5F2EB]">
                    <Truck className="h-4 w-4" />
                  </span>
                  <div>
                    <div className="text-xs font-bold text-[#1B1A17]">
                      {followedShipment.fromCityName} → {followedShipment.toCityName}
                    </div>
                    <div className="font-mono-num text-[11px] text-[#57524A]">
                      {new Intl.NumberFormat('tr-TR').format(followedShipment.amount)}{' '}
                      {cat?.unit} {cat?.shortName} · ~{followedShipment.distanceKm} km · ETA{' '}
                      {formatEta(followedShipment.etaMinutes)}
                    </div>
                  </div>
                </div>

                <div className="h-6 w-px bg-[#D4CEC2] hidden sm:block" />

                <div className="flex items-center gap-1.5">
                  <button
                    type="button"
                    onClick={() => {
                      onCompleteShipment(followedShipment.id);
                      onFollowShipment(null);
                    }}
                    className="inline-flex items-center gap-1 rounded-md border border-[#A6CEB9] bg-[#E7F3EC] px-2.5 py-1.5 text-xs font-semibold text-[#15523C] transition hover:bg-[#D6EBDF] cursor-pointer"
                  >
                    <Check className="h-3.5 w-3.5" />
                    Teslim Alındı
                  </button>
                  <button
                    type="button"
                    onClick={() => onFollowShipment(null)}
                    className="inline-flex items-center gap-1 rounded-md border border-[#CCC6B9] bg-[#EDEAE2] px-2.5 py-1.5 text-xs font-semibold text-[#1B1A17] transition hover:border-[#1B1A17] cursor-pointer"
                  >
                    <X className="h-3.5 w-3.5" />
                    Takibi Bitir
                  </button>
                </div>
              </div>
              <div className="mt-1.5 text-center text-[10px] font-medium text-[#5E5950]">
                3D Yardım Tırı Canlı Takibi · Açıyı değiştirmek için sürükle · ESC ile çık
              </div>
            </motion.div>
          );
        })()}
      </AnimatePresence>

      {/* Lightweight Tooltip when Hovering a Moving 3D Relief Truck */}
      <AnimatePresence>
        {hoveredShipment && !selectedCity && !followedShipment && (() => {
          const s = hoveredShipment.shipment;
          const cat = STOCK_CATEGORIES.find((c) => c.id === s.categoryId);
          return (
            <motion.div
              key="truck-hover-tip"
              initial={{ opacity: 0, y: 6 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0 }}
              transition={{ duration: 0.14 }}
              style={{
                left: Math.max(120, Math.min(hoveredShipment.pos.x, containerSize.width - 140)),
                top: Math.max(72, hoveredShipment.pos.y - 68),
              }}
              className="pointer-events-none fixed z-40 -translate-x-1/2 rounded-md border border-[#C6C0B4] bg-[#F3F0E9]/96 px-3 py-2 shadow-lg backdrop-blur-md"
            >
              <div className="flex items-center gap-1.5 text-xs font-bold text-[#1B1A17]">
                <Truck className="h-3.5 w-3.5 text-[#AE242A]" />
                {s.fromCityName} → {s.toCityName}
              </div>
              <div className="mt-0.5 font-mono-num text-[10.5px] text-[#57524A]">
                {new Intl.NumberFormat('tr-TR').format(s.amount)} {cat?.unit} {cat?.shortName} · ETA{' '}
                {formatEta(s.etaMinutes)}
              </div>
              <div className="mt-0.5 text-[10px] font-medium text-[#24529E]">
                3D takip için tıkla
              </div>
            </motion.div>
          );
        })()}
      </AnimatePresence>

      {/* Non-blocking Floating Stock Card directly above the hovered province
          (pointer-events-none so surrounding provinces behind the card are always 100% reachable!) */}
      <AnimatePresence>
        {hoveredCity && hoverAnchor && !selectedCity && !followedShipment && (
          <CityHoverCard
            key="floating-hover-card"
            city={hoveredCity}
            anchor={hoverAnchor}
            containerSize={containerSize}
          />
        )}
      </AnimatePresence>
    </div>
  );
}
