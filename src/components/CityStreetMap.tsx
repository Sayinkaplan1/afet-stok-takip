import { useEffect, useMemo, useRef, useState } from 'react';
import * as maplibregl from 'maplibre-gl';
import 'maplibre-gl/dist/maplibre-gl.css';
import { motion } from 'framer-motion';
import { ArrowLeft, Box, Compass, Globe2, Layers, Navigation, Route } from 'lucide-react';
import { STOCK_CATEGORIES } from '../data/mockStockData';
import { PROVINCE_COORDS } from '../data/provinceCoordinates';
import type { ProvinceDisasterData, StockStatus } from '../types/disaster';

export interface CityStreetMapProps {
  city: ProvinceDisasterData;
  focusedDepotId: string | null;
  onBackTo3D: () => void;
  onBackToTurkey: () => void;
}

const PIN_COLOR: Record<StockStatus, string> = {
  yeterli: '#1F6348',
  dikkat: '#B45D0A',
  kritik: '#AE242A',
};

const OPENFREEMAP_POSITRON = 'https://tiles.openfreemap.org/styles/positron';

const OSM_FALLBACK_STYLE: maplibregl.StyleSpecification = {
  version: 8,
  sources: {
    osm: {
      type: 'raster',
      tiles: ['https://tile.openstreetmap.org/{z}/{x}/{y}.png'],
      tileSize: 256,
      attribution: '© OpenStreetMap',
    },
  },
  layers: [
    {
      id: 'osm-tiles',
      type: 'raster',
      source: 'osm',
    },
  ],
};

interface RouteSummary {
  isRealRoad: boolean;
  distanceKm: number;
  durationMin: number;
}

export function CityStreetMap({
  city,
  focusedDepotId,
  onBackTo3D,
  onBackToTurkey,
}: CityStreetMapProps) {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const mapRef = useRef<maplibregl.Map | null>(null);
  const markersRef = useRef<maplibregl.Marker[]>([]);
  const [is3DPitch, setIs3DPitch] = useState(true);
  const [mapReady, setMapReady] = useState(false);
  const [routeSummary, setRouteSummary] = useState<RouteSummary | null>(null);

  const center = useMemo(
    () => PROVINCE_COORDS[city.id] ?? { lat: 39.0, lng: 35.2, zoom: 11.2 },
    [city.id],
  );

  // Distribute depots realistically around the province's real GPS center
  const geoDepots = useMemo(() => {
    const offsets = [
      { dLat: 0.022, dLng: -0.032 },
      { dLat: -0.026, dLng: 0.036 },
      { dLat: 0.038, dLng: 0.028 },
    ];
    return city.depots.map((depot, i) => ({
      ...depot,
      lat: center.lat + (offsets[i]?.dLat ?? 0),
      lng: center.lng + (offsets[i]?.dLng ?? 0),
    }));
  }, [city.depots, center]);

  useEffect(() => {
    if (!containerRef.current) return;
    setMapReady(false);
    setRouteSummary(null);

    const abortController = new AbortController();
    const isWide = window.innerWidth >= 1024;
    const targetZoom = center.zoom ?? 11.2;

    const map = new maplibregl.Map({
      container: containerRef.current,
      style: OPENFREEMAP_POSITRON,
      center: [center.lng, center.lat],
      zoom: Math.max(7.8, targetZoom - 2.4),
      pitch: 16,
      bearing: 0,
      attributionControl: false,
    });

    mapRef.current = map;

    let fellBack = false;
    map.on('error', () => {
      if (!fellBack && !map.isStyleLoaded()) {
        fellBack = true;
        map.setStyle(OSM_FALLBACK_STYLE);
      }
    });

    const updateCorridorGeoJson = (coordinates: number[][]) => {
      const src = map.getSource('depot-corridors') as maplibregl.GeoJSONSource | undefined;
      if (!src) return;
      src.setData({
        type: 'Feature',
        properties: {},
        geometry: {
          type: 'LineString',
          coordinates,
        },
      });
    };

    const fetchOsrmRoadRoute = async (fallbackCoords: number[][]) => {
      if (geoDepots.length < 2) return;
      const waypoints = [...geoDepots, geoDepots[0]];
      const coordString = waypoints.map((d) => `${d.lng.toFixed(5)},${d.lat.toFixed(5)}`).join(';');
      const timeoutId = window.setTimeout(() => abortController.abort(), 4500);

      try {
        const res = await fetch(
          `https://router.project-osrm.org/route/v1/driving/${coordString}?overview=full&geometries=geojson`,
          { signal: abortController.signal },
        );
        window.clearTimeout(timeoutId);
        if (!res.ok) throw new Error('OSRM error');
        const json = (await res.json()) as {
          code?: string;
          routes?: Array<{
            distance: number;
            duration: number;
            geometry?: { coordinates: number[][] };
          }>;
        };
        const route = json.routes?.[0];
        if (route?.geometry?.coordinates && route.geometry.coordinates.length > 2) {
          updateCorridorGeoJson(route.geometry.coordinates);
          setRouteSummary({
            isRealRoad: true,
            distanceKm: Math.round((route.distance / 1000) * 10) / 10,
            durationMin: Math.max(4, Math.round(route.duration / 60)),
          });
          return;
        }
      } catch {
        window.clearTimeout(timeoutId);
        // Keep clean fallback straight corridor silently
      }

      if (!abortController.signal.aborted) {
        updateCorridorGeoJson(fallbackCoords);
        setRouteSummary({ isRealRoad: false, distanceKm: 0, durationMin: 0 });
      }
    };

    const setupOverlays = () => {
      const style = map.getStyle();

      // Tint all MapLibre seas, lakes, and rivers in harmonious calm cartographic blue
      for (const layer of style.layers ?? []) {
        const lid = layer.id.toLowerCase();
        if (lid.includes('water')) {
          try {
            if (layer.type === 'fill') {
              map.setPaintProperty(layer.id, 'fill-color', '#8BB8D8');
            } else if (layer.type === 'line') {
              map.setPaintProperty(layer.id, 'line-color', '#78A9CC');
            }
          } catch {
            // Ignore immutable or mismatched paint properties
          }
        }
      }

      const vectorSourceName = Object.keys(style.sources ?? {}).find(
        (key) => style.sources[key]?.type === 'vector',
      );
      if (vectorSourceName && !map.getLayer('afet-3d-buildings')) {
        try {
          map.addLayer({
            id: 'afet-3d-buildings',
            source: vectorSourceName,
            'source-layer': 'building',
            type: 'fill-extrusion',
            minzoom: 12.5,
            paint: {
              'fill-extrusion-color': '#D7D2C7',
              'fill-extrusion-height': ['coalesce', ['get', 'render_height'], 12],
              'fill-extrusion-base': ['coalesce', ['get', 'render_min_height'], 0],
              'fill-extrusion-opacity': 0.72,
            },
          });
        } catch {
          // Ignore if source lacks building layer
        }
      }

      const fallbackCoords = geoDepots.map((d) => [d.lng, d.lat]);
      if (fallbackCoords.length >= 2) {
        fallbackCoords.push(fallbackCoords[0]);
      }

      if (!map.getSource('depot-corridors')) {
        map.addSource('depot-corridors', {
          type: 'geojson',
          data: {
            type: 'Feature',
            properties: {},
            geometry: {
              type: 'LineString',
              coordinates: fallbackCoords,
            },
          },
        });

        map.addLayer({
          id: 'depot-corridors-glow',
          type: 'line',
          source: 'depot-corridors',
          layout: { 'line-join': 'round', 'line-cap': 'round' },
          paint: {
            'line-color': PIN_COLOR[city.status],
            'line-width': 6,
            'line-opacity': 0.18,
          },
        });

        map.addLayer({
          id: 'depot-corridors-main',
          type: 'line',
          source: 'depot-corridors',
          layout: { 'line-join': 'round', 'line-cap': 'round' },
          paint: {
            'line-color': PIN_COLOR[city.status],
            'line-width': 2.6,
            'line-opacity': 0.9,
          },
        });
      }

      // Fetch real road geometry between depots via OSRM
      void fetchOsrmRoadRoute(fallbackCoords);

      // Refined circular depot micro-markers with full per-depot stock breakdown in popup
      markersRef.current.forEach((m) => m.remove());
      markersRef.current = [];
      const fmt = (n: number) => new Intl.NumberFormat('tr-TR').format(n);

      geoDepots.forEach((depot, idx) => {
        const el = document.createElement('div');
        el.className = 'cursor-pointer';
        el.title = `${depot.name} (%${depot.capacityPercent})`;
        el.innerHTML = `
          <div style="display:flex;align-items:center;gap:5px;">
            <div style="position:relative;display:flex;align-items:center;justify-content:center;width:22px;height:22px;border-radius:999px;background:rgba(243,240,233,0.94);border:1.5px solid ${PIN_COLOR[city.status]};box-shadow:0 4px 12px rgba(23,22,20,0.18);">
              <span style="width:7px;height:7px;border-radius:999px;background:${PIN_COLOR[city.status]};"></span>
            </div>
            <span style="background:rgba(243,240,233,0.92);border:1px solid #CFC9BC;border-radius:4px;padding:1.5px 5px;font-family:'IBM Plex Mono',monospace;font-size:10px;font-weight:600;color:#292524;box-shadow:0 2px 6px rgba(23,22,20,0.08);">
              D${idx + 1} · %${depot.capacityPercent}
            </span>
          </div>
        `;

        const stockRows = STOCK_CATEGORIES.map((cat) => {
          const val = depot.stocks?.[cat.id] ?? 0;
          return `<div style="display:flex;justify-content:space-between;gap:8px;font-size:10.5px;">
            <span style="color:#666057;">${cat.shortName}</span>
            <span style="font-family:'IBM Plex Mono',monospace;font-weight:600;color:#1B1A17;">${fmt(val)}</span>
          </div>`;
        }).join('');

        const popup = new maplibregl.Popup({
          offset: 14,
          closeButton: false,
          className: 'afet-map-popup',
        }).setHTML(`
          <div style="font-family:'IBM Plex Sans',sans-serif;padding:2px;color:#1B1A17;min-width:200px;">
            <div style="font-weight:700;font-size:12px;">${depot.name}</div>
            <div style="font-size:10.5px;color:#666057;margin-top:2px;">
              Doluluk: <strong>%${depot.capacityPercent}</strong> · Personel: <strong>${depot.activeStaff}</strong>
            </div>
            <div style="display:grid;grid-template-columns:1fr 1fr;gap:4px 10px;margin-top:7px;padding-top:7px;border-top:1px solid #DED8CC;">
              ${stockRows}
            </div>
            <div style="font-size:9.5px;font-family:'IBM Plex Mono',monospace;color:#8A857E;margin-top:6px;">
              ${depot.lat.toFixed(4)}°N, ${depot.lng.toFixed(4)}°E
            </div>
          </div>
        `);

        const marker = new maplibregl.Marker({ element: el, anchor: 'left' })
          .setLngLat([depot.lng, depot.lat])
          .setPopup(popup)
          .addTo(map);

        markersRef.current.push(marker);
      });

      setMapReady(true);

      map.flyTo({
        center: [center.lng, center.lat],
        zoom: targetZoom,
        pitch: 52,
        bearing: -14,
        padding: isWide
          ? { right: 430, top: 64, bottom: 32, left: 32 }
          : { top: 72, bottom: Math.round(window.innerHeight * 0.48), left: 16, right: 16 },
        duration: 1450,
        essential: true,
      });
    };

    map.on('load', setupOverlays);

    return () => {
      abortController.abort();
      markersRef.current.forEach((m) => m.remove());
      markersRef.current = [];
      map.remove();
      mapRef.current = null;
    };
  }, [city.id, city.status, center, geoDepots]);

  useEffect(() => {
    if (!focusedDepotId || !mapRef.current || !mapReady) return;
    const depot = geoDepots.find((d) => d.id === focusedDepotId);
    if (!depot) return;
    const isWide = window.innerWidth >= 1024;
    mapRef.current.flyTo({
      center: [depot.lng, depot.lat],
      zoom: 13.4,
      pitch: 58,
      bearing: 12,
      padding: isWide ? { right: 430, top: 64, bottom: 32, left: 32 } : { top: 64 },
      duration: 1100,
    });
  }, [focusedDepotId, geoDepots, mapReady]);

  const togglePitch = () => {
    const map = mapRef.current;
    if (!map) return;
    const next = !is3DPitch;
    setIs3DPitch(next);
    map.easeTo({
      pitch: next ? 52 : 0,
      bearing: next ? -14 : 0,
      duration: 650,
    });
  };

  const resetCityCamera = () => {
    const map = mapRef.current;
    if (!map) return;
    const isWide = window.innerWidth >= 1024;
    map.flyTo({
      center: [center.lng, center.lat],
      zoom: center.zoom ?? 11.2,
      pitch: is3DPitch ? 52 : 0,
      bearing: is3DPitch ? -14 : 0,
      padding: isWide ? { right: 430, top: 64, bottom: 32, left: 32 } : { top: 64 },
      duration: 900,
    });
  };

  return (
    <motion.div
      key={`street-map-${city.id}`}
      initial={{ opacity: 0, scale: 1.03 }}
      animate={{ opacity: 1, scale: 1 }}
      exit={{ opacity: 0, scale: 0.98 }}
      transition={{ duration: 0.45, ease: [0.22, 1, 0.36, 1] }}
      className="relative h-full w-full overflow-hidden bg-[#B2D0E4]"
    >
      <div
        ref={containerRef}
        className="h-full w-full"
        style={{ filter: 'brightness(96%) contrast(99%)' }}
      />

      {/* Top-Left Stage Navigation Bar */}
      <div className="fixed top-[102px] left-3 z-20 flex flex-wrap items-center gap-1.5 md:top-[72px] sm:left-6 sm:gap-2">
        <button
          type="button"
          onClick={onBackTo3D}
          className="inline-flex items-center gap-1.5 rounded-md border border-[#C6C0B4] bg-[#F3F0E9]/95 px-2.5 py-1.5 text-xs font-semibold text-[#1B1A17] shadow-sm backdrop-blur-md transition hover:border-[#1B1A17] hover:bg-[#FAF8F3] sm:px-3 cursor-pointer"
        >
          <ArrowLeft className="h-3.5 w-3.5" />
          <Box className="h-3.5 w-3.5 text-[#57524A]" />
          <span className="hidden sm:inline">3D İl Görünümü</span>
          <span className="sm:hidden">3D İl</span>
        </button>

        <button
          type="button"
          onClick={onBackToTurkey}
          className="inline-flex items-center gap-1.5 rounded-md border border-[#C6C0B4] bg-[#EDEAE2]/92 px-2.5 py-1.5 text-xs font-medium text-[#44403C] shadow-sm backdrop-blur-md transition hover:border-[#1B1A17] hover:text-[#1B1A17] sm:px-3 cursor-pointer"
        >
          <Globe2 className="h-3.5 w-3.5" />
          <span className="hidden sm:inline">Türkiye Atlası</span>
          <span className="sm:hidden">Atlas</span>
        </button>

        <div className="hidden items-center gap-2 rounded-md border border-[#CCC6B8] bg-[#EDEAE2]/92 px-3 py-1.5 text-[11px] text-[#57524A] backdrop-blur-md md:flex">
          <Navigation className="h-3 w-3 text-[#24529E]" />
          <span className="font-mono-num">
            {center.lat.toFixed(4)}°N · {center.lng.toFixed(4)}°E
          </span>
          {routeSummary?.isRealRoad && (
            <>
              <span className="text-[#9A948A]">|</span>
              <span className="inline-flex items-center gap-1 font-medium text-[#1F6348]">
                <Route className="h-3 w-3" />
                Depolar arası karayolu: {routeSummary.distanceKm} km · {routeSummary.durationMin} dk
              </span>
            </>
          )}
        </div>
      </div>

      {/* MapLibre View Controls (top-right on mobile above bottom sheet, bottom-left on desktop) */}
      <div className="fixed top-[102px] right-3 z-20 flex items-center divide-x divide-[#D4CEC2] overflow-hidden rounded-md border border-[#C6C0B4] bg-[#EDEAE2]/95 shadow-sm backdrop-blur-md md:top-auto md:right-auto md:bottom-5 md:left-6">
        <button
          type="button"
          onClick={togglePitch}
          className="inline-flex items-center gap-1.5 px-2.5 py-1.5 text-xs font-semibold text-[#1B1A17] transition hover:bg-[#F5F2EB] sm:px-3 cursor-pointer"
        >
          <Layers className="h-3.5 w-3.5" />
          <span className="hidden sm:inline">{is3DPitch ? '3D Eğim (52°)' : '2D Kuş Bakışı'}</span>
          <span className="sm:hidden">{is3DPitch ? '3D' : '2D'}</span>
        </button>

        <button
          type="button"
          onClick={resetCityCamera}
          className="inline-flex items-center gap-1.5 px-2.5 py-1.5 text-xs font-medium text-[#57524A] transition hover:bg-[#F5F2EB] hover:text-[#1B1A17] sm:px-3 cursor-pointer"
        >
          <Compass className="h-3.5 w-3.5" />
          <span className="hidden sm:inline">Merkeze Odakla</span>
        </button>
      </div>
    </motion.div>
  );
}

export default CityStreetMap;
