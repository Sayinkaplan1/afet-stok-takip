import { useMemo, useState } from 'react';
import { motion } from 'framer-motion';
import {
  ArrowLeft,
  Box,
  Building2,
  Check,
  ChevronDown,
  ChevronUp,
  Clock,
  Map as MapIcon,
  MapPin,
  Minus,
  Package,
  Plus,
  Send,
  Truck,
  Users,
  X,
} from 'lucide-react';
import { estimateRoadTrip, formatEta, STOCK_CATEGORIES } from '../data/mockStockData';
import type {
  AidShipment,
  ProvinceDisasterData,
  StockCategoryId,
  StockStatus,
} from '../types/disaster';

interface CityDetailPanelProps {
  city: ProvinceDisasterData;
  allProvinces: ProvinceDisasterData[];
  shipments: AidShipment[];
  viewMode: '3d-turkey' | 'street-map';
  onToggleViewMode: () => void;
  onFocusDepot: (depotId: string) => void;
  onClose: () => void;
  onJumpToCity: (cityId: string) => void;
  onUpdateStock: (cityId: string, categoryId: StockCategoryId, delta: number) => void;
  onDispatchShipment: (
    fromCityId: string,
    toCityId: string,
    categoryId: StockCategoryId,
    amount: number,
  ) => void;
  onCompleteShipment: (shipmentId: string) => void;
  onCancelShipment: (shipmentId: string) => void;
  onFollowShipment: (shipmentId: string) => void;
}

const STATUS_STYLE: Record<
  StockStatus,
  { label: string; ring: string; badge: string; bar: string }
> = {
  yeterli: {
    label: 'Yeterli',
    ring: '#1F6348',
    badge: 'border-[#BFE0D0] bg-[#E9F5EF] text-[#15523C]',
    bar: 'bg-[#1F6348]',
  },
  dikkat: {
    label: 'Dikkat',
    ring: '#B45D0A',
    badge: 'border-[#F4D094] bg-[#FEF3DF] text-[#92400E]',
    bar: 'bg-[#B45D0A]',
  },
  kritik: {
    label: 'Kritik',
    ring: '#AE242A',
    badge: 'border-[#F0B8B8] bg-[#FCEAEA] text-[#991B1B]',
    bar: 'bg-[#AE242A]',
  },
};

export function CityDetailPanel({
  city,
  allProvinces,
  shipments,
  viewMode,
  onToggleViewMode,
  onFocusDepot,
  onClose,
  onJumpToCity,
  onUpdateStock,
  onDispatchShipment,
  onCompleteShipment,
  onCancelShipment,
  onFollowShipment,
}: CityDetailPanelProps) {
  const [activeTab, setActiveTab] = useState<'stok' | 'depolar' | 'sevkiyat'>('stok');
  const [mobileSheetSize, setMobileSheetSize] = useState<'peek' | 'half' | 'full'>('half');
  const [transferDirection, setTransferDirection] = useState<'in' | 'out'>('in');
  const [partnerCityId, setPartnerCityId] = useState<string>(
    city.neighbors[0] ?? (city.id === 'ankara' ? 'istanbul' : 'ankara'),
  );
  const [transferCategory, setTransferCategory] = useState<StockCategoryId>('cadir');
  const [transferAmount, setTransferAmount] = useState<number>(500);

  const statusMeta = STATUS_STYLE[city.status];
  const formatNum = (n: number) => new Intl.NumberFormat('tr-TR').format(n);

  const neighborCities = city.neighbors
    .map((id) => allProvinces.find((p) => p.id === id))
    .filter((p): p is ProvinceDisasterData => Boolean(p));

  const cityShipments = shipments.filter(
    (s) => s.fromCityId === city.id || s.toCityId === city.id,
  );

  const validPartnerId =
    partnerCityId && partnerCityId !== city.id
      ? partnerCityId
      : neighborCities[0]?.id ?? allProvinces.find((p) => p.id !== city.id)?.id ?? '';

  const previewTrip = useMemo(() => {
    if (!validPartnerId) return null;
    return transferDirection === 'in'
      ? estimateRoadTrip(validPartnerId, city.id)
      : estimateRoadTrip(city.id, validPartnerId);
  }, [validPartnerId, transferDirection, city.id]);

  const handleTransferSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!validPartnerId || transferAmount <= 0) return;
    if (transferDirection === 'in') {
      onDispatchShipment(validPartnerId, city.id, transferCategory, transferAmount);
    } else {
      onDispatchShipment(city.id, validPartnerId, transferCategory, transferAmount);
    }
  };

  const mobileHeightCls =
    mobileSheetSize === 'peek'
      ? 'h-[118px]'
      : mobileSheetSize === 'full'
        ? 'h-[82dvh]'
        : 'h-[52dvh]';

  return (
    <motion.aside
      key="city-detail-drawer"
      initial={{ y: 260, opacity: 0 }}
      animate={{ y: 0, opacity: 1 }}
      exit={{ y: 260, opacity: 0 }}
      transition={{ duration: 0.36, ease: [0.22, 1, 0.36, 1] }}
      className={`fixed inset-x-0 bottom-0 z-30 flex flex-col rounded-t-2xl border-t border-[#CEC8BC] bg-[#EFECE5]/98 shadow-[0_-14px_40px_rgba(23,22,20,0.16)] backdrop-blur-md transition-[height] duration-300 lg:inset-x-auto lg:top-14 lg:right-0 lg:bottom-0 lg:h-auto lg:w-full lg:max-w-[430px] lg:rounded-none lg:border-t-0 lg:border-l lg:shadow-[-18px_0_44px_rgba(23,22,20,0.11)] ${mobileHeightCls}`}
    >
      {/* Mobile Sheet Resize Bar (< lg only) */}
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
          aria-label="Çekmece boyutunu değiştir"
          className="h-1.5 w-10 rounded-full bg-[#C2BCB0] cursor-pointer"
        />

        <button
          type="button"
          onClick={() => setMobileSheetSize((s) => (s === 'peek' ? 'half' : 'peek'))}
          className="text-[11px] font-medium text-[#666057] cursor-pointer"
        >
          {mobileSheetSize === 'peek' ? 'Göster' : 'Haritayı Gör'}
        </button>
      </div>

      {/* Header */}
      <div className="border-b border-[#D8D3C7] px-4 pt-3 pb-3 sm:px-6 lg:pt-5 lg:pb-4">
        <div className="mb-3.5 flex items-center justify-between">
          <button
            type="button"
            onClick={onClose}
            className="inline-flex items-center gap-1.5 text-xs font-semibold text-[#57534E] transition hover:text-[#171614] cursor-pointer"
          >
            <ArrowLeft className="h-3.5 w-3.5" />
            Türkiye haritasına dön
            <span className="ml-1 rounded border border-[#D4CEC2] bg-[#E5E1D8] px-1.5 py-0.5 font-mono-num text-[10px] font-medium text-[#6B655E]">
              ESC
            </span>
          </button>

          <button
            type="button"
            onClick={onClose}
            aria-label="Paneli Kapat"
            className="flex h-7 w-7 items-center justify-center rounded-md border border-[#D4CEC2] text-[#6B655E] transition hover:border-[#1B1A17] hover:bg-[#F5F2EB] hover:text-[#1B1A17] cursor-pointer"
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        {/* City Title & Readiness */}
        <div className="flex items-start justify-between gap-4">
          <div>
            <div className="flex items-center gap-2">
              <span className="font-mono-num rounded bg-[#1B1A17] px-2 py-0.5 text-xs font-semibold text-[#F5F2EB]">
                {String(city.plateNumber).padStart(2, '0')}
              </span>
              <span
                className={`rounded border px-2 py-0.5 text-[10px] font-semibold uppercase tracking-wide ${statusMeta.badge}`}
              >
                {statusMeta.label}
              </span>
              <span className="text-[11px] text-[#756F65]">{city.regionLabel}</span>
            </div>

            <h2 className="font-serif-display mt-2 text-2xl font-bold tracking-tight text-[#1B1A17]">
              {city.name}
            </h2>

            <p className="mt-1 text-xs text-[#666057]">
              Nüfus:{' '}
              <span className="font-mono-num font-medium text-[#292524]">
                {formatNum(city.population)}
              </span>{' '}
              · Risk:{' '}
              <span
                className={`font-semibold ${
                  city.riskLevel === 'Yüksek'
                    ? 'text-[#AE242A]'
                    : city.riskLevel === 'Orta'
                      ? 'text-[#9A5410]'
                      : 'text-[#1F6348]'
                }`}
              >
                {city.riskLevel}
              </span>
            </p>
          </div>

          <div className="shrink-0 text-right">
            <div className="text-[10px] font-semibold uppercase tracking-wider text-[#756F65]">
              Hazırlık
            </div>
            <div
              className="font-mono-num mt-0.5 text-2xl font-bold"
              style={{ color: statusMeta.ring }}
            >
              %{city.readinessScore}
            </div>
            <div className="text-[10px] text-[#8A857E]">{city.depots.length} aktif depo</div>
          </div>
        </div>

        {/* Stage 1 <-> Stage 2 Switch Button */}
        <button
          type="button"
          onClick={onToggleViewMode}
          className="mt-3.5 flex w-full items-center justify-center gap-2 rounded-md border border-[#1B1A17] bg-[#1B1A17] px-3 py-2 text-xs font-semibold text-[#F5F2EB] transition hover:bg-[#2F2D28] cursor-pointer"
        >
          {viewMode === '3d-turkey' ? (
            <>
              <MapIcon className="h-3.5 w-3.5" />
              Gerçek İlçe, Yol ve Depo Haritasına İn
            </>
          ) : (
            <>
              <Box className="h-3.5 w-3.5" />
              3D İl Modeline Dön
            </>
          )}
        </button>

        {/* Neighbor Quick Links */}
        {neighborCities.length > 0 && (
          <div className="mt-3.5 flex items-center gap-1.5 overflow-x-auto pb-0.5">
            <span className="shrink-0 text-[10px] font-semibold uppercase tracking-wider text-[#8A857E]">
              Komşular
            </span>
            {neighborCities.map((n) => (
              <button
                key={n.id}
                type="button"
                onClick={() => onJumpToCity(n.id)}
                className="inline-flex shrink-0 items-center gap-1.5 rounded border border-[#D4CEC2] bg-[#F5F2EB] px-2 py-0.5 text-[11px] font-medium text-[#44403C] transition hover:border-[#1B1A17] hover:text-[#1B1A17] cursor-pointer"
              >
                <span
                  className={`h-1.5 w-1.5 rounded-full ${
                    n.status === 'kritik'
                      ? 'bg-[#AE242A]'
                      : n.status === 'dikkat'
                        ? 'bg-[#B45D0A]'
                        : 'bg-[#1F6348]'
                  }`}
                />
                {n.name}
              </button>
            ))}
          </div>
        )}

        {/* Underline Tabs */}
        <div className="mt-3.5 -mb-4 flex items-center gap-5 border-t border-[#DED8CC] pt-3">
          {(
            [
              { id: 'stok', label: 'Stok Durumu', icon: Package },
              { id: 'depolar', label: `Depolar (${city.depots.length})`, icon: Building2 },
              {
                id: 'sevkiyat',
                label: `Sevkiyat (${cityShipments.filter((s) => s.status === 'Yolda').length})`,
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
      </div>

      {/* Scrollable Body */}
      <div className="flex-1 overflow-y-auto px-5 py-4 sm:px-6 sm:py-5">
        {activeTab === 'stok' && (
          <div className="divide-y divide-[#DED8CC]">
            {STOCK_CATEGORIES.map((cat) => {
              const item = city.stocks[cat.id];
              const pct = Math.min(100, Math.round((item.quantity / item.targetCapacity) * 100));
              const isCritical = pct < 42;
              const isCaution = pct >= 42 && pct < 70;

              return (
                <div key={cat.id} className="py-3.5 first:pt-0 last:pb-0">
                  <div className="flex items-baseline justify-between gap-2">
                    <div>
                      <span className="text-xs font-semibold text-[#1B1A17]">{cat.name}</span>
                      <span className="ml-2 font-mono-num text-[10px] text-[#8A857E]">
                        / {formatNum(item.targetCapacity)} {cat.unit}
                      </span>
                    </div>
                    <div className="font-mono-num text-sm font-bold text-[#1B1A17]">
                      {formatNum(item.quantity)}
                      <span className="ml-1 text-[10px] font-normal text-[#756F65]">
                        {cat.unit}
                      </span>
                    </div>
                  </div>

                  <div className="mt-2 h-1.5 w-full overflow-hidden rounded-full bg-[#DFD9CD]">
                    <div
                      style={{ width: `${pct}%` }}
                      className={`h-full rounded-full transition-all duration-300 ${
                        isCritical
                          ? 'bg-[#AE242A]'
                          : isCaution
                            ? 'bg-[#B45D0A]'
                            : 'bg-[#1F6348]'
                      }`}
                    />
                  </div>

                  <div className="mt-2 flex items-center justify-between text-[11px]">
                    <span
                      className={`font-mono-num font-medium ${
                        isCritical
                          ? 'text-[#921C22]'
                          : isCaution
                            ? 'text-[#8A480C]'
                            : 'text-[#1F6348]'
                      }`}
                    >
                      %{pct} doluluk
                      <span className="ml-2 font-sans font-normal text-[#8A857E]">
                        · {item.lastUpdated}
                      </span>
                    </span>

                    <div className="flex items-center gap-1">
                      <button
                        type="button"
                        onClick={() => onUpdateStock(city.id, cat.id, -cat.stepAmount)}
                        className="inline-flex items-center gap-0.5 rounded border border-[#CCC6B9] bg-[#F5F2EB] px-2 py-0.5 font-mono-num text-[11px] font-medium text-[#44403C] transition hover:border-[#AE242A] hover:bg-[#F5DDDD] hover:text-[#921C22] cursor-pointer"
                      >
                        <Minus className="h-3 w-3" />
                        {cat.stepAmount}
                      </button>
                      <button
                        type="button"
                        onClick={() => onUpdateStock(city.id, cat.id, cat.stepAmount)}
                        className="inline-flex items-center gap-0.5 rounded border border-[#CCC6B9] bg-[#F5F2EB] px-2 py-0.5 font-mono-num text-[11px] font-medium text-[#1B1A17] transition hover:border-[#1F6348] hover:bg-[#DCE7DF] hover:text-[#15523C] cursor-pointer"
                      >
                        <Plus className="h-3 w-3" />
                        {cat.stepAmount}
                      </button>
                    </div>
                  </div>
                </div>
              );
            })}
          </div>
        )}

        {/* Depo Bazlı Stok Kırılımı */}
        {activeTab === 'depolar' && (
          <div className="space-y-3">
            {city.depots.map((depot, idx) => (
              <div
                key={depot.id}
                className="rounded-lg border border-[#D4CEC2] bg-[#F5F2EB] p-4"
              >
                <div className="flex items-start justify-between gap-2">
                  <div className="flex items-start gap-2.5">
                    <span className="font-mono-num mt-0.5 flex h-5 w-5 shrink-0 items-center justify-center rounded border border-[#CBC5B8] bg-[#EDEAE2] text-[10px] font-bold text-[#292524]">
                      D{idx + 1}
                    </span>
                    <div>
                      <h4 className="text-xs font-semibold text-[#1B1A17]">{depot.name}</h4>
                      <p className="mt-0.5 flex items-center gap-1 text-[11px] text-[#756F65]">
                        <Users className="h-3 w-3" />
                        {depot.activeStaff} görevli personel
                      </p>
                    </div>
                  </div>
                  <button
                    type="button"
                    onClick={() => onFocusDepot(depot.id)}
                    className="inline-flex items-center gap-1 rounded border border-[#CCC6B9] bg-[#EDEAE2] px-2 py-1 text-[10px] font-semibold text-[#1B1A17] transition hover:border-[#1B1A17] hover:bg-[#FFFFFF] cursor-pointer"
                  >
                    <MapPin className="h-3 w-3" />
                    Haritada Göster
                  </button>
                </div>

                {/* Fill bar */}
                <div className="mt-3">
                  <div className="mb-1 flex items-center justify-between text-[11px]">
                    <span className="text-[#666057]">Depo doluluğu</span>
                    <span className="font-mono-num font-semibold text-[#1B1A17]">
                      %{depot.capacityPercent}
                    </span>
                  </div>
                  <div className="h-1.5 w-full overflow-hidden rounded-full bg-[#DFD9CD]">
                    <div
                      style={{ width: `${depot.capacityPercent}%` }}
                      className={`h-full rounded-full ${statusMeta.bar}`}
                    />
                  </div>
                </div>

                {/* Per-Depot Stock Breakdown Grid */}
                <div className="mt-3 grid grid-cols-2 gap-x-4 gap-y-1.5 border-t border-[#E2DDD3] pt-2.5">
                  {STOCK_CATEGORIES.map((cat) => (
                    <div
                      key={cat.id}
                      className="flex items-baseline justify-between text-[11px]"
                    >
                      <span className="text-[#666057]">{cat.shortName}</span>
                      <span className="font-mono-num font-semibold text-[#1B1A17]">
                        {formatNum(depot.stocks?.[cat.id] ?? 0)}
                      </span>
                    </div>
                  ))}
                </div>
              </div>
            ))}
          </div>
        )}

        {/* Sevkiyat Yaşam Döngüsü + Mesafe / ETA */}
        {activeTab === 'sevkiyat' && (
          <div className="space-y-5">
            <form
              onSubmit={handleTransferSubmit}
              className="space-y-3.5 rounded-lg border border-[#D1CBBF] bg-[#E8E4DC] p-4"
            >
              <div className="text-xs font-bold uppercase tracking-wider text-[#292524]">
                İller Arası Yardım Sevkiyatı
              </div>

              <div className="grid grid-cols-2 gap-1 rounded-md border border-[#CCC6B9] bg-[#DFDBD1] p-0.5">
                <button
                  type="button"
                  onClick={() => setTransferDirection('in')}
                  className={`rounded py-1.5 text-[11px] font-semibold transition cursor-pointer ${
                    transferDirection === 'in'
                      ? 'bg-[#F5F2EB] text-[#1B1A17] shadow-xs'
                      : 'text-[#666057] hover:text-[#1B1A17]'
                  }`}
                >
                  {city.name} iline al
                </button>
                <button
                  type="button"
                  onClick={() => setTransferDirection('out')}
                  className={`rounded py-1.5 text-[11px] font-semibold transition cursor-pointer ${
                    transferDirection === 'out'
                      ? 'bg-[#F5F2EB] text-[#1B1A17] shadow-xs'
                      : 'text-[#666057] hover:text-[#1B1A17]'
                  }`}
                >
                  {city.name} ilinden gönder
                </button>
              </div>

              <div>
                <label className="mb-1 block text-[11px] font-medium text-[#57524A]">
                  {transferDirection === 'in' ? 'Kaynak İl' : 'Hedef İl'}
                </label>
                <select
                  value={validPartnerId}
                  onChange={(e) => setPartnerCityId(e.target.value)}
                  className="w-full rounded-md border border-[#C8C2B5] bg-[#F5F2EB] px-3 py-2 text-xs text-[#1B1A17] outline-none focus:border-[#1B1A17]"
                >
                  {allProvinces
                    .filter((p) => p.id !== city.id)
                    .map((p) => (
                      <option key={p.id} value={p.id}>
                        {String(p.plateNumber).padStart(2, '0')} — {p.name} (%{p.readinessScore})
                      </option>
                    ))}
                </select>
              </div>

              <div className="grid grid-cols-2 gap-2.5">
                <div>
                  <label className="mb-1 block text-[11px] font-medium text-[#57524A]">
                    Malzeme
                  </label>
                  <select
                    value={transferCategory}
                    onChange={(e) => setTransferCategory(e.target.value as StockCategoryId)}
                    className="w-full rounded-md border border-[#C8C2B5] bg-[#F5F2EB] px-2.5 py-2 text-xs text-[#1B1A17] outline-none focus:border-[#1B1A17]"
                  >
                    {STOCK_CATEGORIES.map((c) => (
                      <option key={c.id} value={c.id}>
                        {c.shortName} ({c.unit})
                      </option>
                    ))}
                  </select>
                </div>

                <div>
                  <label className="mb-1 block text-[11px] font-medium text-[#57524A]">
                    Miktar
                  </label>
                  <input
                    type="number"
                    min={10}
                    max={25000}
                    step={50}
                    value={transferAmount}
                    onChange={(e) => setTransferAmount(Math.max(10, Number(e.target.value)))}
                    className="font-mono-num w-full rounded-md border border-[#C8C2B5] bg-[#F5F2EB] px-3 py-2 text-xs text-[#1B1A17] outline-none focus:border-[#1B1A17]"
                  />
                </div>
              </div>

              {previewTrip && (
                <div className="flex items-center justify-between rounded border border-[#D4CEC2] bg-[#F2EFE8] px-3 py-1.5 text-[11px] text-[#57524A]">
                  <span className="inline-flex items-center gap-1">
                    <Clock className="h-3 w-3 text-[#24529E]" />
                    Tahmini karayolu süresi
                  </span>
                  <span className="font-mono-num font-semibold text-[#1B1A17]">
                    ~{previewTrip.distanceKm} km · {formatEta(previewTrip.etaMinutes)}
                  </span>
                </div>
              )}

              <button
                type="submit"
                className="flex w-full items-center justify-center gap-2 rounded-md bg-[#1B1A17] py-2.5 text-xs font-semibold text-[#F5F2EB] transition hover:bg-[#2E2C28] cursor-pointer"
              >
                <Send className="h-3.5 w-3.5" />
                Konvoyu Yola Çıkar
              </button>
            </form>

            <div>
              <h5 className="mb-2 text-[11px] font-semibold uppercase tracking-wider text-[#756F65]">
                İl Sevkiyat Kayıtları
              </h5>
              {cityShipments.length === 0 ? (
                <div className="rounded-lg border border-dashed border-[#CCC6B9] p-4 text-center text-xs text-[#7C766C]">
                  Bu il için sevkiyat kaydı bulunmuyor.
                </div>
              ) : (
                <div className="divide-y divide-[#DED8CC] rounded-lg border border-[#D4CEC2] bg-[#F5F2EB]">
                  {cityShipments.map((s) => {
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
                              {formatNum(s.amount)} {cat?.unit} {cat?.shortName} · Çıkış {s.createdAt}
                            </div>
                            <div className="mt-0.5 font-mono-num text-[10px] text-[#7C766C]">
                              ~{s.distanceKm} km · ETA {formatEta(s.etaMinutes)}
                              {s.updatedAt ? ` · Güncelleme ${s.updatedAt}` : ''}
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
                              onClick={() => onFollowShipment(s.id)}
                              className="inline-flex items-center justify-center gap-1 rounded border border-[#BFDBFE] bg-[#EFF6FF] px-2.5 py-1 text-[11px] font-semibold text-[#1D4ED8] transition hover:bg-[#DBEAFE] cursor-pointer"
                            >
                              <Truck className="h-3 w-3" />
                              3D Takip
                            </button>
                            <button
                              type="button"
                              onClick={() => onCompleteShipment(s.id)}
                              className="inline-flex flex-1 items-center justify-center gap-1 rounded border border-[#A6CEB9] bg-[#E7F3EC] py-1 text-[11px] font-semibold text-[#15523C] transition hover:bg-[#D6EBDF] cursor-pointer"
                            >
                              <Check className="h-3 w-3" />
                              Teslim Alındı
                            </button>
                            <button
                              type="button"
                              onClick={() => onCancelShipment(s.id)}
                              className="inline-flex items-center justify-center gap-1 rounded border border-[#D4CEC2] bg-[#EDEAE2] px-2 py-1 text-[11px] font-medium text-[#57524A] transition hover:border-[#AE242A] hover:bg-[#F5DDDD] hover:text-[#921C22] cursor-pointer"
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
          </div>
        )}
      </div>
    </motion.aside>
  );
}
