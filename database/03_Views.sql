/* ============================================================================
   AFET STOK ATLASI — 03: GÖRÜNÜMLER (VIEWS)
   ----------------------------------------------------------------------------
   Haritayı ve detay panellerini besleyen özet View katmanı.
   Derslerde yeni raporlama / analiz konuları işlendikçe yeni View'lar buraya
   eklenecektir.
   ============================================================================ */

USE AfetStokDB;
GO

/* İl x Kategori toplam stok görünümü */
CREATE OR ALTER VIEW dbo.vw_IlKategoriStoklari
AS
SELECT
    d.IlId,
    ds.KategoriId,
    k.KategoriAdi,
    k.KisaAd,
    k.Birim,
    k.AgirlikOrani,
    SUM(ds.Miktar) AS ToplamMiktar,
    SUM(ds.HedefKapasite) AS ToplamHedefKapasite,
    MAX(ds.SonGuncelleme) AS SonGuncelleme
FROM dbo.DepoStoklari ds
INNER JOIN dbo.Depolar d ON d.DepoId = ds.DepoId
INNER JOIN dbo.Kategoriler k ON k.KategoriId = ds.KategoriId
WHERE d.AktifMi = 1
GROUP BY
    d.IlId,
    ds.KategoriId,
    k.KategoriAdi,
    k.KisaAd,
    k.Birim,
    k.AgirlikOrani;
GO

/* 81 ilin harita renklerini ve hazırlık puanını hesaplayan ana özet View */
CREATE OR ALTER VIEW dbo.vw_TurkiyeStokOzeti
AS
WITH IlSkor AS (
    SELECT
        v.IlId,
        CAST(
            ROUND(
                SUM(
                    CASE
                        WHEN v.ToplamHedefKapasite <= 0 THEN 0
                        WHEN CAST(v.ToplamMiktar AS FLOAT) / v.ToplamHedefKapasite > 1.0 THEN 1.0
                        ELSE CAST(v.ToplamMiktar AS FLOAT) / v.ToplamHedefKapasite
                    END * v.AgirlikOrani * 100.0
                ),
                0
            ) AS INT
        ) AS HazirlikPuani,
        MAX(v.SonGuncelleme) AS SonGuncelleme
    FROM dbo.vw_IlKategoriStoklari v
    GROUP BY v.IlId
)
SELECT
    i.IlId,
    i.PlakaKodu,
    i.IlAdi,
    i.BolgeKodu,
    i.BolgeAdi,
    i.Nufus,
    i.YuzolcumuKm2,
    i.RiskSeviyesi,
    i.Enlem,
    i.Boylam,
    ISNULL(s.HazirlikPuani, 0) AS HazirlikPuani,
    CASE
        WHEN ISNULL(s.HazirlikPuani, 0) >= 70 THEN N'yeterli'
        WHEN ISNULL(s.HazirlikPuani, 0) >= 44 THEN N'dikkat'
        ELSE N'kritik'
    END AS Durum,
    s.SonGuncelleme
FROM dbo.Iller i
LEFT JOIN IlSkor s ON s.IlId = i.IlId;
GO
