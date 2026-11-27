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
    string CategoryId,
    int Delta,
    string? Note
);

public sealed record CreateShipmentRequest(
    string FromCityId,
    string ToCityId,
    string CategoryId,
    int Amount,
    int DistanceKm,
    int EtaMinutes
);
