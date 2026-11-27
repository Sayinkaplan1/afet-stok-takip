import type {
  AidShipment,
  CityDepot,
  CityStockItem,
  ProvinceDisasterData,
  RiskLevel,
  StockCategoryId,
  StockStatus,
} from '../types/disaster';

export const API_BASE_URL =
  (import.meta.env.VITE_API_URL as string | undefined)?.replace(/\/$/, '') ??
  'http://localhost:5200/api';

interface ApiProvinceSummary {
  id: string;
  plateNumber: number;
  name: string;
  region: ProvinceDisasterData['region'];
  regionLabel: string;
  population: number;
  areaKm2: number;
  riskLevel: RiskLevel;
  readinessScore: number;
  status: StockStatus;
  lastAuditTime: string;
  depots: CityDepot[];
  stocks: Record<StockCategoryId, CityStockItem>;
}

async function fetchJson<T>(path: string, init?: RequestInit, timeoutMs = 2500): Promise<T> {
  const controller = new AbortController();
  const timer = window.setTimeout(() => controller.abort(), timeoutMs);
  try {
    const res = await fetch(`${API_BASE_URL}${path}`, {
      ...init,
      headers: {
        'Content-Type': 'application/json',
        ...(init?.headers ?? {}),
      },
      signal: controller.signal,
    });
    if (!res.ok) {
      throw new Error(`API ${res.status}`);
    }
    return (await res.json()) as T;
  } finally {
    window.clearTimeout(timer);
  }
}

/** Merges SQL Server DTO rows onto our 81-province SVG path/centroid/neighbor geometry */
export function mergeApiProvincesWithGeometry(
  geometryBase: ProvinceDisasterData[],
  apiRows: ApiProvinceSummary[],
): ProvinceDisasterData[] {
  const apiById = new Map(apiRows.map((r) => [r.id, r]));
  return geometryBase.map((geo) => {
    const row = apiById.get(geo.id);
    if (!row) return geo;
    return {
      ...geo,
      population: row.population,
      riskLevel: row.riskLevel,
      readinessScore: row.readinessScore,
      status: row.status,
      lastAuditTime: row.lastAuditTime,
      depots: row.depots.length > 0 ? row.depots : geo.depots,
      stocks: Object.keys(row.stocks ?? {}).length > 0 ? row.stocks : geo.stocks,
    };
  });
}

export const apiClient = {
  async checkHealth(): Promise<boolean> {
    try {
      const data = await fetchJson<{ status: string; database: string }>('/health', undefined, 1400);
      return data.status === 'ok' && data.database === 'connected';
    } catch {
      return false;
    }
  },

  async fetchProvinces(): Promise<ApiProvinceSummary[]> {
    return fetchJson<ApiProvinceSummary[]>('/provinces', undefined, 4000);
  },

  async fetchShipments(): Promise<AidShipment[]> {
    return fetchJson<AidShipment[]>('/shipments', undefined, 4000);
  },

  async updateCityStock(
    cityId: string,
    categoryId: StockCategoryId,
    delta: number,
  ): Promise<ApiProvinceSummary[]> {
    return fetchJson<ApiProvinceSummary[]>(
      `/provinces/${encodeURIComponent(cityId)}/stocks`,
      {
        method: 'PATCH',
        body: JSON.stringify({ categoryId, delta }),
      },
      4000,
    );
  },

  async createShipment(payload: {
    fromCityId: string;
    toCityId: string;
    categoryId: StockCategoryId;
    amount: number;
    distanceKm: number;
    etaMinutes: number;
  }): Promise<{ shipmentId: string; provinces: ApiProvinceSummary[]; shipments: AidShipment[] }> {
    return fetchJson(
      '/shipments',
      {
        method: 'POST',
        body: JSON.stringify(payload),
      },
      4000,
    );
  },

  async completeShipment(
    shipmentId: string,
  ): Promise<{ provinces: ApiProvinceSummary[]; shipments: AidShipment[] }> {
    return fetchJson(
      `/shipments/${encodeURIComponent(shipmentId)}/complete`,
      { method: 'PATCH' },
      4000,
    );
  },

  async cancelShipment(
    shipmentId: string,
  ): Promise<{ provinces: ApiProvinceSummary[]; shipments: AidShipment[] }> {
    return fetchJson(
      `/shipments/${encodeURIComponent(shipmentId)}/cancel`,
      { method: 'PATCH' },
      4000,
    );
  },
};
