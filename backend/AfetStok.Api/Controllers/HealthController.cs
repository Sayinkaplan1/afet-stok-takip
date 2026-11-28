using AfetStok.Api.Repositories;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace AfetStok.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
public sealed class HealthController(DisasterStockRepository repo, IHostEnvironment env) : ControllerBase
{
    [HttpGet]
    [EnableRateLimiting("read")]
    public async Task<IActionResult> Get(CancellationToken ct)
    {
        try
        {
            var dbOk = await repo.CanConnectAsync(ct);
            return Ok(new { status = "ok", database = dbOk ? "connected" : "disconnected", engine = "SQL Server (T-SQL)" });
        }
        catch (Exception ex)
        {
            return StatusCode(
                503,
                env.IsDevelopment()
                    ? new { status = "degraded", database = "error", message = ex.Message }
                    : new { status = "degraded", database = "unavailable", message = "Veritabanı bağlantısı geçici olarak kullanılamıyor." }
            );
        }
    }
}
