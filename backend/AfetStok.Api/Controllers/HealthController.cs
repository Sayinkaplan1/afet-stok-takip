using AfetStok.Api.Repositories;
using Microsoft.AspNetCore.Mvc;

namespace AfetStok.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
public sealed class HealthController(DisasterStockRepository repo) : ControllerBase
{
    [HttpGet]
    public async Task<IActionResult> Get(CancellationToken ct)
    {
        try
        {
            var dbOk = await repo.CanConnectAsync(ct);
            return Ok(new { status = "ok", database = dbOk ? "connected" : "disconnected", engine = "SQL Server (T-SQL)" });
        }
        catch (Exception ex)
        {
            return StatusCode(503, new { status = "degraded", database = "error", message = ex.Message });
        }
    }
}
