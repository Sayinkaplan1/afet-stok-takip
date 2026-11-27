/* ============================================================================
   AFET STOK ATLASI — 01: VERİTABANI VE TEMEL TABLO ŞEMASI (T-SQL)
   ----------------------------------------------------------------------------
   Bu dosya projenin temel ilişkisel tablolarını ve kısıtlarını (PK, FK,
   UNIQUE, CHECK, DEFAULT) oluşturur.
   Ders PDF'leri geldikçe yeni konular (Trigger, Function, Index, Cursor vb.)
   ayrı numaralı .sql dosyaları olarak eklenecektir.
   ============================================================================ */

IF DB_ID(N'AfetStokDB') IS NULL
BEGIN
    CREATE DATABASE AfetStokDB;
END
GO

USE AfetStokDB;
GO

/* Temiz kurulum için bağımlılık sırasına göre mevcut tabloları kontrol et */
IF OBJECT_ID(N'dbo.Sevkiyatlar', N'U') IS NOT NULL DROP TABLE dbo.Sevkiyatlar;
IF OBJECT_ID(N'dbo.StokHareketleri', N'U') IS NOT NULL DROP TABLE dbo.StokHareketleri;
IF OBJECT_ID(N'dbo.DepoStoklari', N'U') IS NOT NULL DROP TABLE dbo.DepoStoklari;
IF OBJECT_ID(N'dbo.Depolar', N'U') IS NOT NULL DROP TABLE dbo.Depolar;
IF OBJECT_ID(N'dbo.Kategoriler', N'U') IS NOT NULL DROP TABLE dbo.Kategoriler;
IF OBJECT_ID(N'dbo.Iller', N'U') IS NOT NULL DROP TABLE dbo.Iller;
GO

/* 1. İLLER TABLOSU (81 İl) */
CREATE TABLE dbo.Iller (
    IlId            NVARCHAR(40)    NOT NULL CONSTRAINT PK_Iller PRIMARY KEY,
    PlakaKodu       TINYINT         NOT NULL CONSTRAINT UQ_Iller_Plaka UNIQUE,
    IlAdi           NVARCHAR(60)    NOT NULL,
    BolgeKodu       NVARCHAR(30)    NOT NULL,
    BolgeAdi        NVARCHAR(40)    NOT NULL,
    Nufus           INT             NOT NULL CONSTRAINT CK_Iller_Nufus CHECK (Nufus > 0),
    YuzolcumuKm2    INT             NOT NULL CONSTRAINT CK_Iller_Alan CHECK (YuzolcumuKm2 > 0),
    RiskSeviyesi    NVARCHAR(15)    NOT NULL CONSTRAINT CK_Iller_Risk CHECK (RiskSeviyesi IN (N'Yüksek', N'Orta', N'Düşük')),
    Enlem           DECIMAL(9, 6)   NOT NULL,
    Boylam          DECIMAL(9, 6)   NOT NULL,
    CONSTRAINT CK_Iller_PlakaAralik CHECK (PlakaKodu BETWEEN 1 AND 81)
);
GO

/* 2. KATEGORİLER TABLOSU (Çadır, Gıda, Su, Sağlık, Battaniye, Jeneratör) */
CREATE TABLE dbo.Kategoriler (
    KategoriId      NVARCHAR(30)    NOT NULL CONSTRAINT PK_Kategoriler PRIMARY KEY,
    KategoriAdi     NVARCHAR(80)    NOT NULL,
    KisaAd          NVARCHAR(40)    NOT NULL,
    Birim           NVARCHAR(20)    NOT NULL,
    AdimMiktari     INT             NOT NULL CONSTRAINT CK_Kategoriler_Adim CHECK (AdimMiktari > 0),
    AgirlikOrani    DECIMAL(4, 2)   NOT NULL CONSTRAINT CK_Kategoriler_Agirlik CHECK (AgirlikOrani > 0 AND AgirlikOrani <= 1)
);
GO

/* 3. DEPOLAR TABLOSU */
CREATE TABLE dbo.Depolar (
    DepoId          NVARCHAR(60)    NOT NULL CONSTRAINT PK_Depolar PRIMARY KEY,
    IlId            NVARCHAR(40)    NOT NULL CONSTRAINT FK_Depolar_Iller FOREIGN KEY REFERENCES dbo.Iller(IlId),
    DepoAdi         NVARCHAR(120)   NOT NULL,
    AktifPersonel   INT             NOT NULL CONSTRAINT CK_Depolar_Personel CHECK (AktifPersonel >= 0),
    KapasiteAgirlik DECIMAL(4, 2)   NOT NULL CONSTRAINT DF_Depolar_Agirlik DEFAULT (0.50),
    OffsetX         DECIMAL(6, 2)   NOT NULL CONSTRAINT DF_Depolar_OffX DEFAULT (0),
    OffsetY         DECIMAL(6, 2)   NOT NULL CONSTRAINT DF_Depolar_OffY DEFAULT (0),
    AktifMi         BIT             NOT NULL CONSTRAINT DF_Depolar_Aktif DEFAULT (1)
);
GO

/* 4. DEPO STOKLARI TABLOSU (Depo x Kategori bazlı anlık stok) */
CREATE TABLE dbo.DepoStoklari (
    StokId              INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_DepoStoklari PRIMARY KEY,
    DepoId              NVARCHAR(60)      NOT NULL CONSTRAINT FK_DepoStoklari_Depolar FOREIGN KEY REFERENCES dbo.Depolar(DepoId),
    KategoriId          NVARCHAR(30)      NOT NULL CONSTRAINT FK_DepoStoklari_Kategoriler FOREIGN KEY REFERENCES dbo.Kategoriler(KategoriId),
    Miktar              INT               NOT NULL CONSTRAINT CK_DepoStoklari_Miktar CHECK (Miktar >= 0),
    HedefKapasite       INT               NOT NULL CONSTRAINT CK_DepoStoklari_Hedef CHECK (HedefKapasite > 0),
    SonGuncelleme       DATETIME2(0)      NOT NULL CONSTRAINT DF_DepoStoklari_Tarih DEFAULT (SYSDATETIME()),
    CONSTRAINT UQ_DepoStoklari_DepoKategori UNIQUE (DepoId, KategoriId)
);
GO

/* 5. SEVKİYATLAR TABLOSU (İller arası yardım tırı transferleri) */
CREATE TABLE dbo.Sevkiyatlar (
    SevkiyatId          NVARCHAR(60)      NOT NULL CONSTRAINT PK_Sevkiyatlar PRIMARY KEY,
    KaynakIlId          NVARCHAR(40)      NOT NULL CONSTRAINT FK_Sevkiyatlar_Kaynak FOREIGN KEY REFERENCES dbo.Iller(IlId),
    HedefIlId           NVARCHAR(40)      NOT NULL CONSTRAINT FK_Sevkiyatlar_Hedef FOREIGN KEY REFERENCES dbo.Iller(IlId),
    KategoriId          NVARCHAR(30)      NOT NULL CONSTRAINT FK_Sevkiyatlar_Kategori FOREIGN KEY REFERENCES dbo.Kategoriler(KategoriId),
    Miktar              INT               NOT NULL CONSTRAINT CK_Sevkiyatlar_Miktar CHECK (Miktar > 0),
    MesafeKm            INT               NOT NULL CONSTRAINT CK_Sevkiyatlar_Mesafe CHECK (MesafeKm > 0),
    TahminiSureDk       INT               NOT NULL CONSTRAINT CK_Sevkiyatlar_Sure CHECK (TahminiSureDk > 0),
    Durum               NVARCHAR(20)      NOT NULL CONSTRAINT DF_Sevkiyatlar_Durum DEFAULT (N'Yolda')
                                                   CONSTRAINT CK_Sevkiyatlar_Durum CHECK (Durum IN (N'Yolda', N'Teslim Edildi', N'İptal Edildi')),
    OlusturmaTarihi     DATETIME2(0)      NOT NULL CONSTRAINT DF_Sevkiyatlar_Olusturma DEFAULT (SYSDATETIME()),
    GuncellemeTarihi    DATETIME2(0)      NULL,
    CONSTRAINT CK_Sevkiyatlar_FarkliIl CHECK (KaynakIlId <> HedefIlId)
);
GO

/* 6. STOK HAREKETLERİ TABLOSU (Denetim / Audit Log — Trigger ve SP dersleri için hazır) */
CREATE TABLE dbo.StokHareketleri (
    HareketId           INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_StokHareketleri PRIMARY KEY,
    IlId                NVARCHAR(40)      NOT NULL CONSTRAINT FK_Hareket_Iller FOREIGN KEY REFERENCES dbo.Iller(IlId),
    KategoriId          NVARCHAR(30)      NOT NULL CONSTRAINT FK_Hareket_Kategori FOREIGN KEY REFERENCES dbo.Kategoriler(KategoriId),
    IslemTuru           NVARCHAR(30)      NOT NULL, -- Giriş, Çıkış, Sevkiyat Çıkışı, Sevkiyat Teslimi, İptal İadesi
    DegisimMiktari      INT               NOT NULL,
    Aciklama            NVARCHAR(250)     NULL,
    IslemTarihi         DATETIME2(0)      NOT NULL CONSTRAINT DF_Hareket_Tarih DEFAULT (SYSDATETIME())
);
GO
