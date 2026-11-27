using Microsoft.AspNetCore.OpenApi;
using Microsoft.OpenApi;

namespace ECommerce.WebApi.Documentation;

public sealed class StoreApiDocument(IHttpContextAccessor requests) : IOpenApiDocumentTransformer
{
    public Task TransformAsync(OpenApiDocument document, OpenApiDocumentTransformerContext context, CancellationToken token)
    {
        document.Info = new()
        {
            Title = "ECommerce API",
            Version = "v1",
            Description = "Catálogo, cuentas y pedidos. Los importes y estados definitivos proceden de Odoo."
        };
        var prefix = requests.HttpContext?.Request.PathBase.Value;
        document.Servers = [new OpenApiServer { Url = string.IsNullOrEmpty(prefix) ? "/" : prefix }];
        document.Components ??= new();
        document.Components.SecuritySchemes = new Dictionary<string, IOpenApiSecurityScheme>
        {
            ["Bearer"] = new OpenApiSecurityScheme
            {
                Type = SecuritySchemeType.Http,
                Scheme = "bearer",
                BearerFormat = "ASP.NET Core Identity opaque token",
                Description = "Access token de inicio/renovación de sesión. No es una clave de Odoo ni un JWT."
            }
        };
        return Task.CompletedTask;
    }
}
