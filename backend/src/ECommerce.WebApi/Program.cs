using ECommerce.WebApi.Documentation;
using ECommerce.WebApi.Hosting;
using ECommerce.WebApi.Security;
using ECommerce.Domain.Catalog;
using System.Threading.RateLimiting;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using ECommerce.Infrastructure.Identity;
using ECommerce.WebApi.Identity;
using ECommerce.Application.Catalog;
using ECommerce.Infrastructure.Odoo;
using ECommerce.Application.Orders;
using ECommerce.WebApi.Orders;
using ECommerce.Infrastructure.Orders;
var builder = WebApplication.CreateBuilder(args);
builder.Logging.AddFilter("Microsoft.AspNetCore.Hosting.Diagnostics",LogLevel.None);
builder.Logging.AddJsonConsole(options=>
{
    options.UseUtcTimestamp=true;
    options.TimestampFormat="yyyy-MM-dd'T'HH:mm:ss.fff'Z'";
    options.IncludeScopes=false;
});
var pathBase = StorePathBase.Parse(builder.Configuration["Hosting:PathBase"]);
var trustedProxy = StoreProxy.CreateOptions(builder.Configuration["Hosting:TrustedProxy"]);
var publicPreview = builder.Configuration.GetValue<bool>("Hosting:PublicPreview");
using var dataProtectionCertificates = builder.ConfigureStoreDataProtection();
builder.WebHost.ConfigureKestrel(options => options.Limits.MaxRequestBodySize = HttpSecurity.MaxRequestBodyBytes);
string Required(string name) => builder.Configuration[name] is { Length: > 0 } value ? value : throw new InvalidOperationException($"Missing configuration: {name}");
var address = new Uri(Required("Odoo:BaseUrl"));
if (!address.IsAbsoluteUri || !string.IsNullOrEmpty(address.UserInfo) || !string.IsNullOrEmpty(address.Query) || !string.IsNullOrEmpty(address.Fragment)
    || (address.Scheme != "https" && !(builder.Environment.IsDevelopment() && address.Scheme == "http" && address.IsLoopback)))
    throw new InvalidOperationException("Odoo URL must use HTTPS; development permits loopback HTTP.");
var database = Required("Odoo:Database");
var apiKey = Required("Odoo:ApiKey");
builder.Services.AddProblemDetails();
builder.Services.AddExceptionHandler<StoreExceptionHandler>();
builder.Services.AddOpenApi(options =>
{
    options.AddDocumentTransformer<StoreApiDocument>();
    options.AddOperationTransformer<StoreApiSecurity>();
});
var identityDatabase = Required("Identity:ConnectionString");
builder.Services.AddDbContext<BuyerDbContext>(options => options.UseSqlite(identityDatabase));
builder.Services.AddIdentityApiEndpoints<IdentityUser>(options =>
{
    options.User.RequireUniqueEmail = true;
    options.Password.RequiredLength = 12;
    options.Lockout.MaxFailedAccessAttempts = 5;
    options.Lockout.DefaultLockoutTimeSpan = TimeSpan.FromMinutes(15);
}).AddEntityFrameworkStores<BuyerDbContext>();
builder.Services.AddAuthorization(options =>
{
    options.DefaultPolicy = new Microsoft.AspNetCore.Authorization.AuthorizationPolicyBuilder()
        .RequireAuthenticatedUser()
        .RequireAssertion(async context => context.Resource is HttpContext http &&
            await http.RequestServices.GetRequiredService<SignInManager<IdentityUser>>().ValidateSecurityStampAsync(context.User) is not null)
        .Build();
});
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    if (publicPreview)
        options.GlobalLimiter = PartitionedRateLimiter.Create<HttpContext, string>(_ =>
            RateLimitPartition.GetConcurrencyLimiter("public-preview", _ => new ConcurrencyLimiterOptions
            {
                PermitLimit = 16,
                QueueLimit = 0
            }));
    options.AddPolicy("identity", context => RateLimitPartition.GetFixedWindowLimiter(
        context.Connection.RemoteIpAddress?.ToString() ?? "unknown",
        _ => new FixedWindowRateLimiterOptions
        {
            PermitLimit = 30,
            Window = TimeSpan.FromMinutes(1),
            QueueLimit = 0,
            AutoReplenishment = true
        }));
    options.OnRejected = async (context, token) =>
    {
        if (context.Lease.TryGetMetadata(MetadataName.RetryAfter, out var retry))
            context.HttpContext.Response.Headers.RetryAfter = Math.Ceiling(retry.TotalSeconds).ToString(System.Globalization.CultureInfo.InvariantCulture);
        await context.HttpContext.Response.WriteAsJsonAsync(new { message = "Demasiadas solicitudes. Inténtalo más tarde." }, cancellationToken: token);
    };
});
builder.Services.AddHttpClient("odoo", client =>
{
    client.BaseAddress = new Uri(address.AbsoluteUri.TrimEnd('/') + "/");
    client.Timeout = TimeSpan.FromSeconds(15);
    client.MaxResponseContentBufferSize = 2 * 1024 * 1024;
}).ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false });
builder.Services.AddScoped<ICatalog>(services => new OdooCatalog(services.GetRequiredService<IHttpClientFactory>().CreateClient("odoo"), database, apiKey));
builder.Services.AddScoped<ListProducts>();
builder.Services.AddScoped<FindProduct>();
builder.Services.AddScoped<ListCategories>();
builder.Services.AddScoped<IProductImages, OdooProductImages>();
builder.Services.AddScoped<FindProductImage>();
builder.Services.AddHttpContextAccessor();
builder.Services.AddScoped<ICurrentBuyer, HttpCurrentBuyer>();
builder.Services.AddScoped<ECommerce.Application.Accounts.IRefreshTokenRedemptions, SqliteRefreshTokenRedemptions>();
builder.Services.AddHttpClient("stripe", client =>
{
    client.BaseAddress = new Uri("https://api.stripe.com/");
    client.Timeout = TimeSpan.FromSeconds(20);
});
var stripeSecret = builder.Configuration["Stripe:SecretKey"] ?? "";
builder.Services.AddScoped(services => new ECommerce.WebApi.Payments.StripeCheckout(
    services.GetRequiredService<IHttpClientFactory>().CreateClient("stripe"), stripeSecret));
builder.Services.AddScoped(services => new OdooRpc(services.GetRequiredService<IHttpClientFactory>().CreateClient("odoo"), database, apiKey));
builder.Services.AddScoped<SqliteOdooBuyerDirectory>();
builder.Services.AddScoped<IOdooBuyerDirectory>(services => services.GetRequiredService<SqliteOdooBuyerDirectory>());
builder.Services.AddHostedService<BuyerNameSynchronization>();
builder.Services.AddScoped<IPurchaseHistory, OdooPurchaseHistory>();
builder.Services.AddScoped<ListOwnOrders>();
builder.Services.AddScoped<FindOwnOrderDetails>();
builder.Services.AddScoped<IOrderQuotes, OdooOrderQuotes>();
builder.Services.AddScoped<QuoteOrder>();
builder.Services.AddScoped<QuoteAcceptance>();
builder.Services.AddScoped<SqliteOrderOperations>();
builder.Services.AddScoped<IOrderOperations>(services => services.GetRequiredService<SqliteOrderOperations>());
builder.Services.AddScoped<IOrderOperationReader>(services => services.GetRequiredService<SqliteOrderOperations>());
builder.Services.AddScoped<IRemoteOrders, OdooRemoteOrders>();
builder.Services.AddScoped<IOrders, CoordinatedOrders>();
builder.Services.AddScoped<CreateOrder>();
builder.Services.AddScoped<FindOwnOperation>();
builder.Services.AddScoped<RetryAcceptedOrder>();
var app = builder.Build();
app.VerifyStoreDataProtection();
if (app.Configuration.GetValue<bool>("DataProtection:RotateKeyOnce"))
{
    try
    {
        app.RotateStoreDataProtectionKey();
        Console.WriteLine("Data Protection key rotated. No HTTP server was started.");
    }
    finally { await app.DisposeAsync(); }
    return;
}
if (trustedProxy is not null) app.UseForwardedHeaders(trustedProxy);
app.UseExceptionHandler(new ExceptionHandlerOptions
{
    StatusCodeSelector = error => error is BadHttpRequestException badRequest
        ? badRequest.StatusCode : StatusCodes.Status500InternalServerError
});
app.UseStatusCodePages();
app.UseStoreHttpSecurity();
app.UseStoreRequestDiagnostics();
app.UseStorePathBase(pathBase);
app.UseAuthentication();
app.UseAuthorization();
app.UseRateLimiter();
app.Use(async (context, next) =>
{
    if (context.User.Identity?.IsAuthenticated == true &&
        context.GetEndpoint()?.Metadata.GetMetadata<Microsoft.AspNetCore.Authorization.IAuthorizeData>() is not null)
    {
        var users = context.RequestServices.GetRequiredService<UserManager<IdentityUser>>();
        var buyer = context.RequestServices.GetRequiredService<SqliteOdooBuyerDirectory>();
        var denied = await AccountEndpoints.CheckBuyerAccessAsync(
            buyer, users.GetUserId(context.User), context.RequestAborted);
        if (denied is not null)
        {
            await denied.ExecuteAsync(context);
            return;
        }
    }
    await next(context);
});
if (builder.Environment.IsDevelopment() && builder.Configuration.GetValue<bool>("Identity:Initialize"))
{
    using var scope = app.Services.CreateScope();
    await scope.ServiceProvider.GetRequiredService<BuyerDbContext>().Database.MigrateAsync();
}
if (app.Environment.IsDevelopment() && !publicPreview) app.MapOpenApi();
app.MapAccounts();
app.MapOrderHistory();
app.MapCheckout();
ECommerce.WebApi.Payments.StripeEndpoints.MapStripePayments(app);
app.MapGet("/health/live", () => Results.Ok(new { status = "alive" })).ExcludeFromDescription();
app.MapGet("/health/ready", StoreReadiness.CheckAsync)
    .WithMetadata(new SensitiveResponse()).ExcludeFromDescription();
app.MapGet("/api/products", async (int? offset, int? limit, int? categoryId, string? search, int? afterId, int? templateId, ListProducts useCase, CancellationToken token) =>
{
    try { return Results.Ok(await useCase.ExecuteAsync(offset ?? 0, limit ?? 20, token, categoryId, search, afterId, templateId)); }
    catch (ArgumentOutOfRangeException) { return Results.Problem(statusCode: 400, title: "Filtros inválidos", detail: "Offset: 0–10000. Limit: 1–50. Categoría y modelo con ID positivo. Búsqueda de hasta 120 caracteres, sin caracteres de control."); }
    catch (CatalogUnavailableException) { return Results.Problem(statusCode: 503, title: "Catálogo temporalmente no disponible"); }
}).Produces<IReadOnlyList<Product>>().Document("ListProducts", "Consultar productos por nombre, código y categoría", 400, 503);
app.MapGet("/api/products/{id:int}", async (int id, FindProduct useCase, CancellationToken token) =>
{
    if (id <= 0) return Results.Problem(statusCode: 400, title: "Producto inválido");
    try
    {
        var product = await useCase.ExecuteAsync(id, token);
        return product is null ? Results.NotFound() : Results.Ok(product);
    }
    catch (CatalogUnavailableException)
    {
        return Results.Problem(statusCode: 503, title: "Producto temporalmente no disponible");
    }
}).Produces<Product>().Document("FindProduct", "Consultar un producto", 400, 404, 503);
app.MapGet("/api/categories", async (int? afterId, int? limit, ListCategories useCase, CancellationToken token) =>
{
    try { return Results.Ok(await useCase.ExecuteAsync(token,afterId,limit ?? 100)); }
    catch (ArgumentOutOfRangeException) { return Results.Problem(statusCode: 400, title: "Página de categorías inválida"); }
    catch (CatalogUnavailableException) { return Results.Problem(statusCode: 503, title: "Categorías temporalmente no disponibles"); }
}).Produces<IReadOnlyList<Category>>().Document("ListCategories", "Consultar categorías", 400, 503);
app.MapGet("/api/products/{id:int}/image", async (int id, int? photoId, FindProductImage useCase, HttpContext context, CancellationToken token) =>
{
    if (id <= 0 || photoId is <= 0) return Results.Problem(statusCode: 400, title: "Producto o fotografía inválidos");
    context.Response.Headers.CacheControl = "no-store";
    try
    {
        var image = await useCase.ExecuteAsync(id, token, photoId);
        return image is null ? Results.NotFound() : Results.File(image.Content.ToArray(), image.ContentType);
    }
    catch (CatalogUnavailableException)
    {
        return Results.Problem(statusCode: 503, title: "Fotografía temporalmente no disponible");
    }
}).Produces(200, contentType: "image/png", additionalContentTypes: ["image/jpeg", "image/webp"]).Document("FindProductImage", "Consultar fotografía de producto", 400, 404, 503);
app.Run();
