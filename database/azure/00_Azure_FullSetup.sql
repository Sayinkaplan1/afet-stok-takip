/* AFET STOK ATLASI — AZURE SQL DATABASE TEK PARÇA KURULUM SCRİPTİ */
/* Azure Portal -> AfetStokDB -> Query Editor veya SSMS üzerinden doğrudan çalıştırın */

/* ============================================================================
   AFET STOK ATLASI — 01: VERİTABANI VE TEMEL TABLO ŞEMASI (T-SQL)
   ----------------------------------------------------------------------------
   Bu dosya projenin temel ilişkisel tablolarını ve kısıtlarını (PK, FK,
   UNIQUE, CHECK, DEFAULT) oluşturur.
   Ders PDF'leri geldikçe yeni konular (Trigger, Function, Index, Cursor vb.)
   ayrı numaralı .sql dosyaları olarak eklenecektir.
   ============================================================================ */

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


/* ============================================================================
   AFET STOK ATLASI — 02: BAŞLANGIÇ VERİLERİ (81 İL, 6 KATEGORİ, DEPOLAR, STOKLAR)
   ============================================================================ */

GO
SET NOCOUNT ON;

/* 1. KATEGORİLER */
INSERT INTO dbo.Kategoriler (KategoriId, KategoriAdi, KisaAd, Birim, AdimMiktari, AgirlikOrani) VALUES (N'cadir', N'Afet Çadırı', N'Çadır', N'adet', 250, 0.24);
INSERT INTO dbo.Kategoriler (KategoriId, KategoriAdi, KisaAd, Birim, AdimMiktari, AgirlikOrani) VALUES (N'gida', N'Gıda Kolisi', N'Gıda', N'koli', 1000, 0.2);
INSERT INTO dbo.Kategoriler (KategoriId, KategoriAdi, KisaAd, Birim, AdimMiktari, AgirlikOrani) VALUES (N'su', N'İçme Suyu', N'Su', N'palet', 500, 0.2);
INSERT INTO dbo.Kategoriler (KategoriId, KategoriAdi, KisaAd, Birim, AdimMiktari, AgirlikOrani) VALUES (N'saglik', N'Sağlık & İlaç Kiti', N'Sağlık', N'kit', 400, 0.16);
INSERT INTO dbo.Kategoriler (KategoriId, KategoriAdi, KisaAd, Birim, AdimMiktari, AgirlikOrani) VALUES (N'battaniye', N'Battaniye & Isıtıcı', N'Battaniye', N'adet', 1000, 0.12);
INSERT INTO dbo.Kategoriler (KategoriId, KategoriAdi, KisaAd, Birim, AdimMiktari, AgirlikOrani) VALUES (N'jenerator', N'Mobil Jeneratör', N'Jeneratör', N'adet', 25, 0.08);
GO

/* 2. 81 İL */
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'adana', 1, N'Adana', N'akdeniz', N'Akdeniz', 2283609, 13844, N'Yüksek', 37.000000, 35.321300);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'adiyaman', 2, N'Adıyaman', N'guneydogu-anadolu', N'Güneydoğu Anadolu', 617821, 7337, N'Yüksek', 37.764800, 38.278600);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'afyonkarahisar', 3, N'Afyonkarahisar', N'ege', N'Ege', 751808, 14016, N'Orta', 38.750700, 30.556700);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'agri', 4, N'Ağrı', N'dogu-anadolu', N'Doğu Anadolu', 491489, 11099, N'Orta', 39.719100, 43.050300);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'amasya', 5, N'Amasya', N'karadeniz', N'Karadeniz', 342242, 5628, N'Yüksek', 40.649900, 35.835300);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'ankara', 6, N'Ankara', N'ic-anadolu', N'İç Anadolu', 5910320, 25632, N'Düşük', 39.933400, 32.859700);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'antalya', 7, N'Antalya', N'akdeniz', N'Akdeniz', 2777677, 20177, N'Orta', 36.896900, 30.713300);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'artvin', 8, N'Artvin', N'karadeniz', N'Karadeniz', 167531, 7393, N'Orta', 41.182800, 41.818300);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'aydin', 9, N'Aydın', N'ege', N'Ege', 1172107, 8116, N'Yüksek', 37.856000, 27.841600);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'balikesir', 10, N'Balıkesir', N'marmara', N'Marmara', 1284517, 14583, N'Yüksek', 39.648400, 27.882600);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'bilecik', 11, N'Bilecik', N'marmara', N'Marmara', 228995, 4179, N'Düşük', 40.145100, 29.979900);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'bingol', 12, N'Bingöl', N'dogu-anadolu', N'Doğu Anadolu', 282299, 8004, N'Yüksek', 38.885500, 40.496600);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'bitlis', 13, N'Bitlis', N'dogu-anadolu', N'Doğu Anadolu', 360423, 8294, N'Yüksek', 38.400600, 42.109500);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'bolu', 14, N'Bolu', N'karadeniz', N'Karadeniz', 327173, 8313, N'Yüksek', 40.735000, 31.606100);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'burdur', 15, N'Burdur', N'akdeniz', N'Akdeniz', 277226, 7175, N'Orta', 37.720400, 30.290800);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'bursa', 16, N'Bursa', N'marmara', N'Marmara', 3263011, 10813, N'Yüksek', 40.188500, 29.061000);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'canakkale', 17, N'Çanakkale', N'marmara', N'Marmara', 573976, 9817, N'Yüksek', 40.155300, 26.414200);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'cankiri', 18, N'Çankırı', N'ic-anadolu', N'İç Anadolu', 200549, 7542, N'Orta', 40.601300, 33.613400);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'corum', 19, N'Çorum', N'karadeniz', N'Karadeniz', 519590, 12428, N'Orta', 40.550600, 34.955600);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'denizli', 20, N'Denizli', N'ege', N'Ege', 1060975, 12134, N'Yüksek', 37.776500, 29.086400);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'diyarbakir', 21, N'Diyarbakır', N'guneydogu-anadolu', N'Güneydoğu Anadolu', 1852356, 15168, N'Orta', 37.914400, 40.230600);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'edirne', 22, N'Edirne', N'marmara', N'Marmara', 422438, 6145, N'Düşük', 41.677100, 26.555700);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'elazig', 23, N'Elazığ', N'dogu-anadolu', N'Doğu Anadolu', 605678, 9383, N'Yüksek', 38.681000, 39.226400);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'erzincan', 24, N'Erzincan', N'dogu-anadolu', N'Doğu Anadolu', 239625, 11815, N'Yüksek', 39.750000, 39.500000);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'erzurum', 25, N'Erzurum', N'dogu-anadolu', N'Doğu Anadolu', 736877, 25006, N'Orta', 39.905500, 41.265800);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'eskisehir', 26, N'Eskişehir', N'ic-anadolu', N'İç Anadolu', 927956, 13960, N'Orta', 39.776700, 30.520600);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'gaziantep', 27, N'Gaziantep', N'guneydogu-anadolu', N'Güneydoğu Anadolu', 2222415, 6803, N'Yüksek', 37.066200, 37.383300);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'giresun', 28, N'Giresun', N'karadeniz', N'Karadeniz', 455074, 7025, N'Düşük', 40.912800, 38.389500);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'gumushane', 29, N'Gümüşhane', N'karadeniz', N'Karadeniz', 138807, 6668, N'Düşük', 40.460300, 39.481400);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'hakkari', 30, N'Hakkâri', N'dogu-anadolu', N'Doğu Anadolu', 279681, 7095, N'Yüksek', 37.574400, 43.740800);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'hatay', 31, N'Hatay', N'akdeniz', N'Akdeniz', 1577531, 5524, N'Yüksek', 36.202300, 36.161300);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'isparta', 32, N'Isparta', N'akdeniz', N'Akdeniz', 445303, 8946, N'Orta', 37.764800, 30.556600);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'mersin', 33, N'Mersin', N'akdeniz', N'Akdeniz', 1956428, 16010, N'Düşük', 36.812100, 34.641500);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'istanbul', 34, N'İstanbul', N'marmara', N'Marmara', 15754053, 5461, N'Yüksek', 41.008200, 28.978400);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'izmir', 35, N'İzmir', N'ege', N'Ege', 4504185, 11891, N'Yüksek', 38.423700, 27.142800);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'kars', 36, N'Kars', N'dogu-anadolu', N'Doğu Anadolu', 268991, 10193, N'Orta', 40.601300, 43.097500);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'kastamonu', 37, N'Kastamonu', N'karadeniz', N'Karadeniz', 379934, 13064, N'Orta', 41.388700, 33.782700);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'kayseri', 38, N'Kayseri', N'ic-anadolu', N'İç Anadolu', 1458991, 16970, N'Orta', 38.731200, 35.478700);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'kirklareli', 39, N'Kırklareli', N'marmara', N'Marmara', 379595, 6459, N'Düşük', 41.733300, 27.216700);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'kirsehir', 40, N'Kırşehir', N'ic-anadolu', N'İç Anadolu', 242777, 6584, N'Düşük', 39.142500, 34.170900);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'kocaeli', 41, N'Kocaeli', N'marmara', N'Marmara', 2161171, 3397, N'Yüksek', 40.765400, 29.940800);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'konya', 42, N'Konya', N'ic-anadolu', N'İç Anadolu', 2343409, 40838, N'Düşük', 37.874600, 32.493200);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'kutahya', 43, N'Kütahya', N'ege', N'Ege', 570478, 11634, N'Orta', 39.416700, 29.983300);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'malatya', 44, N'Malatya', N'dogu-anadolu', N'Doğu Anadolu', 755854, 12259, N'Yüksek', 38.355200, 38.309500);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'manisa', 45, N'Manisa', N'ege', N'Ege', 1477756, 13339, N'Yüksek', 38.619100, 27.428900);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'kahramanmaras', 46, N'Kahramanmaraş', N'akdeniz', N'Akdeniz', 1146278, 14520, N'Yüksek', 37.585800, 36.937100);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'mardin', 47, N'Mardin', N'guneydogu-anadolu', N'Güneydoğu Anadolu', 903576, 8780, N'Düşük', 37.321200, 40.724500);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'mugla', 48, N'Muğla', N'ege', N'Ege', 1099547, 12654, N'Yüksek', 37.215300, 28.363600);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'mus', 49, N'Muş', N'dogu-anadolu', N'Doğu Anadolu', 389127, 8650, N'Yüksek', 38.743200, 41.506400);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'nevsehir', 50, N'Nevşehir', N'ic-anadolu', N'İç Anadolu', 320150, 5485, N'Düşük', 38.624400, 34.723900);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'nigde', 51, N'Niğde', N'ic-anadolu', N'İç Anadolu', 374492, 7234, N'Düşük', 37.966700, 34.683300);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'ordu', 52, N'Ordu', N'karadeniz', N'Karadeniz', 768087, 5861, N'Orta', 40.983900, 37.876400);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'rize', 53, N'Rize', N'karadeniz', N'Karadeniz', 346947, 3835, N'Orta', 41.020100, 40.523400);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'sakarya', 54, N'Sakarya', N'marmara', N'Marmara', 1123693, 4824, N'Yüksek', 40.756900, 30.378100);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'samsun', 55, N'Samsun', N'karadeniz', N'Karadeniz', 1392403, 9725, N'Orta', 41.286700, 36.330000);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'siirt', 56, N'Siirt', N'guneydogu-anadolu', N'Güneydoğu Anadolu', 332369, 5717, N'Düşük', 37.933300, 41.950000);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'sinop', 57, N'Sinop', N'karadeniz', N'Karadeniz', 225848, 5717, N'Düşük', 42.023100, 35.153100);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'sivas', 58, N'Sivas', N'ic-anadolu', N'İç Anadolu', 631401, 28164, N'Orta', 39.747700, 37.017900);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'tekirdag', 59, N'Tekirdağ', N'marmara', N'Marmara', 1208441, 6190, N'Orta', 40.983300, 27.516700);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'tokat', 60, N'Tokat', N'karadeniz', N'Karadeniz', 614141, 10042, N'Yüksek', 40.316700, 36.550000);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'trabzon', 61, N'Trabzon', N'karadeniz', N'Karadeniz', 823323, 4628, N'Orta', 41.002700, 39.716800);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'tunceli', 62, N'Tunceli', N'dogu-anadolu', N'Doğu Anadolu', 85083, 7582, N'Orta', 39.107900, 39.540100);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'sanliurfa', 63, N'Şanlıurfa', N'guneydogu-anadolu', N'Güneydoğu Anadolu', 2265800, 19242, N'Orta', 37.167400, 38.795500);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'usak', 64, N'Uşak', N'ege', N'Ege', 374405, 5555, N'Düşük', 38.682300, 29.408200);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'van', 65, N'Van', N'dogu-anadolu', N'Doğu Anadolu', 1112013, 20921, N'Yüksek', 38.489100, 43.408900);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'yozgat', 66, N'Yozgat', N'ic-anadolu', N'İç Anadolu', 413208, 13690, N'Düşük', 39.818100, 34.814700);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'zonguldak', 67, N'Zonguldak', N'karadeniz', N'Karadeniz', 585203, 3342, N'Düşük', 41.456400, 31.798700);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'aksaray', 68, N'Aksaray', N'ic-anadolu', N'İç Anadolu', 441136, 7659, N'Düşük', 38.368700, 34.037000);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'bayburt', 69, N'Bayburt', N'karadeniz', N'Karadeniz', 82836, 3746, N'Düşük', 40.255200, 40.224900);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'karaman', 70, N'Karaman', N'ic-anadolu', N'İç Anadolu', 262355, 8678, N'Düşük', 37.175900, 33.228700);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'kirikkale', 71, N'Kırıkkale', N'ic-anadolu', N'İç Anadolu', 282830, 4791, N'Düşük', 39.846800, 33.515300);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'batman', 72, N'Batman', N'guneydogu-anadolu', N'Güneydoğu Anadolu', 662626, 4477, N'Düşük', 37.881200, 41.135100);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'sirnak', 73, N'Şırnak', N'guneydogu-anadolu', N'Güneydoğu Anadolu', 573666, 7078, N'Düşük', 37.516400, 42.461100);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'bartin', 74, N'Bartın', N'karadeniz', N'Karadeniz', 206663, 2330, N'Düşük', 41.634400, 32.337500);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'ardahan', 75, N'Ardahan', N'dogu-anadolu', N'Doğu Anadolu', 90392, 4934, N'Düşük', 41.110500, 42.702200);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'igdir', 76, N'Iğdır', N'dogu-anadolu', N'Doğu Anadolu', 205071, 3664, N'Orta', 39.923700, 44.045000);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'yalova', 77, N'Yalova', N'marmara', N'Marmara', 311635, 798, N'Yüksek', 40.650000, 29.266700);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'karabuk', 78, N'Karabük', N'karadeniz', N'Karadeniz', 249614, 4142, N'Düşük', 41.206100, 32.620400);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'kilis', 79, N'Kilis', N'guneydogu-anadolu', N'Güneydoğu Anadolu', 157363, 1412, N'Orta', 36.718400, 37.121200);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'osmaniye', 80, N'Osmaniye', N'akdeniz', N'Akdeniz', 564123, 3320, N'Yüksek', 37.074200, 36.247800);
INSERT INTO dbo.Iller (IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2, RiskSeviyesi, Enlem, Boylam) VALUES (N'duzce', 81, N'Düzce', N'karadeniz', N'Karadeniz', 415622, 2492, N'Yüksek', 40.843800, 31.156500);
GO

/* 3. DEPOLAR VE DEPO STOKLARI */
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'adana-depo-1', N'adana', N'Adana Merkez Lojistik Deposu', 107, 0.46, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'adana-depo-2', N'adana', N'Adana Bölge Afet İstasyonu', 53, 0.32, 5.2, 2.8);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'adana-depo-3', N'adana', N'Adana Acil Müdahale Hangarı', 50, 0.22, 0.5, -5.4);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-1', N'cadir', 3404, 4209);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-2', N'cadir', 2368, 2928);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-3', N'cadir', 1628, 2013);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-1', N'gida', 16666, 22494);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-2', N'gida', 11594, 15648);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-3', N'gida', 7970, 10758);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-1', N'su', 10497, 13110);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-2', N'su', 7302, 9120);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-3', N'su', 5021, 6270);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-1', N'saglik', 4651, 6095);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-2', N'saglik', 3235, 4240);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-3', N'saglik', 2224, 2915);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-1', N'battaniye', 13050, 17802);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-2', N'battaniye', 9078, 12384);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-3', N'battaniye', 6242, 8514);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-1', N'jenerator', 175, 207);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-2', N'jenerator', 122, 144);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adana-depo-3', N'jenerator', 83, 99);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'adiyaman-depo-1', N'adiyaman', N'Adıyaman Merkez Lojistik Deposu', 37, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'adiyaman-depo-2', N'adiyaman', N'Adıyaman Bölge Afet İstasyonu', 98, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adiyaman-depo-1', N'cadir', 661, 2088);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adiyaman-depo-2', N'cadir', 479, 1512);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adiyaman-depo-1', N'gida', 5017, 11078);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adiyaman-depo-2', N'gida', 3633, 8022);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adiyaman-depo-1', N'su', 2233, 6438);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adiyaman-depo-2', N'su', 1617, 4662);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adiyaman-depo-1', N'saglik', 940, 2987);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adiyaman-depo-2', N'saglik', 680, 2163);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adiyaman-depo-1', N'battaniye', 2917, 8758);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adiyaman-depo-2', N'battaniye', 2113, 6342);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adiyaman-depo-1', N'jenerator', 29, 102);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'adiyaman-depo-2', N'jenerator', 21, 73);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'afyonkarahisar-depo-1', N'afyonkarahisar', N'Afyonkarahisar Merkez Lojistik Deposu', 33, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'afyonkarahisar-depo-2', N'afyonkarahisar', N'Afyonkarahisar Bölge Afet İstasyonu', 72, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'afyonkarahisar-depo-1', N'cadir', 2158, 2378);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'afyonkarahisar-depo-2', N'cadir', 1562, 1722);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'afyonkarahisar-depo-1', N'gida', 12760, 12760);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'afyonkarahisar-depo-2', N'gida', 9240, 9240);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'afyonkarahisar-depo-1', N'su', 7424, 7424);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'afyonkarahisar-depo-2', N'su', 5376, 5376);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'afyonkarahisar-depo-1', N'saglik', 3335, 3451);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'afyonkarahisar-depo-2', N'saglik', 2415, 2499);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'afyonkarahisar-depo-1', N'battaniye', 8828, 10092);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'afyonkarahisar-depo-2', N'battaniye', 6392, 7308);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'afyonkarahisar-depo-1', N'jenerator', 110, 116);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'afyonkarahisar-depo-2', N'jenerator', 80, 84);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'agri-depo-1', N'agri', N'Ağrı Merkez Lojistik Deposu', 112, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'agri-depo-2', N'agri', N'Ağrı Bölge Afet İstasyonu', 36, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'agri-depo-1', N'cadir', 1380, 1769);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'agri-depo-2', N'cadir', 1000, 1281);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'agri-depo-1', N'gida', 8265, 9396);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'agri-depo-2', N'gida', 5985, 6804);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'agri-depo-1', N'su', 4228, 5452);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'agri-depo-2', N'su', 3062, 3948);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'agri-depo-1', N'saglik', 1862, 2552);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'agri-depo-2', N'saglik', 1348, 1848);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'agri-depo-1', N'battaniye', 5284, 7424);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'agri-depo-2', N'battaniye', 3826, 5376);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'agri-depo-1', N'jenerator', 75, 87);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'agri-depo-2', N'jenerator', 55, 63);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'amasya-depo-1', N'amasya', N'Amasya Merkez Lojistik Deposu', 72, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'amasya-depo-2', N'amasya', N'Amasya Bölge Afet İstasyonu', 61, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'amasya-depo-1', N'cadir', 1154, 1363);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'amasya-depo-2', N'cadir', 836, 987);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'amasya-depo-1', N'gida', 6531, 7250);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'amasya-depo-2', N'gida', 4729, 5250);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'amasya-depo-1', N'su', 3138, 4234);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'amasya-depo-2', N'su', 2272, 3066);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'amasya-depo-1', N'saglik', 1763, 1972);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'amasya-depo-2', N'saglik', 1277, 1428);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'amasya-depo-1', N'battaniye', 5336, 5742);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'amasya-depo-2', N'battaniye', 3864, 4158);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'amasya-depo-1', N'jenerator', 58, 67);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'amasya-depo-2', N'jenerator', 42, 48);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'ankara-depo-1', N'ankara', N'Ankara Merkez Lojistik Deposu', 31, 0.46, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'ankara-depo-2', N'ankara', N'Ankara Bölge Afet İstasyonu', 98, 0.32, 5.2, 2.8);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'ankara-depo-3', N'ankara', N'Ankara Acil Müdahale Hangarı', 74, 0.22, 0.5, -5.4);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-1', N'cadir', 7733, 8372);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-2', N'cadir', 5379, 5824);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-3', N'cadir', 3698, 4004);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-1', N'gida', 40958, 44620);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-2', N'gida', 28493, 31040);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-3', N'gida', 19589, 21340);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-1', N'su', 21266, 26036);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-2', N'su', 14794, 18112);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-3', N'su', 10170, 12452);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-1', N'saglik', 10378, 12075);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-2', N'saglik', 7219, 8400);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-3', N'saglik', 4963, 5775);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-1', N'battaniye', 29555, 35328);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-2', N'battaniye', 20560, 24576);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-3', N'battaniye', 14135, 16896);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-1', N'jenerator', 308, 409);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-2', N'jenerator', 214, 285);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ankara-depo-3', N'jenerator', 148, 196);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'antalya-depo-1', N'antalya', N'Antalya Merkez Lojistik Deposu', 45, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'antalya-depo-2', N'antalya', N'Antalya Bölge Afet İstasyonu', 35, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'antalya-depo-1', N'cadir', 4895, 6119);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'antalya-depo-2', N'cadir', 3545, 4431);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'antalya-depo-1', N'gida', 29012, 32654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'antalya-depo-2', N'gida', 21008, 23646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'antalya-depo-1', N'su', 16443, 19024);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'antalya-depo-2', N'su', 11907, 13776);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'antalya-depo-1', N'saglik', 6351, 8845);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'antalya-depo-2', N'saglik', 4599, 6405);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'antalya-depo-1', N'battaniye', 22411, 25868);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'antalya-depo-2', N'battaniye', 16229, 18732);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'antalya-depo-1', N'jenerator', 203, 299);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'antalya-depo-2', N'jenerator', 147, 216);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'artvin-depo-1', N'artvin', N'Artvin Merkez Lojistik Deposu', 93, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'artvin-depo-2', N'artvin', N'Artvin Bölge Afet İstasyonu', 94, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'artvin-depo-1', N'cadir', 644, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'artvin-depo-2', N'cadir', 466, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'artvin-depo-1', N'gida', 3729, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'artvin-depo-2', N'gida', 2701, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'artvin-depo-1', N'su', 2105, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'artvin-depo-2', N'su', 1525, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'artvin-depo-1', N'saglik', 1102, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'artvin-depo-2', N'saglik', 798, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'artvin-depo-1', N'battaniye', 3167, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'artvin-depo-2', N'battaniye', 2293, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'artvin-depo-1', N'jenerator', 29, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'artvin-depo-2', N'jenerator', 21, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'aydin-depo-1', N'aydin', N'Aydın Merkez Lojistik Deposu', 115, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'aydin-depo-2', N'aydin', N'Aydın Bölge Afet İstasyonu', 113, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aydin-depo-1', N'cadir', 1781, 3277);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aydin-depo-2', N'cadir', 1289, 2373);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aydin-depo-1', N'gida', 8149, 17516);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aydin-depo-2', N'gida', 5901, 12684);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aydin-depo-1', N'su', 6148, 10208);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aydin-depo-2', N'su', 4452, 7392);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aydin-depo-1', N'saglik', 3080, 4756);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aydin-depo-2', N'saglik', 2230, 3444);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aydin-depo-1', N'battaniye', 8097, 13862);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aydin-depo-2', N'battaniye', 5863, 10038);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aydin-depo-1', N'jenerator', 75, 160);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aydin-depo-2', N'jenerator', 55, 115);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'balikesir-depo-1', N'balikesir', N'Balıkesir Merkez Lojistik Deposu', 80, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'balikesir-depo-2', N'balikesir', N'Balıkesir Bölge Afet İstasyonu', 121, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'balikesir-depo-1', N'cadir', 3509, 3509);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'balikesir-depo-2', N'cadir', 2541, 2541);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'balikesir-depo-1', N'gida', 17719, 18734);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'balikesir-depo-2', N'gida', 12831, 13566);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'balikesir-depo-1', N'su', 10254, 10904);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'balikesir-depo-2', N'su', 7426, 7896);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'balikesir-depo-1', N'saglik', 5075, 5075);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'balikesir-depo-2', N'saglik', 3675, 3675);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'balikesir-depo-1', N'battaniye', 12731, 14848);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'balikesir-depo-2', N'battaniye', 9219, 10752);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'balikesir-depo-1', N'jenerator', 151, 171);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'balikesir-depo-2', N'jenerator', 109, 124);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bilecik-depo-1', N'bilecik', N'Bilecik Merkez Lojistik Deposu', 34, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bilecik-depo-2', N'bilecik', N'Bilecik Bölge Afet İstasyonu', 103, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bilecik-depo-1', N'cadir', 1056, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bilecik-depo-2', N'cadir', 764, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bilecik-depo-1', N'gida', 4623, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bilecik-depo-2', N'gida', 3347, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bilecik-depo-1', N'su', 3057, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bilecik-depo-2', N'su', 2213, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bilecik-depo-1', N'saglik', 1288, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bilecik-depo-2', N'saglik', 932, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bilecik-depo-1', N'battaniye', 3637, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bilecik-depo-2', N'battaniye', 2633, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bilecik-depo-1', N'jenerator', 52, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bilecik-depo-2', N'jenerator', 38, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bingol-depo-1', N'bingol', N'Bingöl Merkez Lojistik Deposu', 80, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bingol-depo-2', N'bingol', N'Bingöl Bölge Afet İstasyonu', 119, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bingol-depo-1', N'cadir', 296, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bingol-depo-2', N'cadir', 214, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bingol-depo-1', N'gida', 1810, 6322);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bingol-depo-2', N'gida', 1310, 4578);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bingol-depo-1', N'su', 1404, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bingol-depo-2', N'su', 1016, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bingol-depo-1', N'saglik', 418, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bingol-depo-2', N'saglik', 302, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bingol-depo-1', N'battaniye', 1618, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bingol-depo-2', N'battaniye', 1172, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bingol-depo-1', N'jenerator', 17, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bingol-depo-2', N'jenerator', 13, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bitlis-depo-1', N'bitlis', N'Bitlis Merkez Lojistik Deposu', 64, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bitlis-depo-2', N'bitlis', N'Bitlis Bölge Afet İstasyonu', 114, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bitlis-depo-1', N'cadir', 911, 1421);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bitlis-depo-2', N'cadir', 659, 1029);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bitlis-depo-1', N'gida', 4541, 7482);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bitlis-depo-2', N'gida', 3289, 5418);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bitlis-depo-1', N'su', 3028, 4350);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bitlis-depo-2', N'su', 2192, 3150);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bitlis-depo-1', N'saglik', 1195, 2030);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bitlis-depo-2', N'saglik', 865, 1470);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bitlis-depo-1', N'battaniye', 3985, 5916);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bitlis-depo-2', N'battaniye', 2885, 4284);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bitlis-depo-1', N'jenerator', 35, 70);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bitlis-depo-2', N'jenerator', 25, 50);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bolu-depo-1', N'bolu', N'Bolu Merkez Lojistik Deposu', 100, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bolu-depo-2', N'bolu', N'Bolu Bölge Afet İstasyonu', 82, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bolu-depo-1', N'cadir', 1125, 1305);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bolu-depo-2', N'cadir', 815, 945);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bolu-depo-1', N'gida', 6055, 7018);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bolu-depo-2', N'gida', 4385, 5082);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bolu-depo-1', N'su', 3793, 4060);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bolu-depo-2', N'su', 2747, 2940);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bolu-depo-1', N'saglik', 1885, 1885);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bolu-depo-2', N'saglik', 1365, 1365);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bolu-depo-1', N'battaniye', 4930, 5568);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bolu-depo-2', N'battaniye', 3570, 4032);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bolu-depo-1', N'jenerator', 58, 64);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bolu-depo-2', N'jenerator', 42, 46);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'burdur-depo-1', N'burdur', N'Burdur Merkez Lojistik Deposu', 62, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'burdur-depo-2', N'burdur', N'Burdur Bölge Afet İstasyonu', 68, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'burdur-depo-1', N'cadir', 1085, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'burdur-depo-2', N'cadir', 785, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'burdur-depo-1', N'gida', 5353, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'burdur-depo-2', N'gida', 3877, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'burdur-depo-1', N'su', 3294, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'burdur-depo-2', N'su', 2386, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'burdur-depo-1', N'saglik', 1206, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'burdur-depo-2', N'saglik', 874, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'burdur-depo-1', N'battaniye', 4275, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'burdur-depo-2', N'battaniye', 3095, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'burdur-depo-1', N'jenerator', 52, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'burdur-depo-2', N'jenerator', 38, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bursa-depo-1', N'bursa', N'Bursa Merkez Lojistik Deposu', 99, 0.46, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bursa-depo-2', N'bursa', N'Bursa Bölge Afet İstasyonu', 58, 0.32, 5.2, 2.8);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bursa-depo-3', N'bursa', N'Bursa Acil Müdahale Hangarı', 78, 0.22, 0.5, -5.4);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-1', N'cadir', 4899, 5451);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-2', N'cadir', 3408, 3792);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-3', N'cadir', 2343, 2607);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-1', N'gida', 23354, 29072);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-2', N'gida', 16246, 20224);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-3', N'gida', 11170, 13904);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-1', N'su', 16229, 16974);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-2', N'su', 11290, 11808);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-3', N'su', 7761, 8118);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-1', N'saglik', 6491, 7866);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-2', N'saglik', 4515, 5472);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-3', N'saglik', 3104, 3762);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-1', N'battaniye', 18437, 23000);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-2', N'battaniye', 12826, 16000);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-3', N'battaniye', 8817, 11000);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-1', N'jenerator', 230, 267);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-2', N'jenerator', 160, 186);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bursa-depo-3', N'jenerator', 110, 127);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'canakkale-depo-1', N'canakkale', N'Çanakkale Merkez Lojistik Deposu', 109, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'canakkale-depo-2', N'canakkale', N'Çanakkale Bölge Afet İstasyonu', 41, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'canakkale-depo-1', N'cadir', 893, 1972);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'canakkale-depo-2', N'cadir', 647, 1428);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'canakkale-depo-1', N'gida', 4808, 10498);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'canakkale-depo-2', N'gida', 3482, 7602);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'canakkale-depo-1', N'su', 3236, 6148);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'canakkale-depo-2', N'su', 2344, 4452);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'canakkale-depo-1', N'saglik', 1763, 2842);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'canakkale-depo-2', N'saglik', 1277, 2058);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'canakkale-depo-1', N'battaniye', 4889, 8294);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'canakkale-depo-2', N'battaniye', 3541, 6006);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'canakkale-depo-1', N'jenerator', 52, 96);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'canakkale-depo-2', N'jenerator', 38, 69);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'cankiri-depo-1', N'cankiri', N'Çankırı Merkez Lojistik Deposu', 110, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'cankiri-depo-2', N'cankiri', N'Çankırı Bölge Afet İstasyonu', 66, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'cankiri-depo-1', N'cadir', 1143, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'cankiri-depo-2', N'cadir', 827, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'cankiri-depo-1', N'gida', 5168, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'cankiri-depo-2', N'gida', 3742, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'cankiri-depo-1', N'su', 3486, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'cankiri-depo-2', N'su', 2524, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'cankiri-depo-1', N'saglik', 1380, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'cankiri-depo-2', N'saglik', 1000, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'cankiri-depo-1', N'battaniye', 4646, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'cankiri-depo-2', N'battaniye', 3364, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'cankiri-depo-1', N'jenerator', 46, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'cankiri-depo-2', N'jenerator', 34, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'corum-depo-1', N'corum', N'Çorum Merkez Lojistik Deposu', 28, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'corum-depo-2', N'corum', N'Çorum Bölge Afet İstasyonu', 114, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'corum-depo-1', N'cadir', 1804, 1827);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'corum-depo-2', N'cadir', 1306, 1323);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'corum-depo-1', N'gida', 8335, 9744);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'corum-depo-2', N'gida', 6035, 7056);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'corum-depo-1', N'su', 4536, 5684);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'corum-depo-2', N'su', 3284, 4116);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'corum-depo-1', N'saglik', 2349, 2639);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'corum-depo-2', N'saglik', 1701, 1911);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'corum-depo-1', N'battaniye', 6821, 7714);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'corum-depo-2', N'battaniye', 4939, 5586);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'corum-depo-1', N'jenerator', 81, 90);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'corum-depo-2', N'jenerator', 59, 65);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'denizli-depo-1', N'denizli', N'Denizli Merkez Lojistik Deposu', 29, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'denizli-depo-2', N'denizli', N'Denizli Bölge Afet İstasyonu', 78, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'denizli-depo-1', N'cadir', 1114, 3074);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'denizli-depo-2', N'cadir', 806, 2226);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'denizli-depo-1', N'gida', 6490, 16356);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'denizli-depo-2', N'gida', 4700, 11844);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'denizli-depo-1', N'su', 4565, 9512);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'denizli-depo-2', N'su', 3305, 6888);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'denizli-depo-1', N'saglik', 1682, 4408);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'denizli-depo-2', N'saglik', 1218, 3192);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'denizli-depo-1', N'battaniye', 6566, 12934);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'denizli-depo-2', N'battaniye', 4754, 9366);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'denizli-depo-1', N'jenerator', 64, 151);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'denizli-depo-2', N'jenerator', 46, 109);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'diyarbakir-depo-1', N'diyarbakir', N'Diyarbakır Merkez Lojistik Deposu', 62, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'diyarbakir-depo-2', N'diyarbakir', N'Diyarbakır Bölge Afet İstasyonu', 87, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'diyarbakir-depo-1', N'cadir', 4019, 4582);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'diyarbakir-depo-2', N'cadir', 2911, 3318);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'diyarbakir-depo-1', N'gida', 24290, 24418);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'diyarbakir-depo-2', N'gida', 17590, 17682);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'diyarbakir-depo-1', N'su', 14187, 14210);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'diyarbakir-depo-2', N'su', 10273, 10290);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'diyarbakir-depo-1', N'saglik', 5597, 6612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'diyarbakir-depo-2', N'saglik', 4053, 4788);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'diyarbakir-depo-1', N'battaniye', 19314, 19314);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'diyarbakir-depo-2', N'battaniye', 13986, 13986);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'diyarbakir-depo-1', N'jenerator', 215, 223);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'diyarbakir-depo-2', N'jenerator', 155, 162);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'edirne-depo-1', N'edirne', N'Edirne Merkez Lojistik Deposu', 85, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'edirne-depo-2', N'edirne', N'Edirne Bölge Afet İstasyonu', 52, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'edirne-depo-1', N'cadir', 1502, 1566);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'edirne-depo-2', N'cadir', 1088, 1134);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'edirne-depo-1', N'gida', 8410, 8410);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'edirne-depo-2', N'gida', 6090, 6090);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'edirne-depo-1', N'su', 4304, 4930);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'edirne-depo-2', N'su', 3116, 3570);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'edirne-depo-1', N'saglik', 2059, 2291);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'edirne-depo-2', N'saglik', 1491, 1659);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'edirne-depo-1', N'battaniye', 6496, 6670);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'edirne-depo-2', N'battaniye', 4704, 4830);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'edirne-depo-1', N'jenerator', 81, 78);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'edirne-depo-2', N'jenerator', 59, 57);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'elazig-depo-1', N'elazig', N'Elazığ Merkez Lojistik Deposu', 96, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'elazig-depo-2', N'elazig', N'Elazığ Bölge Afet İstasyonu', 44, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'elazig-depo-1', N'cadir', 1137, 2059);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'elazig-depo-2', N'cadir', 823, 1491);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'elazig-depo-1', N'gida', 6566, 10904);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'elazig-depo-2', N'gida', 4754, 7896);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'elazig-depo-1', N'su', 3480, 6380);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'elazig-depo-2', N'su', 2520, 4620);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'elazig-depo-1', N'saglik', 1873, 2958);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'elazig-depo-2', N'saglik', 1357, 2142);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'elazig-depo-1', N'battaniye', 4043, 8642);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'elazig-depo-2', N'battaniye', 2927, 6258);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'elazig-depo-1', N'jenerator', 58, 99);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'elazig-depo-2', N'jenerator', 42, 71);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'erzincan-depo-1', N'erzincan', N'Erzincan Merkez Lojistik Deposu', 55, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'erzincan-depo-2', N'erzincan', N'Erzincan Bölge Afet İstasyonu', 38, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzincan-depo-1', N'cadir', 847, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzincan-depo-2', N'cadir', 613, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzincan-depo-1', N'gida', 3886, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzincan-depo-2', N'gida', 2814, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzincan-depo-1', N'su', 2221, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzincan-depo-2', N'su', 1609, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzincan-depo-1', N'saglik', 1166, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzincan-depo-2', N'saglik', 844, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzincan-depo-1', N'battaniye', 3503, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzincan-depo-2', N'battaniye', 2537, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzincan-depo-1', N'jenerator', 41, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzincan-depo-2', N'jenerator', 29, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'erzurum-depo-1', N'erzurum', N'Erzurum Merkez Lojistik Deposu', 97, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'erzurum-depo-2', N'erzurum', N'Erzurum Bölge Afet İstasyonu', 51, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzurum-depo-1', N'cadir', 2071, 2349);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzurum-depo-2', N'cadir', 1499, 1701);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzurum-depo-1', N'gida', 10869, 12586);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzurum-depo-2', N'gida', 7871, 9114);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzurum-depo-1', N'su', 7093, 7308);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzurum-depo-2', N'su', 5137, 5292);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzurum-depo-1', N'saglik', 3294, 3393);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzurum-depo-2', N'saglik', 2386, 2457);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzurum-depo-1', N'battaniye', 7766, 9918);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzurum-depo-2', N'battaniye', 5624, 7182);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzurum-depo-1', N'jenerator', 110, 116);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'erzurum-depo-2', N'jenerator', 80, 84);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'eskisehir-depo-1', N'eskisehir', N'Eskişehir Merkez Lojistik Deposu', 122, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'eskisehir-depo-2', N'eskisehir', N'Eskişehir Bölge Afet İstasyonu', 115, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'eskisehir-depo-1', N'cadir', 2784, 2784);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'eskisehir-depo-2', N'cadir', 2016, 2016);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'eskisehir-depo-1', N'gida', 14036, 14848);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'eskisehir-depo-2', N'gida', 10164, 10752);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'eskisehir-depo-1', N'su', 8642, 8642);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'eskisehir-depo-2', N'su', 6258, 6258);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'eskisehir-depo-1', N'saglik', 3816, 4002);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'eskisehir-depo-2', N'saglik', 2764, 2898);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'eskisehir-depo-1', N'battaniye', 10852, 11716);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'eskisehir-depo-2', N'battaniye', 7858, 8484);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'eskisehir-depo-1', N'jenerator', 133, 136);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'eskisehir-depo-2', N'jenerator', 97, 99);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'gaziantep-depo-1', N'gaziantep', N'Gaziantep Merkez Lojistik Deposu', 31, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'gaziantep-depo-2', N'gaziantep', N'Gaziantep Bölge Afet İstasyonu', 92, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gaziantep-depo-1', N'cadir', 5162, 5220);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gaziantep-depo-2', N'cadir', 3738, 3780);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gaziantep-depo-1', N'gida', 26755, 27782);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gaziantep-depo-2', N'gida', 19375, 20118);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gaziantep-depo-1', N'su', 14993, 16240);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gaziantep-depo-2', N'su', 10857, 11760);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gaziantep-depo-1', N'saglik', 6641, 7540);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gaziantep-depo-2', N'saglik', 4809, 5460);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gaziantep-depo-1', N'battaniye', 19007, 22040);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gaziantep-depo-2', N'battaniye', 13763, 15960);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gaziantep-depo-1', N'jenerator', 249, 255);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gaziantep-depo-2', N'jenerator', 181, 185);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'giresun-depo-1', N'giresun', N'Giresun Merkez Lojistik Deposu', 84, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'giresun-depo-2', N'giresun', N'Giresun Bölge Afet İstasyonu', 42, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'giresun-depo-1', N'cadir', 1392, 1653);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'giresun-depo-2', N'cadir', 1008, 1197);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'giresun-depo-1', N'gida', 8062, 8874);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'giresun-depo-2', N'gida', 5838, 6426);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'giresun-depo-1', N'su', 4211, 5162);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'giresun-depo-2', N'su', 3049, 3738);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'giresun-depo-1', N'saglik', 2279, 2407);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'giresun-depo-2', N'saglik', 1651, 1743);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'giresun-depo-1', N'battaniye', 6531, 7018);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'giresun-depo-2', N'battaniye', 4729, 5082);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'giresun-depo-1', N'jenerator', 64, 81);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'giresun-depo-2', N'jenerator', 46, 59);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'gumushane-depo-1', N'gumushane', N'Gümüşhane Merkez Lojistik Deposu', 72, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'gumushane-depo-2', N'gumushane', N'Gümüşhane Bölge Afet İstasyonu', 51, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gumushane-depo-1', N'cadir', 713, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gumushane-depo-2', N'cadir', 517, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gumushane-depo-1', N'gida', 4025, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gumushane-depo-2', N'gida', 2915, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gumushane-depo-1', N'su', 1798, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gumushane-depo-2', N'su', 1302, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gumushane-depo-1', N'saglik', 824, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gumushane-depo-2', N'saglik', 596, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gumushane-depo-1', N'battaniye', 2720, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gumushane-depo-2', N'battaniye', 1970, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gumushane-depo-1', N'jenerator', 35, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'gumushane-depo-2', N'jenerator', 25, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'hakkari-depo-1', N'hakkari', N'Hakkâri Merkez Lojistik Deposu', 79, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'hakkari-depo-2', N'hakkari', N'Hakkâri Bölge Afet İstasyonu', 44, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hakkari-depo-1', N'cadir', 278, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hakkari-depo-2', N'cadir', 202, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hakkari-depo-1', N'gida', 1630, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hakkari-depo-2', N'gida', 1180, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hakkari-depo-1', N'su', 1491, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hakkari-depo-2', N'su', 1079, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hakkari-depo-1', N'saglik', 481, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hakkari-depo-2', N'saglik', 349, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hakkari-depo-1', N'battaniye', 1931, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hakkari-depo-2', N'battaniye', 1399, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hakkari-depo-1', N'jenerator', 23, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hakkari-depo-2', N'jenerator', 17, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'hatay-depo-1', N'hatay', N'Hatay Merkez Lojistik Deposu', 83, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'hatay-depo-2', N'hatay', N'Hatay Bölge Afet İstasyonu', 62, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hatay-depo-1', N'cadir', 899, 4060);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hatay-depo-2', N'cadir', 651, 2940);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hatay-depo-1', N'gida', 5510, 21750);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hatay-depo-2', N'gida', 3990, 15750);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hatay-depo-1', N'su', 3091, 12702);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hatay-depo-2', N'su', 2239, 9198);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hatay-depo-1', N'saglik', 2036, 5887);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hatay-depo-2', N'saglik', 1474, 4263);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hatay-depo-1', N'battaniye', 3115, 17226);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hatay-depo-2', N'battaniye', 2255, 12474);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hatay-depo-1', N'jenerator', 41, 200);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'hatay-depo-2', N'jenerator', 29, 145);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'isparta-depo-1', N'isparta', N'Isparta Merkez Lojistik Deposu', 62, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'isparta-depo-2', N'isparta', N'Isparta Bölge Afet İstasyonu', 108, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'isparta-depo-1', N'cadir', 1404, 1653);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'isparta-depo-2', N'cadir', 1016, 1197);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'isparta-depo-1', N'gida', 7285, 8758);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'isparta-depo-2', N'gida', 5275, 6342);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'isparta-depo-1', N'su', 4768, 5104);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'isparta-depo-2', N'su', 3452, 3696);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'isparta-depo-1', N'saglik', 1995, 2378);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'isparta-depo-2', N'saglik', 1445, 1722);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'isparta-depo-1', N'battaniye', 5098, 6902);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'isparta-depo-2', N'battaniye', 3692, 4998);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'isparta-depo-1', N'jenerator', 75, 81);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'isparta-depo-2', N'jenerator', 55, 59);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'mersin-depo-1', N'mersin', N'Mersin Merkez Lojistik Deposu', 95, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'mersin-depo-2', N'mersin', N'Mersin Bölge Afet İstasyonu', 63, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mersin-depo-1', N'cadir', 3828, 4756);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mersin-depo-2', N'cadir', 2772, 3444);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mersin-depo-1', N'gida', 17649, 25346);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mersin-depo-2', N'gida', 12781, 18354);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mersin-depo-1', N'su', 10463, 14790);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mersin-depo-2', N'su', 7577, 10710);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mersin-depo-1', N'saglik', 5591, 6873);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mersin-depo-2', N'saglik', 4049, 4977);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mersin-depo-1', N'battaniye', 17087, 20068);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mersin-depo-2', N'battaniye', 12373, 14532);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mersin-depo-1', N'jenerator', 209, 232);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mersin-depo-2', N'jenerator', 151, 168);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'istanbul-depo-1', N'istanbul', N'İstanbul Merkez Lojistik Deposu', 42, 0.46, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'istanbul-depo-2', N'istanbul', N'İstanbul Bölge Afet İstasyonu', 29, 0.32, 5.2, 2.8);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'istanbul-depo-3', N'istanbul', N'İstanbul Acil Müdahale Hangarı', 36, 0.22, 0.5, -5.4);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-1', N'cadir', 13874, 16951);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-2', N'cadir', 9651, 11792);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-3', N'cadir', 6635, 8107);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-1', N'gida', 67896, 90344);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-2', N'gida', 47232, 62848);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-3', N'gida', 32472, 43208);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-1', N'su', 50375, 52716);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-2', N'su', 35043, 36672);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-3', N'su', 24092, 25212);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-1', N'saglik', 19205, 24472);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-2', N'saglik', 13360, 17024);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-3', N'saglik', 9185, 11704);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-1', N'battaniye', 60301, 71530);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-2', N'battaniye', 41949, 49760);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-3', N'battaniye', 28840, 34210);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-1', N'jenerator', 662, 828);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-2', N'jenerator', 461, 576);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'istanbul-depo-3', N'jenerator', 317, 396);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'izmir-depo-1', N'izmir', N'İzmir Merkez Lojistik Deposu', 86, 0.46, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'izmir-depo-2', N'izmir', N'İzmir Bölge Afet İstasyonu', 60, 0.32, 5.2, 2.8);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'izmir-depo-3', N'izmir', N'İzmir Acil Müdahale Hangarı', 71, 0.22, 0.5, -5.4);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-1', N'cadir', 6288, 6877);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-2', N'cadir', 4374, 4784);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-3', N'cadir', 3008, 3289);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-1', N'gida', 32241, 36662);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-2', N'gida', 22429, 25504);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-3', N'gida', 15420, 17534);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-1', N'su', 18014, 21390);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-2', N'su', 12531, 14880);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-3', N'su', 8615, 10230);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-1', N'saglik', 8938, 9936);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-2', N'saglik', 6218, 6912);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-3', N'saglik', 4274, 4752);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-1', N'battaniye', 26565, 29026);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-2', N'battaniye', 18480, 20192);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-3', N'battaniye', 12705, 13882);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-1', N'jenerator', 317, 336);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-2', N'jenerator', 221, 234);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'izmir-depo-3', N'jenerator', 152, 160);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kars-depo-1', N'kars', N'Kars Merkez Lojistik Deposu', 101, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kars-depo-2', N'kars', N'Kars Bölge Afet İstasyonu', 72, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kars-depo-1', N'cadir', 655, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kars-depo-2', N'cadir', 475, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kars-depo-1', N'gida', 3358, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kars-depo-2', N'gida', 2432, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kars-depo-1', N'su', 2042, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kars-depo-2', N'su', 1478, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kars-depo-1', N'saglik', 899, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kars-depo-2', N'saglik', 651, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kars-depo-1', N'battaniye', 2999, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kars-depo-2', N'battaniye', 2171, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kars-depo-1', N'jenerator', 35, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kars-depo-2', N'jenerator', 25, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kastamonu-depo-1', N'kastamonu', N'Kastamonu Merkez Lojistik Deposu', 39, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kastamonu-depo-2', N'kastamonu', N'Kastamonu Bölge Afet İstasyonu', 119, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kastamonu-depo-1', N'cadir', 1195, 1450);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kastamonu-depo-2', N'cadir', 865, 1050);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kastamonu-depo-1', N'gida', 5951, 7772);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kastamonu-depo-2', N'gida', 4309, 5628);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kastamonu-depo-1', N'su', 3567, 4524);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kastamonu-depo-2', N'su', 2583, 3276);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kastamonu-depo-1', N'saglik', 1833, 2117);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kastamonu-depo-2', N'saglik', 1327, 1533);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kastamonu-depo-1', N'battaniye', 4640, 6148);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kastamonu-depo-2', N'battaniye', 3360, 4452);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kastamonu-depo-1', N'jenerator', 58, 73);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kastamonu-depo-2', N'jenerator', 42, 52);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kayseri-depo-1', N'kayseri', N'Kayseri Merkez Lojistik Deposu', 93, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kayseri-depo-2', N'kayseri', N'Kayseri Bölge Afet İstasyonu', 32, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kayseri-depo-1', N'cadir', 3306, 3857);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kayseri-depo-2', N'cadir', 2394, 2793);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kayseri-depo-1', N'gida', 16605, 20532);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kayseri-depo-2', N'gida', 12025, 14868);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kayseri-depo-1', N'su', 10046, 12006);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kayseri-depo-2', N'su', 7274, 8694);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kayseri-depo-1', N'saglik', 4512, 5568);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kayseri-depo-2', N'saglik', 3268, 4032);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kayseri-depo-1', N'battaniye', 14477, 16240);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kayseri-depo-2', N'battaniye', 10483, 11760);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kayseri-depo-1', N'jenerator', 157, 189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kayseri-depo-2', N'jenerator', 113, 136);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kirklareli-depo-1', N'kirklareli', N'Kırklareli Merkez Lojistik Deposu', 29, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kirklareli-depo-2', N'kirklareli', N'Kırklareli Bölge Afet İstasyonu', 65, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirklareli-depo-1', N'cadir', 1259, 1450);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirklareli-depo-2', N'cadir', 911, 1050);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirklareli-depo-1', N'gida', 7772, 7772);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirklareli-depo-2', N'gida', 5628, 5628);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirklareli-depo-1', N'su', 3747, 4524);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirklareli-depo-2', N'su', 2713, 3276);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirklareli-depo-1', N'saglik', 2105, 2117);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirklareli-depo-2', N'saglik', 1525, 1533);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirklareli-depo-1', N'battaniye', 5812, 6148);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirklareli-depo-2', N'battaniye', 4208, 4452);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirklareli-depo-1', N'jenerator', 64, 73);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirklareli-depo-2', N'jenerator', 46, 52);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kirsehir-depo-1', N'kirsehir', N'Kırşehir Merkez Lojistik Deposu', 117, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kirsehir-depo-2', N'kirsehir', N'Kırşehir Bölge Afet İstasyonu', 41, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirsehir-depo-1', N'cadir', 1172, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirsehir-depo-2', N'cadir', 848, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirsehir-depo-1', N'gida', 5295, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirsehir-depo-2', N'gida', 3835, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirsehir-depo-1', N'su', 3347, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirsehir-depo-2', N'su', 2423, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirsehir-depo-1', N'saglik', 1438, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirsehir-depo-2', N'saglik', 1042, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirsehir-depo-1', N'battaniye', 4611, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirsehir-depo-2', N'battaniye', 3339, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirsehir-depo-1', N'jenerator', 52, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirsehir-depo-2', N'jenerator', 38, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kocaeli-depo-1', N'kocaeli', N'Kocaeli Merkez Lojistik Deposu', 116, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kocaeli-depo-2', N'kocaeli', N'Kocaeli Bölge Afet İstasyonu', 72, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kocaeli-depo-1', N'cadir', 4280, 5104);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kocaeli-depo-2', N'cadir', 3100, 3696);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kocaeli-depo-1', N'gida', 23536, 27260);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kocaeli-depo-2', N'gida', 17044, 19740);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kocaeli-depo-1', N'su', 15451, 15892);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kocaeli-depo-2', N'su', 11189, 11508);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kocaeli-depo-1', N'saglik', 5725, 7395);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kocaeli-depo-2', N'saglik', 4145, 5355);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kocaeli-depo-1', N'battaniye', 19308, 21576);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kocaeli-depo-2', N'battaniye', 13982, 15624);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kocaeli-depo-1', N'jenerator', 203, 249);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kocaeli-depo-2', N'jenerator', 147, 181);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'konya-depo-1', N'konya', N'Konya Merkez Lojistik Deposu', 89, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'konya-depo-2', N'konya', N'Konya Bölge Afet İstasyonu', 92, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'konya-depo-1', N'cadir', 5046, 5423);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'konya-depo-2', N'cadir', 3654, 3927);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'konya-depo-1', N'gida', 22695, 28884);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'konya-depo-2', N'gida', 16435, 20916);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'konya-depo-1', N'su', 16692, 16878);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'konya-depo-2', N'su', 12088, 12222);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'konya-depo-1', N'saglik', 6815, 7830);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'konya-depo-2', N'saglik', 4935, 5670);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'konya-depo-1', N'battaniye', 19279, 22852);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'konya-depo-2', N'battaniye', 13961, 16548);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'konya-depo-1', N'jenerator', 249, 264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'konya-depo-2', N'jenerator', 181, 191);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kutahya-depo-1', N'kutahya', N'Kütahya Merkez Lojistik Deposu', 43, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kutahya-depo-2', N'kutahya', N'Kütahya Bölge Afet İstasyonu', 67, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kutahya-depo-1', N'cadir', 1566, 1972);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kutahya-depo-2', N'cadir', 1134, 1428);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kutahya-depo-1', N'gida', 8062, 10440);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kutahya-depo-2', N'gida', 5838, 7560);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kutahya-depo-1', N'su', 4373, 6090);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kutahya-depo-2', N'su', 3167, 4410);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kutahya-depo-1', N'saglik', 2013, 2842);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kutahya-depo-2', N'saglik', 1457, 2058);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kutahya-depo-1', N'battaniye', 6316, 8294);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kutahya-depo-2', N'battaniye', 4574, 6006);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kutahya-depo-1', N'jenerator', 75, 96);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kutahya-depo-2', N'jenerator', 55, 69);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'malatya-depo-1', N'malatya', N'Malatya Merkez Lojistik Deposu', 74, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'malatya-depo-2', N'malatya', N'Malatya Bölge Afet İstasyonu', 36, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'malatya-depo-1', N'cadir', 1438, 2407);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'malatya-depo-2', N'cadir', 1042, 1743);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'malatya-depo-1', N'gida', 8926, 12818);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'malatya-depo-2', N'gida', 6464, 9282);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'malatya-depo-1', N'su', 4884, 7482);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'malatya-depo-2', N'su', 3536, 5418);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'malatya-depo-1', N'saglik', 2436, 3451);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'malatya-depo-2', N'saglik', 1764, 2499);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'malatya-depo-1', N'battaniye', 7134, 10150);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'malatya-depo-2', N'battaniye', 5166, 7350);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'malatya-depo-1', N'jenerator', 64, 116);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'malatya-depo-2', N'jenerator', 46, 84);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'manisa-depo-1', N'manisa', N'Manisa Merkez Lojistik Deposu', 43, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'manisa-depo-2', N'manisa', N'Manisa Bölge Afet İstasyonu', 71, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'manisa-depo-1', N'cadir', 3695, 3886);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'manisa-depo-2', N'cadir', 2675, 2814);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'manisa-depo-1', N'gida', 20706, 20706);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'manisa-depo-2', N'gida', 14994, 14994);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'manisa-depo-1', N'su', 10898, 12064);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'manisa-depo-2', N'su', 7892, 8736);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'manisa-depo-1', N'saglik', 5139, 5626);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'manisa-depo-2', N'saglik', 3721, 4074);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'manisa-depo-1', N'battaniye', 14686, 16414);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'manisa-depo-2', N'battaniye', 10634, 11886);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'manisa-depo-1', N'jenerator', 191, 191);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'manisa-depo-2', N'jenerator', 139, 139);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kahramanmaras-depo-1', N'kahramanmaras', N'Kahramanmaraş Merkez Lojistik Deposu', 82, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kahramanmaras-depo-2', N'kahramanmaras', N'Kahramanmaraş Bölge Afet İstasyonu', 49, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kahramanmaras-depo-1', N'cadir', 679, 3248);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kahramanmaras-depo-2', N'cadir', 491, 2352);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kahramanmaras-depo-1', N'gida', 5887, 17284);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kahramanmaras-depo-2', N'gida', 4263, 12516);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kahramanmaras-depo-1', N'su', 2007, 10092);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kahramanmaras-depo-2', N'su', 1453, 7308);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kahramanmaras-depo-1', N'saglik', 1781, 4669);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kahramanmaras-depo-2', N'saglik', 1289, 3381);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kahramanmaras-depo-1', N'battaniye', 3190, 13688);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kahramanmaras-depo-2', N'battaniye', 2310, 9912);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kahramanmaras-depo-1', N'jenerator', 52, 160);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kahramanmaras-depo-2', N'jenerator', 38, 115);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'mardin-depo-1', N'mardin', N'Mardin Merkez Lojistik Deposu', 63, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'mardin-depo-2', N'mardin', N'Mardin Bölge Afet İstasyonu', 34, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mardin-depo-1', N'cadir', 2494, 2726);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mardin-depo-2', N'cadir', 1806, 1974);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mardin-depo-1', N'gida', 12841, 14558);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mardin-depo-2', N'gida', 9299, 10542);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mardin-depo-1', N'su', 7505, 8468);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mardin-depo-2', N'su', 5435, 6132);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mardin-depo-1', N'saglik', 3857, 3944);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mardin-depo-2', N'saglik', 2793, 2856);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mardin-depo-1', N'battaniye', 10921, 11542);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mardin-depo-2', N'battaniye', 7909, 8358);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mardin-depo-1', N'jenerator', 122, 133);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mardin-depo-2', N'jenerator', 88, 97);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'mugla-depo-1', N'mugla', N'Muğla Merkez Lojistik Deposu', 85, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'mugla-depo-2', N'mugla', N'Muğla Bölge Afet İstasyonu', 115, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mugla-depo-1', N'cadir', 2598, 3132);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mugla-depo-2', N'cadir', 1882, 2268);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mugla-depo-1', N'gida', 15498, 16762);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mugla-depo-2', N'gida', 11222, 12138);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mugla-depo-1', N'su', 8845, 9802);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mugla-depo-2', N'su', 6405, 7098);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mugla-depo-1', N'saglik', 3869, 4524);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mugla-depo-2', N'saglik', 2801, 3276);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mugla-depo-1', N'battaniye', 10568, 13282);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mugla-depo-2', N'battaniye', 7652, 9618);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mugla-depo-1', N'jenerator', 139, 154);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mugla-depo-2', N'jenerator', 101, 111);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'mus-depo-1', N'mus', N'Muş Merkez Lojistik Deposu', 70, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'mus-depo-2', N'mus', N'Muş Bölge Afet İstasyonu', 46, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mus-depo-1', N'cadir', 539, 1479);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mus-depo-2', N'cadir', 391, 1071);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mus-depo-1', N'gida', 2482, 7946);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mus-depo-2', N'gida', 1798, 5754);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mus-depo-1', N'su', 1647, 4640);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mus-depo-2', N'su', 1193, 3360);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mus-depo-1', N'saglik', 800, 2146);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mus-depo-2', N'saglik', 580, 1554);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mus-depo-1', N'battaniye', 1386, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mus-depo-2', N'battaniye', 1004, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mus-depo-1', N'jenerator', 23, 73);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'mus-depo-2', N'jenerator', 17, 52);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'nevsehir-depo-1', N'nevsehir', N'Nevşehir Merkez Lojistik Deposu', 61, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'nevsehir-depo-2', N'nevsehir', N'Nevşehir Bölge Afet İstasyonu', 117, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nevsehir-depo-1', N'cadir', 1056, 1305);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nevsehir-depo-2', N'cadir', 764, 945);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nevsehir-depo-1', N'gida', 5730, 6902);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nevsehir-depo-2', N'gida', 4150, 4998);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nevsehir-depo-1', N'su', 3277, 4002);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nevsehir-depo-2', N'su', 2373, 2898);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nevsehir-depo-1', N'saglik', 1740, 1856);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nevsehir-depo-2', N'saglik', 1260, 1344);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nevsehir-depo-1', N'battaniye', 4878, 5452);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nevsehir-depo-2', N'battaniye', 3532, 3948);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nevsehir-depo-1', N'jenerator', 58, 64);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nevsehir-depo-2', N'jenerator', 42, 46);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'nigde-depo-1', N'nigde', N'Niğde Merkez Lojistik Deposu', 60, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'nigde-depo-2', N'nigde', N'Niğde Bölge Afet İstasyonu', 110, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nigde-depo-1', N'cadir', 1276, 1450);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nigde-depo-2', N'cadir', 924, 1050);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nigde-depo-1', N'gida', 7436, 7714);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nigde-depo-2', N'gida', 5384, 5586);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nigde-depo-1', N'su', 3677, 4524);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nigde-depo-2', N'su', 2663, 3276);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nigde-depo-1', N'saglik', 1995, 2088);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nigde-depo-2', N'saglik', 1445, 1512);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nigde-depo-1', N'battaniye', 4744, 6090);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nigde-depo-2', N'battaniye', 3436, 4410);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nigde-depo-1', N'jenerator', 64, 70);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'nigde-depo-2', N'jenerator', 46, 50);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'ordu-depo-1', N'ordu', N'Ordu Merkez Lojistik Deposu', 103, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'ordu-depo-2', N'ordu', N'Ordu Bölge Afet İstasyonu', 73, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ordu-depo-1', N'cadir', 1810, 2436);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ordu-depo-2', N'cadir', 1310, 1764);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ordu-depo-1', N'gida', 11635, 12934);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ordu-depo-2', N'gida', 8425, 9366);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ordu-depo-1', N'su', 6595, 7540);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ordu-depo-2', N'su', 4775, 5460);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ordu-depo-1', N'saglik', 3062, 3509);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ordu-depo-2', N'saglik', 2218, 2541);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ordu-depo-1', N'battaniye', 8259, 10266);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ordu-depo-2', N'battaniye', 5981, 7434);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ordu-depo-1', N'jenerator', 99, 119);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ordu-depo-2', N'jenerator', 71, 86);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'rize-depo-1', N'rize', N'Rize Merkez Lojistik Deposu', 73, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'rize-depo-2', N'rize', N'Rize Bölge Afet İstasyonu', 117, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'rize-depo-1', N'cadir', 1270, 1363);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'rize-depo-2', N'cadir', 920, 987);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'rize-depo-1', N'gida', 6119, 7308);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'rize-depo-2', N'gida', 4431, 5292);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'rize-depo-1', N'su', 4182, 4234);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'rize-depo-2', N'su', 3028, 3066);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'rize-depo-1', N'saglik', 1560, 1972);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'rize-depo-2', N'saglik', 1130, 1428);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'rize-depo-1', N'battaniye', 4843, 5800);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'rize-depo-2', N'battaniye', 3507, 4200);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'rize-depo-1', N'jenerator', 64, 67);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'rize-depo-2', N'jenerator', 46, 48);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'sakarya-depo-1', N'sakarya', N'Sakarya Merkez Lojistik Deposu', 100, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'sakarya-depo-2', N'sakarya', N'Sakarya Bölge Afet İstasyonu', 119, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sakarya-depo-1', N'cadir', 1740, 3190);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sakarya-depo-2', N'cadir', 1260, 2310);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sakarya-depo-1', N'gida', 10347, 16994);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sakarya-depo-2', N'gida', 7493, 12306);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sakarya-depo-1', N'su', 5701, 9918);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sakarya-depo-2', N'su', 4129, 7182);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sakarya-depo-1', N'saglik', 2900, 4611);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sakarya-depo-2', N'saglik', 2100, 3339);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sakarya-depo-1', N'battaniye', 5939, 13456);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sakarya-depo-2', N'battaniye', 4301, 9744);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sakarya-depo-1', N'jenerator', 81, 157);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sakarya-depo-2', N'jenerator', 59, 113);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'samsun-depo-1', N'samsun', N'Samsun Merkez Lojistik Deposu', 91, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'samsun-depo-2', N'samsun', N'Samsun Bölge Afet İstasyonu', 76, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'samsun-depo-1', N'cadir', 3358, 3712);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'samsun-depo-2', N'cadir', 2432, 2688);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'samsun-depo-1', N'gida', 17470, 19836);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'samsun-depo-2', N'gida', 12650, 14364);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'samsun-depo-1', N'su', 10660, 11600);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'samsun-depo-2', N'su', 7720, 8400);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'samsun-depo-1', N'saglik', 5365, 5365);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'samsun-depo-2', N'saglik', 3885, 3885);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'samsun-depo-1', N'battaniye', 15480, 15718);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'samsun-depo-2', N'battaniye', 11210, 11382);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'samsun-depo-1', N'jenerator', 168, 183);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'samsun-depo-2', N'jenerator', 122, 132);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'siirt-depo-1', N'siirt', N'Siirt Merkez Lojistik Deposu', 120, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'siirt-depo-2', N'siirt', N'Siirt Bölge Afet İstasyonu', 44, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'siirt-depo-1', N'cadir', 1253, 1334);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'siirt-depo-2', N'cadir', 907, 966);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'siirt-depo-1', N'gida', 6554, 7076);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'siirt-depo-2', N'gida', 4746, 5124);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'siirt-depo-1', N'su', 3202, 4118);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'siirt-depo-2', N'su', 2318, 2982);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'siirt-depo-1', N'saglik', 1665, 1914);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'siirt-depo-2', N'saglik', 1205, 1386);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'siirt-depo-1', N'battaniye', 4356, 5626);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'siirt-depo-2', N'battaniye', 3154, 4074);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'siirt-depo-1', N'jenerator', 58, 64);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'siirt-depo-2', N'jenerator', 42, 46);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'sinop-depo-1', N'sinop', N'Sinop Merkez Lojistik Deposu', 38, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'sinop-depo-2', N'sinop', N'Sinop Bölge Afet İstasyonu', 94, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sinop-depo-1', N'cadir', 655, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sinop-depo-2', N'cadir', 475, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sinop-depo-1', N'gida', 3202, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sinop-depo-2', N'gida', 2318, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sinop-depo-1', N'su', 1757, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sinop-depo-2', N'su', 1273, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sinop-depo-1', N'saglik', 899, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sinop-depo-2', N'saglik', 651, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sinop-depo-1', N'battaniye', 2453, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sinop-depo-2', N'battaniye', 1777, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sinop-depo-1', N'jenerator', 29, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sinop-depo-2', N'jenerator', 21, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'sivas-depo-1', N'sivas', N'Sivas Merkez Lojistik Deposu', 120, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'sivas-depo-2', N'sivas', N'Sivas Bölge Afet İstasyonu', 68, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sivas-depo-1', N'cadir', 2111, 2117);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sivas-depo-2', N'cadir', 1529, 1533);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sivas-depo-1', N'gida', 9106, 11252);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sivas-depo-2', N'gida', 6594, 8148);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sivas-depo-1', N'su', 6183, 6554);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sivas-depo-2', N'su', 4477, 4746);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sivas-depo-1', N'saglik', 2830, 3045);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sivas-depo-2', N'saglik', 2050, 2205);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sivas-depo-1', N'battaniye', 7320, 8874);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sivas-depo-2', N'battaniye', 5300, 6426);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sivas-depo-1', N'jenerator', 87, 104);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sivas-depo-2', N'jenerator', 63, 76);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'tekirdag-depo-1', N'tekirdag', N'Tekirdağ Merkez Lojistik Deposu', 104, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'tekirdag-depo-2', N'tekirdag', N'Tekirdağ Bölge Afet İstasyonu', 73, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tekirdag-depo-1', N'cadir', 2674, 3364);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tekirdag-depo-2', N'cadir', 1936, 2436);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tekirdag-depo-1', N'gida', 13166, 17922);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tekirdag-depo-2', N'gida', 9534, 12978);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tekirdag-depo-1', N'su', 9576, 10440);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tekirdag-depo-2', N'su', 6934, 7560);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tekirdag-depo-1', N'saglik', 4211, 4843);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tekirdag-depo-2', N'saglik', 3049, 3507);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tekirdag-depo-1', N'battaniye', 10249, 14210);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tekirdag-depo-2', N'battaniye', 7421, 10290);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tekirdag-depo-1', N'jenerator', 122, 165);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tekirdag-depo-2', N'jenerator', 88, 120);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'tokat-depo-1', N'tokat', N'Tokat Merkez Lojistik Deposu', 58, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'tokat-depo-2', N'tokat', N'Tokat Bölge Afet İstasyonu', 79, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tokat-depo-1', N'cadir', 1201, 2059);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tokat-depo-2', N'cadir', 869, 1491);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tokat-depo-1', N'gida', 7731, 11020);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tokat-depo-2', N'gida', 5599, 7980);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tokat-depo-1', N'su', 4112, 6438);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tokat-depo-2', N'su', 2978, 4662);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tokat-depo-1', N'saglik', 1717, 2987);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tokat-depo-2', N'saglik', 1243, 2163);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tokat-depo-1', N'battaniye', 4321, 8700);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tokat-depo-2', N'battaniye', 3129, 6300);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tokat-depo-1', N'jenerator', 70, 102);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tokat-depo-2', N'jenerator', 50, 73);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'trabzon-depo-1', N'trabzon', N'Trabzon Merkez Lojistik Deposu', 99, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'trabzon-depo-2', N'trabzon', N'Trabzon Bölge Afet İstasyonu', 79, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'trabzon-depo-1', N'cadir', 2448, 2552);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'trabzon-depo-2', N'cadir', 1772, 1848);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'trabzon-depo-1', N'gida', 11159, 13630);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'trabzon-depo-2', N'gida', 8081, 9870);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'trabzon-depo-1', N'su', 6890, 7946);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'trabzon-depo-2', N'su', 4990, 5754);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'trabzon-depo-1', N'saglik', 3202, 3683);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'trabzon-depo-2', N'saglik', 2318, 2667);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'trabzon-depo-1', N'battaniye', 10788, 10788);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'trabzon-depo-2', N'battaniye', 7812, 7812);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'trabzon-depo-1', N'jenerator', 110, 125);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'trabzon-depo-2', N'jenerator', 80, 90);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'tunceli-depo-1', N'tunceli', N'Tunceli Merkez Lojistik Deposu', 82, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'tunceli-depo-2', N'tunceli', N'Tunceli Bölge Afet İstasyonu', 110, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tunceli-depo-1', N'cadir', 754, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tunceli-depo-2', N'cadir', 546, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tunceli-depo-1', N'gida', 3903, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tunceli-depo-2', N'gida', 2827, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tunceli-depo-1', N'su', 2442, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tunceli-depo-2', N'su', 1768, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tunceli-depo-1', N'saglik', 1119, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tunceli-depo-2', N'saglik', 811, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tunceli-depo-1', N'battaniye', 2825, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tunceli-depo-2', N'battaniye', 2045, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tunceli-depo-1', N'jenerator', 29, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'tunceli-depo-2', N'jenerator', 21, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'sanliurfa-depo-1', N'sanliurfa', N'Şanlıurfa Merkez Lojistik Deposu', 33, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'sanliurfa-depo-2', N'sanliurfa', N'Şanlıurfa Bölge Afet İstasyonu', 55, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sanliurfa-depo-1', N'cadir', 5011, 5278);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sanliurfa-depo-2', N'cadir', 3629, 3822);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sanliurfa-depo-1', N'gida', 28188, 28188);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sanliurfa-depo-2', N'gida', 20412, 20412);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sanliurfa-depo-1', N'su', 16431, 16472);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sanliurfa-depo-2', N'su', 11899, 11928);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sanliurfa-depo-1', N'saglik', 7575, 7627);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sanliurfa-depo-2', N'saglik', 5485, 5523);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sanliurfa-depo-1', N'battaniye', 22330, 22330);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sanliurfa-depo-2', N'battaniye', 16170, 16170);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sanliurfa-depo-1', N'jenerator', 215, 258);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sanliurfa-depo-2', N'jenerator', 155, 187);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'usak-depo-1', N'usak', N'Uşak Merkez Lojistik Deposu', 90, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'usak-depo-2', N'usak', N'Uşak Bölge Afet İstasyonu', 60, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'usak-depo-1', N'cadir', 1264, 1450);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'usak-depo-2', N'cadir', 916, 1050);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'usak-depo-1', N'gida', 6107, 7714);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'usak-depo-2', N'gida', 4423, 5586);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'usak-depo-1', N'su', 4083, 4524);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'usak-depo-2', N'su', 2957, 3276);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'usak-depo-1', N'saglik', 1641, 2088);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'usak-depo-2', N'saglik', 1189, 1512);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'usak-depo-1', N'battaniye', 4785, 6090);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'usak-depo-2', N'battaniye', 3465, 4410);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'usak-depo-1', N'jenerator', 52, 70);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'usak-depo-2', N'jenerator', 38, 50);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'van-depo-1', N'van', N'Van Merkez Lojistik Deposu', 78, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'van-depo-2', N'van', N'Van Bölge Afet İstasyonu', 64, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'van-depo-1', N'cadir', 1781, 3161);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'van-depo-2', N'cadir', 1289, 2289);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'van-depo-1', N'gida', 10179, 16878);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'van-depo-2', N'gida', 7371, 12222);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'van-depo-1', N'su', 5168, 9860);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'van-depo-2', N'su', 3742, 7140);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'van-depo-1', N'saglik', 2395, 4582);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'van-depo-2', N'saglik', 1735, 3318);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'van-depo-1', N'battaniye', 5817, 13398);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'van-depo-2', N'battaniye', 4213, 9702);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'van-depo-1', N'jenerator', 64, 154);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'van-depo-2', N'jenerator', 46, 111);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'yozgat-depo-1', N'yozgat', N'Yozgat Merkez Lojistik Deposu', 72, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'yozgat-depo-2', N'yozgat', N'Yozgat Bölge Afet İstasyonu', 73, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yozgat-depo-1', N'cadir', 1299, 1566);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yozgat-depo-2', N'cadir', 941, 1134);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yozgat-depo-1', N'gida', 6136, 8294);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yozgat-depo-2', N'gida', 4444, 6006);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yozgat-depo-1', N'su', 3660, 4814);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yozgat-depo-2', N'su', 2650, 3486);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yozgat-depo-1', N'saglik', 1566, 2233);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yozgat-depo-2', N'saglik', 1134, 1617);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yozgat-depo-1', N'battaniye', 5516, 6554);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yozgat-depo-2', N'battaniye', 3994, 4746);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yozgat-depo-1', N'jenerator', 58, 75);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yozgat-depo-2', N'jenerator', 42, 55);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'zonguldak-depo-1', N'zonguldak', N'Zonguldak Merkez Lojistik Deposu', 104, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'zonguldak-depo-2', N'zonguldak', N'Zonguldak Bölge Afet İstasyonu', 36, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'zonguldak-depo-1', N'cadir', 1699, 2001);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'zonguldak-depo-2', N'cadir', 1231, 1449);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'zonguldak-depo-1', N'gida', 9529, 10614);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'zonguldak-depo-2', N'gida', 6901, 7686);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'zonguldak-depo-1', N'su', 5939, 6206);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'zonguldak-depo-2', N'su', 4301, 4494);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'zonguldak-depo-1', N'saglik', 2233, 2871);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'zonguldak-depo-2', N'saglik', 1617, 2079);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'zonguldak-depo-1', N'battaniye', 7151, 8410);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'zonguldak-depo-2', N'battaniye', 5179, 6090);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'zonguldak-depo-1', N'jenerator', 75, 99);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'zonguldak-depo-2', N'jenerator', 55, 71);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'aksaray-depo-1', N'aksaray', N'Aksaray Merkez Lojistik Deposu', 47, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'aksaray-depo-2', N'aksaray', N'Aksaray Bölge Afet İstasyonu', 118, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aksaray-depo-1', N'cadir', 1485, 1624);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aksaray-depo-2', N'cadir', 1075, 1176);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aksaray-depo-1', N'gida', 8253, 8700);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aksaray-depo-2', N'gida', 5977, 6300);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aksaray-depo-1', N'su', 4327, 5046);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aksaray-depo-2', N'su', 3133, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aksaray-depo-1', N'saglik', 2349, 2349);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aksaray-depo-2', N'saglik', 1701, 1701);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aksaray-depo-1', N'battaniye', 6206, 6844);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aksaray-depo-2', N'battaniye', 4494, 4956);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aksaray-depo-1', N'jenerator', 75, 78);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'aksaray-depo-2', N'jenerator', 55, 57);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bayburt-depo-1', N'bayburt', N'Bayburt Merkez Lojistik Deposu', 75, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bayburt-depo-2', N'bayburt', N'Bayburt Bölge Afet İstasyonu', 117, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bayburt-depo-1', N'cadir', 406, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bayburt-depo-2', N'cadir', 294, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bayburt-depo-1', N'gida', 1850, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bayburt-depo-2', N'gida', 1340, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bayburt-depo-1', N'su', 951, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bayburt-depo-2', N'su', 689, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bayburt-depo-1', N'saglik', 464, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bayburt-depo-2', N'saglik', 336, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bayburt-depo-1', N'battaniye', 1288, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bayburt-depo-2', N'battaniye', 932, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bayburt-depo-1', N'jenerator', 12, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bayburt-depo-2', N'jenerator', 8, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'karaman-depo-1', N'karaman', N'Karaman Merkez Lojistik Deposu', 97, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'karaman-depo-2', N'karaman', N'Karaman Bölge Afet İstasyonu', 75, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karaman-depo-1', N'cadir', 1125, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karaman-depo-2', N'cadir', 815, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karaman-depo-1', N'gida', 5690, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karaman-depo-2', N'gida', 4120, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karaman-depo-1', N'su', 3463, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karaman-depo-2', N'su', 2507, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karaman-depo-1', N'saglik', 1351, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karaman-depo-2', N'saglik', 979, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karaman-depo-1', N'battaniye', 4907, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karaman-depo-2', N'battaniye', 3553, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karaman-depo-1', N'jenerator', 52, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karaman-depo-2', N'jenerator', 38, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kirikkale-depo-1', N'kirikkale', N'Kırıkkale Merkez Lojistik Deposu', 55, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kirikkale-depo-2', N'kirikkale', N'Kırıkkale Bölge Afet İstasyonu', 29, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirikkale-depo-1', N'cadir', 1166, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirikkale-depo-2', N'cadir', 844, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirikkale-depo-1', N'gida', 6119, 6322);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirikkale-depo-2', N'gida', 4431, 4578);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirikkale-depo-1', N'su', 2975, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirikkale-depo-2', N'su', 2155, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirikkale-depo-1', N'saglik', 1444, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirikkale-depo-2', N'saglik', 1046, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirikkale-depo-1', N'battaniye', 4669, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirikkale-depo-2', N'battaniye', 3381, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirikkale-depo-1', N'jenerator', 58, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kirikkale-depo-2', N'jenerator', 42, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'batman-depo-1', N'batman', N'Batman Merkez Lojistik Deposu', 119, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'batman-depo-2', N'batman', N'Batman Bölge Afet İstasyonu', 83, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'batman-depo-1', N'cadir', 2036, 2175);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'batman-depo-2', N'cadir', 1474, 1575);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'batman-depo-1', N'gida', 10968, 11658);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'batman-depo-2', N'gida', 7942, 8442);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'batman-depo-1', N'su', 6026, 6786);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'batman-depo-2', N'su', 4364, 4914);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'batman-depo-1', N'saglik', 2680, 3161);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'batman-depo-2', N'saglik', 1940, 2289);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'batman-depo-1', N'battaniye', 9123, 9222);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'batman-depo-2', N'battaniye', 6607, 6678);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'batman-depo-1', N'jenerator', 99, 107);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'batman-depo-2', N'jenerator', 71, 78);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'sirnak-depo-1', N'sirnak', N'Şırnak Merkez Lojistik Deposu', 111, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'sirnak-depo-2', N'sirnak', N'Şırnak Bölge Afet İstasyonu', 84, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sirnak-depo-1', N'cadir', 557, 1972);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sirnak-depo-2', N'cadir', 403, 1428);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sirnak-depo-1', N'gida', 2564, 10498);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sirnak-depo-2', N'gida', 1856, 7602);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sirnak-depo-1', N'su', 2680, 6090);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sirnak-depo-2', N'su', 1940, 4410);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sirnak-depo-1', N'saglik', 777, 2842);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sirnak-depo-2', N'saglik', 563, 2058);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sirnak-depo-1', N'battaniye', 3074, 8294);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sirnak-depo-2', N'battaniye', 2226, 6006);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sirnak-depo-1', N'jenerator', 29, 96);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'sirnak-depo-2', N'jenerator', 21, 69);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bartin-depo-1', N'bartin', N'Bartın Merkez Lojistik Deposu', 108, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'bartin-depo-2', N'bartin', N'Bartın Bölge Afet İstasyonu', 44, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bartin-depo-1', N'cadir', 1166, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bartin-depo-2', N'cadir', 844, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bartin-depo-1', N'gida', 5719, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bartin-depo-2', N'gida', 4141, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bartin-depo-1', N'su', 3422, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bartin-depo-2', N'su', 2478, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bartin-depo-1', N'saglik', 1357, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bartin-depo-2', N'saglik', 983, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bartin-depo-1', N'battaniye', 3903, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bartin-depo-2', N'battaniye', 2827, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bartin-depo-1', N'jenerator', 52, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'bartin-depo-2', N'jenerator', 38, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'ardahan-depo-1', N'ardahan', N'Ardahan Merkez Lojistik Deposu', 53, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'ardahan-depo-2', N'ardahan', N'Ardahan Bölge Afet İstasyonu', 104, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ardahan-depo-1', N'cadir', 684, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ardahan-depo-2', N'cadir', 496, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ardahan-depo-1', N'gida', 2581, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ardahan-depo-2', N'gida', 1869, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ardahan-depo-1', N'su', 1717, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ardahan-depo-2', N'su', 1243, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ardahan-depo-1', N'saglik', 731, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ardahan-depo-2', N'saglik', 529, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ardahan-depo-1', N'battaniye', 1833, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ardahan-depo-2', N'battaniye', 1327, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ardahan-depo-1', N'jenerator', 29, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'ardahan-depo-2', N'jenerator', 21, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'igdir-depo-1', N'igdir', N'Iğdır Merkez Lojistik Deposu', 57, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'igdir-depo-2', N'igdir', N'Iğdır Bölge Afet İstasyonu', 39, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'igdir-depo-1', N'cadir', 713, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'igdir-depo-2', N'cadir', 517, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'igdir-depo-1', N'gida', 2604, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'igdir-depo-2', N'gida', 1886, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'igdir-depo-1', N'su', 1763, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'igdir-depo-2', N'su', 1277, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'igdir-depo-1', N'saglik', 829, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'igdir-depo-2', N'saglik', 601, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'igdir-depo-1', N'battaniye', 2390, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'igdir-depo-2', N'battaniye', 1730, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'igdir-depo-1', N'jenerator', 29, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'igdir-depo-2', N'jenerator', 21, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'yalova-depo-1', N'yalova', N'Yalova Merkez Lojistik Deposu', 52, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'yalova-depo-2', N'yalova', N'Yalova Bölge Afet İstasyonu', 98, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yalova-depo-1', N'cadir', 870, 1276);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yalova-depo-2', N'cadir', 630, 924);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yalova-depo-1', N'gida', 3683, 6786);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yalova-depo-2', N'gida', 2667, 4914);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yalova-depo-1', N'su', 2245, 3944);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yalova-depo-2', N'su', 1625, 2856);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yalova-depo-1', N'saglik', 1119, 1827);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yalova-depo-2', N'saglik', 811, 1323);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yalova-depo-1', N'battaniye', 2784, 5336);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yalova-depo-2', N'battaniye', 2016, 3864);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yalova-depo-1', N'jenerator', 35, 61);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'yalova-depo-2', N'jenerator', 25, 44);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'karabuk-depo-1', N'karabuk', N'Karabük Merkez Lojistik Deposu', 105, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'karabuk-depo-2', N'karabuk', N'Karabük Bölge Afet İstasyonu', 85, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karabuk-depo-1', N'cadir', 1189, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karabuk-depo-2', N'cadir', 861, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karabuk-depo-1', N'gida', 6264, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karabuk-depo-2', N'gida', 4536, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karabuk-depo-1', N'su', 3654, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karabuk-depo-2', N'su', 2646, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karabuk-depo-1', N'saglik', 1607, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karabuk-depo-2', N'saglik', 1163, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karabuk-depo-1', N'battaniye', 4240, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karabuk-depo-2', N'battaniye', 3070, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karabuk-depo-1', N'jenerator', 52, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'karabuk-depo-2', N'jenerator', 38, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kilis-depo-1', N'kilis', N'Kilis Merkez Lojistik Deposu', 82, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'kilis-depo-2', N'kilis', N'Kilis Bölge Afet İstasyonu', 29, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kilis-depo-1', N'cadir', 754, 1189);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kilis-depo-2', N'cadir', 546, 861);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kilis-depo-1', N'gida', 3677, 6264);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kilis-depo-2', N'gida', 2663, 4536);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kilis-depo-1', N'su', 2221, 3654);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kilis-depo-2', N'su', 1609, 2646);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kilis-depo-1', N'saglik', 771, 1711);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kilis-depo-2', N'saglik', 559, 1239);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kilis-depo-1', N'battaniye', 2651, 4988);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kilis-depo-2', N'battaniye', 1919, 3612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kilis-depo-1', N'jenerator', 35, 58);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'kilis-depo-2', N'jenerator', 25, 42);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'osmaniye-depo-1', N'osmaniye', N'Osmaniye Merkez Lojistik Deposu', 116, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'osmaniye-depo-2', N'osmaniye', N'Osmaniye Bölge Afet İstasyonu', 34, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'osmaniye-depo-1', N'cadir', 1201, 1943);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'osmaniye-depo-2', N'cadir', 869, 1407);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'osmaniye-depo-1', N'gida', 6815, 10382);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'osmaniye-depo-2', N'gida', 4935, 7518);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'osmaniye-depo-1', N'su', 4327, 6032);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'osmaniye-depo-2', N'su', 3133, 4368);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'osmaniye-depo-1', N'saglik', 1612, 2813);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'osmaniye-depo-2', N'saglik', 1168, 2037);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'osmaniye-depo-1', N'battaniye', 5875, 8178);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'osmaniye-depo-2', N'battaniye', 4255, 5922);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'osmaniye-depo-1', N'jenerator', 70, 96);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'osmaniye-depo-2', N'jenerator', 50, 69);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'duzce-depo-1', N'duzce', N'Düzce Merkez Lojistik Deposu', 59, 0.58, -4.5, -2.2);
INSERT INTO dbo.Depolar (DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY) VALUES (N'duzce-depo-2', N'duzce', N'Düzce Bölge Afet İstasyonu', 93, 0.42, 5.2, 2.8);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'duzce-depo-1', N'cadir', 754, 1566);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'duzce-depo-2', N'cadir', 546, 1134);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'duzce-depo-1', N'gida', 5092, 8294);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'duzce-depo-2', N'gida', 3688, 6006);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'duzce-depo-1', N'su', 2326, 4872);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'duzce-depo-2', N'su', 1684, 3528);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'duzce-depo-1', N'saglik', 1090, 2262);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'duzce-depo-2', N'saglik', 790, 1638);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'duzce-depo-1', N'battaniye', 3654, 6612);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'duzce-depo-2', N'battaniye', 2646, 4788);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'duzce-depo-1', N'jenerator', 46, 75);
INSERT INTO dbo.DepoStoklari (DepoId, KategoriId, Miktar, HedefKapasite) VALUES (N'duzce-depo-2', N'jenerator', 34, 55);
GO

/* 4. ÖRNEK AKTİF SEVKİYATLAR */
INSERT INTO dbo.Sevkiyatlar (SevkiyatId, KaynakIlId, HedefIlId, KategoriId, Miktar, MesafeKm, TahminiSureDk, Durum) VALUES
  (N'svk-101', N'ankara', N'hatay', N'cadir', 1200, 628, 523, N'Yolda'),
  (N'svk-102', N'konya', N'kahramanmaras', N'gida', 4500, 488, 407, N'Yolda'),
  (N'svk-103', N'erzurum', N'bingol', N'battaniye', 3200, 165, 138, N'Yolda'),
  (N'svk-104', N'diyarbakir', N'adiyaman', N'su', 2800, 214, 178, N'Yolda'),
  (N'svk-105', N'istanbul', N'yalova', N'saglik', 950, 58, 48, N'Yolda');
GO

/* ============================================================================
   AFET STOK ATLASI — 03: GÖRÜNÜMLER (VIEWS)
   ----------------------------------------------------------------------------
   Haritayı ve detay panellerini besleyen özet View katmanı.
   Derslerde yeni raporlama / analiz konuları işlendikçe yeni View'lar buraya
   eklenecektir.
   ============================================================================ */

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


/* ============================================================================
   AFET STOK ATLASI — 04: SAKLI YORDAMLAR (STORED PROCEDURES)
   ----------------------------------------------------------------------------
   ASP.NET Core API'nin doğrudan çağırdığı T-SQL iş mantığı katmanı.
   Tüm kritik stok değişimleri TRANSACTION (atomik işlem) ile güvence altındadır.
   ============================================================================ */

GO

/* 1. İL STOK GÜNCELLEME (Depolara ağırlıklı dağıtım + hareket kaydı) */
CREATE OR ALTER PROCEDURE dbo.sp_StokGuncelle
    @IlId        NVARCHAR(40),
    @KategoriId  NVARCHAR(30),
    @Degisim     INT,
    @Aciklama    NVARCHAR(250) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @DepoSayisi INT;
    SELECT @DepoSayisi = COUNT(*)
    FROM dbo.Depolar
    WHERE IlId = @IlId AND AktifMi = 1;

    IF @DepoSayisi = 0
    BEGIN
        ROLLBACK TRAN;
        THROW 50001, N'Belirtilen ile ait aktif depo bulunamadı.', 1;
    END;

    /* İlk aktif (merkez) depoya stok değişimini güvenli sınırlarla uygula */
    DECLARE @HedefDepoId NVARCHAR(60);
    SELECT TOP (1) @HedefDepoId = DepoId
    FROM dbo.Depolar
    WHERE IlId = @IlId AND AktifMi = 1
    ORDER BY KapasiteAgirlik DESC, DepoId ASC;

    UPDATE dbo.DepoStoklari
    SET
        Miktar = CASE
            WHEN Miktar + @Degisim < 0 THEN 0
            ELSE Miktar + @Degisim
        END,
        SonGuncelleme = SYSDATETIME()
    WHERE DepoId = @HedefDepoId AND KategoriId = @KategoriId;

    INSERT INTO dbo.StokHareketleri (IlId, KategoriId, IslemTuru, DegisimMiktari, Aciklama)
    VALUES (
        @IlId,
        @KategoriId,
        CASE WHEN @Degisim >= 0 THEN N'Stok Girişi' ELSE N'Stok Çıkışı' END,
        @Degisim,
        ISNULL(@Aciklama, N'Panel üzerinden manuel stok güncellemesi')
    );

    COMMIT TRAN;
END
GO

/* 2. SEVKİYAT BAŞLAT (Kaynak ilden stok rezerve et + Sevkiyatlar tablosuna ekle) */
CREATE OR ALTER PROCEDURE dbo.sp_SevkiyatBaslat
    @SevkiyatId     NVARCHAR(60),
    @KaynakIlId     NVARCHAR(40),
    @HedefIlId      NVARCHAR(40),
    @KategoriId     NVARCHAR(30),
    @Miktar         INT,
    @MesafeKm       INT,
    @TahminiSureDk  INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @KaynakIlId = @HedefIlId
        THROW 50002, N'Kaynak il ve hedef il aynı olamaz.', 1;

    BEGIN TRAN;

    DECLARE @MevcutToplam INT;
    SELECT @MevcutToplam = ISNULL(SUM(ds.Miktar), 0)
    FROM dbo.DepoStoklari ds
    INNER JOIN dbo.Depolar d ON d.DepoId = ds.DepoId
    WHERE d.IlId = @KaynakIlId AND ds.KategoriId = @KategoriId AND d.AktifMi = 1;

    IF @MevcutToplam <= 0
    BEGIN
        ROLLBACK TRAN;
        THROW 50003, N'Kaynak ilde yeterli stok bulunmuyor.', 1;
    END;

    DECLARE @GercekMiktar INT = CASE WHEN @Miktar > @MevcutToplam THEN @MevcutToplam ELSE @Miktar END;

    /* Kaynak ilin depolarından sırayla düş */
    DECLARE @Kalan INT = @GercekMiktar;
    DECLARE @DepoId NVARCHAR(60), @DepoMiktar INT, @Dusulecek INT;

    DECLARE curDepo CURSOR LOCAL FAST_FORWARD FOR
        SELECT ds.DepoId, ds.Miktar
        FROM dbo.DepoStoklari ds
        INNER JOIN dbo.Depolar d ON d.DepoId = ds.DepoId
        WHERE d.IlId = @KaynakIlId AND ds.KategoriId = @KategoriId AND d.AktifMi = 1 AND ds.Miktar > 0
        ORDER BY ds.Miktar DESC;

    OPEN curDepo;
    FETCH NEXT FROM curDepo INTO @DepoId, @DepoMiktar;

    WHILE @@FETCH_STATUS = 0 AND @Kalan > 0
    BEGIN
        SET @Dusulecek = CASE WHEN @DepoMiktar >= @Kalan THEN @Kalan ELSE @DepoMiktar END;

        UPDATE dbo.DepoStoklari
        SET Miktar = Miktar - @Dusulecek, SonGuncelleme = SYSDATETIME()
        WHERE DepoId = @DepoId AND KategoriId = @KategoriId;

        SET @Kalan = @Kalan - @Dusulecek;
        FETCH NEXT FROM curDepo INTO @DepoId, @DepoMiktar;
    END

    CLOSE curDepo;
    DEALLOCATE curDepo;

    INSERT INTO dbo.Sevkiyatlar (SevkiyatId, KaynakIlId, HedefIlId, KategoriId, Miktar, MesafeKm, TahminiSureDk, Durum)
    VALUES (@SevkiyatId, @KaynakIlId, @HedefIlId, @KategoriId, @GercekMiktar, @MesafeKm, @TahminiSureDk, N'Yolda');

    INSERT INTO dbo.StokHareketleri (IlId, KategoriId, IslemTuru, DegisimMiktari, Aciklama)
    VALUES (@KaynakIlId, @KategoriId, N'Sevkiyat Çıkışı', -@GercekMiktar, CONCAT(N'Sevkiyat: ', @SevkiyatId, N' -> ', @HedefIlId));

    COMMIT TRAN;
END
GO

/* 3. SEVKİYAT TESLİM AL (Hedef ilin merkez deposuna ekle + durumu güncelle) */
CREATE OR ALTER PROCEDURE dbo.sp_SevkiyatTeslimAl
    @SevkiyatId NVARCHAR(60)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @HedefIlId NVARCHAR(40), @KategoriId NVARCHAR(30), @Miktar INT, @Durum NVARCHAR(20);
    SELECT @HedefIlId = HedefIlId, @KategoriId = KategoriId, @Miktar = Miktar, @Durum = Durum
    FROM dbo.Sevkiyatlar
    WHERE SevkiyatId = @SevkiyatId;

    IF @Durum IS NULL OR @Durum <> N'Yolda'
    BEGIN
        ROLLBACK TRAN;
        THROW 50004, N'Sevkiyat bulunamadı veya zaten sonuçlanmış.', 1;
    END;

    DECLARE @HedefDepoId NVARCHAR(60);
    SELECT TOP (1) @HedefDepoId = DepoId
    FROM dbo.Depolar
    WHERE IlId = @HedefIlId AND AktifMi = 1
    ORDER BY KapasiteAgirlik DESC, DepoId ASC;

    UPDATE dbo.DepoStoklari
    SET Miktar = Miktar + @Miktar, SonGuncelleme = SYSDATETIME()
    WHERE DepoId = @HedefDepoId AND KategoriId = @KategoriId;

    UPDATE dbo.Sevkiyatlar
    SET Durum = N'Teslim Edildi', GuncellemeTarihi = SYSDATETIME()
    WHERE SevkiyatId = @SevkiyatId;

    INSERT INTO dbo.StokHareketleri (IlId, KategoriId, IslemTuru, DegisimMiktari, Aciklama)
    VALUES (@HedefIlId, @KategoriId, N'Sevkiyat Teslimi', @Miktar, CONCAT(N'Teslim Alındı: ', @SevkiyatId));

    COMMIT TRAN;
END
GO

/* 4. SEVKİYAT İPTAL ET (Rezerve edilen stoku kaynak ile iade et) */
CREATE OR ALTER PROCEDURE dbo.sp_SevkiyatIptal
    @SevkiyatId NVARCHAR(60)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRAN;

    DECLARE @KaynakIlId NVARCHAR(40), @KategoriId NVARCHAR(30), @Miktar INT, @Durum NVARCHAR(20);
    SELECT @KaynakIlId = KaynakIlId, @KategoriId = KategoriId, @Miktar = Miktar, @Durum = Durum
    FROM dbo.Sevkiyatlar
    WHERE SevkiyatId = @SevkiyatId;

    IF @Durum IS NULL OR @Durum <> N'Yolda'
    BEGIN
        ROLLBACK TRAN;
        THROW 50005, N'Sevkiyat bulunamadı veya iptal edilebilir durumda değil.', 1;
    END;

    DECLARE @KaynakDepoId NVARCHAR(60);
    SELECT TOP (1) @KaynakDepoId = DepoId
    FROM dbo.Depolar
    WHERE IlId = @KaynakIlId AND AktifMi = 1
    ORDER BY KapasiteAgirlik DESC, DepoId ASC;

    UPDATE dbo.DepoStoklari
    SET Miktar = Miktar + @Miktar, SonGuncelleme = SYSDATETIME()
    WHERE DepoId = @KaynakDepoId AND KategoriId = @KategoriId;

    UPDATE dbo.Sevkiyatlar
    SET Durum = N'İptal Edildi', GuncellemeTarihi = SYSDATETIME()
    WHERE SevkiyatId = @SevkiyatId;

    INSERT INTO dbo.StokHareketleri (IlId, KategoriId, IslemTuru, DegisimMiktari, Aciklama)
    VALUES (@KaynakIlId, @KategoriId, N'Sevkiyat İptal İadesi', @Miktar, CONCAT(N'İptal İadesi: ', @SevkiyatId));

    COMMIT TRAN;
END
GO
