/* ============================================================================
   AFET STOK ATLASI — 04: SAKLI YORDAMLAR (STORED PROCEDURES)
   ----------------------------------------------------------------------------
   ASP.NET Core API'nin doğrudan çağırdığı T-SQL iş mantığı katmanı.
   Tüm kritik stok değişimleri TRANSACTION (atomik işlem) ile güvence altındadır.
   ============================================================================ */

USE AfetStokDB;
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
