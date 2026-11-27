import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import {
  AnimatePresence,
  animate,
  motion,
  useMotionValue,
  useSpring,
  useTransform,
} from 'framer-motion';
import { CityHoverCard } from './CityHoverCard';
import type { AidShipment, ProvinceDisasterData, StockStatus } from '../types/disaster';

interface TurkeyDisasterMapProps {
  provinces: ProvinceDisasterData[];
  shipments: AidShipment[];
  selectedCityId: string | null;
  statusFilter: StockStatus | 'all';
  showLabels: boolean;
  showShipments: boolean;
  onSelectCity: (cityId: string | null) => void;
}

const VB_X = 0;
const VB_Y = 126;
const VB_W = 1052;
const VB_H = 486;

const EXTRUSION_LAYERS = 14;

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

const LABEL_OFFSETS: Record<string, { dx: number; dy: number }> = {
  istanbul: { dx: -2, dy: -4 },
  izmir: { dx: -3, dy: 4 },
  antalya: { dx: 4, dy: -4 },
  canakkale: { dx: 4, dy: 4 },
  hatay: { dx: 1, dy: 5 },
  yalova: { dx: 0, dy: 1 },
  kocaeli: { dx: 2, dy: 1 },
  trabzon: { dx: 0, dy: 2 },
  rize: { dx: 2, dy: 2 },
  mugla: { dx: 2, dy: 2 },
  van: { dx: 5, dy: 0 },
  bitlis: { dx: -4, dy: 3 },
};

/**
 * Low-Glare Soft Mineral Atlas Palette + 3D Extruded Side-Wall Shading
 */
const STATUS_COLORS: Record<
  StockStatus,
  {
    fill: string;
    hoverFill: string;
    focusedTopLight: string;
    focusedTopDark: string;
    stroke: string;
    focusStroke: string;
    wallDark: string;
    wallMid: string;
    wallLight: string;
    pin: string;
    subText: string;
  }
> = {
  yeterli: {
    fill: '#DCE7DF',
    hoverFill: '#E8F1EB',
    focusedTopLight: '#F1F7F2',
    focusedTopDark: '#D2E2D7',
    stroke: '#A3BBA9',
    focusStroke: '#1F6348',
    wallDark: '#476A55',
    wallMid: '#688F77',
    wallLight: '#8DB39B',
    pin: '#1F6348',
    subText: '#1F6348',
  },
  dikkat: {
    fill: '#EFE1C0',
    hoverFill: '#F5E9CE',
    focusedTopLight: '#FAF3E2',
    focusedTopDark: '#E7D3A6',
    stroke: '#CBB17D',
    focusStroke: '#9A5410',
    wallDark: '#876024',
    wallMid: '#AF833E',
    wallLight: '#CCA35E',
    pin: '#B45D0A',
    subText: '#8A480C',
  },
  kritik: {
    fill: '#EED0CE',
    hoverFill: '#F5DDDD',
    focusedTopLight: '#FAECEB',
    focusedTopDark: '#E6BFBC',
    stroke: '#CE9692',
    focusStroke: '#AE242A',
    wallDark: '#7F2E32',
    wallMid: '#A64A4E',
    wallLight: '#C57074',
    pin: '#AE242A',
    subText: '#921C22',
  },
};

interface BBox {
  x: number;
  y: number;
  width: number;
  height: number;
}

/** Interpolate hex colors smoothly across 3D extrusion depth */
function lerpHex(hexA: string, hexB: string, t: number): string {
  const a = parseInt(hexA.slice(1), 16);
  const b = parseInt(hexB.slice(1), 16);
  const ar = (a >> 16) & 255;
  const ag = (a >> 8) & 255;
  const ab = a & 255;
  const br = (b >> 16) & 255;
  const bg = (b >> 8) & 255;
  const bb = b & 255;
  const r = Math.round(ar + (br - ar) * t);
  const g = Math.round(ag + (bg - ag) * t);
  const bl = Math.round(ab + (bb - ab) * t);
  return `rgb(${r}, ${g}, ${bl})`;
}

export function TurkeyDisasterMap({
  provinces,
  shipments,
  selectedCityId,
  statusFilter,
  showLabels,
  showShipments,
  onSelectCity,
}: TurkeyDisasterMapProps) {
  const stageRef = useRef<HTMLDivElement | null>(null);
  const bgSvgRef = useRef<SVGSVGElement | null>(null);
  const bgGroupRef = useRef<SVGGElement | null>(null);
  const fgGroupRef = useRef<SVGGElement | null>(null);
  const pathRefs = useRef<Map<string, SVGPathElement>>(new Map());
  const bboxCache = useRef<Map<string, BBox>>(new Map());

  const [hoveredCityId, setHoveredCityId] = useState<string | null>(null);
  const [hoverAnchor, setHoverAnchor] = useState<{ x: number; y: number } | null>(null);
  const [containerSize, setContainerSize] = useState({ width: 1280, height: 800 });
  const [activeZoomScale, setActiveZoomScale] = useState(1);

  // Camera motion values (SVG space)
  const camX = useMotionValue(0);
  const camY = useMotionValue(0);
  const camScale = useMotionValue(1);
  const cameraTransform = useTransform(
    [camX, camY, camScale],
    ([x, y, s]) => `translate(${x} ${y}) scale(${s})`,
  );

  // Interactive 3D perspective tilt springs (activates when a province is focused/zoomed)
  const rawRotateX = useMotionValue(0);
  const rawRotateY = useMotionValue(0);
  const tiltX = useSpring(rawRotateX, { stiffness: 110, damping: 20, mass: 0.9 });
  const tiltY = useSpring(rawRotateY, { stiffness: 110, damping: 20, mass: 0.9 });
  const bgTiltX = useTransform(tiltX, (v) => v * 0.55);
  const bgTiltY = useTransform(tiltY, (v) => v * 0.35);

  // Sync native SVG `transform` directly on both layers at 60 FPS
  useEffect(() => {
    const apply = (val: string) => {
      bgGroupRef.current?.setAttribute('transform', val);
      fgGroupRef.current?.setAttribute('transform', val);
    };
    apply(cameraTransform.get());
    return cameraTransform.on('change', apply);
  }, [cameraTransform]);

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
    setHoveredCityId(null);
    setHoverAnchor(null);
  }, [statusFilter]);

  const selectedCity = selectedCityId ? provinceById.get(selectedCityId) ?? null : null;
  const rawHoveredCity =
    !selectedCity && hoveredCityId ? provinceById.get(hoveredCityId) ?? null : null;
  const hoveredCity = rawHoveredCity && isCityActive(rawHoveredCity) ? rawHoveredCity : null;

  useEffect(() => {
    const cache = bboxCache.current;
    pathRefs.current.forEach((el, id) => {
      try {
        const b = el.getBBox();
        if (Number.isFinite(b.width) && b.width > 0) {
          cache.set(id, { x: b.x, y: b.y, width: b.width, height: b.height });
        }
      } catch {
        // Ignore
      }
    });
  }, [provinces.length]);

  useEffect(() => {
    const updateSize = () => {
      setContainerSize({ width: window.innerWidth, height: window.innerHeight });
    };
    updateSize();
    window.addEventListener('resize', updateSize);
    return () => window.removeEventListener('resize', updateSize);
  }, []);

  const computeScreenAnchor = useCallback(
    (city: ProvinceDisasterData) => {
      const svg = bgSvgRef.current;
      if (!svg) return null;
      const rect = svg.getBoundingClientRect();
      if (rect.width <= 0 || rect.height <= 0) return null;

      const scaleX = rect.width / VB_W;
      const scaleY = rect.height / VB_H;
      const fitScale = Math.min(scaleX, scaleY);
      const renderedW = VB_W * fitScale;
      const renderedH = VB_H * fitScale;
      const offsetX = rect.left + (rect.width - renderedW) / 2;
      const offsetY = rect.top + (rect.height - renderedH) / 2;

      const s = camScale.get();
      const tx = camX.get();
      const ty = camY.get();
      const transformedX = city.centroid.x * s + tx;
      const transformedY = city.centroid.y * s + ty;

      return {
        x: offsetX + (transformedX - VB_X) * fitScale,
        y: offsetY + (transformedY - VB_Y) * fitScale,
      };
    },
    [camScale, camX, camY],
  );

  // Smooth zoom-in camera + 3D perspective angle transition
  useEffect(() => {
    const transition = {
      duration: 0.85,
      ease: [0.22, 1, 0.36, 1] as const,
    };

    if (!selectedCity) {
      setActiveZoomScale(1);
      rawRotateX.set(0);
      rawRotateY.set(0);
      const a1 = animate(camX, 0, transition);
      const a2 = animate(camY, 0, transition);
      const a3 = animate(camScale, 1, transition);
      return () => {
        a1.stop();
        a2.stop();
        a3.stop();
      };
    }

    const bbox = bboxCache.current.get(selectedCity.id);
    const cx = bbox ? bbox.x + bbox.width / 2 : selectedCity.centroid.x;
    const cy = bbox ? bbox.y + bbox.height / 2 : selectedCity.centroid.y;
    const bw = bbox ? Math.max(bbox.width, 28) : 65;
    const bh = bbox ? Math.max(bbox.height, 26) : 52;

    const isWide = containerSize.width >= 1024;
    const targetX = VB_X + VB_W * (isWide ? 0.34 : 0.5);
    const targetY = VB_Y + VB_H * 0.52;

    const rawScale = Math.min((VB_W * (isWide ? 0.32 : 0.45)) / bw, (VB_H * 0.5) / bh);
    const targetScale = Math.max(2.3, Math.min(rawScale, 5.2));
    setActiveZoomScale(targetScale);

    // Engage dramatic architectural 3D viewing angle
    rawRotateX.set(28);
    rawRotateY.set(-7);

    const targetTx = targetX - targetScale * cx;
    const targetTy = targetY - targetScale * cy;

    const a1 = animate(camX, targetTx, transition);
    const a2 = animate(camY, targetTy, transition);
    const a3 = animate(camScale, targetScale, transition);

    return () => {
      a1.stop();
      a2.stop();
      a3.stop();
    };
  }, [selectedCity, containerSize.width, camX, camY, camScale, rawRotateX, rawRotateY]);

  // Interactive 3D parallax tilt as the user moves the cursor in zoomed mode
  const handleStageMouseMove = useCallback(
    (e: React.MouseEvent<HTMLDivElement>) => {
      if (!selectedCity) return;
      const isWide = containerSize.width >= 1024;
      const focusCenterX = containerSize.width * (isWide ? 0.34 : 0.5);
      const focusCenterY = containerSize.height * 0.52;
      const nx = Math.max(-1, Math.min(1, (e.clientX - focusCenterX) / (containerSize.width * 0.45)));
      const ny = Math.max(-1, Math.min(1, (e.clientY - focusCenterY) / (containerSize.height * 0.45)));

      rawRotateX.set(28 - ny * 11);
      rawRotateY.set(nx * 14);
    },
    [selectedCity, containerSize, rawRotateX, rawRotateY],
  );

  const handleStageMouseLeave = useCallback(() => {
    if (!selectedCity) return;
    rawRotateX.set(28);
    rawRotateY.set(-7);
  }, [selectedCity, rawRotateX, rawRotateY]);

  const handleCityEnter = useCallback(
    (city: ProvinceDisasterData) => {
      if (selectedCityId || !isCityActive(city)) return;
      setHoveredCityId(city.id);
      const anchor = computeScreenAnchor(city);
      if (anchor) setHoverAnchor(anchor);
    },
    [selectedCityId, isCityActive, computeScreenAnchor],
  );

  const handleCityLeave = useCallback((cityId: string) => {
    setHoveredCityId((prev) => (prev === cityId ? null : prev));
  }, []);

  const handleCityClick = useCallback(
    (city: ProvinceDisasterData) => {
      if (!isCityActive(city)) return;
      setHoveredCityId(null);
      setHoverAnchor(null);
      onSelectCity(city.id === selectedCityId ? null : city.id);
    },
    [isCityActive, onSelectCity, selectedCityId],
  );

  const heroCity = selectedCity ?? hoveredCity;
  const isZoomed = Boolean(selectedCity);
  const isWide = containerSize.width >= 1024;

  const heroDepotPins = useMemo(() => {
    if (!selectedCity) return [];
    const bbox = bboxCache.current.get(selectedCity.id);
    const cx = selectedCity.centroid.x;
    const cy = selectedCity.centroid.y;
    const spreadX = bbox ? Math.min(bbox.width * 0.2, 15) : 8;
    const spreadY = bbox ? Math.min(bbox.height * 0.2, 11) : 6;
    const offsets = [
      { dx: -spreadX * 0.65, dy: -spreadY * 0.45 },
      { dx: spreadX * 0.65, dy: spreadY * 0.35 },
      { dx: 0, dy: -spreadY * 0.8 },
    ];
    return selectedCity.depots.map((depot, i) => ({
      ...depot,
      x: cx + (offsets[i]?.dx ?? 0),
      y: cy + (offsets[i]?.dy ?? 0),
    }));
  }, [selectedCity]);

  const backgroundFilterStyle = isZoomed
    ? 'blur(7.5px) opacity(0.36) saturate(0.45)'
    : hoveredCity
      ? 'blur(2px) opacity(0.74) saturate(0.82)'
      : 'blur(0px) opacity(1) saturate(1)';

  // Scale-compensated 3D slab depth so every province (from huge Konya to tiny Kilis) has consistent sculptural height
  const totalExtrusionSvg = isZoomed ? 15 / Math.max(activeZoomScale, 2.2) : 0;
  const pinStemHeight = isZoomed ? 12 / Math.max(activeZoomScale, 2.2) : 0;
  const pivotOrigin = isWide ? '34% 52%' : '50% 52%';

  return (
    <div
      ref={stageRef}
      className="relative flex h-full w-full items-center justify-center overflow-hidden select-none"
      style={{ perspective: '1250px' }}
      onMouseMove={handleStageMouseMove}
      onMouseLeave={handleStageMouseLeave}
      onClick={(e) => {
        if (e.target === e.currentTarget && selectedCityId) {
          onSelectCity(null);
        }
      }}
    >
      {/* Subtle Geographic Coordinate Ticks */}
      <div className="pointer-events-none fixed top-20 left-5 z-10 hidden flex-col gap-16 font-mono-num text-[10px] text-[#8E887B] lg:flex">
        <span>42°N</span>
        <span>39°N</span>
        <span>36°N</span>
      </div>

      {/* LAYER 1: Background Matte Cartographic Map (Tilts subtly with the tabletop & blurs on focus) */}
      <motion.div
        className="absolute inset-0 h-full w-full"
        style={{
          transformOrigin: pivotOrigin,
          rotateX: bgTiltX,
          rotateY: bgTiltY,
        }}
      >
        <svg
          ref={bgSvgRef}
          viewBox={`${VB_X} ${VB_Y} ${VB_W} ${VB_H}`}
          preserveAspectRatio="xMidYMid meet"
          className="h-full w-full px-4 pt-16 pb-12 sm:px-10"
          style={{
            filter: backgroundFilterStyle,
            transition: isZoomed
              ? 'filter 0.78s cubic-bezier(0.22, 1, 0.36, 1)'
              : 'filter 0.25s cubic-bezier(0.22, 1, 0.36, 1)',
          }}
          onClick={(e) => {
            if (e.target === e.currentTarget && selectedCityId) {
              onSelectCity(null);
            }
          }}
        >
          <defs>
            <filter id="atlasPaperShadow" x="-8%" y="-8%" width="116%" height="116%">
              <feDropShadow
                dx="0"
                dy="4"
                stdDeviation="6"
                floodColor="#1C1917"
                floodOpacity="0.11"
              />
            </filter>
          </defs>

          <g ref={bgGroupRef} filter="url(#atlasPaperShadow)">
            {/* Delicate cartographic graticule lines */}
            <g opacity={isZoomed ? 0.14 : 0.45} pointerEvents="none">
              {[210, 320, 430, 540].map((y) => (
                <line
                  key={`lat-${y}`}
                  x1={VB_X}
                  y1={y}
                  x2={VB_X + VB_W}
                  y2={y}
                  stroke="#BCB5A6"
                  strokeWidth={0.45}
                  strokeDasharray="2 5"
                />
              ))}
              {[160, 340, 520, 700, 880].map((x) => (
                <line
                  key={`lon-${x}`}
                  x1={x}
                  y1={VB_Y}
                  x2={x}
                  y2={VB_Y + VB_H}
                  stroke="#BCB5A6"
                  strokeWidth={0.45}
                  strokeDasharray="2 5"
                />
              ))}
            </g>

            {/* All 81 Provinces */}
            {provinces.map((city) => {
              const colors = STATUS_COLORS[city.status];
              const active = isCityActive(city);
              const isHero = heroCity?.id === city.id;

              return (
                <path
                  key={city.id}
                  ref={(el) => {
                    if (el) pathRefs.current.set(city.id, el);
                    else pathRefs.current.delete(city.id);
                  }}
                  d={city.path}
                  fill={!active ? '#D6D2C9' : colors.fill}
                  fillOpacity={isHero ? 0.25 : !active ? 0.58 : 1}
                  stroke={!active ? '#C4BFB4' : colors.stroke}
                  strokeWidth={0.8}
                  strokeLinejoin="round"
                  pointerEvents={active ? 'auto' : 'none'}
                  className={
                    active
                      ? 'cursor-pointer transition-colors duration-250'
                      : 'cursor-default transition-colors duration-250'
                  }
                  onMouseEnter={active ? () => handleCityEnter(city) : undefined}
                  onMouseLeave={active ? () => handleCityLeave(city.id) : undefined}
                  onClick={
                    active
                      ? (e) => {
                          e.stopPropagation();
                          handleCityClick(city);
                        }
                      : undefined
                  }
                />
              );
            })}

            {/* Editorial Aid Shipment Arcs (Bird's-Eye Mode) */}
            {showShipments && !isZoomed && (
              <g pointerEvents="none" opacity={statusFilter === 'all' ? 1 : 0.32}>
                {shipments.slice(0, 6).map((shipment) => {
                  const from = provinceById.get(shipment.fromCityId);
                  const to = provinceById.get(shipment.toCityId);
                  if (!from || !to) return null;
                  const midX = (from.centroid.x + to.centroid.x) / 2;
                  const dist = Math.hypot(
                    to.centroid.x - from.centroid.x,
                    to.centroid.y - from.centroid.y,
                  );
                  const midY = (from.centroid.y + to.centroid.y) / 2 - Math.min(46, dist * 0.22);
                  const d = `M ${from.centroid.x} ${from.centroid.y} Q ${midX} ${midY} ${to.centroid.x} ${to.centroid.y}`;

                  return (
                    <g key={shipment.id}>
                      <path
                        d={d}
                        fill="none"
                        stroke="rgba(29, 28, 25, 0.14)"
                        strokeWidth={2.2}
                        strokeLinecap="round"
                      />
                      <path
                        d={d}
                        fill="none"
                        stroke="#24529E"
                        strokeOpacity={0.78}
                        strokeWidth={1.2}
                        strokeLinecap="round"
                        className="shipment-arc"
                      />
                      <circle
                        cx={from.centroid.x}
                        cy={from.centroid.y}
                        r={2.1}
                        fill="#F4F1EA"
                        stroke="#24529E"
                        strokeWidth={1}
                      />
                      <circle cx={to.centroid.x} cy={to.centroid.y} r={2.4} fill="#AE242A" />
                    </g>
                  );
                })}
              </g>
            )}

            {/* Small, Crisp Province Names in Bird's-Eye View */}
            {showLabels && !isZoomed && (
              <g pointerEvents="none">
                {provinces.map((city) => {
                  const isHero = heroCity?.id === city.id;
                  if (isHero) return null;
                  const active = isCityActive(city);
                  const isCompact = COMPACT_CITY_IDS.has(city.id);
                  const nudge = LABEL_OFFSETS[city.id] ?? { dx: 0, dy: 0 };

                  return (
                    <text
                      key={`label-${city.id}`}
                      x={city.centroid.x + nudge.dx}
                      y={city.centroid.y + nudge.dy}
                      textAnchor="middle"
                      dominantBaseline="central"
                      fontSize={isCompact ? 4.7 : 5.6}
                      fontWeight={active ? 600 : 500}
                      letterSpacing="0.015em"
                      fill={active ? '#23201C' : '#9B9589'}
                      opacity={active ? 1 : 0.45}
                      style={{
                        paintOrder: 'stroke',
                        stroke: active ? 'rgba(242, 239, 232, 0.88)' : 'rgba(218, 214, 205, 0.7)',
                        strokeWidth: 1.7,
                        strokeLinejoin: 'round',
                      }}
                    >
                      {city.name}
                    </text>
                  );
                })}
              </g>
            )}
          </g>
        </svg>
      </motion.div>

      {/* LAYER 2: Foreground 3D Extruded Hero Province (Interactive 3D Tilt + Zero Blur!) */}
      <motion.div
        className="pointer-events-none absolute inset-0 h-full w-full"
        style={{
          transformOrigin: pivotOrigin,
          rotateX: tiltX,
          rotateY: tiltY,
        }}
      >
        <svg
          viewBox={`${VB_X} ${VB_Y} ${VB_W} ${VB_H}`}
          preserveAspectRatio="xMidYMid meet"
          className="h-full w-full px-4 pt-16 pb-12 sm:px-10"
        >
          <defs>
            {/* Hover gentle architectural shadow */}
            <filter id="paperLiftShadow" x="-45%" y="-45%" width="190%" height="190%">
              <feDropShadow
                dx="0"
                dy="8"
                stdDeviation="7"
                floodColor="#1C1917"
                floodOpacity="0.24"
              />
              <feDropShadow
                dx="0"
                dy="2"
                stdDeviation="2"
                floodColor="#1C1917"
                floodOpacity="0.14"
              />
            </filter>

            {/* Deep ambient ground contact shadow beneath the 3D extruded slab */}
            <filter id="groundShadow3D" x="-60%" y="-60%" width="220%" height="220%">
              <feGaussianBlur stdDeviation="5.5" />
            </filter>

            {/* Directional sunlit top face gradients per status */}
            {(['yeterli', 'dikkat', 'kritik'] as const).map((st) => (
              <linearGradient
                key={st}
                id={`topFace3D-${st}`}
                x1="12%"
                y1="0%"
                x2="88%"
                y2="100%"
              >
                <stop offset="0%" stopColor={STATUS_COLORS[st].focusedTopLight} />
                <stop offset="100%" stopColor={STATUS_COLORS[st].focusedTopDark} />
              </linearGradient>
            ))}
          </defs>

          <g ref={fgGroupRef}>
            <AnimatePresence>
              {heroCity && (() => {
                const colors = STATUS_COLORS[heroCity.status];
                const cx = heroCity.centroid.x;
                const cy = heroCity.centroid.y;
                const nudge = LABEL_OFFSETS[heroCity.id] ?? { dx: 0, dy: 0 };
                const liftScale = isZoomed ? 1.04 : 1.12;
                const liftY = isZoomed ? -totalExtrusionSvg * 0.45 : -4.2;

                return (
                  <motion.g
                    key={heroCity.id}
                    initial={{ opacity: 0.45 }}
                    animate={{ opacity: 1 }}
                    exit={{ opacity: 0 }}
                    transition={{ duration: isZoomed ? 0.3 : 0.16, ease: 'easeOut' }}
                  >
                    <g
                      transform={`translate(${cx} ${cy + liftY}) scale(${liftScale}) translate(${-cx} ${-cy})`}
                      filter={isZoomed ? undefined : 'url(#paperLiftShadow)'}
                    >
                      {/* 3D EXTRUDED ARCHITECTURAL RELIEF (Only when clicked/zoomed!) */}
                      {isZoomed && (
                        <g>
                          {/* 1. Ground Cast Shadow underneath the 3D slab */}
                          <path
                            d={heroCity.path}
                            transform={`translate(${totalExtrusionSvg * 0.35} ${totalExtrusionSvg * 1.55})`}
                            fill="#171412"
                            fillOpacity={0.34}
                            filter="url(#groundShadow3D)"
                          />

                          {/* 2. Stacked 3D Vertical Side Walls (bottom-to-top shaded extrusion) */}
                          {Array.from({ length: EXTRUSION_LAYERS }, (_, idx) => {
                            const progress = idx / (EXTRUSION_LAYERS - 1); // 0 = bottom base, 1 = just under top rim
                            const dy = totalExtrusionSvg * (1 - progress);
                            const dx = totalExtrusionSvg * 0.12 * (1 - progress);
                            const wallColor =
                              progress < 0.5
                                ? lerpHex(colors.wallDark, colors.wallMid, progress * 2)
                                : lerpHex(colors.wallMid, colors.wallLight, (progress - 0.5) * 2);

                            return (
                              <path
                                key={`wall-${idx}`}
                                d={heroCity.path}
                                transform={`translate(${dx} ${dy})`}
                                fill={wallColor}
                                stroke={wallColor}
                                strokeWidth={0.55}
                                strokeLinejoin="round"
                              />
                            );
                          })}
                        </g>
                      )}

                      {/* 3. Sunlit Top Face of the Province */}
                      <path
                        d={heroCity.path}
                        fill={isZoomed ? `url(#topFace3D-${heroCity.status})` : colors.hoverFill}
                        stroke={colors.focusStroke}
                        strokeWidth={isZoomed ? 0.55 : 1.55}
                        strokeLinejoin="round"
                      />

                      {/* 4. 3D Standing Logistics Depot Pins (Pure SVG vectors — zero blurry CSS transform layers!) */}
                      {isZoomed &&
                        heroDepotPins.map((pin) => {
                          const headR = 1.65 / Math.max(activeZoomScale / 3.2, 0.8);
                          const ringR = 2.6 / Math.max(activeZoomScale / 3.2, 0.8);

                          return (
                            <g key={pin.id}>
                              {/* Crisp concentric ground halo (no CSS transform layer promotion) */}
                              <ellipse
                                cx={pin.x}
                                cy={pin.y}
                                rx={ringR}
                                ry={ringR * 0.62}
                                fill={colors.pin}
                                fillOpacity={0.14}
                                stroke={colors.pin}
                                strokeOpacity={0.35}
                                strokeWidth={headR * 0.22}
                              />
                              {/* Ground base shadow */}
                              <ellipse
                                cx={pin.x + headR * 0.22}
                                cy={pin.y + headR * 0.14}
                                rx={headR * 0.85}
                                ry={headR * 0.48}
                                fill="#1C1917"
                                fillOpacity={0.28}
                              />
                              {/* Vertical 3D pin stem */}
                              <line
                                x1={pin.x}
                                y1={pin.y}
                                x2={pin.x}
                                y2={pin.y - pinStemHeight}
                                stroke="#292524"
                                strokeWidth={headR * 0.36}
                                strokeLinecap="round"
                              />
                              {/* Elevated 3D pin head */}
                              <circle
                                cx={pin.x}
                                cy={pin.y - pinStemHeight}
                                r={headR}
                                fill={colors.pin}
                                stroke="#F7F5F0"
                                strokeWidth={headR * 0.34}
                              />
                              {/* Specular highlight dot on pin head */}
                              <circle
                                cx={pin.x - headR * 0.28}
                                cy={pin.y - pinStemHeight - headR * 0.28}
                                r={headR * 0.25}
                                fill="#FFFFFF"
                                fillOpacity={0.9}
                              />
                            </g>
                          );
                        })}

                      {/* 5. Hover-only City Label inside SVG (Zoomed title rendered as crisp HTML overlay!) */}
                      {!isZoomed && (
                        <text
                          x={cx + nudge.dx}
                          y={cy + nudge.dy}
                          textAnchor="middle"
                          dominantBaseline="central"
                          fontSize={6.6}
                          fontWeight={700}
                          letterSpacing="0.03em"
                          fill="#1B1917"
                          style={{
                            paintOrder: 'stroke',
                            stroke: '#F4F1EA',
                            strokeWidth: 2.3,
                            strokeLinejoin: 'round',
                          }}
                        >
                          {heroCity.name}
                        </text>
                      )}
                    </g>
                  </motion.g>
                );
              })()}
            </AnimatePresence>
          </g>
        </svg>
      </motion.div>

      {/* Razor-Sharp HTML Title Overlay for Zoomed 3D City (Never blurs under SVG/3D scale!) */}
      <AnimatePresence>
        {selectedCity && (
          <motion.div
            key={`3d-caption-${selectedCity.id}`}
            initial={{ opacity: 0, y: 10 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: 6 }}
            transition={{ duration: 0.38, delay: 0.14, ease: [0.22, 1, 0.36, 1] }}
            style={{
              left: isWide ? '34%' : '50%',
              bottom: '76px',
            }}
            className="pointer-events-none fixed z-20 -translate-x-1/2"
          >
            <div className="flex items-center gap-3 rounded-lg border border-[#C6C0B4] bg-[#F3F0E9]/95 px-4 py-2 shadow-[0_12px_30px_rgba(23,22,20,0.14)] backdrop-blur-md">
              <span className="font-mono-num rounded bg-[#1B1A17] px-2 py-0.5 text-xs font-semibold text-[#F5F2EB]">
                {String(selectedCity.plateNumber).padStart(2, '0')}
              </span>
              <div className="flex items-baseline gap-2.5">
                <span className="font-serif-display text-lg font-bold tracking-tight text-[#1B1A17]">
                  {selectedCity.name}
                </span>
                <span
                  className="font-mono-num text-xs font-semibold"
                  style={{ color: STATUS_COLORS[selectedCity.status].subText }}
                >
                  Hazırlık %{selectedCity.readinessScore} · {selectedCity.depots.length} Depo
                </span>
              </div>
            </div>
          </motion.div>
        )}
      </AnimatePresence>

      {/* Floating Editorial Index Stock Card directly over the hovered active province */}
      <AnimatePresence>
        {hoveredCity && hoverAnchor && !selectedCity && (
          <CityHoverCard
            city={hoveredCity}
            anchor={hoverAnchor}
            containerSize={containerSize}
          />
        )}
      </AnimatePresence>
    </div>
  );
}
