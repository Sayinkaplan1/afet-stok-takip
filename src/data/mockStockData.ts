import { cities } from 'turkey-map-react/data';
import type { Region } from 'turkey-map-react';
import { PROVINCE_COORDS } from './provinceCoordinates';
import type {
  AidShipment,
  CityDepot,
  CityStockItem,
  ProvinceDisasterData,
  RiskLevel,
  StockCategory,
  StockCategoryId,
  StockStatus,
} from '../types/disaster';

export const STOCK_CATEGORIES: StockCategory[] = [
  { id: 'cadir', name: 'Afet Çadırı', shortName: 'Çadır', unit: 'adet', stepAmount: 250 },
  { id: 'gida', name: 'Gıda Kolisi', shortName: 'Gıda', unit: 'koli', stepAmount: 1000 },
  { id: 'su', name: 'İçme Suyu', shortName: 'Su', unit: 'palet', stepAmount: 500 },
  { id: 'saglik', name: 'Sağlık & İlaç Kiti', shortName: 'Sağlık', unit: 'kit', stepAmount: 400 },
  { id: 'battaniye', name: 'Battaniye & Isıtıcı', shortName: 'Battaniye', unit: 'adet', stepAmount: 1000 },
  { id: 'jenerator', name: 'Mobil Jeneratör', shortName: 'Jeneratör', unit: 'adet', stepAmount: 25 },
];

export const REGION_LABELS: Record<Region, string> = {
  marmara: 'Marmara',
  ege: 'Ege',
  akdeniz: 'Akdeniz',
  'ic-anadolu': 'İç Anadolu',
  karadeniz: 'Karadeniz',
  'dogu-anadolu': 'Doğu Anadolu',
  'guneydogu-anadolu': 'Güneydoğu Anadolu',
};

const HIGH_RISK_IDS = new Set([
  'istanbul',
  'izmir',
  'hatay',
  'kahramanmaras',
  'adiyaman',
  'malatya',
  'gaziantep',
  'erzincan',
  'bingol',
  'elazig',
  'van',
  'kocaeli',
  'sakarya',
  'duzce',
  'yalova',
  'bursa',
  'balikesir',
  'manisa',
  'denizli',
  'mugla',
  'aydin',
  'canakkale',
  'bolu',
  'tokat',
  'amasya',
  'mus',
  'bitlis',
  'hakkari',
  'osmaniye',
  'adana',
]);

const MEDIUM_RISK_IDS = new Set([
  'tekirdag',
  'eskisehir',
  'kutahya',
  'afyonkarahisar',
  'isparta',
  'burdur',
  'antalya',
  'kayseri',
  'sivas',
  'erzurum',
  'kars',
  'agri',
  'igdir',
  'diyarbakir',
  'sanliurfa',
  'tunceli',
  'corum',
  'cankiri',
  'kastamonu',
  'samsun',
  'ordu',
  'trabzon',
  'rize',
  'artvin',
  'kilis',
]);

const CRITICAL_PROVINCE_IDS = new Set([
  'hatay',
  'adiyaman',
  'kahramanmaras',
  'bingol',
  'hakkari',
  'sirnak',
  'mus',
  'bayburt',
]);

const CAUTION_PROVINCE_IDS = new Set([
  'malatya',
  'elazig',
  'erzincan',
  'van',
  'bitlis',
  'tunceli',
  'kilis',
  'osmaniye',
  'yalova',
  'duzce',
  'sakarya',
  'canakkale',
  'aydin',
  'denizli',
  'tokat',
  'sinop',
  'artvin',
  'ardahan',
  'igdir',
  'kars',
  'gumushane',
]);

function seededRandom(seed: number): number {
  const x = Math.sin(seed * 9301 + 49297) * 233280;
  return x - Math.floor(x);
}

/** Realistic road distance (km) & relief convoy ETA (minutes) between two Turkish provinces */
export function estimateRoadTrip(
  fromCityId: string,
  toCityId: string,
): { distanceKm: number; etaMinutes: number } {
  const a = PROVINCE_COORDS[fromCityId];
  const b = PROVINCE_COORDS[toCityId];
  if (!a || !b) return { distanceKm: 280, etaMinutes: 235 };

  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const R = 6371;
  const dLat = toRad(b.lat - a.lat);
  const dLng = toRad(b.lng - a.lng);
  const sinLat = Math.sin(dLat / 2);
  const sinLng = Math.sin(dLng / 2);
  const h =
    sinLat * sinLat +
    Math.cos(toRad(a.lat)) * Math.cos(toRad(b.lat)) * sinLng * sinLng;
  const straightKm = 2 * R * Math.asin(Math.sqrt(h));

  // Road winding multiplier (~1.24x) and heavy relief convoy speed (~72 km/h)
  const distanceKm = Math.max(35, Math.round(straightKm * 1.24));
  const etaMinutes = Math.max(35, Math.round((distanceKm / 72) * 60));
  return { distanceKm, etaMinutes };
}

export function formatEta(minutes: number): string {
  const h = Math.floor(minutes / 60);
  const m = minutes % 60;
  if (h === 0) return `${m} dk`;
  if (m === 0) return `${h} sa`;
  return `${h} sa ${m} dk`;
}

export function computeReadiness(stocks: Record<StockCategoryId, CityStockItem>): {
  score: number;
  status: StockStatus;
} {
  const weights: Record<StockCategoryId, number> = {
    cadir: 0.24,
    gida: 0.2,
    su: 0.2,
    saglik: 0.16,
    battaniye: 0.12,
    jenerator: 0.08,
  };

  let total = 0;
  for (const cat of STOCK_CATEGORIES) {
    const item = stocks[cat.id];
    const ratio = item.targetCapacity > 0 ? Math.min(item.quantity / item.targetCapacity, 1.15) : 0;
    total += Math.min(ratio, 1) * weights[cat.id] * 100;
  }

  const score = Math.round(total);
  const status: StockStatus = score >= 70 ? 'yeterli' : score >= 44 ? 'dikkat' : 'kritik';
  return { score, status };
}

/** Distributes province total stocks cleanly across the province's depots so sums match exactly */
export function distributeStocksAcrossDepots(
  depots: CityDepot[],
  stocks: Record<StockCategoryId, CityStockItem>,
): CityDepot[] {
  if (depots.length === 0) return depots;
  const weights =
    depots.length === 3 ? [0.46, 0.32, 0.22] : depots.length === 2 ? [0.58, 0.42] : [1];

  const nextDepots = depots.map((d) => ({
    ...d,
    stocks: {} as Record<StockCategoryId, number>,
  }));

  for (const cat of STOCK_CATEGORIES) {
    const total = stocks[cat.id].quantity;
    let assigned = 0;
    for (let i = 0; i < nextDepots.length; i++) {
      if (i === nextDepots.length - 1) {
        nextDepots[i].stocks[cat.id] = Math.max(0, total - assigned);
      } else {
        const share = Math.round(total * (weights[i] ?? 1 / nextDepots.length));
        nextDepots[i].stocks[cat.id] = share;
        assigned += share;
      }
    }
  }

  // Keep each depot's fill % synced with its share of target capacity
  for (let i = 0; i < nextDepots.length; i++) {
    const w = weights[i] ?? 1 / nextDepots.length;
    let sumRatio = 0;
    for (const cat of STOCK_CATEGORIES) {
      const targetShare = Math.max(1, stocks[cat.id].targetCapacity * w);
      sumRatio += Math.min(1, nextDepots[i].stocks[cat.id] / targetShare);
    }
    nextDepots[i].capacityPercent = Math.max(
      12,
      Math.min(100, Math.round((sumRatio / STOCK_CATEGORIES.length) * 100)),
    );
  }

  return nextDepots;
}

function buildDepots(
  cityId: string,
  cityName: string,
  plate: number,
  stocks: Record<StockCategoryId, CityStockItem>,
  readinessScore: number,
): CityDepot[] {
  const depotCount = plate === 34 || plate === 6 || plate === 35 || plate === 1 || plate === 16 ? 3 : 2;
  const suffixNames = ['Merkez Lojistik Deposu', 'Bölge Afet İstasyonu', 'Acil Müdahale Hangarı'];
  const offsets = [
    { x: -4.5, y: -2.2 },
    { x: 5.2, y: 2.8 },
    { x: 0.5, y: -5.4 },
  ];

  const baseDepots: CityDepot[] = Array.from({ length: depotCount }, (_, idx) => {
    const staff = Math.round(28 + seededRandom(plate * 11 + idx * 7) * 95);
    return {
      id: `${cityId}-depo-${idx + 1}`,
      name: `${cityName} ${suffixNames[idx]}`,
      capacityPercent: readinessScore,
      activeStaff: staff,
      offsetX: offsets[idx].x,
      offsetY: offsets[idx].y,
      stocks: {} as Record<StockCategoryId, number>,
    };
  });

  return distributeStocksAcrossDepots(baseDepots, stocks);
}

export function generateInitialProvinces(): ProvinceDisasterData[] {
  const nowStr = 'Bugün 22:45';

  return cities
    .map((city) => {
      const plate = city.plateNumber;
      const pop = city.population ?? 450000;
      const region: Region = city.region ?? 'ic-anadolu';
      const riskLevel: RiskLevel = HIGH_RISK_IDS.has(city.id)
        ? 'Yüksek'
        : MEDIUM_RISK_IDS.has(city.id)
          ? 'Orta'
          : 'Düşük';

      const popFactor = Math.max(0.45, Math.pow(pop / 850000, 0.72));

      let baseFill = 0.78 + seededRandom(plate * 3.7) * 0.19;
      if (CRITICAL_PROVINCE_IDS.has(city.id)) {
        baseFill = 0.22 + seededRandom(plate * 5.3) * 0.17;
      } else if (CAUTION_PROVINCE_IDS.has(city.id)) {
        baseFill = 0.47 + seededRandom(plate * 7.1) * 0.18;
      }

      const targets: Record<StockCategoryId, number> = {
        cadir: Math.round((4500 * popFactor) / 50) * 50,
        gida: Math.round((24000 * popFactor) / 100) * 100,
        su: Math.round((14000 * popFactor) / 100) * 100,
        saglik: Math.round((6500 * popFactor) / 50) * 50,
        battaniye: Math.round((19000 * popFactor) / 100) * 100,
        jenerator: Math.max(40, Math.round((220 * popFactor) / 5) * 5),
      };

      const stocks = {} as Record<StockCategoryId, CityStockItem>;
      STOCK_CATEGORIES.forEach((cat, idx) => {
        const jitter = (seededRandom(plate * 23 + idx * 13) - 0.5) * 0.22;
        const fill = Math.max(0.12, Math.min(1.0, baseFill + jitter));
        const targetCapacity = targets[cat.id];
        const quantity = Math.round((targetCapacity * fill) / 10) * 10;
        stocks[cat.id] = {
          categoryId: cat.id,
          quantity,
          targetCapacity,
          lastUpdated: nowStr,
        };
      });

      const { score, status } = computeReadiness(stocks);

      return {
        id: city.id,
        plateNumber: plate,
        name: city.name,
        region,
        regionLabel: REGION_LABELS[region],
        population: pop,
        areaKm2: city.areaKm2 ?? 8000,
        riskLevel,
        centroid: city.centroid ?? { x: 500, y: 340 },
        neighbors: city.neighbors ?? [],
        path: city.path,
        depots: buildDepots(city.id, city.name, plate, stocks, score),
        stocks,
        readinessScore: score,
        status,
        lastAuditTime: nowStr,
      };
    })
    .sort((a, b) => a.plateNumber - b.plateNumber);
}

function makeInitialShipment(
  id: string,
  fromCityId: string,
  fromCityName: string,
  toCityId: string,
  toCityName: string,
  categoryId: StockCategoryId,
  amount: number,
  createdAt: string,
): AidShipment {
  const { distanceKm, etaMinutes } = estimateRoadTrip(fromCityId, toCityId);
  return {
    id,
    fromCityId,
    fromCityName,
    toCityId,
    toCityName,
    categoryId,
    amount,
    distanceKm,
    etaMinutes,
    status: 'Yolda',
    createdAt,
  };
}

export const INITIAL_SHIPMENTS: AidShipment[] = [
  makeInitialShipment('svk-101', 'ankara', 'Ankara', 'hatay', 'Hatay', 'cadir', 1200, '21:15'),
  makeInitialShipment(
    'svk-102',
    'konya',
    'Konya',
    'kahramanmaras',
    'Kahramanmaraş',
    'gida',
    4500,
    '21:40',
  ),
  makeInitialShipment('svk-103', 'erzurum', 'Erzurum', 'bingol', 'Bingöl', 'battaniye', 3200, '22:05'),
  makeInitialShipment('svk-104', 'diyarbakir', 'Diyarbakır', 'adiyaman', 'Adıyaman', 'su', 2800, '22:20'),
  makeInitialShipment('svk-105', 'istanbul', 'İstanbul', 'yalova', 'Yalova', 'saglik', 950, '22:32'),
];
