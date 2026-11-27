import { useMemo, useState } from 'react';
import { Activity, Search, X } from 'lucide-react';
import type { ProvinceDisasterData, StockStatus } from '../types/disaster';

interface TopCommandBarProps {
  provinces: ProvinceDisasterData[];
  statusFilter: StockStatus | 'all';
  onStatusFilterChange: (filter: StockStatus | 'all') => void;
  onSelectCity: (cityId: string) => void;
  onOpenSimulation: () => void;
}

export function TopCommandBar({
  provinces,
  statusFilter,
  onStatusFilterChange,
  onSelectCity,
  onOpenSimulation,
}: TopCommandBarProps) {
  const [query, setQuery] = useState('');
  const [searchFocused, setSearchFocused] = useState(false);

  const stats = useMemo(() => {
    let totalTents = 0;
    let criticalCount = 0;
    let cautionCount = 0;
    let healthyCount = 0;

    provinces.forEach((p) => {
      totalTents += p.stocks.cadir.quantity;
      if (p.status === 'kritik') criticalCount++;
      else if (p.status === 'dikkat') cautionCount++;
      else healthyCount++;
    });

    return { totalTents, criticalCount, cautionCount, healthyCount };
  }, [provinces]);

  const searchResults = useMemo(() => {
    const q = query.trim().toLocaleLowerCase('tr-TR');
    if (!q) return [];
    return provinces
      .filter(
        (p) =>
          p.name.toLocaleLowerCase('tr-TR').includes(q) ||
          String(p.plateNumber).padStart(2, '0').includes(q) ||
          String(p.plateNumber) === q,
      )
      .slice(0, 7);
  }, [provinces, query]);

  const formatNum = (n: number) => new Intl.NumberFormat('tr-TR').format(n);

  return (
    <>
      <header className="fixed inset-x-0 top-0 z-30 flex h-14 items-center justify-between gap-3 border-b border-[#CEC8BC] bg-[#EDEAE2]/94 px-3 backdrop-blur-md sm:gap-4 sm:px-6">
        {/* Left: Editorial Civic Wordmark */}
        <div className="flex items-center gap-2.5 shrink-0 sm:gap-3">
          <div className="flex h-7 w-7 items-center justify-center rounded bg-[#AE242A] text-[#F5F2EB]">
            <svg viewBox="0 0 16 16" className="h-3.5 w-3.5 fill-current" aria-hidden="true">
              <rect x="6.5" y="2" width="3" height="12" rx="0.5" />
              <rect x="2" y="6.5" width="12" height="3" rx="0.5" />
            </svg>
          </div>
          <div className="flex items-baseline gap-2.5">
            <span className="font-serif-display text-sm font-bold tracking-tight text-[#1B1A17] sm:text-base">
              Afet Stok Atlası
            </span>
            <span className="hidden text-[11px] font-medium text-[#756F65] lg:inline">
              Türkiye 81 İl Lojistik İzleme
            </span>
          </div>
        </div>

        {/* Center: Search + Desktop Segmented Filter */}
        <div className="flex flex-1 max-w-2xl items-center justify-end gap-3 md:justify-center">
          <div className="relative flex-1 max-w-[240px]">
            <Search className="pointer-events-none absolute top-1/2 left-2.5 h-3.5 w-3.5 -translate-y-1/2 text-[#7C766C]" />
            <input
              type="text"
              value={query}
              onFocus={() => setSearchFocused(true)}
              onBlur={() => setTimeout(() => setSearchFocused(false), 160)}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="İl veya plaka ara..."
              className="w-full rounded-md border border-[#C8C2B5] bg-[#F5F2EB] py-1.5 pr-7 pl-8 text-xs text-[#1B1A17] placeholder:text-[#8C867B] outline-none transition focus:border-[#1B1A17]"
            />
            {query && (
              <button
                type="button"
                onClick={() => setQuery('')}
                className="absolute top-1/2 right-2 -translate-y-1/2 text-[#7C766C] hover:text-[#1B1A17] cursor-pointer"
              >
                <X className="h-3.5 w-3.5" />
              </button>
            )}

            {searchFocused && searchResults.length > 0 && (
              <div className="absolute inset-x-0 top-full mt-1.5 overflow-hidden rounded-lg border border-[#C6C0B4] bg-[#F3F0E9] py-1 shadow-[0_14px_34px_rgba(23,22,20,0.14)]">
                {searchResults.map((p) => (
                  <button
                    key={p.id}
                    type="button"
                    onMouseDown={(e) => {
                      e.preventDefault();
                      onSelectCity(p.id);
                      setQuery('');
                      setSearchFocused(false);
                    }}
                    className="flex w-full items-center justify-between px-3 py-1.5 text-left text-xs transition hover:bg-[#E5E1D8] cursor-pointer"
                  >
                    <div className="flex items-center gap-2">
                      <span className="font-mono-num text-[11px] text-[#756F65]">
                        {String(p.plateNumber).padStart(2, '0')}
                      </span>
                      <span className="font-medium text-[#1B1A17]">{p.name}</span>
                    </div>
                    <span
                      className={`font-mono-num text-[11px] font-semibold ${
                        p.status === 'kritik'
                          ? 'text-[#AE242A]'
                          : p.status === 'dikkat'
                            ? 'text-[#9A5410]'
                            : 'text-[#1F6348]'
                      }`}
                    >
                      %{p.readinessScore}
                    </span>
                  </button>
                ))}
              </div>
            )}
          </div>

          {/* Desktop Segmented Filter */}
          <div className="hidden items-center rounded-md border border-[#CCC6B8] bg-[#E2DED5] p-0.5 md:flex">
            {(
              [
                { id: 'all', label: 'Tümü', count: 81, dot: null },
                { id: 'kritik', label: 'Kritik', count: stats.criticalCount, dot: 'bg-[#AE242A]' },
                { id: 'dikkat', label: 'Dikkat', count: stats.cautionCount, dot: 'bg-[#B45D0A]' },
                { id: 'yeterli', label: 'Yeterli', count: stats.healthyCount, dot: 'bg-[#1F6348]' },
              ] as const
            ).map((f) => {
              const active = statusFilter === f.id;
              return (
                <button
                  key={f.id}
                  type="button"
                  onClick={() => onStatusFilterChange(f.id)}
                  className={`flex items-center gap-1.5 rounded px-2.5 py-1 text-[11px] font-semibold transition cursor-pointer ${
                    active
                      ? 'bg-[#F5F2EB] text-[#1B1A17] shadow-xs'
                      : 'text-[#5E5950] hover:text-[#1B1A17]'
                  }`}
                >
                  {f.dot && <span className={`h-1.5 w-1.5 rounded-full ${f.dot}`} />}
                  <span>{f.label}</span>
                  <span className="font-mono-num text-[10px] text-[#7A746A]">{f.count}</span>
                </button>
              );
            })}
          </div>
        </div>

        {/* Right: Simulation Mode Button + Clean Editorial Metrics */}
        <div className="flex items-center gap-3 shrink-0">
          <button
            type="button"
            onClick={onOpenSimulation}
            className="inline-flex items-center gap-1.5 rounded-md border border-[#C99B9D] bg-[#F5E6E6] px-3 py-1.5 text-xs font-semibold text-[#921C22] transition hover:border-[#AE242A] hover:bg-[#AE242A] hover:text-[#FAF8F4] cursor-pointer"
          >
            <Activity className="h-3.5 w-3.5" />
            <span className="hidden sm:inline">Simülasyon Modu</span>
            <span className="sm:hidden">Simülasyon</span>
          </button>

          <div className="hidden items-center divide-x divide-[#CCC6B8] xl:flex">
            <div className="pr-4 text-right">
              <div className="font-mono-num text-xs font-bold text-[#1B1A17]">
                {formatNum(stats.totalTents)}
              </div>
              <div className="text-[10px] text-[#756F65]">Toplam çadır</div>
            </div>

            <button
              type="button"
              onClick={() => onStatusFilterChange(statusFilter === 'kritik' ? 'all' : 'kritik')}
              className="pl-4 text-right transition hover:opacity-75 cursor-pointer"
            >
              <div className="font-mono-num text-xs font-bold text-[#AE242A]">
                {stats.criticalCount} il
              </div>
              <div className="text-[10px] text-[#756F65]">Kritik eşik</div>
            </button>
          </div>
        </div>
      </header>

      {/* Mobile & Compact Tablet Filter Strip (accessible below masthead on < md screens) */}
      <div className="fixed inset-x-0 top-14 z-20 flex items-center justify-center border-b border-[#D4CEC2] bg-[#EAE7DF]/95 px-3 py-1.5 backdrop-blur-md md:hidden">
        <div className="flex w-full max-w-md items-center justify-between rounded-md border border-[#CCC6B8] bg-[#E2DED5] p-0.5">
          {(
            [
              { id: 'all', label: 'Tümü', count: 81, dot: null },
              { id: 'kritik', label: 'Kritik', count: stats.criticalCount, dot: 'bg-[#AE242A]' },
              { id: 'dikkat', label: 'Dikkat', count: stats.cautionCount, dot: 'bg-[#B45D0A]' },
              { id: 'yeterli', label: 'Yeterli', count: stats.healthyCount, dot: 'bg-[#1F6348]' },
            ] as const
          ).map((f) => {
            const active = statusFilter === f.id;
            return (
              <button
                key={f.id}
                type="button"
                onClick={() => onStatusFilterChange(f.id)}
                className={`flex flex-1 items-center justify-center gap-1 rounded px-2 py-1 text-[11px] font-semibold transition cursor-pointer ${
                  active
                    ? 'bg-[#F5F2EB] text-[#1B1A17] shadow-xs'
                    : 'text-[#5E5950] hover:text-[#1B1A17]'
                }`}
              >
                {f.dot && <span className={`h-1.5 w-1.5 rounded-full ${f.dot}`} />}
                <span>{f.label}</span>
                <span className="font-mono-num text-[10px] text-[#7A746A]">{f.count}</span>
              </button>
            );
          })}
        </div>
      </div>
    </>
  );
}
