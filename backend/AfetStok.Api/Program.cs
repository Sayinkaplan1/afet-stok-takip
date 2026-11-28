using System.Threading.RateLimiting;
using AfetStok.Api.Data;
using AfetStok.Api.Repositories;

var builder = WebApplication.CreateBuilder(args);

// İstek gövde boyutu üst sınırı (64 KB — aşırı büyük payload DoS koruması)
builder.WebHost.ConfigureKestrel(options =>
{
    options.Limits.MaxRequestBodySize = 64 * 1024;
});

builder.Services.AddControllers();
builder.Services.AddOpenApi();

// Sıkı CORS politikası: Yalnızca sayinkaplan.com, afet.sayinkaplan.com ve kendi Pages/yerel adreslerimiz
var configuredOrigins = builder.Configuration
    .GetSection("Cors:AllowedOrigins")
    .Get<string[]>() ?? [];

var allowedOrigins = new HashSet<string>(
    [
        "https://sayinkaplan.com",
        "https://www.sayinkaplan.com",
        "https://afet.sayinkaplan.com",
        "https://afet-stok-takip.pages.dev",
        "https://sayinkaplan-portfolio.pages.dev",
    ],
    StringComparer.OrdinalIgnoreCase
);

if (builder.Environment.IsDevelopment())
{
    allowedOrigins.Add("http://localhost:5173");
    allowedOrigins.Add("http://127.0.0.1:5173");
    allowedOrigins.Add("http://localhost:5174");
}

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
            .SetIsOriginAllowed(origin => allowedOrigins.Contains(origin.TrimEnd('/')))
            .WithMethods("GET", "POST", "PATCH", "OPTIONS")
            .WithHeaders("Content-Type", "Accept", "Authorization");
    });
});

// Yerleşik IP bazlı Rate Limiting (Spam / Bot / DoS koruması)
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;

    static string ResolveClientIp(HttpContext ctx)
    {
        var cfIp = ctx.Request.Headers["CF-Connecting-IP"].FirstOrDefault();
        if (!string.IsNullOrWhiteSpace(cfIp)) return cfIp.Trim();
        var fwd = ctx.Request.Headers["X-Forwarded-For"].FirstOrDefault()?.Split(',')[0];
        if (!string.IsNullOrWhiteSpace(fwd)) return fwd.Trim();
        return ctx.Connection.RemoteIpAddress?.ToString() ?? "unknown";
    }

    options.AddPolicy("read", ctx => RateLimitPartition.GetFixedWindowLimiter(
        partitionKey: $"r:{ResolveClientIp(ctx)}",
        factory: _ => new FixedWindowRateLimiterOptions
        {
            PermitLimit = 90,
            Window = TimeSpan.FromMinutes(1),
            QueueLimit = 0,
        }));

    options.AddPolicy("write", ctx => RateLimitPartition.GetFixedWindowLimiter(
        partitionKey: $"w:{ResolveClientIp(ctx)}",
        factory: _ => new FixedWindowRateLimiterOptions
        {
            PermitLimit = 25,
            Window = TimeSpan.FromMinutes(1),
            QueueLimit = 0,
        }));
});

builder.Services.AddSingleton<ISqlConnectionFactory, SqlConnectionFactory>();
builder.Services.AddScoped<DisasterStockRepository>();

var app = builder.Build();

// Global hata yakalayıcı: Canlı ortamda stack trace / SQL detaylarını asla dışarı sızdırmaz
app.UseExceptionHandler(errorApp =>
{
    errorApp.Run(async context =>
    {
        context.Response.StatusCode = StatusCodes.Status500InternalServerError;
        context.Response.ContentType = "application/json; charset=utf-8";
        await context.Response.WriteAsJsonAsync(new
        {
            error = "İstek işlenirken beklenmeyen bir sunucu hatası oluştu.",
        });
    });
});

// Güvenlik HTTP başlıkları
app.Use(async (context, next) =>
{
    context.Response.Headers["X-Content-Type-Options"] = "nosniff";
    context.Response.Headers["X-Frame-Options"] = "DENY";
    context.Response.Headers["Referrer-Policy"] = "strict-origin-when-cross-origin";
    context.Response.Headers["Permissions-Policy"] = "geolocation=(), microphone=(), camera=()";
    await next();
});

if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();
}

app.UseCors("AfetStokCors");
app.UseRateLimiter();

app.MapGet("/", () => Results.Ok(new
{
    service = "Afet Stok Atlası API",
    status = "running",
    endpoints = new[] { "/api/health", "/api/provinces", "/api/shipments" }
}));

app.MapControllers();

app.Run();
