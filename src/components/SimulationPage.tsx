import { lazy, Suspense, useCallback, useEffect, useMemo, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import {
  Activity,
  AlertTriangle,
  ArrowLeft,
  Check,
  CheckCircle2,
  ChevronDown,
  ChevronUp,
  Clock,
  Loader2,
  MapPin,
  PackageOpen,
  Play,
  RotateCcw,
  Send,
  Truck,
  X,
} from 'lucide-react';
import { TurkeyMap3D } from './three/TurkeyMap3D';
import {
  applyEarthquakeImpact,
  computeDeficitRecommendations,
  createPreEarthquakeBaseline,
  MARAS_EARTHQUAKE_SCENARIO,
  type DeficitRecommendation,
  type ImpactTier,
} from '../data/simulationScenarios';
import {
  computeReadiness,
  distributeStocksAcrossDepots,
  estimateRoadTrip,
  formatEta,
  STOCK_CATEGORIES,
} from '../data/mockStockData';
import type {
  AidShipment,
  ProvinceDisasterData,
  StockCategoryId,
} from '../types/disaster';

const CityStreetMap = lazy(() => import('./CityStreetMap'));

interface SimulationPageProps {
  baseProvinces: ProvinceDisasterData[];
  onExitSimulation: () => void;
}

const TIER_BADGE: Record<ImpactTier, { label: string; cls: string }> = {
  epicenter: {
    label: 'Merkez Üssü',
    cls: 'border-[#E6A4A6] bg-[#F9E3E3] text-[#921C22]',
  },
  severe: {
    label: '1. Derece',
    cls: 'border-[#F0B8B8] bg-[#FCEAEA] text-[#991B1B]',
  },
  moderate: {
    label: '2. Derece',
    cls: 'border-[#F4D094] bg-[#FEF3DF] text-[#92400E]',
  },
};

function nowHHMM(): string {
  const d = new Date();
  return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
}

/** Pure in-memory stock update for the isolated simulation sandbox (never touches live localStorage!) */
function updateSandboxStock(
  provinces: ProvinceDisasterData[],
  cityId: string,
  categoryId: StockCategoryId,
  delta: number,
): ProvinceDisasterData[] {
  const timeLabel = `Sim ${nowHHMM()}`;
  return provinces.map((city) => {
    if (city.id !== cityId) return city;
    const current = city.stocks[categoryId];
    const nextQty = Math.max(0, Math.min(current.targetCapacity * 1.5, current.quantity + delta));
    const updatedStocks = {
      ...city.stocks,
      [categoryId]: {
        ...current,
        quantity: Math.round(nextQty),
        lastUpdated: timeLabel,
      },
    };
    const { score, status } = computeReadiness(updatedStocks);
    return {
      ...city,
      stocks: updatedStocks,
      depots: distributeStocksAcrossDepots(city.depots, updatedStocks),
      readinessScore: score,
      status,
      lastAuditTime: timeLabel,
    };
  });
}

export function SimulationPage({ baseProvinces, onExitSimulation }: SimulationPageProps) {
  const scenario = MARAS_EARTHQUAKE_SCENARIO;

  const [simProvinces, setSimProvinces] = useState<ProvinceDisasterData[]>(() =>
    createPreEarthquakeBaseline(baseProvinces),
  );
  const [simShipments, setSimShipments] = useState<AidShipment[]>([]);
  const [triggered, setTriggered] = useState(false);
  const [selectedCityId, setSelectedCityId] = useState<string | null>(null);
  const [followedShipmentId, setFollowedShipmentId] = useState<string | null>(null);
  const [inStreetMap, setInStreetMap] = useState(false);
  const [activeTab, setActiveTab] = useState<'iller' | 'eksikler' | 'konvoylar'>('iller');
  const [categoryFilter, setCategoryFilter] = useState<StockCategoryId | 'all'>('all');
  const [expandedCityId, setExpandedCityId] = useState<string | null>('kahramanmaras');
  const [mobileSheetSize, setMobileSheetSize] = useState<'peek' | 'half' | 'full'>('half');
  const [toast, setToast] = useState<string | null>(null);

  const provinceById = useMemo(
    () => new Map(simProvinces.map((p) => [p.id, p])),
    [simProvinces],
  );

  const epicenterCity = provinceById.get(scenario.epicenterCityId) ?? null;
  const selectedCity = selectedCityId ? provinceById.get(selectedCityId) ?? null : null;

  const affectedProvinces = useMemo(() => {
    return scenario.affected
      .map((profile) => {
        const city = provinceById.get(profile.cityId);
        return city ? { profile, city } : null;
      })
      .filter(Boolean) as Array<{
      profile: (typeof scenario.affected)[number];
      city: ProvinceDisasterData;
    }>;
  }, [provinceById, scenario.affected]);

  const deficits = useMemo(
    () => (triggered ? computeDeficitRecommendations(simProvinces, scenario) : []),
    [triggered, simProvinces, scenario],
  );

  const filteredDeficits = useMemo(
    () =>
      categoryFilter === 'all'
        ? deficits
        : deficits.filter((d) => d.categoryId === categoryFilter),
    [deficits, categoryFilter],
  );

  const activeConvoys = useMemo(
    () => simShipments.filter((s) => s.status === 'Yolda'),
    [simShipments],
  );

  const simMetrics = useMemo(() => {
    const criticalCount = affectedProvinces.filter((a) => a.city.status === 'kritik').length;
    const avgReadiness = Math.round(
      affectedProvinces.reduce((acc, a) => acc + a.city.readinessScore, 0) /
        Math.max(1, affectedProvinces.length),
    );
    return {
      affectedCount: affectedProvinces.length,
      criticalCount,
      avgReadiness,
      deficitCount: deficits.length,
      activeConvoyCount: activeConvoys.length,
    };
  }, [affectedProvinces, deficits.length, activeConvoys.length]);

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 3200);
    return () => clearTimeout(t);
  }, [toast]);

  // ESC navigates smoothly inside simulation mode
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key !== 'Escape') return;
      if (inStreetMap) {
        setInStreetMap(false);
      } else if (followedShipmentId) {
        setFollowedShipmentId(null);
      } else if (selectedCityId) {
        setSelectedCityId(null);
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [inStreetMap, followedShipmentId, selectedCityId]);

  const handleTriggerEarthquake = useCallback(() => {
    const baseline = createPreEarthquakeBaseline(baseProvinces);
    const impacted = applyEarthquakeImpact(baseline, scenario);
    setSimProvinces(impacted);
    setSimShipments([]);
    setSelectedCityId(null);
    setFollowedShipmentId(null);
    setInStreetMap(false);
    setTriggered(true);
    setExpandedCityId('kahramanmaras');
    setActiveTab('iller');
    setToast('7.7 Mw Kahramanmaraş depremi simüle edildi — 11 ilde acil stok açıkları tespit edildi.');
  }, [baseProvinces, scenario]);

  const handleResetSimulation = useCallback(() => {
    setSimProvinces(createPreEarthquakeBaseline(baseProvinces));
    setSimShipments([]);
    setTriggered(false);
    setSelectedCityId(null);
    setFollowedShipmentId(null);
    setInStreetMap(false);
    setActiveTab('iller');
    setToast('Simülasyon T=0 başlangıç durumuna sıfırlandı.');
  }, [baseProvinces]);

  const handleDispatchFromRecommendation = useCallback(
    (rec: DeficitRecommendation) => {
      setSimProvinces((prev) =>
        updateSandboxStock(prev, rec.donorCityId, rec.categoryId, -rec.recommendedSendQty),
      );
      const trip = estimateRoadTrip(rec.donorCityId, rec.targetCityId);
      const newShipment: AidShipment = {
        id: `sim-svk-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
        fromCityId: rec.donorCityId,
        fromCityName: rec.donorCityName,
        toCityId: rec.targetCityId,
        toCityName: rec.targetCityName,
        categoryId: rec.categoryId,
        amount: rec.recommendedSendQty,
        distanceKm: trip.distanceKm,
        etaMinutes: trip.etaMinutes,
        status: 'Yolda',
        createdAt: nowHHMM(),
      };
      setSimShipments((prev) => [newShipment, ...prev]);
      setToast(
        `3D Tır yola çıktı: ${rec.donorCityName} → ${rec.targetCityName} (${new Intl.NumberFormat('tr-TR').format(rec.recommendedSendQty)} ${rec.unit} ${rec.categoryShortName})`,
      );
    },
    [],
  );

  /** Launch coordinated 3D relief convoys for the top 6 most urgent distinct city deficits */
  const handleAutoDispatchBatch = useCallback(() => {
    if (!triggered || deficits.length === 0) return;

    let workingProvinces = simProvinces;
    const created: AidShipment[] = [];
    const usedCityIds = new Set<string>();

    // Pick top priority shortage from up to 6 distinct affected cities (so 6 trucks fan out simultaneously!)
    const picks: DeficitRecommendation[] = [];
    for (const rec of deficits) {
      if (picks.length >= 6) break;
      if (!usedCityIds.has(rec.targetCityId)) {
        picks.push(rec);
        usedCityIds.add(rec.targetCityId);
      }
    }
    // Fill remaining slots if fewer than 6 distinct cities remain
    for (const rec of deficits) {
      if (picks.length >= 6) break;
      if (!picks.some((p) => p.id === rec.id)) {
        picks.push(rec);
      }
    }

    for (const rec of picks) {
      const donor = workingProvinces.find((p) => p.id === rec.donorCityId);
      if (!donor) continue;
      const available = donor.stocks[rec.categoryId].quantity;
      const sendQty = Math.min(rec.recommendedSendQty, Math.floor(available * 0.45));
      if (sendQty < 10) continue;

      workingProvinces = updateSandboxStock(workingProvinces, rec.donorCityId, rec.categoryId, -sendQty);
      created.push({
        id: `sim-auto-${Date.now()}-${created.length}`,
        fromCityId: rec.donorCityId,
        fromCityName: rec.donorCityName,
        toCityId: rec.targetCityId,
        toCityName: rec.targetCityName,
        categoryId: rec.categoryId,
        amount: sendQty,
        distanceKm: rec.distanceKm,
        etaMinutes: rec.etaMinutes,
        status: 'Yolda',
        createdAt: nowHHMM(),
      });
    }

    if (created.length === 0) {
      setToast('Gönderilecek yeni kritik açık kalmadı.');
      return;
    }

    setSimProvinces(workingProvinces);
    setSimShipments((prev) => [...created, ...prev]);
    setSelectedCityId(null);
    setFollowedShipmentId(null);
    setActiveTab('konvoylar');
    setToast(`${created.length} il için çevre illerden eşzamanlı 3D yardım tırları yola çıkarıldı!`);
  }, [triggered, deficits, simProvinces]);

  const handleCompleteShipment = useCallback(
    (shipmentId: string) => {
      const target = simShipments.find((s) => s.id === shipmentId && s.status === 'Yolda');
      if (!target) return;
      setSimProvinces((prev) =>
        updateSandboxStock(prev, target.toCityId, target.categoryId, target.amount),
      );
      setSimShipments((prev) =>
        prev.map((s) =>
          s.id === shipmentId ? { ...s, status: 'Teslim Edildi', updatedAt: nowHHMM() } : s,
        ),
      );
      const cat = STOCK_CATEGORIES.find((c) => c.id === target.categoryId);
      setToast(
        `${target.toCityName} depolarına ${new Intl.NumberFormat('tr-TR').format(target.amount)} ${cat?.unit ?? ''} ${cat?.shortName ?? ''} teslim alındı.`,
      );
    },
    [simShipments],
  );

  const handleCancelShipment = useCallback(
    (shipmentId: string) => {
      const target = simShipments.find((s) => s.id === shipmentId && s.status === 'Yolda');
      if (!target) return;
      setSimProvinces((prev) =>
        updateSandboxStock(prev, target.fromCityId, target.categoryId, target.amount),
      );
      setSimShipments((prev) =>
        prev.map((s) =>
          s.id === shipmentId ? { ...s, status: 'İptal Edildi', updatedAt: nowHHMM() } : s,
        ),
      );
      if (followedShipmentId === shipmentId) setFollowedShipmentId(null);
      setToast(`${target.fromCityName} → ${target.toCityName} konvoyu iptal edildi.`);
    },
    [simShipments, followedShipmentId],
  );

  const handleDeliverAllConvoys = useCallback(() => {
    const active = simShipments.filter((s) => s.status === 'Yolda');
    if (active.length === 0) return;

    let nextProvinces = simProvinces;
    for (const s of active) {
      nextProvinces = updateSandboxStock(nextProvinces, s.toCityId, s.categoryId, s.amount);
    }
    const stamp = nowHHMM();
    setSimProvinces(nextProvinces);
    setSimShipments((prev) =>
      prev.map((s) => (s.status === 'Yolda' ? { ...s, status: 'Teslim Edildi', updatedAt: stamp } : s)),
    );
    setFollowedShipmentId(null);
    setToast(`Yoldaki ${active.length} 3D yardım tırı hedeflere teslim edildi — stoklar güncellendi!`);
  }, [simShipments, simProvinces]);

  // Camera default smoothly frames Southern/Eastern Turkey disaster zone left of the right-hand panel
  const simCameraPos: [number, number, number] = triggered ? [3.6, 12.2, 8.8] : [1.8, 16.5, 9.6];
  const simCameraTarget: [number, number, number] = triggered ? [3.8, 0.2, 1.85] : [1.6, 0, 0.6];

  const formatNum = (n: number) => new Intl.NumberFormat('tr-TR').format(n);

  const mobileSheetCls =
    mobileSheetSize === 'peek'
      ? 'h-[112px]'
      : mobileSheetSize === 'full'
        ? 'h-[82dvh]'
        : 'h-[48dvh]';

  return (
    <div className="bg-atlas-paper relative h-[100dvh] w-screen overflow-hidden text-[#1B1A17]">
      {/* Dedicated Simulation Top Masthead */}
      <header className="fixed inset-x-0 top-0 z-30 flex h-14 items-center justify-between gap-3 border-b border-[#C9B7B2] bg-[#ECE6DE]/96 px-4 backdrop-blur-md sm:px-6">
        <div className="flex items-center gap-3 min-w-0">
          <button
            type="button"
            onClick={onExitSimulation}
            className="inline-flex shrink-0 items-center gap-1.5 rounded-md border border-[#C6C0B4] bg-[#F5F2EB] px-2.5 py-1.5 text-xs font-semibold text-[#1B1A17] transition hover:border-[#1B1A17] cursor-pointer"
          >
            <ArrowLeft className="h-3.5 w-3.5" />
            <span className="hidden sm:inline">Canlı Atlasa Dön</span>
          </button>

          <div className="flex items-center gap-2 min-w-0">
            <span className="inline-flex shrink-0 items-center gap-1 rounded bg-[#AE242A] px-2 py-0.5 font-mono-num text-[10px] font-bold tracking-wider text-[#F5F2EB] uppercase">
              <Activity className="h-3 w-3" />
              Simülasyon
            </span>
            <span className="font-serif-display truncate text-sm font-bold text-[#1B1A17] sm:text-base">
              {scenario.title}
            </span>
          </div>
        </div>

        {/* Center Primary Simulation Controls */}
        <div className="flex items-center gap-2 shrink-0">
          {!triggered ? (
            <button
              type="button"
              onClick={handleTriggerEarthquake}
              className="inline-flex items-center gap-1.5 rounded-md bg-[#AE242A] px-3.5 py-1.5 text-xs font-semibold text-[#FAF8F4] shadow-sm transition hover:bg-[#921C22] cursor-pointer"
            >
              <Play className="h-3.5 w-3.5 fill-current" />
              Depremi Başlat ({scenario.magnitude})
            </button>
          ) : (
            <>
              <button
                type="button"
                onClick={handleAutoDispatchBatch}
                disabled={deficits.length === 0}
                className="inline-flex items-center gap-1.5 rounded-md bg-[#1B1A17] px-3 py-1.5 text-xs font-semibold text-[#F5F2EB] transition hover:bg-[#2F2D28] disabled:opacity-45 cursor-pointer"
              >
                <Truck className="h-3.5 w-3.5" />
                <span className="hidden md:inline">Otomatik 3D Konvoy Başlat</span>
                <span className="md:hidden">Oto Konvoy</span>
              </button>
              <button
                type="button"
                onClick={handleResetSimulation}
                className="inline-flex items-center gap-1 rounded-md border border-[#C6C0B4] bg-[#F5F2EB] px-2.5 py-1.5 text-xs font-semibold text-[#44403C] transition hover:border-[#1B1A17] hover:text-[#1B1A17] cursor-pointer"
              >
                <RotateCcw className="h-3.5 w-3.5" />
                <span className="hidden sm:inline">Sıfırla</span>
              </button>
            </>
          )}
        </div>

        {/* Right Live Sandbox Status */}
        <div className="hidden items-center divide-x divide-[#CFC8BC] xl:flex">
          <div className="pr-3.5 text-right">
            <div className="font-mono-num text-xs font-bold text-[#AE242A]">
              {triggered ? `${simMetrics.criticalCount} / 11 il` : 'T=0 Hazır'}
            </div>
            <div className="text-[10px] text-[#756F65]">Kritik bölge</div>
          </div>
          <div className="pl-3.5 text-right">
            <div className="font-mono-num text-xs font-bold text-[#24529E]">
              {simMetrics.activeConvoyCount} tır
            </div>
            <div className="text-[10px] text-[#756F65]">Yolda (3D)</div>
          </div>
        </div>
      </header>

      {/* Main 3D Simulation Stage */}
      <main className="relative h-full w-full">
        <div
          className={`absolute inset-0 transition-opacity duration-350 ${
            inStreetMap ? 'pointer-events-none opacity-0' : 'opacity-100'
          }`}
        >
          <TurkeyMap3D
            provinces={simProvinces}
            shipments={simShipments}
            selectedCityId={selectedCityId}
            followedShipmentId={followedShipmentId}
            statusFilter="all"
            showLabels={true}
            showShipments={true}
            seismicEpicenter={
              epicenterCity ? { centroid: epicenterCity.centroid, active: triggered } : null
            }
            defaultCameraPos={simCameraPos}
            defaultCameraTarget={simCameraTarget}
            onSelectCity={(id) => {
              setFollowedShipmentId(null);
              setSelectedCityId(id);
              if (id && scenario.affected.some((a) => a.cityId === id)) {
                setExpandedCityId(id);
                setActiveTab('iller');
              }
            }}
            onFollowShipment={(id) => {
              setFollowedShipmentId(id);
              if (id) setSelectedCityId(null);
            }}
            onCompleteShipment={handleCompleteShipment}
            onEnterStreetMap={(id) => {
              setSelectedCityId(id);
              setInStreetMap(true);
            }}
          />
        </div>

        {/* Optional Drill-Down into Real MapLibre Street Map during Simulation */}
        <AnimatePresence>
          {inStreetMap && selectedCity && (
            <div className="absolute inset-0 z-10">
              <Suspense
                fallback={
                  <div className="flex h-full w-full items-center justify-center bg-[#E3E0D7]">
                    <div className="flex items-center gap-2 rounded-lg border border-[#C6C0B4] bg-[#F3F0E9] px-4 py-2.5 text-xs font-semibold text-[#1B1A17]">
                      <Loader2 className="h-4 w-4 animate-spin text-[#AE242A]" />
                      {selectedCity.name} şehir haritası yükleniyor...
                    </div>
                  </div>
                }
              >
                <CityStreetMap
                  city={selectedCity}
                  focusedDepotId={null}
                  onBackTo3D={() => setInStreetMap(false)}
                  onBackToTurkey={() => {
                    setInStreetMap(false);
                    setSelectedCityId(null);
                  }}
                />
              </Suspense>
            </div>
          )}
        </AnimatePresence>
      </main>

      {/* Right-Hand Desktop Drawer / Collapsible Mobile Bottom Sheet */}
      <aside
        className={`fixed inset-x-0 bottom-0 z-20 flex flex-col rounded-t-2xl border-t border-[#CEC8BC] bg-[#EFECE5]/97 shadow-[0_-14px_40px_rgba(23,22,20,0.16)] backdrop-blur-md transition-[height] duration-300 lg:inset-x-auto lg:top-14 lg:right-0 lg:bottom-0 lg:h-auto lg:w-full lg:max-w-[435px] lg:rounded-none lg:border-t-0 lg:border-l lg:shadow-[-18px_0_44px_rgba(23,22,20,0.1)] ${mobileSheetCls}`}
      >
        {/* Mobile Sheet Handle (< lg only) */}
        <div className="flex items-center justify-between border-b border-[#DED8CC] px-4 py-1.5 lg:hidden">
          <button
            type="button"
            onClick={() =>
              setMobileSheetSize((s) => (s === 'peek' ? 'half' : s === 'half' ? 'full' : 'half'))
            }
            className="inline-flex items-center gap-1 text-[11px] font-semibold text-[#57524A] cursor-pointer"
          >
            {mobileSheetSize === 'full' ? (
              <ChevronDown className="h-3.5 w-3.5" />
            ) : (
              <ChevronUp className="h-3.5 w-3.5" />
            )}
            {mobileSheetSize === 'peek'
              ? 'Paneli Aç'
              : mobileSheetSize === 'full'
                ? 'Yarı Ekran'
                : 'Genişlet'}
          </button>

          <button
            type="button"
            onClick={() => setMobileSheetSize((s) => (s === 'peek' ? 'half' : 'peek'))}
            aria-label="Simülasyon panelini daralt veya aç"
            className="h-1.5 w-10 rounded-full bg-[#C2BCB0] cursor-pointer"
          />

          <button
            type="button"
            onClick={() => setMobileSheetSize((s) => (s === 'peek' ? 'half' : 'peek'))}
            className="text-[11px] font-medium text-[#666057] cursor-pointer"
          >
            {mobileSheetSize === 'peek' ? 'Göster' : '3D Haritayı Gör'}
          </button>
        </div>

        {/* Scenario Summary Header */}
        <div className="border-b border-[#D8D3C7] px-4 pt-3 pb-3 lg:px-5 lg:pt-4 lg:pb-3.5">
          <div className="flex items-center justify-between gap-2">
            <span className="font-mono-num text-[10px] font-semibold uppercase tracking-wider text-[#756F65]">
              {scenario.dateReference} · Derinlik {scenario.depthKm} km
            </span>
            <span
              className={`rounded border px-2 py-0.5 font-mono-num text-[10px] font-bold ${
                triggered
                  ? 'border-[#E6A4A6] bg-[#F9E3E3] text-[#921C22]'
                  : 'border-[#BFE0D0] bg-[#E9F5EF] text-[#15523C]'
              }`}
            >
              {triggered ? `AKTİF · ${scenario.magnitude}` : 'SENARYO HAZIR'}
            </span>
          </div>

          <h2 className="font-serif-display mt-1.5 text-xl font-bold text-[#1B1A17]">
            {scenario.subtitle}
          </h2>

          {/* Mini Metrics Grid */}
          <div className="mt-3 grid grid-cols-3 gap-2">
            <div className="rounded-md border border-[#D8D3C7] bg-[#F5F2EB] px-2.5 py-2">
              <div className="text-[10px] text-[#756F65]">Bölge Hazırlık</div>
              <div
                className={`font-mono-num mt-0.5 text-base font-bold ${
                  simMetrics.avgReadiness < 45
                    ? 'text-[#AE242A]'
                    : simMetrics.avgReadiness < 70
                      ? 'text-[#9A5410]'
                      : 'text-[#1F6348]'
                }`}
              >
                %{simMetrics.avgReadiness}
              </div>
            </div>
            <div className="rounded-md border border-[#D8D3C7] bg-[#F5F2EB] px-2.5 py-2">
              <div className="text-[10px] text-[#756F65]">Eksik Kalem</div>
              <div className="font-mono-num mt-0.5 text-base font-bold text-[#1B1A17]">
                {triggered ? simMetrics.deficitCount : 0}
              </div>
            </div>
            <div className="rounded-md border border-[#D8D3C7] bg-[#F5F2EB] px-2.5 py-2">
              <div className="text-[10px] text-[#756F65]">Yoldaki 3D Tır</div>
              <div className="font-mono-num mt-0.5 text-base font-bold text-[#24529E]">
                {simMetrics.activeConvoyCount}
              </div>
            </div>
          </div>

          {/* Navigation Tabs (Visible once simulation is triggered) */}
          {triggered && (
            <div className="mt-3.5 -mb-3.5 flex items-center gap-4 border-t border-[#DED8CC] pt-2.5">
              {(
                [
                  { id: 'iller', label: `Etkilenen 11 İl`, icon: MapPin },
                  { id: 'eksikler', label: `Eksikler (${deficits.length})`, icon: AlertTriangle },
                  {
                    id: 'konvoylar',
                    label: `3D Tırlar (${activeConvoys.length})`,
                    icon: Truck,
                  },
                ] as const
              ).map((tab) => {
                const Icon = tab.icon;
                const active = activeTab === tab.id;
                return (
                  <button
                    key={tab.id}
                    type="button"
                    onClick={() => setActiveTab(tab.id)}
                    className={`inline-flex items-center gap-1.5 border-b-2 pb-2.5 text-xs font-semibold transition cursor-pointer ${
                      active
                        ? 'border-[#1B1A17] text-[#1B1A17]'
                        : 'border-transparent text-[#756F65] hover:text-[#1B1A17]'
                    }`}
                  >
                    <Icon className="h-3.5 w-3.5" />
                    {tab.label}
                  </button>
                );
              })}
            </div>
          )}
        </div>

        {/* Drawer Body */}
        <div className="flex-1 overflow-y-auto px-5 py-4">
          {!triggered ? (
            /* Pre-Trigger Scenario Briefing */
            <div className="space-y-4">
              <p className="text-xs leading-relaxed text-[#57524A]">{scenario.description}</p>

              <div className="rounded-lg border border-[#D4CEC2] bg-[#F5F2EB] p-3.5">
                <div className="text-[11px] font-bold uppercase tracking-wider text-[#292524]">
                  Senaryo Kapsamındaki 11 İl
                </div>
                <div className="mt-2.5 flex flex-wrap gap-1.5">
                  {affectedProvinces.map(({ profile, city }) => (
                    <span
                      key={city.id}
                      className={`inline-flex items-center gap-1 rounded border px-2 py-0.5 text-[11px] font-medium ${TIER_BADGE[profile.tier].cls}`}
                    >
                      <span className="font-mono-num text-[10px] opacity-75">
                        {String(city.plateNumber).padStart(2, '0')}
                      </span>
                      {city.name}
                    </span>
                  ))}
                </div>
              </div>

              <div className="rounded-lg border border-[#D4CEC2] bg-[#EAE6DD] p-3.5 text-xs text-[#44403C] space-y-1.5">
                <div className="font-semibold text-[#1B1A17]">Simülasyon Nasıl Çalışır?</div>
                <p>1. Depremi başlattığında merkez üssü Kahramanmaraş&apos;tan sismik dalgalar yayılır.</p>
                <p>2. 11 ilde gerçekçi hasar derecesine göre acil stok açıkları oluşur.</p>
                <p>
                  3. Sistem her eksik malzeme için <strong>en yakın yeterli çevre ili</strong> bulur ve
                  tek tıkla <strong>3D yardım tırları</strong> yola çıkarmanı sağlar.
                </p>
                <p className="text-[11px] text-[#756F65] pt-1">
                  * Simülasyon izole çalışır; ana haritadaki canlı verilerini etkilemez.
                </p>
              </div>

              <button
                type="button"
                onClick={handleTriggerEarthquake}
                className="flex w-full items-center justify-center gap-2 rounded-md bg-[#AE242A] py-3 text-xs font-bold text-[#FAF8F4] shadow-sm transition hover:bg-[#921C22] cursor-pointer"
              >
                <Play className="h-4 w-4 fill-current" />
                Kahramanmaraş Deprem Simülasyonunu Başlat ({scenario.magnitude})
              </button>
            </div>
          ) : (
            <>
              {/* TAB 1: Etkilenen 11 İl & İl Bazlı Hızlı Takviye */}
              {activeTab === 'iller' && (
                <div className="space-y-2.5">
                  {affectedProvinces.map(({ profile, city }) => {
                    const cityDeficits = deficits.filter((d) => d.targetCityId === city.id);
                    const isExpanded = expandedCityId === city.id;
                    const badge = TIER_BADGE[profile.tier];

                    return (
                      <div
                        key={city.id}
                        className={`overflow-hidden rounded-lg border transition ${
                          selectedCityId === city.id
                            ? 'border-[#1B1A17] bg-[#F7F4ED]'
                            : 'border-[#D4CEC2] bg-[#F5F2EB]'
                        }`}
                      >
                        <button
                          type="button"
                          onClick={() => {
                            setExpandedCityId(isExpanded ? null : city.id);
                            setSelectedCityId(city.id);
                            setFollowedShipmentId(null);
                          }}
                          className="flex w-full items-center justify-between gap-2 px-3.5 py-2.5 text-left cursor-pointer hover:bg-[#FAF8F2]"
                        >
                          <div className="min-w-0">
                            <div className="flex items-center gap-2">
                              <span className="font-mono-num text-[11px] font-semibold text-[#756F65]">
                                {String(city.plateNumber).padStart(2, '0')}
                              </span>
                              <span className="text-xs font-bold text-[#1B1A17]">{city.name}</span>
                              <span
                                className={`rounded border px-1.5 py-0.5 text-[9.5px] font-semibold ${badge.cls}`}
                              >
                                {badge.label}
                              </span>
                            </div>
                            <div className="mt-1 flex items-center gap-2 text-[10.5px] text-[#666057]">
                              {cityDeficits.length > 0 ? (
                                <span className="text-[#921C22] font-medium">
                                  {cityDeficits.length} malzeme eksik
                                </span>
                              ) : (
                                <span className="inline-flex items-center gap-1 text-[#1F6348] font-medium">
                                  <CheckCircle2 className="h-3 w-3" />
                                  Stok dengelendi
                                </span>
                              )}
                            </div>
                          </div>

                          <div className="text-right shrink-0">
                            <div
                              className={`font-mono-num text-sm font-bold ${
                                city.status === 'kritik'
                                  ? 'text-[#AE242A]'
                                  : city.status === 'dikkat'
                                    ? 'text-[#9A5410]'
                                    : 'text-[#1F6348]'
                              }`}
                            >
                              %{city.readinessScore}
                            </div>
                            <div className="mt-1 h-1 w-14 overflow-hidden rounded-full bg-[#DFD9CD]">
                              <div
                                style={{ width: `${city.readinessScore}%` }}
                                className={`h-full rounded-full ${
                                  city.status === 'kritik'
                                    ? 'bg-[#AE242A]'
                                    : city.status === 'dikkat'
                                      ? 'bg-[#B45D0A]'
                                      : 'bg-[#1F6348]'
                                }`}
                              />
                            </div>
                          </div>
                        </button>

                        {/* Expanded Deficit List with 1-Click 3D Truck Dispatch */}
                        {isExpanded && (
                          <div className="border-t border-[#E2DDD3] bg-[#EDEAE2]/65 px-3.5 py-2.5 space-y-2">
                            {cityDeficits.length === 0 ? (
                              <div className="py-1 text-center text-[11px] font-medium text-[#1F6348]">
                                Bu ilin tüm kritik malzemeleri güvenli eşikte.
                              </div>
                            ) : (
                              cityDeficits.map((rec) => (
                                <div
                                  key={rec.id}
                                  className="flex items-center justify-between gap-2 rounded border border-[#D8D3C7] bg-[#F5F2EB] px-2.5 py-2 text-[11px]"
                                >
                                  <div className="min-w-0">
                                    <div className="flex items-center gap-1.5">
                                      <span className="font-bold text-[#1B1A17]">
                                        {rec.categoryShortName}
                                      </span>
                                      <span className="font-mono-num text-[10px] font-semibold text-[#AE242A]">
                                        %{rec.fillPercent}
                                      </span>
                                    </div>
                                    <div className="text-[10px] text-[#666057]">
                                      Kaynak: <strong>{rec.donorCityName}</strong> · ~{rec.distanceKm}{' '}
                                      km ({formatEta(rec.etaMinutes)})
                                    </div>
                                  </div>
                                  <button
                                    type="button"
                                    onClick={() => handleDispatchFromRecommendation(rec)}
                                    className="inline-flex shrink-0 items-center gap-1 rounded bg-[#1B1A17] px-2.5 py-1 text-[10.5px] font-semibold text-[#F5F2EB] transition hover:bg-[#AE242A] cursor-pointer"
                                  >
                                    <Send className="h-3 w-3" />
                                    +{formatNum(rec.recommendedSendQty)}
                                  </button>
                                </div>
                              ))
                            )}
                          </div>
                        )}
                      </div>
                    );
                  })}
                </div>
              )}

              {/* TAB 2: Tüm Eksik Malzemeler & Toplu Konvoy */}
              {activeTab === 'eksikler' && (
                <div className="space-y-3">
                  {/* Category filter pills */}
                  <div className="flex flex-wrap gap-1">
                    <button
                      type="button"
                      onClick={() => setCategoryFilter('all')}
                      className={`rounded border px-2 py-1 text-[10.5px] font-semibold transition cursor-pointer ${
                        categoryFilter === 'all'
                          ? 'border-[#1B1A17] bg-[#1B1A17] text-[#F5F2EB]'
                          : 'border-[#D4CEC2] bg-[#F5F2EB] text-[#57524A] hover:border-[#1B1A17]'
                      }`}
                    >
                      Tümü ({deficits.length})
                    </button>
                    {STOCK_CATEGORIES.map((cat) => (
                      <button
                        key={cat.id}
                        type="button"
                        onClick={() => setCategoryFilter(cat.id)}
                        className={`rounded border px-2 py-1 text-[10.5px] font-semibold transition cursor-pointer ${
                          categoryFilter === cat.id
                            ? 'border-[#1B1A17] bg-[#1B1A17] text-[#F5F2EB]'
                            : 'border-[#D4CEC2] bg-[#F5F2EB] text-[#57524A] hover:border-[#1B1A17]'
                        }`}
                      >
                        {cat.shortName}
                      </button>
                    ))}
                  </div>

                  {filteredDeficits.length === 0 ? (
                    <div className="rounded-lg border border-[#BFE0D0] bg-[#E9F5EF] p-5 text-center text-xs font-medium text-[#15523C]">
                      <PackageOpen className="mx-auto mb-1.5 h-5 w-5" />
                      Seçili kategoride kritik malzeme açığı kalmadı!
                    </div>
                  ) : (
                    <div className="space-y-2">
                      {filteredDeficits.slice(0, 24).map((rec) => (
                        <div
                          key={rec.id}
                          className="rounded-lg border border-[#D4CEC2] bg-[#F5F2EB] p-3 text-xs"
                        >
                          <div className="flex items-start justify-between gap-2">
                            <div>
                              <div className="flex items-center gap-1.5">
                                <span className="font-bold text-[#1B1A17]">
                                  {rec.targetCityName}
                                </span>
                                <span className="text-[#8A857E]">·</span>
                                <span className="font-semibold text-[#921C22]">
                                  {rec.categoryName} (%{rec.fillPercent})
                                </span>
                              </div>
                              <div className="mt-1 flex items-center gap-1.5 text-[11px] text-[#57524A]">
                                <Clock className="h-3 w-3 text-[#24529E]" />
                                En yakın kaynak: <strong>{rec.donorCityName}</strong> (~
                                {rec.distanceKm} km · {formatEta(rec.etaMinutes)})
                              </div>
                            </div>

                            <button
                              type="button"
                              onClick={() => handleDispatchFromRecommendation(rec)}
                              className="inline-flex shrink-0 items-center gap-1 rounded-md bg-[#1B1A17] px-2.5 py-1.5 text-[11px] font-semibold text-[#F5F2EB] transition hover:bg-[#AE242A] cursor-pointer"
                            >
                              <Truck className="h-3 w-3" />
                              Gönder ({formatNum(rec.recommendedSendQty)})
                            </button>
                          </div>
                        </div>
                      ))}
                    </div>
                  )}
                </div>
              )}

              {/* TAB 3: Simülasyon 3D Konvoyları & Teslimat */}
              {activeTab === 'konvoylar' && (
                <div className="space-y-3">
                  {activeConvoys.length > 0 && (
                    <button
                      type="button"
                      onClick={handleDeliverAllConvoys}
                      className="flex w-full items-center justify-center gap-1.5 rounded-md border border-[#96BFA9] bg-[#E3F1E9] py-2 text-xs font-semibold text-[#15523C] transition hover:bg-[#D2E9DC] cursor-pointer"
                    >
                      <Check className="h-3.5 w-3.5" />
                      Yoldaki Tüm 3D Tırları Teslim Al ({activeConvoys.length})
                    </button>
                  )}

                  {simShipments.length === 0 ? (
                    <div className="rounded-lg border border-dashed border-[#C6C0B4] p-5 text-center text-xs text-[#666057]">
                      Henüz yola çıkarılmış simülasyon tırı yok. Üstteki{' '}
                      <strong>&ldquo;Otomatik 3D Konvoy Başlat&rdquo;</strong> veya il listesi
                      üzerinden sevkiyat başlatabilirsin.
                    </div>
                  ) : (
                    <div className="divide-y divide-[#DED8CC] rounded-lg border border-[#D4CEC2] bg-[#F5F2EB]">
                      {simShipments.map((s) => {
                        const cat = STOCK_CATEGORIES.find((c) => c.id === s.categoryId);
                        const isActive = s.status === 'Yolda';
                        const isDelivered = s.status === 'Teslim Edildi';

                        return (
                          <div key={s.id} className="px-3.5 py-3 text-xs">
                            <div className="flex items-start justify-between gap-2">
                              <div>
                                <div className="font-semibold text-[#1B1A17]">
                                  {s.fromCityName} → {s.toCityName}
                                </div>
                                <div className="mt-0.5 text-[11px] text-[#666057]">
                                  {formatNum(s.amount)} {cat?.unit} {cat?.shortName} · ~
                                  {s.distanceKm} km · ETA {formatEta(s.etaMinutes)}
                                </div>
                              </div>
                              <span
                                className={`shrink-0 rounded border px-2 py-0.5 text-[10px] font-semibold ${
                                  isActive
                                    ? 'border-[#BFDBFE] bg-[#EFF6FF] text-[#1D4ED8]'
                                    : isDelivered
                                      ? 'border-[#BFE0D0] bg-[#E9F5EF] text-[#15523C]'
                                      : 'border-[#D4CEC2] bg-[#E8E4DC] text-[#666057]'
                                }`}
                              >
                                {s.status}
                              </span>
                            </div>

                            {isActive && (
                              <div className="mt-2.5 flex items-center gap-1.5">
                                <button
                                  type="button"
                                  onClick={() => {
                                    setSelectedCityId(null);
                                    setInStreetMap(false);
                                    setFollowedShipmentId(s.id);
                                  }}
                                  className="inline-flex items-center gap-1 rounded border border-[#BFDBFE] bg-[#EFF6FF] px-2.5 py-1 text-[11px] font-semibold text-[#1D4ED8] transition hover:bg-[#DBEAFE] cursor-pointer"
                                >
                                  <Truck className="h-3 w-3" />
                                  3D Takip
                                </button>
                                <button
                                  type="button"
                                  onClick={() => handleCompleteShipment(s.id)}
                                  className="inline-flex flex-1 items-center justify-center gap-1 rounded border border-[#A6CEB9] bg-[#E7F3EC] py-1 text-[11px] font-semibold text-[#15523C] transition hover:bg-[#D6EBDF] cursor-pointer"
                                >
                                  <Check className="h-3 w-3" />
                                  Teslim Alındı
                                </button>
                                <button
                                  type="button"
                                  onClick={() => handleCancelShipment(s.id)}
                                  className="inline-flex items-center justify-center rounded border border-[#D4CEC2] bg-[#EDEAE2] px-2 py-1 text-[#57524A] transition hover:border-[#AE242A] hover:bg-[#F5DDDD] hover:text-[#921C22] cursor-pointer"
                                >
                                  <X className="h-3 w-3" />
                                </button>
                              </div>
                            )}
                          </div>
                        );
                      })}
                    </div>
                  )}
                </div>
              )}
            </>
          )}
        </div>
      </aside>

      {/* Bottom-Left Simulation Legend */}
      {!inStreetMap && (
        <div className="fixed bottom-4 left-4 z-20 hidden items-center gap-3.5 rounded-md border border-[#CBC5B8] bg-[#EDEAE2]/94 px-3 py-1.5 text-[11px] text-[#3F3B34] shadow-xs backdrop-blur-sm sm:flex">
          <span className="flex items-center gap-1.5">
            <span className="h-2.5 w-2.5 rounded-full bg-[#AE242A]" />
            Merkez Üssü / Kritik
          </span>
          <span className="flex items-center gap-1.5">
            <span className="h-2.5 w-2.5 rounded-[2px] border border-[#CBB17D] bg-[#EFE1C0]" />
            Dikkat
          </span>
          <span className="flex items-center gap-1.5">
            <span className="h-2.5 w-2.5 rounded-[2px] border border-[#96B19D] bg-[#DCE7DF]" />
            Kaynak İl (Yeterli)
          </span>
        </div>
      )}

      {/* Toast */}
      <AnimatePresence>
        {toast && (
          <motion.div
            initial={{ opacity: 0, y: 14 }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: 10 }}
            className="fixed bottom-14 left-1/2 z-50 -translate-x-1/2 rounded-md border border-[#2E2C28] bg-[#171614] px-4 py-2 text-xs font-medium text-[#FAF9F6] shadow-lg"
          >
            {toast}
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}
