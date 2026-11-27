# Canlıya Alma Rehberi — Azure SQL + Azure App Service + Cloudflare Pages (`sayinkaplan.com`)

Bu rehberle **Afet Stok Atlası** ve **`sayinkaplan.com`** portföyünü tamamen ücretsiz (Azure for Students + Cloudflare Pages) şekilde canlıya alabilirsin.

---

## Adım 1: Azure for Students & Azure SQL Database (Ücretsiz 32 GB T-SQL)
1. https://azure.microsoft.com/free/students adresinden **üniversite `.edu.tr` mailinle** giriş yap (kredi kartı gerekmez).
2. Azure Portal'da **SQL databases → Create** aç.
3. **"Want to try Azure SQL Database for free?"** banner'ındaki **Apply offer** seçeneğini işaretle (**32 GB + 100.000 vCore sn/ay ücretsiz**, limit dolunca duraklat / *Auto-pause* açık bırak).
4. Veritabanı adını **`AfetStokDB`**, sunucu adını örn. `sayinkaplan-sql` seç; kullanıcı adı ve şifreni not al.
5. **Networking** sekmesinde:
   - *Public endpoint* seç
   - **Allow Azure services and resources to access this server → Yes**
   - **Add current client IP address → Yes** (kendi bilgisayarından SSMS / Query Editor ile bağlanabilmek için)
6. Veritabanı oluşturulduktan sonra **Azure Portal → AfetStokDB → Query editor** (veya SSMS) ile `database/azure/00_Azure_FullSetup.sql` dosyasını çalıştır.
   - Bu tek dosya tüm tabloları, 81 ili, 167 depoyu, 1.002 stok satırını, 2 View'ı ve 4 Stored Procedure'ü Azure SQL uyumlu şekilde (CREATE/USE DATABASE olmadan) kurar.

---

## Adım 2: ASP.NET Core 9 C# API'yi Azure App Service'e Yayınlama
1. Azure Portal'da **App Services → Create → Web App**:
   - **Name:** `afetstok-api` *(veya dilediğin ad)*
   - **Runtime stack:** `.NET 9 (STS)` · **OS:** Linux · **Plan:** `Free F1` (veya öğrenci kredisiyle `B1`)
2. Oluşunca **Settings → Environment variables → Connection strings → Add**:
   - **Name:** `DefaultConnection`
   - **Type:** `SQLAzure`
   - **Value:** Azure SQL Database → *Connection strings (ADO.NET)* kısmından aldığın metin (şifreni içine yaz).
3. `backend/AfetStok.Api` klasöründen Visual Studio **Publish → Azure** ile (veya GitHub Actions / Azure CLI `az webapp up`) yayınla.
4. Test et: `https://afetstok-api.azurewebsites.net/api/health` → `{"status":"ok","database":"connected"}` dönmeli!

---

## Adım 3: Cloudflare Pages ile `sayinkaplan.com` ve `afet.sayinkaplan.com`
1. `sayinkaplan.com` domaininin nameserver'larını Cloudflare'a yönlendir (Cloudflare Free plan).
2. İki projeyi GitHub'a yükle:
   - Repo 1: `sayinkaplan-portfolio` → Cloudflare Pages'te **Build command:** `npm run build`, **Output:** `dist` → **Custom domain:** `sayinkaplan.com` ve `www.sayinkaplan.com`
   - Repo 2: `afet-stok-takip` → Cloudflare Pages'te **Build command:** `npm run build`, **Output:** `dist`
     - **Environment Variables:** `VITE_API_URL` = `https://afetstok-api.azurewebsites.net/api` *(veya kendi custom domainin `https://api-afet.sayinkaplan.com/api`)*
     - **Custom domain:** `afet.sayinkaplan.com`

Artık `sayinkaplan.com` açıldığında portföyün, içinden **Afet Stok Atlası**'na tıklandığında ise gerçek **Azure SQL Server + ASP.NET Core 9** ile çalışan 3D haritan açılır!
