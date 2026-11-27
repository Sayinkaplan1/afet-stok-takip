using System.Data;
using AfetStok.Api.Data;
using AfetStok.Api.Models;
using Dapper;

namespace AfetStok.Api.Repositories;

/// <summary>
/// Doğrudan T-SQL View ve Stored Procedure'leri çağıran veri erişim katmanı.
/// Ders PDF'leri geldikçe yeni T-SQL Trigger / Function / SP çağrıları buraya temizce eklenebilir.
/// </summary>
public sealed class DisasterStockRepository(ISqlConnectionFactory connectionFactory)
{
    public async Task<bool> CanConnectAsync(CancellationToken ct = default)
    {
        await using var conn = connectionFactory.CreateConnection();
        await conn.OpenAsync(ct);
        var result = await conn.ExecuteScalarAsync<int>("SELECT 1");
        return result == 1;
    }

    public async Task<List<ProvinceStockSummaryDto>> GetAllProvincesAsync()
    {
        await using var conn = connectionFactory.CreateConnection();
        await conn.OpenAsync();

        // 1. Ana özet View (vw_TurkiyeStokOzeti)
        const string sql = """
            SELECT IlId, PlakaKodu, IlAdi, BolgeKodu, BolgeAdi, Nufus, YuzolcumuKm2,
                   RiskSeviyesi, HazirlikPuani, Durum, SonGuncelleme
            FROM dbo.vw_TurkiyeStokOzeti
            ORDER BY PlakaKodu ASC;

            SELECT IlId, KategoriId, ToplamMiktar, ToplamHedefKapasite, SonGuncelleme
            FROM dbo.vw_IlKategoriStoklari;

            SELECT DepoId, IlId, DepoAdi, AktifPersonel, KapasiteAgirlik, OffsetX, OffsetY
            FROM dbo.Depolar
            WHERE AktifMi = 1
            ORDER BY DepoId ASC;

            SELECT DepoId, KategoriId, Miktar, HedefKapasite
            FROM dbo.DepoStoklari;
            """;

        using var multi = await conn.QueryMultipleAsync(sql);
        var ilRows = (await multi.ReadAsync<IlOzetRow>()).ToList();
        var catRows = (await multi.ReadAsync<IlKategoriRow>()).ToList();
        var depoRows = (await multi.ReadAsync<DepoRow>()).ToList();
        var depoStokRows = (await multi.ReadAsync<DepoStokRow>()).ToList();

        var catByIl = catRows.GroupBy(r => r.IlId).ToDictionary(g => g.Key, g => g.ToList());
        var depoByIl = depoRows.GroupBy(r => r.IlId).ToDictionary(g => g.Key, g => g.ToList());
        var stokByDepo = depoStokRows.GroupBy(r => r.DepoId).ToDictionary(g => g.Key, g => g.ToList());

        var result = new List<ProvinceStockSummaryDto>(ilRows.Count);

        foreach (var il in ilRows)
        {
            var stocksDict = new Dictionary<string, CityStockItemDto>(StringComparer.OrdinalIgnoreCase);
            if (catByIl.TryGetValue(il.IlId, out var ilCats))
            {
                foreach (var c in ilCats)
                {
                    stocksDict[c.KategoriId] = new CityStockItemDto(
                        c.KategoriId,
                        c.ToplamMiktar,
                        c.ToplamHedefKapasite,
                        FormatTime(c.SonGuncelleme)
                    );
                }
            }

            var depotsList = new List<CityDepotDto>();
            if (depoByIl.TryGetValue(il.IlId, out var ilDepots))
            {
                foreach (var d in ilDepots)
                {
                    var dStocks = new Dictionary<string, int>(StringComparer.OrdinalIgnoreCase);
                    double ratioSum = 0;
                    int count = 0;

                    if (stokByDepo.TryGetValue(d.DepoId, out var dsList))
                    {
                        foreach (var ds in dsList)
                        {
                            dStocks[ds.KategoriId] = ds.Miktar;
                            if (ds.HedefKapasite > 0)
                            {
                                ratioSum += Math.Min(1.0, (double)ds.Miktar / ds.HedefKapasite);
                                count++;
                            }
                        }
                    }

                    int capPct = count > 0 ? Math.Clamp((int)Math.Round(ratioSum / count * 100), 0, 100) : 0;

                    depotsList.Add(new CityDepotDto(
                        d.DepoId,
                        d.DepoAdi,
                        capPct,
                        d.AktifPersonel,
                        (double)d.OffsetX,
                        (double)d.OffsetY,
                        dStocks
                    ));
                }
            }

            result.Add(new ProvinceStockSummaryDto(
                il.IlId,
                il.PlakaKodu,
                il.IlAdi,
                il.BolgeKodu,
                il.BolgeAdi,
                il.Nufus,
                il.YuzolcumuKm2,
                il.RiskSeviyesi,
                il.HazirlikPuani,
                il.Durum,
                FormatTime(il.SonGuncelleme),
                depotsList,
                stocksDict
            ));
        }

        return result;
    }

    public async Task UpdateCityStockAsync(string cityId, UpdateStockRequest req)
    {
        await using var conn = connectionFactory.CreateConnection();
        await conn.OpenAsync();
        await conn.ExecuteAsync(
            "dbo.sp_StokGuncelle",
            new
            {
                IlId = cityId,
                KategoriId = req.CategoryId,
                Degisim = req.Delta,
                Aciklama = req.Note
            },
            commandType: CommandType.StoredProcedure
        );
    }

    public async Task<List<AidShipmentDto>> GetShipmentsAsync()
    {
        await using var conn = connectionFactory.CreateConnection();
        await conn.OpenAsync();

        const string sql = """
            SELECT TOP (25)
                s.SevkiyatId,
                s.KaynakIlId,
                k.IlAdi AS KaynakIlAdi,
                s.HedefIlId,
                h.IlAdi AS HedefIlAdi,
                s.KategoriId,
                s.Miktar,
                s.MesafeKm,
                s.TahminiSureDk,
                s.Durum,
                s.OlusturmaTarihi,
                s.GuncellemeTarihi
            FROM dbo.Sevkiyatlar s
            INNER JOIN dbo.Iller k ON k.IlId = s.KaynakIlId
            INNER JOIN dbo.Iller h ON h.IlId = s.HedefIlId
            ORDER BY s.OlusturmaTarihi DESC;
            """;

        var rows = await conn.QueryAsync<SevkiyatRow>(sql);
        return rows.Select(r => new AidShipmentDto(
            r.SevkiyatId,
            r.KaynakIlId,
            r.KaynakIlAdi,
            r.HedefIlId,
            r.HedefIlAdi,
            r.KategoriId,
            r.Miktar,
            r.MesafeKm,
            r.TahminiSureDk,
            r.Durum,
            r.OlusturmaTarihi.ToString("HH:mm"),
            r.GuncellemeTarihi?.ToString("HH:mm")
        )).ToList();
    }

    public async Task<string> CreateShipmentAsync(CreateShipmentRequest req)
    {
        var shipmentId = $"svk-{DateTimeOffset.UtcNow.ToUnixTimeMilliseconds()}";
        await using var conn = connectionFactory.CreateConnection();
        await conn.OpenAsync();

        await conn.ExecuteAsync(
            "dbo.sp_SevkiyatBaslat",
            new
            {
                SevkiyatId = shipmentId,
                KaynakIlId = req.FromCityId,
                HedefIlId = req.ToCityId,
                KategoriId = req.CategoryId,
                Miktar = req.Amount,
                MesafeKm = Math.Max(10, req.DistanceKm),
                TahminiSureDk = Math.Max(15, req.EtaMinutes)
            },
            commandType: CommandType.StoredProcedure
        );

        return shipmentId;
    }

    public async Task CompleteShipmentAsync(string shipmentId)
    {
        await using var conn = connectionFactory.CreateConnection();
        await conn.OpenAsync();
        await conn.ExecuteAsync(
            "dbo.sp_SevkiyatTeslimAl",
            new { SevkiyatId = shipmentId },
            commandType: CommandType.StoredProcedure
        );
    }

    public async Task CancelShipmentAsync(string shipmentId)
    {
        await using var conn = connectionFactory.CreateConnection();
        await conn.OpenAsync();
        await conn.ExecuteAsync(
            "dbo.sp_SevkiyatIptal",
            new { SevkiyatId = shipmentId },
            commandType: CommandType.StoredProcedure
        );
    }

    private static string FormatTime(DateTime? dt) =>
        dt is null ? "Bugün" : $"Bugün {dt.Value:HH:mm}";

    private sealed record IlOzetRow(
        string IlId, byte PlakaKodu, string IlAdi, string BolgeKodu, string BolgeAdi,
        int Nufus, int YuzolcumuKm2, string RiskSeviyesi, int HazirlikPuani,
        string Durum, DateTime? SonGuncelleme
    );

    private sealed record IlKategoriRow(
        string IlId, string KategoriId, int ToplamMiktar, int ToplamHedefKapasite, DateTime? SonGuncelleme
    );

    private sealed record DepoRow(
        string DepoId, string IlId, string DepoAdi, int AktifPersonel,
        decimal KapasiteAgirlik, decimal OffsetX, decimal OffsetY
    );

    private sealed record DepoStokRow(
        string DepoId, string KategoriId, int Miktar, int HedefKapasite
    );

    private sealed record SevkiyatRow(
        string SevkiyatId, string KaynakIlId, string KaynakIlAdi, string HedefIlId, string HedefIlAdi,
        string KategoriId, int Miktar, int MesafeKm, int TahminiSureDk, string Durum,
        DateTime OlusturmaTarihi, DateTime? GuncellemeTarihi
    );
}
