using System.Text.RegularExpressions;
using AfetStok.Api.Models;
using AfetStok.Api.Repositories;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.Data.SqlClient;

namespace AfetStok.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
public sealed partial class ShipmentsController(DisasterStockRepository repo) : ControllerBase
{
    [GeneratedRegex("^[a-zA-Z0-9-]{3,60}$")]
    private static partial Regex ValidShipmentIdRegex();

    [HttpGet]
    [EnableRateLimiting("read")]
    public async Task<ActionResult<List<AidShipmentDto>>> GetAll()
    {
        var list = await repo.GetShipmentsAsync();
        return Ok(list);
    }

    [HttpPost]
    [EnableRateLimiting("write")]
    public async Task<IActionResult> Create([FromBody] CreateShipmentRequest request)
    {
        if (string.Equals(request.FromCityId, request.ToCityId, StringComparison.OrdinalIgnoreCase))
            return BadRequest(new { error = "Kaynak il ve hedef il aynı olamaz." });

        try
        {
            var id = await repo.CreateShipmentAsync(request);
            var provinces = await repo.GetAllProvincesAsync();
            var shipments = await repo.GetShipmentsAsync();
            return Ok(new { shipmentId = id, provinces, shipments });
        }
        catch (SqlException ex) when (ex.Number is >= 50000 and <= 50099)
        {
            return BadRequest(new { error = ex.Message });
        }
    }

    [HttpPatch("{shipmentId}/complete")]
    [EnableRateLimiting("write")]
    public async Task<IActionResult> Complete(string shipmentId)
    {
        if (!ValidShipmentIdRegex().IsMatch(shipmentId))
            return BadRequest(new { error = "Geçersiz sevkiyat kimliği." });

        try
        {
            await repo.CompleteShipmentAsync(shipmentId);
            var provinces = await repo.GetAllProvincesAsync();
            var shipments = await repo.GetShipmentsAsync();
            return Ok(new { provinces, shipments });
        }
        catch (SqlException ex) when (ex.Number is >= 50000 and <= 50099)
        {
            return BadRequest(new { error = ex.Message });
        }
    }

    [HttpPatch("{shipmentId}/cancel")]
    [EnableRateLimiting("write")]
    public async Task<IActionResult> Cancel(string shipmentId)
    {
        if (!ValidShipmentIdRegex().IsMatch(shipmentId))
            return BadRequest(new { error = "Geçersiz sevkiyat kimliği." });

        try
        {
            await repo.CancelShipmentAsync(shipmentId);
            var provinces = await repo.GetAllProvincesAsync();
            var shipments = await repo.GetShipmentsAsync();
            return Ok(new { provinces, shipments });
        }
        catch (SqlException ex) when (ex.Number is >= 50000 and <= 50099)
        {
            return BadRequest(new { error = ex.Message });
        }
    }
}
