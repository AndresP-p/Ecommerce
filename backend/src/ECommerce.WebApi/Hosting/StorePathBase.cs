namespace ECommerce.WebApi.Hosting;

/// Explicit hosting configuration; forwarded headers cannot choose this prefix.
public static class StorePathBase
{
    public static PathString Parse(string? configured)
    {
        if (string.IsNullOrEmpty(configured) || configured == "/") return PathString.Empty;
        if (configured.Length > 200 || configured[0] != '/' ||
            configured.Split('/').Skip(1).Any(segment => segment.Length == 0 ||
                segment.Any(c => !(char.IsAsciiLetterOrDigit(c) || c is '-' or '_'))))
            throw new InvalidOperationException("Hosting:PathBase must be a slash-prefixed path of letters, digits, hyphens or underscores, without a trailing slash.");
        return new PathString(configured);
    }

    public static void UseStorePathBase(this WebApplication app, PathString prefix)
    {
        if (prefix.HasValue)
        {
            app.Use(async (context, next) =>
            {
                // Keep the unprefixed liveness endpoint for the local supervisor.
                if (context.Request.Path != "/health/live" &&
                    !context.Request.Path.StartsWithSegments(prefix))
                {
                    context.Response.StatusCode = StatusCodes.Status404NotFound;
                    return;
                }
                await next(context);
            });
            app.UsePathBase(prefix);
        }
        // Minimal API routing must see Path after UsePathBase has extracted it.
        app.UseRouting();
    }
}
