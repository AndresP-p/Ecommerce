using Microsoft.AspNetCore.Authorization;

namespace ECommerce.WebApi.Security;

public static class HttpSecurity
{
    public const long MaxRequestBodyBytes = 64 * 1024;

    public static IApplicationBuilder UseStoreHttpSecurity(this IApplicationBuilder app) => app.Use(async (context, next) =>
    {
        context.Response.OnStarting(() =>
        {
            // Routing may occur after this middleware (for example after PathBase).
            var endpoint = context.GetEndpoint();
            var sensitive = endpoint?.Metadata.GetMetadata<SensitiveResponse>() is not null ||
                endpoint?.Metadata.GetOrderedMetadata<IAuthorizeData>().Count > 0;
            context.Response.Headers.XContentTypeOptions = "nosniff";
            if (sensitive)
            {
                context.Response.Headers.CacheControl = "no-store";
                context.Response.Headers.Pragma = "no-cache";
            }
            return Task.CompletedTask;
        });
        await next(context);
    });
}
