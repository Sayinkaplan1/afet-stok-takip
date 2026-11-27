using AfetStok.Api.Data;
using AfetStok.Api.Repositories;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddControllers();
builder.Services.AddOpenApi();

// Yerel geliştirme + sayinkaplan.com canlı domainleri + Azure App Service ortam değişkeni CORS desteği
var configuredOrigins = builder.Configuration
    .GetSection("Cors:AllowedOrigins")
    .Get<string[]>() ?? [];

var allowedOrigins = new HashSet<string>(
    [
        "http://localhost:5173",
        "http://127.0.0.1:5173",
        "https://sayinkaplan.com",
        "https://www.sayinkaplan.com",
        "https://afet.sayinkaplan.com",
    ],
    StringComparer.OrdinalIgnoreCase
);

foreach (var origin in configuredOrigins)
{
    if (!string.IsNullOrWhiteSpace(origin))
        allowedOrigins.Add(origin.Trim().TrimEnd('/'));
}

builder.Services.AddCors(options =>
{
    options.AddPolicy("AfetStokCors", policy =>
    {
        policy
            .SetIsOriginAllowed(origin =>
                allowedOrigins.Contains(origin.TrimEnd('/'))
                || origin.EndsWith(".pages.dev", StringComparison.OrdinalIgnoreCase)
                || origin.EndsWith(".workers.dev", StringComparison.OrdinalIgnoreCase)
            )
            .AllowAnyHeader()
            .AllowAnyMethod();
    });
});

builder.Services.AddSingleton<ISqlConnectionFactory, SqlConnectionFactory>();
builder.Services.AddScoped<DisasterStockRepository>();

var app = builder.Build();

if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
}

app.UseCors("AfetStokCors");
app.MapGet("/", () => Results.Ok(new
{
    service = "Afet Stok Atlası API",
    status = "running",
    endpoints = new[] { "/api/health", "/api/provinces", "/api/shipments" }
}));
app.MapControllers();

app.Run();
