# Afet Stok Atlası — Modüler T-SQL Veritabanı Rehberi

Bu klasör **Microsoft SQL Server (T-SQL)** ders konularını adım adım ve temiz biçimde projeye eklemek için numaralı olarak kurgulandı.

## Kurulum Sırası (SSMS veya `sqlcmd`)
1. `01_CreateDatabase_And_Tables.sql` — `AfetStokDB` veritabanı + 6 temel tablo (`PK`, `FK`, `UNIQUE`, `CHECK`, `DEFAULT`).
2. `02_SeedData.sql` — 81 il, 6 kategori, 167 depo, ilk stoklar ve 5 örnek sevkiyat kaydı.
3. `03_Views.sql` — `vw_IlKategoriStoklari` ve `vw_TurkiyeStokOzeti` görünümleri.
4. `04_StoredProcedures.sql` — `sp_StokGuncelle`, `sp_SevkiyatBaslat` (`TRANSACTION` + `CURSOR`), `sp_SevkiyatTeslimAl`, `sp_SevkiyatIptal`.

## Ders PDF'leri Geldikçe Eklenecek Sonraki Dosyalar
- `05_Triggers.sql` — *(Örn. kritik stok eşiği aşılınca otomatik alarm atan `AFTER UPDATE` trigger)*
- `06_Functions.sql` — *(Scalar / Table-Valued Function'lar: mesafe/ETA veya hazırlık skoru hesabı)*
- `07_Indexes_And_Performance.sql` — *(Non-Clustered Index, Filtered Index, Execution Plan optimizasyonları)*
- `08_Security_Roles_And_Backup.sql` — *(Kullanıcı rolleri, yetkilendirme, yedekleme)*

## ASP.NET Core API Bağlantı Adresi
Varsayılan geliştirme bağlantısı `backend/AfetStok.Api/appsettings.json` içinde `(localdb)\MSSQLLocalDB` olarak ayarlıdır.
SSMS'te kendi SQL Server instance'ını (`.\SQLEXPRESS`, `.\MSSQLSERVER_2022` veya `localhost`) kullanıyorsan sadece `appsettings.json` içindeki `DefaultConnection` satırını değiştirmen yeterlidir.
