import { motion } from 'framer-motion';
import { MousePointerClick } from 'lucide-react';
import { STOCK_CATEGORIES } from '../data/mockStockData';
import type { ProvinceDisasterData, StockStatus } from '../types/disaster';

interface CityHoverCardProps {
  city: ProvinceDisasterData;
  anchor: { x: number; y: number };
  containerSize: { width: number; height: number };
}

const STATUS_META: Record<
  StockStatus,
  { label: string; accent: string; dot: string; badgeText: string; badgeBg: string; bar: string }
> = {
  yeterli: {
    label: 'Yeterli',
    accent: 'bg-[#1D6B4F]',
    dot: 'bg-[#1D6B4F]',
    badgeText: 'text-[#15523C]',
    badgeBg: 'bg-[#E9F5EF] border-[#BFE0D0]',
    bar: 'bg-[#1D6B4F]',
  },
  dikkat: {
    label: 'Dikkat',
    accent: 'bg-[#B45309]',
    dot: 'bg-[#D97706]',
    badgeText: 'text-[#92400E]',
    badgeBg: 'bg-[#FEF3DF] border-[#F4D094]',
    bar: 'bg-[#D97706]',
  },
  kritik: {
    label: 'Kritik',
    accent: 'bg-[#C0262D]',
    dot: 'bg-[#C0262D]',
    badgeText: 'text-[#991B1B]',
    badgeBg: 'bg-[#FCEAEA] border-[#F0B8B8]',
    bar: 'bg-[#C0262D]',
  },
};

/**
 * Non-blocking Floating Editorial Stock Card directly above the hovered province:
 * - `pointer-events-none` guarantees neighboring provinces behind the card are ALWAYS 100% reachable.
 * - Left-click the city itself -> 3D Zoom & Management Panel
 * - Right-click the city itself -> Direct MapLibre Street & Depot Map
 */
export function CityHoverCard({ city, anchor, containerSize }: CityHoverCardProps) {
  const cardWidth = 276;
  const cardHeight = 236;
  const padding = 16;

  const preferAbove = anchor.y > cardHeight + 86;
  const rawLeft = anchor.x - cardWidth / 2;
  const targetLeft = Math.max(
    padding,
    Math.min(rawLeft, Math.max(padding, containerSize.width - cardWidth - padding)),
  );
  const rawTop = preferAbove ? anchor.y - cardHeight - 24 : anchor.y + 26;
  const targetTop = Math.max(66, Math.min(rawTop, containerSize.height - cardHeight - 16));
  const meta = STATUS_META[city.status];

  const formatNum = (n: number) => new Intl.NumberFormat('tr-TR').format(n);

  return (
    <motion.div
      initial={{ opacity: 0, scale: 0.96, x: targetLeft, y: targetTop + (preferAbove ? 8 : -8) }}
      animate={{ opacity: 1, scale: 1, x: targetLeft, y: targetTop }}
      exit={{ opacity: 0, scale: 0.97 }}
      transition={{
        opacity: { duration: 0.14, ease: 'easeOut' },
        scale: { duration: 0.14, ease: 'easeOut' },
        x: { type: 'spring', stiffness: 460, damping: 38, mass: 0.65 },
        y: { type: 'spring', stiffness: 460, damping: 38, mass: 0.65 },
      }}
      style={{
        left: 0,
        top: 0,
        width: cardWidth,
      }}
      className="pointer-events-none fixed z-40 overflow-hidden rounded-lg border border-[#BFB8AA] bg-[#F3F0E9]/95 shadow-[0_16px_38px_rgba(23,22,20,0.16),0_2px_8px_rgba(23,22,20,0.07)] backdrop-blur-md"
    >
      {/* Crisp 3px editorial top rule */}
      <div className={`h-[3px] w-full transition-colors duration-200 ${meta.accent}`} />

      <div className="p-3.5">
        {/* Header */}
        <div className="flex items-start justify-between gap-2">
          <div className="flex items-baseline gap-2">
            <span className="font-mono-num text-xs font-semibold text-[#756F65]">
              {String(city.plateNumber).padStart(2, '0')}
            </span>
            <div>
              <h3 className="font-serif-display text-base font-bold leading-tight text-[#1B1A17]">
                {city.name}
              </h3>
              <p className="text-[11px] text-[#666057]">
                {city.regionLabel} · Risk: {city.riskLevel}
              </p>
            </div>
          </div>

          <span
            className={`inline-flex items-center gap-1.5 rounded border px-2 py-0.5 text-[10px] font-semibold tracking-wide uppercase ${meta.badgeBg} ${meta.badgeText}`}
          >
            <span className={`h-1.5 w-1.5 rounded-full ${meta.dot}`} />
            {meta.label}
          </span>
        </div>

        {/* Readiness Bar */}
        <div className="mt-3 border-t border-[#DED8CC] pt-2.5">
          <div className="mb-1 flex items-center justify-between text-[11px]">
            <span className="font-medium text-[#57524A]">Hazırlık Oranı</span>
            <span className="font-mono-num font-semibold text-[#1B1A17]">
              %{city.readinessScore}
            </span>
          </div>
          <div className="h-1.5 w-full overflow-hidden rounded-full bg-[#DFD9CD]">
            <div
              style={{ width: `${city.readinessScore}%` }}
              className={`h-full rounded-full transition-all duration-200 ${meta.bar}`}
            />
          </div>
        </div>

        {/* Clean 2-column Stock Table */}
        <div className="mt-3 grid grid-cols-2 gap-x-3 gap-y-1.5 border-t border-[#DED8CC] pt-2.5">
          {STOCK_CATEGORIES.map((cat) => {
            const item = city.stocks[cat.id];
            const pct = Math.min(100, Math.round((item.quantity / item.targetCapacity) * 100));
            const isLow = pct < 45;

            return (
              <div key={cat.id} className="flex items-baseline justify-between gap-1 text-[11px]">
                <span className="truncate text-[#666057]">{cat.shortName}</span>
                <span
                  className={`font-mono-num font-semibold ${
                    isLow ? 'text-[#A92228]' : 'text-[#1B1A17]'
                  }`}
                >
                  {formatNum(item.quantity)}
                </span>
              </div>
            );
          })}
        </div>

        {/* Direct City Click Shortcut Hints (No need to move cursor onto card!) */}
        <div className="mt-2.5 flex items-center justify-between border-t border-[#DED8CC] pt-2 text-[10px] text-[#666057]">
          <span className="inline-flex items-center gap-1 font-semibold text-[#1B1A17]">
            <MousePointerClick className="h-3 w-3" />
            Sol Tık: 3D
          </span>
          <span className="font-medium text-[#24529E]">Sağ Tık: Yol Haritası</span>
        </div>
      </div>
    </motion.div>
  );
}
