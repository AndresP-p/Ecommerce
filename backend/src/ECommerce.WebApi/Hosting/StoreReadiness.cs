using ECommerce.Application.Catalog;
using ECommerce.Infrastructure.Identity;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;

namespace ECommerce.WebApi.Hosting;

internal static class StoreReadiness
{
    public static async Task<IResult> CheckAsync(
        BuyerDbContext database, ListCategories categories, CancellationToken requestAborted)
    {
        using var deadline = CancellationTokenSource.CreateLinkedTokenSource(requestAborted);
        deadline.CancelAfter(TimeSpan.FromSeconds(4));
        try
        {
            if (!await database.Database.CanConnectAsync(deadline.Token) ||
                (await database.Database.GetPendingMigrationsAsync(deadline.Token)).Any())
                return Unavailable();

            await categories.ExecuteAsync(deadline.Token, limit: 1);
            return Results.Ok(new { status = "ready" });
        }
        catch (Exception error) when (error is SqliteException or CatalogUnavailableException ||
            error is OperationCanceledException && !requestAborted.IsCancellationRequested)
        {
            return Unavailable();
        }
    }

    private static IResult Unavailable() =>
        Results.Json(new { status = "not_ready" }, statusCode: StatusCodes.Status503ServiceUnavailable);
}
