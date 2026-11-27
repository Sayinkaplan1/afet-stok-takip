using AfetStok.Api.Models;
using AfetStok.Api.Repositories;
using Microsoft.AspNetCore.Mvc;

namespace AfetStok.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
public sealed class ProvincesController(DisasterStockRepository repo) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<List<ProvinceStockSummaryDto>>> GetAll()
    {
        var provinces = await repo.GetAllProvincesAsync();
        return Ok(provinces);
    }

    [HttpPatch("{cityId}/stocks")]
    public async Task<IActionResult> UpdateStock(string cityId, [FromBody] UpdateStockRequest request)
    {
        await repo.UpdateCityStockAsync(cityId, request);
        var updated = await repo.GetAllProvincesAsync();
        return Ok(updated);
    }
}
