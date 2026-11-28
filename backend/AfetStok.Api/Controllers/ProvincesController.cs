using System.Text.RegularExpressions;
using AfetStok.Api.Models;
using AfetStok.Api.Repositories;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.Data.SqlClient;

namespace AfetStok.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
public sealed partial class ProvincesController(DisasterStockRepository repo) : ControllerBase
{
    [GeneratedRegex("^[a-z0-9-]{2,40}$")]
    private static partial Regex ValidIdRegex();

    [HttpGet]
    [EnableRateLimiting("read")]
    public async Task<ActionResult<List<ProvinceStockSummaryDto>>> GetAll()
    {
        var provinces = await repo.GetAllProvincesAsync();
        return Ok(provinces);
    }

    [HttpPatch("{cityId}/stocks")]
    [EnableRateLimiting("write")]
    public async Task<IActionResult> UpdateStock(string cityId, [FromBody] UpdateStockRequest request)
    {
        if (!ValidIdRegex().IsMatch(cityId))
            return BadRequest(new { error = "Geçersiz il kimliği." });

        if (request.Delta == 0)
            return BadRequest(new { error = "Stok değişim miktarı 0 olamaz." });

        try
        {
            await repo.UpdateCityStockAsync(cityId, request);
            var updated = await repo.GetAllProvincesAsync();
            return Ok(updated);
        }
        catch (SqlException ex) when (ex.Number is >= 50000 and <= 50099)
        {
            return BadRequest(new { error = ex.Message });
        }
    }
}
