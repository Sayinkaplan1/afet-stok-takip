using System.ComponentModel.DataAnnotations;

namespace AfetStok.Api.Models;

public sealed record CityStockItemDto(
    string CategoryId,
    int Quantity,
    int TargetCapacity,
    string LastUpdated
);

public sealed record CityDepotDto(
    string Id,
    string Name,
    int CapacityPercent,
    int ActiveStaff,
    double OffsetX,
    double OffsetY,
    Dictionary<string, int> Stocks
);

public sealed record ProvinceStockSummaryDto(
    string Id,
    int PlateNumber,
    string Name,
    string Region,
    string RegionLabel,
    int Population,
    int AreaKm2,
    string RiskLevel,
    int ReadinessScore,
    string Status,
    string LastAuditTime,
    List<CityDepotDto> Depots,
    Dictionary<string, CityStockItemDto> Stocks
);

public sealed record AidShipmentDto(
    string Id,
    string FromCityId,
    string FromCityName,
    string ToCityId,
    string ToCityName,
    string CategoryId,
    int Amount,
    int DistanceKm,
    int EtaMinutes,
    string Status,
    string CreatedAt,
    string? UpdatedAt
);

public sealed record UpdateStockRequest(
    [property: Required, RegularExpression("^(cadir|gida|su|saglik|battaniye|jenerator)$", ErrorMessage = "Geçersiz stok kategorisi.")]
    string CategoryId,
    [property: Range(-100000, 100000, ErrorMessage = "Stok değişimi -100.000 ile +100.000 arasında olmalıdır.")]
    int Delta,
    [property: StringLength(250, ErrorMessage = "Açıklama en fazla 250 karakter olabilir.")]
    string? Note
);

public sealed record CreateShipmentRequest(
    [property: Required, StringLength(40), RegularExpression("^[a-z0-9-]+$", ErrorMessage = "Geçersiz kaynak il kodu.")]
    string FromCityId,
    [property: Required, StringLength(40), RegularExpression("^[a-z0-9-]+$", ErrorMessage = "Geçersiz hedef il kodu.")]
    string ToCityId,
    [property: Required, RegularExpression("^(cadir|gida|su|saglik|battaniye|jenerator)$", ErrorMessage = "Geçersiz stok kategorisi.")]
    string CategoryId,
    [property: Range(1, 250000, ErrorMessage = "Sevkiyat miktarı 1 ile 250.000 arasında olmalıdır.")]
    int Amount,
    [property: Range(1, 5000, ErrorMessage = "Mesafe 1 ile 5.000 km arasında olmalıdır.")]
    int DistanceKm,
    [property: Range(1, 10000, ErrorMessage = "Tahmini süre geçersiz.")]
    int EtaMinutes
);
