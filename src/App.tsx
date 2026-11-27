import { lazy, Suspense, useCallback, useEffect, useMemo, useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import { Database, Eye, EyeOff, Loader2, RotateCcw, Route } from 'lucide-react';
import { CityDetailPanel } from './components/CityDetailPanel';
import { SimulationPage } from './components/SimulationPage';
import { TopCommandBar } from './components/TopCommandBar';
import { TurkeyMap3D } from './components/three/TurkeyMap3D';
import { estimateRoadTrip, formatEta, STOCK_CATEGORIES } from './data/mockStockData';
import { apiClient, mergeApiProvincesWithGeometry } from './services/apiClient';
import { stockService } from './services/stockService';
import type {
  AidShipment,
  ProvinceDisasterData,
  StockCategoryId,
  StockStatus,
} from './types/disaster';

// Lazy-load MapLibre GL street map so initial 3D Turkey bundle stays fast and light
const CityStreetMap = lazy(() => import('./components/CityStreetMap'));

export default function App() {
  const [provinces, setProvinces] = useState<ProvinceDisasterData[]>(() =>
    stockService.loadProvinces(),
  );
  const [shipments, setShipments] = useState<AidShipment[]>(() => stockService.loadShipments());
  const [dataSource, setDataSource] = useState<'local' | 'sql'>('local');
  const [appPage, setAppPage] = useState<'atlas' | 'simulation'>('atlas');
  const [selectedCityId, setSelectedCityId] = useState<string | null>(null);
  const [followedShipmentId, setFollowedShipmentId] = useState<string | null>(null);
  const [viewMode, setViewMode] = useState<'3d-turkey' | 'street-map'>('3d-turkey');
  const [focusedDepotId, setFocusedDepotId] = useState<string | null>(null);
  const [statusFilter, setStatusFilter] = useState<StockStatus | 'all'>('all');
  const [showLabels, setShowLabels] = useState(true);
  const [showShipments, setShowShipments] = useState(true);
  const [toast, setToast] = useState<string | null>(null);

  const selectedCity = useMemo(
    () => provinces.find((p) => p.id === selectedCityId) ?? null,
    [provinces, selectedCityId],
  );

  const showNotification = useCallback((msg: string) => {
    setToast(msg);
  }, []);

  /** Try connecting to ASP.NET Core C# + SQL Server API; gracefully stays in local mode if offline */
  const syncFromSqlApi = useCallback(
    async (notifyOnFail = false) => {
      const ok = await apiClient.checkHealth();
      if (!ok) {
        setDataSource('local');
        if (notifyOnFail) {
          showNotification('ASP.NET Core API (localhost:5200) kapalı — yerel modda devam ediliyor.');
        }
        return;
      }
      try {
        const [apiProvinces, apiShipments] = await Promise.all([
          apiClient.fetchProvinces(),
          apiClient.fetchShipments(),
        ]);
        setProvinces((prev) => mergeApiProvincesWithGeometry(prev, apiProvinces));
        setShipments(apiShipments);
        setDataSource('sql');
        if (notifyOnFail) {
          showNotification('SQL Server (ASP.NET Core API) bağlantısı aktif edildi.');
        }
      } catch {
        setDataSource('local');
      }
    },
    [showNotification],
  );

  useEffect(() => {
    void syncFromSqlApi(false);
  }, [syncFromSqlApi]);

  useEffect(() => {
    if (!toast) return;
    const timer = setTimeout(() => setToast(null), 3400);
    return () => clearTimeout(timer);
  }, [toast]);

  // ESC steps gracefully backwards: Street Map -> 3D City -> Convoy Follow -> Bird's-Eye 3D Turkey
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key !== 'Escape') return;
      if (viewMode === 'street-map') {
        setViewMode('3d-turkey');
        setFocusedDepotId(null);
      } else if (followedShipmentId) {
        setFollowedShipmentId(null);
      } else if (selectedCityId) {
        setSelectedCityId(null);
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [selectedCityId, followedShipmentId, viewMode]);

  const handleUpdateStock = useCallback(
    (cityId: string, categoryId: StockCategoryId, delta: number) => {
      const cat = STOCK_CATEGORIES.find((c) => c.id === categoryId);
      const city = provinces.find((p) => p.id === cityId);

      if (dataSource === 'sql') {
        void apiClient
          .updateCityStock(cityId, categoryId, delta)
          .then((apiProvinces) => {
            setProvinces((prev) => mergeApiProvincesWithGeometry(prev, apiProvinces));
            if (cat && city) {
              const sign = delta > 0 ? '+' : '';
              showNotification(
                `[SQL] ${city.name}: ${cat.shortName} ${sign}${delta} ${cat.unit} güncellendi.`,
              );
            }
          })
          .catch(() => {
            setProvinces((prev) => stockService.updateCityStock(prev, cityId, categoryId, delta));
          });
        return;
      }

      setProvinces((prev) => stockService.updateCityStock(prev, cityId, categoryId, delta));
      if (cat && city) {
        const sign = delta > 0 ? '+' : '';
        showNotification(`${city.name}: ${cat.shortName} ${sign}${delta} ${cat.unit} güncellendi.`);
      }
    },
    [provinces, dataSource, showNotification],
  );

  const handleDispatchShipment = useCallback(
    (fromCityId: string, toCityId: string, categoryId: StockCategoryId, amount: number) => {
      if (dataSource === 'sql') {
        const trip = estimateRoadTrip(fromCityId, toCityId);
        void apiClient
          .createShipment({
            fromCityId,
            toCityId,
            categoryId,
            amount,
            distanceKm: trip.distanceKm,
            etaMinutes: trip.etaMinutes,
          })
          .then((res) => {
            setProvinces((prev) => mergeApiProvincesWithGeometry(prev, res.provinces));
            setShipments(res.shipments);
            const cat = STOCK_CATEGORIES.find((c) => c.id === categoryId);
            showNotification(
              `[SQL] Sevkiyat kaydedildi (${new Intl.NumberFormat('tr-TR').format(amount)} ${cat?.unit ?? ''} ${cat?.shortName ?? ''}).`,
            );
          })
          .catch(() => {
            showNotification('SQL API sevkiyat kaydı sırasında hata oluştu.');
          });
        return;
      }

      const result = stockService.dispatchShipment(
        provinces,
        shipments,
        fromCityId,
        toCityId,
        categoryId,
        amount,
      );
      setProvinces(result.provinces);
      setShipments(result.shipments);

      if (result.created) {
        const cat = STOCK_CATEGORIES.find((c) => c.id === categoryId);
        showNotification(
          `${result.created.fromCityName} → ${result.created.toCityName}: ${new Intl.NumberFormat('tr-TR').format(result.created.amount)} ${cat?.unit ?? ''} ${cat?.shortName ?? ''} yola çıktı (ETA ${formatEta(result.created.etaMinutes)}).`,
        );
      }
    },
    [provinces, shipments, dataSource, showNotification],
  );

  const handleCompleteShipment = useCallback(
    (shipmentId: string) => {
      if (dataSource === 'sql') {
        void apiClient
          .completeShipment(shipmentId)
          .then((res) => {
            setProvinces((prev) => mergeApiProvincesWithGeometry(prev, res.provinces));
            setShipments(res.shipments);
            showNotification('[SQL] Sevkiyat teslim alındı ve hedef depo stokları güncellendi.');
          })
          .catch(() => showNotification('SQL API teslim güncellemesi başarısız.'));
        return;
      }

      const result = stockService.completeShipment(provinces, shipments, shipmentId);
      setProvinces(result.provinces);
      setShipments(result.shipments);
      if (result.shipment) {
        const cat = STOCK_CATEGORIES.find((c) => c.id === result.shipment!.categoryId);
        showNotification(
          `${result.shipment.toCityName} depolarına ${new Intl.NumberFormat('tr-TR').format(result.shipment.amount)} ${cat?.unit ?? ''} ${cat?.shortName ?? ''} teslim alındı.`,
        );
      }
    },
    [provinces, shipments, dataSource, showNotification],
  );

  const handleCancelShipment = useCallback(
    (shipmentId: string) => {
      if (dataSource === 'sql') {
        void apiClient
          .cancelShipment(shipmentId)
          .then((res) => {
            setProvinces((prev) => mergeApiProvincesWithGeometry(prev, res.provinces));
            setShipments(res.shipments);
            showNotification('[SQL] Sevkiyat iptal edildi ve stok kaynak depoya iade edildi.');
          })
          .catch(() => showNotification('SQL API iptal işlemi başarısız.'));
        return;
      }

      const result = stockService.cancelShipment(provinces, shipments, shipmentId);
      setProvinces(result.provinces);
      setShipments(result.shipments);
      if (result.shipment) {
        showNotification(
          `${result.shipment.fromCityName} → ${result.shipment.toCityName} sevkiyatı iptal edildi, stok kaynağa iade edildi.`,
        );
      }
    },
    [provinces, shipments, dataSource, showNotification],
  );

  const handleStatusFilterChange = useCallback(
    (nextFilter: StockStatus | 'all') => {
      setStatusFilter(nextFilter);
      if (nextFilter !== 'all' && selectedCityId) {
        const current = provinces.find((p) => p.id === selectedCityId);
        if (current && current.status !== nextFilter) {
          setViewMode('3d-turkey');
          setFocusedDepotId(null);
          setSelectedCityId(null);
        }
      }
    },
    [provinces, selectedCityId],
  );

  const handleSelectCity = useCallback((cityId: string | null) => {
    setFollowedShipmentId(null);
    setSelectedCityId(cityId);
    setFocusedDepotId(null);
    if (!cityId) {
      setViewMode('3d-turkey');
    }
  }, []);

  const handleFollowShipment = useCallback((shipmentId: string | null) => {
    setFollowedShipmentId(shipmentId);
    if (shipmentId) {
      setShowShipments(true);
      setViewMode('3d-turkey');
      setSelectedCityId(null);
      setFocusedDepotId(null);
    }
  }, []);

  const handleSelectFromSearchOrNeighbor = useCallback(
    (cityId: string) => {
      const target = provinces.find((p) => p.id === cityId);
      if (target && statusFilter !== 'all' && target.status !== statusFilter) {
        setStatusFilter('all');
      }
      setFollowedShipmentId(null);
      setSelectedCityId(cityId);
      setFocusedDepotId(null);
    },
    [provinces, statusFilter],
  );

  const handleEnterStreetMap = useCallback((cityId: string) => {
    setSelectedCityId(cityId);
    setFocusedDepotId(null);
    setViewMode('street-map');
  }, []);

  const handleFocusDepot = useCallback((depotId: string) => {
    setViewMode('street-map');
    setFocusedDepotId(depotId);
  }, []);

  const handleReset = useCallback(() => {
    const fresh = stockService.resetAll();
    setProvinces(fresh.provinces);
    setShipments(fresh.shipments);
    setSelectedCityId(null);
    setFollowedShipmentId(null);
    setViewMode('3d-turkey');
    setFocusedDepotId(null);
    setStatusFilter('all');
    showNotification('Stok verileri başlangıç değerlerine sıfırlandı.');
  }, [showNotification]);

  const inStreetMap = viewMode === 'street-map' && Boolean(selectedCity);

  if (appPage === 'simulation') {
    return (
      <SimulationPage
        baseProvinces={provinces}
        onExitSimulation={() => setAppPage('atlas')}
      />
    );
  }

  return (
    <div className="bg-atlas-paper relative h-[100dvh] w-screen overflow-hidden text-[#1B1A17]">
      {/* Editorial Top Masthead + Responsive Mobile Filter Strip */}
      <TopCommandBar
        provinces={provinces}
        statusFilter={statusFilter}
        onStatusFilterChange={handleStatusFilterChange}
        onSelectCity={handleSelectFromSearchOrNeighbor}
        onOpenSimulation={() => setAppPage('simulation')}
      />

      {/* Main Two-Stage Hybrid Map Viewport */}
      <main className="relative h-full w-full">
        {/* Stage 1: Real Three.js 3D Turkey Atlas */}
        <div
          className={`absolute inset-0 transition-opacity duration-400 ${
            inStreetMap ? 'pointer-events-none opacity-0' : 'opacity-100'
          }`}
        >
          <TurkeyMap3D
            provinces={provinces}
            shipments={shipments}
            selectedCityId={selectedCityId}
            followedShipmentId={followedShipmentId}
            statusFilter={statusFilter}
            showLabels={showLabels}
            showShipments={showShipments}
            onSelectCity={handleSelectCity}
            onFollowShipment={handleFollowShipment}
            onCompleteShipment={handleCompleteShipment}
            onEnterStreetMap={handleEnterStreetMap}
          />
        </div>

        {/* Stage 2: Lazy-Loaded MapLibre GL District, Road & Depot Map */}
        <AnimatePresence>
          {inStreetMap && selectedCity && (
            <div className="absolute inset-0 z-10">
              <Suspense
                fallback={
                  <div className="flex h-full w-full items-center justify-center bg-[#E3E0D7]">
                    <div className="flex items-center gap-2.5 rounded-lg border border-[#C6C0B4] bg-[#F3F0E9] px-4 py-2.5 text-xs font-semibold text-[#1B1A17] shadow-sm">
                      <Loader2 className="h-4 w-4 animate-spin text-[#1F6348]" />
                      {selectedCity.name} ilçe ve karayolu haritası yükleniyor...
                    </div>
                  </div>
                }
              >
                <CityStreetMap
                  city={selectedCity}
                  focusedDepotId={focusedDepotId}
                  onBackTo3D={() => {
                    setViewMode('3d-turkey');
                    setFocusedDepotId(null);
                  }}
                  onBackToTurkey={() => {
                    setViewMode('3d-turkey');
                    setFocusedDepotId(null);
                    setSelectedCityId(null);
                  }}
                />
              </Suspense>
            </div>
          )}
        </AnimatePresence>
      </main>

      {/* Right Editorial City Detail Sheet */}
      <AnimatePresence>
        {selectedCity && (
          <CityDetailPanel
            city={selectedCity}
            allProvinces={provinces}
            shipments={shipments}
            viewMode={viewMode}
            onToggleViewMode={() => {
              setFocusedDepotId(null);
              setViewMode((m) => (m === '3d-turkey' ? 'street-map' : '3d-turkey'));
            }}
            onFocusDepot={handleFocusDepot}
            onClose={() => {
              setViewMode('3d-turkey');
              setFocusedDepotId(null);
              setSelectedCityId(null);
            }}
            onJumpToCity={handleSelectFromSearchOrNeighbor}
            onUpdateStock={handleUpdateStock}
            onDispatchShipment={handleDispatchShipment}
            onCompleteShipment={handleCompleteShipment}
            onCancelShipment={handleCancelShipment}
            onFollowShipment={handleFollowShipment}
          />
        )}
      </AnimatePresence>

      {/* Bottom-Left Cartographic Legend & Layer Controls (Stage 1; hidden on mobile while bottom sheet is open) */}
      {!inStreetMap && (
        <div
          className={`fixed bottom-[max(1rem,env(safe-area-inset-bottom))] left-3 z-20 flex flex-wrap items-center gap-2 sm:left-6 ${
            selectedCity ? 'hidden lg:flex' : 'flex'
          }`}
        >
          <div className="hidden items-center gap-3.5 rounded-md border border-[#CBC5B8] bg-[#EDEAE2]/94 px-3 py-1.5 text-[11px] text-[#3F3B34] shadow-xs backdrop-blur-sm sm:flex">
            <span className="flex items-center gap-1.5">
              <span className="h-2.5 w-2.5 rounded-[2px] border border-[#96B19D] bg-[#DCE7DF]" />
              Yeterli (%70+)
            </span>
            <span className="flex items-center gap-1.5">
              <span className="h-2.5 w-2.5 rounded-[2px] border border-[#CBB17D] bg-[#EFE1C0]" />
              Dikkat (%44–69)
            </span>
            <span className="flex items-center gap-1.5">
              <span className="h-2.5 w-2.5 rounded-[2px] border border-[#CE9692] bg-[#EED0CE]" />
              Kritik (&lt;%44)
            </span>
          </div>

          <div className="flex items-center divide-x divide-[#D4CEC2] overflow-hidden rounded-md border border-[#CBC5B8] bg-[#EDEAE2]/94 shadow-xs backdrop-blur-sm">
            <button
              type="button"
              onClick={() => setShowLabels((v) => !v)}
              className={`inline-flex items-center gap-1.5 px-2.5 py-1.5 text-[11px] font-medium transition cursor-pointer ${
                showLabels
                  ? 'bg-[#F5F2EB] text-[#1B1A17]'
                  : 'text-[#7C766C] hover:text-[#1B1A17]'
              }`}
            >
              {showLabels ? <Eye className="h-3.5 w-3.5" /> : <EyeOff className="h-3.5 w-3.5" />}
              İsimler
            </button>

            <button
              type="button"
              onClick={() => setShowShipments((v) => !v)}
              className={`inline-flex items-center gap-1.5 px-2.5 py-1.5 text-[11px] font-medium transition cursor-pointer ${
                showShipments
                  ? 'bg-[#F5F2EB] text-[#24529E]'
                  : 'text-[#7C766C] hover:text-[#1B1A17]'
              }`}
            >
              <Route className="h-3.5 w-3.5" />
              Sevkiyatlar
            </button>

            <button
              type="button"
              onClick={handleReset}
              title="Verileri sıfırla"
              className="inline-flex items-center gap-1 px-2.5 py-1.5 text-[11px] font-medium text-[#5E5950] transition hover:bg-[#F5F2EB] hover:text-[#1B1A17] cursor-pointer"
            >
              <RotateCcw className="h-3.5 w-3.5" />
              Sıfırla
            </button>

            <button
              type="button"
              onClick={() => void syncFromSqlApi(true)}
              title="ASP.NET Core + SQL Server bağlantısını kontrol et"
              className={`inline-flex items-center gap-1.5 px-2.5 py-1.5 text-[11px] font-semibold transition cursor-pointer ${
                dataSource === 'sql'
                  ? 'bg-[#E7F3EC] text-[#15523C]'
                  : 'text-[#5E5950] hover:bg-[#F5F2EB] hover:text-[#1B1A17]'
              }`}
            >
              <Database className="h-3.5 w-3.5" />
              {dataSource === 'sql' ? 'SQL Bağlı' : 'Yerel Mod'}
            </button>
          </div>
        </div>
      )}

      {/* Subtle Bottom-Right Map Hint */}
      <AnimatePresence mode="wait">
        {!selectedCity && (
          <motion.div
            key="hint-birdseye"
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            className="pointer-events-none fixed right-6 bottom-4 z-20 hidden text-[11px] text-[#666057] lg:block"
          >
            {statusFilter === 'all'
              ? 'Özet kart için ilin üzerine gelin · 3D yakınlaşmak için tıklayın'
              : `Filtre aktif: Yalnızca "${
                  statusFilter === 'kritik'
                    ? 'Kritik'
                    : statusFilter === 'dikkat'
                      ? 'Dikkat'
                      : 'Yeterli'
                }" iller etkileşime açık`}
          </motion.div>
        )}
      </AnimatePresence>

      {/* Clean Ink Toast */}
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
