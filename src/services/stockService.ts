import {
  computeReadiness,
  distributeStocksAcrossDepots,
  estimateRoadTrip,
  generateInitialProvinces,
  INITIAL_SHIPMENTS,
} from '../data/mockStockData';
import type {
  AidShipment,
  ProvinceDisasterData,
  StockCategoryId,
} from '../types/disaster';

// Bumped schema version so depot-level stock breakdowns & shipment ETA load cleanly
const STORAGE_KEY_PROVINCES = 'afetstok_provinces_v2';
const STORAGE_KEY_SHIPMENTS = 'afetstok_shipments_v2';

function nowTimeHHMM(): string {
  const now = new Date();
  return `${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`;
}

/**
 * SQL-Hazır Servis Katmanı:
 * Şu an mock + localStorage ile çalışır.
 * İleride SQL Server (T-SQL) + Web API eklendiğinde sadece bu dosyadaki
 * metodların içi fetch('/api/...') çağrılarına çevrilecektir.
 */
export const stockService = {
  loadProvinces(): ProvinceDisasterData[] {
    try {
      const raw = localStorage.getItem(STORAGE_KEY_PROVINCES);
      if (raw) {
        const parsed = JSON.parse(raw) as ProvinceDisasterData[];
        if (
          Array.isArray(parsed) &&
          parsed.length === 81 &&
          parsed[0]?.depots?.[0]?.stocks !== undefined
        ) {
          return parsed;
        }
      }
    } catch {
      // Fallback
    }
    return generateInitialProvinces();
  },

  saveProvinces(provinces: ProvinceDisasterData[]): void {
    try {
      localStorage.setItem(STORAGE_KEY_PROVINCES, JSON.stringify(provinces));
    } catch {
      // Ignore quota errors
    }
  },

  loadShipments(): AidShipment[] {
    try {
      const raw = localStorage.getItem(STORAGE_KEY_SHIPMENTS);
      if (raw) {
        const parsed = JSON.parse(raw) as AidShipment[];
        if (
          Array.isArray(parsed) &&
          (parsed.length === 0 || typeof parsed[0]?.distanceKm === 'number')
        ) {
          return parsed;
        }
      }
    } catch {
      // Fallback
    }
    return INITIAL_SHIPMENTS;
  },

  saveShipments(shipments: AidShipment[]): void {
    try {
      localStorage.setItem(STORAGE_KEY_SHIPMENTS, JSON.stringify(shipments));
    } catch {
      // Ignore
    }
  },

  resetAll(): { provinces: ProvinceDisasterData[]; shipments: AidShipment[] } {
    localStorage.removeItem(STORAGE_KEY_PROVINCES);
    localStorage.removeItem(STORAGE_KEY_SHIPMENTS);
    return {
      provinces: generateInitialProvinces(),
      shipments: INITIAL_SHIPMENTS,
    };
  },

  updateCityStock(
    provinces: ProvinceDisasterData[],
    cityId: string,
    categoryId: StockCategoryId,
    delta: number,
  ): ProvinceDisasterData[] {
    const timeLabel = `Bugün ${nowTimeHHMM()}`;

    const next = provinces.map((city) => {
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
      const updatedDepots = distributeStocksAcrossDepots(city.depots, updatedStocks);

      return {
        ...city,
        stocks: updatedStocks,
        depots: updatedDepots,
        readinessScore: score,
        status,
        lastAuditTime: timeLabel,
      };
    });

    this.saveProvinces(next);
    return next;
  },

  /**
   * Dispatch a relief convoy:
   * Immediately reserves/deducts stock from source province and creates an active `'Yolda'` shipment.
   * Destination stock is added when the convoy is marked `'Teslim Edildi'`.
   */
  dispatchShipment(
    provinces: ProvinceDisasterData[],
    shipments: AidShipment[],
    fromCityId: string,
    toCityId: string,
    categoryId: StockCategoryId,
    amount: number,
  ): { provinces: ProvinceDisasterData[]; shipments: AidShipment[]; created?: AidShipment } {
    const source = provinces.find((p) => p.id === fromCityId);
    const target = provinces.find((p) => p.id === toCityId);
    if (!source || !target || amount <= 0 || fromCityId === toCityId) {
      return { provinces, shipments };
    }

    const actualAmount = Math.min(amount, source.stocks[categoryId].quantity);
    if (actualAmount <= 0) return { provinces, shipments };

    const updatedProvinces = this.updateCityStock(provinces, fromCityId, categoryId, -actualAmount);
    const { distanceKm, etaMinutes } = estimateRoadTrip(fromCityId, toCityId);

    const newShipment: AidShipment = {
      id: `svk-${Date.now()}`,
      fromCityId: source.id,
      fromCityName: source.name,
      toCityId: target.id,
      toCityName: target.name,
      categoryId,
      amount: actualAmount,
      distanceKm,
      etaMinutes,
      status: 'Yolda',
      createdAt: nowTimeHHMM(),
    };

    const nextShipments = [newShipment, ...shipments].slice(0, 18);
    this.saveShipments(nextShipments);

    return { provinces: updatedProvinces, shipments: nextShipments, created: newShipment };
  },

  /** Mark an active `'Yolda'` shipment as delivered and credit the target province's depots */
  completeShipment(
    provinces: ProvinceDisasterData[],
    shipments: AidShipment[],
    shipmentId: string,
  ): { provinces: ProvinceDisasterData[]; shipments: AidShipment[]; shipment?: AidShipment } {
    const target = shipments.find((s) => s.id === shipmentId);
    if (!target || target.status !== 'Yolda') return { provinces, shipments };

    const updatedProvinces = this.updateCityStock(
      provinces,
      target.toCityId,
      target.categoryId,
      target.amount,
    );
    const updatedShipments: AidShipment[] = shipments.map((s) =>
      s.id === shipmentId ? { ...s, status: 'Teslim Edildi', updatedAt: nowTimeHHMM() } : s,
    );
    this.saveShipments(updatedShipments);
    return { provinces: updatedProvinces, shipments: updatedShipments, shipment: target };
  },

  /** Cancel an active `'Yolda'` shipment and return reserved stock to the source province */
  cancelShipment(
    provinces: ProvinceDisasterData[],
    shipments: AidShipment[],
    shipmentId: string,
  ): { provinces: ProvinceDisasterData[]; shipments: AidShipment[]; shipment?: AidShipment } {
    const target = shipments.find((s) => s.id === shipmentId);
    if (!target || target.status !== 'Yolda') return { provinces, shipments };

    const updatedProvinces = this.updateCityStock(
      provinces,
      target.fromCityId,
      target.categoryId,
      target.amount,
    );
    const updatedShipments: AidShipment[] = shipments.map((s) =>
      s.id === shipmentId ? { ...s, status: 'İptal Edildi', updatedAt: nowTimeHHMM() } : s,
    );
    this.saveShipments(updatedShipments);
    return { provinces: updatedProvinces, shipments: updatedShipments, shipment: target };
  },
};
