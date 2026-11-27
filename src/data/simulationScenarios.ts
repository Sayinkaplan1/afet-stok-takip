import {
  computeReadiness,
  distributeStocksAcrossDepots,
  estimateRoadTrip,
  STOCK_CATEGORIES,
} from './mockStockData';
import type {
  ProvinceDisasterData,
  StockCategoryId,
} from '../types/disaster';

export type ImpactTier = 'epicenter' | 'severe' | 'moderate';

export interface AffectedProvinceProfile {
  cityId: string;
  tier: ImpactTier;
  tierLabel: string;
  /** Remaining fraction of each stock category after immediate disaster surge demand (0.05..0.85) */
  remainingMultiplier: Record<StockCategoryId, number>;
}

export interface EarthquakeScenario {
  id: string;
  title: string;
  subtitle: string;
  magnitude: string;
  depthKm: number;
  epicenterCityId: string;
  epicenterLabel: string;
  dateReference: string;
  description: string;
  affected: AffectedProvinceProfile[];
}

export interface DeficitRecommendation {
  id: string;
  targetCityId: string;
  targetCityName: string;
  tier: ImpactTier;
  categoryId: StockCategoryId;
  categoryName: string;
  categoryShortName: string;
  unit: string;
  currentQty: number;
  targetCapacity: number;
  missingQty: number;
  fillPercent: number;
  donorCityId: string;
  donorCityName: string;
  donorAvailableQty: number;
  recommendedSendQty: number;
  distanceKm: number;
  etaMinutes: number;
}

/**
 * 6 Şubat 2023 Kahramanmaraş (Pazarcık 7.7 / Elbistan 7.6) Depremleri örnek alınarak
 * hazırlanmış 11 ili kapsayan gerçekçi stok ve lojistik simülasyon senaryosu.
 */
export const MARAS_EARTHQUAKE_SCENARIO: EarthquakeScenario = {
  id: 'maras-77',
  title: 'Kahramanmaraş Merkezli Deprem Senaryosu',
  subtitle: 'Pazarcık / Elbistan · 11 İl Afet Bölgesi',
  magnitude: '7.7 Mw',
  depthKm: 8.6,
  epicenterCityId: 'kahramanmaras',
  epicenterLabel: 'Kahramanmaraş (Pazarcık)',
  dateReference: '6 Şubat Örnek Senaryosu',
  description:
    'Kahramanmaraş merkezli yıkıcı deprem sonrası 11 ilde çadır, gıda, içme suyu, sağlık kiti, battaniye ve jeneratör stoklarının acil tükenişini ve çevre illerden 3D yardım tırlarıyla takviye koordinasyonunu simüle eder.',
  affected: [
    {
      cityId: 'kahramanmaras',
      tier: 'epicenter',
      tierLabel: 'Merkez Üssü',
      remainingMultiplier: {
        cadir: 0.14,
        gida: 0.18,
        su: 0.16,
        saglik: 0.15,
        battaniye: 0.12,
        jenerator: 0.18,
      },
    },
    {
      cityId: 'hatay',
      tier: 'severe',
      tierLabel: '1. Derece Ağır',
      remainingMultiplier: {
        cadir: 0.12,
        gida: 0.16,
        su: 0.14,
        saglik: 0.13,
        battaniye: 0.15,
        jenerator: 0.16,
      },
    },
    {
      cityId: 'adiyaman',
      tier: 'severe',
      tierLabel: '1. Derece Ağır',
      remainingMultiplier: {
        cadir: 0.16,
        gida: 0.21,
        su: 0.18,
        saglik: 0.19,
        battaniye: 0.14,
        jenerator: 0.2,
      },
    },
    {
      cityId: 'malatya',
      tier: 'severe',
      tierLabel: '1. Derece Ağır',
      remainingMultiplier: {
        cadir: 0.22,
        gida: 0.28,
        su: 0.25,
        saglik: 0.24,
        battaniye: 0.19,
        jenerator: 0.26,
      },
    },
    {
      cityId: 'gaziantep',
      tier: 'severe',
      tierLabel: '1. Derece Ağır',
      remainingMultiplier: {
        cadir: 0.26,
        gida: 0.34,
        su: 0.3,
        saglik: 0.29,
        battaniye: 0.25,
        jenerator: 0.32,
      },
    },
    {
      cityId: 'osmaniye',
      tier: 'moderate',
      tierLabel: '2. Derece Etkilenen',
      remainingMultiplier: {
        cadir: 0.32,
        gida: 0.38,
        su: 0.34,
        saglik: 0.36,
        battaniye: 0.33,
        jenerator: 0.38,
      },
    },
    {
      cityId: 'kilis',
      tier: 'moderate',
      tierLabel: '2. Derece Etkilenen',
      remainingMultiplier: {
        cadir: 0.38,
        gida: 0.44,
        su: 0.4,
        saglik: 0.42,
        battaniye: 0.38,
        jenerator: 0.45,
      },
    },
    {
      cityId: 'sanliurfa',
      tier: 'moderate',
      tierLabel: '2. Derece Etkilenen',
      remainingMultiplier: {
        cadir: 0.44,
        gida: 0.48,
        su: 0.45,
        saglik: 0.47,
        battaniye: 0.42,
        jenerator: 0.5,
      },
    },
    {
      cityId: 'adana',
      tier: 'moderate',
      tierLabel: '2. Derece Etkilenen',
      remainingMultiplier: {
        cadir: 0.48,
        gida: 0.52,
        su: 0.5,
        saglik: 0.51,
        battaniye: 0.48,
        jenerator: 0.54,
      },
    },
    {
      cityId: 'diyarbakir',
      tier: 'moderate',
      tierLabel: '2. Derece Etkilenen',
      remainingMultiplier: {
        cadir: 0.5,
        gida: 0.54,
        su: 0.52,
        saglik: 0.53,
        battaniye: 0.49,
        jenerator: 0.56,
      },
    },
    {
      cityId: 'elazig',
      tier: 'moderate',
      tierLabel: '2. Derece Etkilenen',
      remainingMultiplier: {
        cadir: 0.52,
        gida: 0.56,
        su: 0.54,
        saglik: 0.55,
        battaniye: 0.5,
        jenerator: 0.58,
      },
    },
  ],
};

/**
 * Prepares a clean pre-earthquake baseline where all provinces start in a realistic ready state,
 * so triggering the earthquake creates an unmistakable before → after contrast.
 */
export function createPreEarthquakeBaseline(
  baseProvinces: ProvinceDisasterData[],
): ProvinceDisasterData[] {
  return baseProvinces.map((city) => {
    const stocks = { ...city.stocks };
    for (const cat of STOCK_CATEGORIES) {
      const item = stocks[cat.id];
      const minReady = Math.round((item.targetCapacity * 0.78) / 10) * 10;
      const qty = Math.max(item.quantity, minReady);
      stocks[cat.id] = {
        ...item,
        quantity: qty,
        lastUpdated: 'Simülasyon T=0',
      };
    }
    const { score, status } = computeReadiness(stocks);
    return {
      ...city,
      stocks,
      depots: distributeStocksAcrossDepots(city.depots, stocks),
      readinessScore: score,
      status,
      lastAuditTime: 'Simülasyon T=0',
    };
  });
}

/**
 * Applies the earthquake impact to the 11 affected provinces inside the isolated sandbox.
 */
export function applyEarthquakeImpact(
  provinces: ProvinceDisasterData[],
  scenario: EarthquakeScenario,
): ProvinceDisasterData[] {
  const affectedMap = new Map(scenario.affected.map((a) => [a.cityId, a]));

  return provinces.map((city) => {
    const impact = affectedMap.get(city.id);
    if (!impact) return city;

    const updatedStocks = { ...city.stocks };
    for (const cat of STOCK_CATEGORIES) {
      const item = updatedStocks[cat.id];
      const mult = impact.remainingMultiplier[cat.id];
      const nextQty = Math.max(
        10,
        Math.round((item.targetCapacity * mult) / 10) * 10,
      );
      updatedStocks[cat.id] = {
        ...item,
        quantity: nextQty,
        lastUpdated: 'Deprem Anı (T+0)',
      };
    }

    const { score, status } = computeReadiness(updatedStocks);
    return {
      ...city,
      stocks: updatedStocks,
      depots: distributeStocksAcrossDepots(city.depots, updatedStocks),
      readinessScore: score,
      status,
      lastAuditTime: 'Deprem Anı (T+0)',
    };
  });
}

/**
 * Analyzes all affected provinces, detects every material below 70% readiness threshold,
 * and recommends the closest healthy non-affected donor province with surplus stock.
 */
export function computeDeficitRecommendations(
  provinces: ProvinceDisasterData[],
  scenario: EarthquakeScenario,
): DeficitRecommendation[] {
  const affectedIds = new Set(scenario.affected.map((a) => a.cityId));
  const tierMap = new Map(scenario.affected.map((a) => [a.cityId, a.tier]));
  const provinceById = new Map(provinces.map((p) => [p.id, p]));

  // Healthy donor candidates outside the 11-province disaster zone
  const donors = provinces.filter((p) => !affectedIds.has(p.id) && p.readinessScore >= 62);
  const results: DeficitRecommendation[] = [];

  for (const profile of scenario.affected) {
    const target = provinceById.get(profile.cityId);
    if (!target) continue;

    for (const cat of STOCK_CATEGORIES) {
      const item = target.stocks[cat.id];
      const desiredSafeLevel = Math.round(item.targetCapacity * 0.75);
      const fillPercent = Math.round((item.quantity / Math.max(1, item.targetCapacity)) * 100);

      if (fillPercent >= 68 || item.quantity >= desiredSafeLevel) continue;

      const missingQty = Math.max(cat.stepAmount, desiredSafeLevel - item.quantity);

      // Find nearest donor with usable surplus (> 45% of its own target capacity)
      let bestDonor: {
        city: ProvinceDisasterData;
        surplus: number;
        distanceKm: number;
        etaMinutes: number;
      } | null = null;

      for (const donor of donors) {
        const dItem = donor.stocks[cat.id];
        const minKeep = Math.round(dItem.targetCapacity * 0.45);
        const surplus = Math.max(0, dItem.quantity - minKeep);
        if (surplus < Math.min(cat.stepAmount, missingQty * 0.35)) continue;

        const trip = estimateRoadTrip(donor.id, target.id);
        if (!bestDonor || trip.distanceKm < bestDonor.distanceKm) {
          bestDonor = {
            city: donor,
            surplus,
            distanceKm: trip.distanceKm,
            etaMinutes: trip.etaMinutes,
          };
        }
      }

      if (!bestDonor) continue;

      const rawSend = Math.min(missingQty, bestDonor.surplus);
      const recommendedSendQty = Math.max(
        10,
        Math.round(rawSend / 10) * 10,
      );

      results.push({
        id: `${target.id}-${cat.id}`,
        targetCityId: target.id,
        targetCityName: target.name,
        tier: tierMap.get(target.id) ?? 'moderate',
        categoryId: cat.id,
        categoryName: cat.name,
        categoryShortName: cat.shortName,
        unit: cat.unit,
        currentQty: item.quantity,
        targetCapacity: item.targetCapacity,
        missingQty,
        fillPercent,
        donorCityId: bestDonor.city.id,
        donorCityName: bestDonor.city.name,
        donorAvailableQty: bestDonor.surplus,
        recommendedSendQty,
        distanceKm: bestDonor.distanceKm,
        etaMinutes: bestDonor.etaMinutes,
      });
    }
  }

  // Sort by most critical shortage first (epicenter & lowest fill % at top)
  const tierWeight: Record<ImpactTier, number> = { epicenter: 0, severe: 1, moderate: 2 };
  return results.sort((a, b) => {
    if (tierWeight[a.tier] !== tierWeight[b.tier]) {
      return tierWeight[a.tier] - tierWeight[b.tier];
    }
    return a.fillPercent - b.fillPercent;
  });
}
