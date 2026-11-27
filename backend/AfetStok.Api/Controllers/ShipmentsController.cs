using AfetStok.Api.Models;
using AfetStok.Api.Repositories;
using Microsoft.AspNetCore.Mvc;

namespace AfetStok.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
public sealed class ShipmentsController(DisasterStockRepository repo) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<List<AidShipmentDto>>> GetAll()
    {
        var list = await repo.GetShipmentsAsync();
        return Ok(list);
    }

    [HttpPost]
    public async Task<IActionResult> Create([FromBody] CreateShipmentRequest request)
    {
        var id = await repo.CreateShipmentAsync(request);
        var provinces = await repo.GetAllProvincesAsync();
        var shipments = await repo.GetShipmentsAsync();
        return Ok(new { shipmentId = id, provinces, shipments });
    }

    [HttpPatch("{shipmentId}/complete")]
    public async Task<IActionResult> Complete(string shipmentId)
    {
        await repo.CompleteShipmentAsync(shipmentId);
        var provinces = await repo.GetAllProvincesAsync();
        var shipments = await repo.GetShipmentsAsync();
        return Ok(new { provinces, shipments });
    }

    [HttpPatch("{shipmentId}/cancel")]
    public async Task<IActionResult> Cancel(string shipmentId)
    {
        await repo.CancelShipmentAsync(shipmentId);
        var provinces = await repo.GetAllProvincesAsync();
        var shipments = await repo.GetShipmentsAsync();
        return Ok(new { provinces, shipments });
    }
}
