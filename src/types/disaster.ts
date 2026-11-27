import type { Region } from 'turkey-map-react';

export type StockCategoryId =
  | 'cadir'
  | 'gida'
  | 'su'
  | 'saglik'
  | 'battaniye'
  | 'jenerator';

export type StockStatus = 'yeterli' | 'dikkat' | 'kritik';

export type RiskLevel = 'Yüksek' | 'Orta' | 'Düşük';

export type ShipmentStatus = 'Yolda' | 'Teslim Edildi' | 'İptal Edildi';

/**
 * SQL Server (T-SQL) tablosuna birebir uyumlu Kategori tanımı:
 * TABLE Kategoriler (kategori_id, ad, birim, kritik_oran)
 */
export interface StockCategory {
  id: StockCategoryId;
  name: string;
  shortName: string;
  unit: string;
  stepAmount: number;
}

/**
 * TABLE Stoklar (stok_id, il_id, kategori_id, miktar, hedef_kapasite, guncelleme_tarihi)
 */
export interface CityStockItem {
  categoryId: StockCategoryId;
  quantity: number;
  targetCapacity: number;
  lastUpdated: string;
}

/**
 * TABLE Depolar (depo_id, il_id, ad, doluluk_orani, aktif_personel, offset_x, offset_y)
 * + depo bazlı stok kırılımı (DepoStoklari karşılığı)
 */
export interface CityDepot {
  id: string;
  name: string;
  capacityPercent: number;
  activeStaff: number;
  offsetX: number;
  offsetY: number;
  stocks: Record<StockCategoryId, number>;
}

/**
 * TABLE Iller + özet stok view (vw_TurkiyeStokDurumu) karşılığı
 */
export interface ProvinceDisasterData {
  id: string;
  plateNumber: number;
  name: string;
  region: Region;
  regionLabel: string;
  population: number;
  areaKm2: number;
  riskLevel: RiskLevel;
  centroid: { x: number; y: number };
  neighbors: string[];
  path: string;
  depots: CityDepot[];
  stocks: Record<StockCategoryId, CityStockItem>;
  readinessScore: number; // 0 - 100
  status: StockStatus;
  lastAuditTime: string;
}

/**
 * TABLE Sevkiyatlar (sevkiyat_id, kaynak_il_id, hedef_il_id, kategori_id, miktar, mesafe_km, tahmini_dk, durum)
 */
export interface AidShipment {
  id: string;
  fromCityId: string;
  fromCityName: string;
  toCityId: string;
  toCityName: string;
  categoryId: StockCategoryId;
  amount: number;
  distanceKm: number;
  etaMinutes: number;
  status: ShipmentStatus;
  createdAt: string;
  updatedAt?: string;
}
