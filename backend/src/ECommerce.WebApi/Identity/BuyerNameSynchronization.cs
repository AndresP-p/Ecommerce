using System.Security.Claims;
using System.Text.Json;
using ECommerce.Application.Orders;
using ECommerce.Infrastructure.Identity;
using ECommerce.Infrastructure.Odoo;
using Microsoft.EntityFrameworkCore;

namespace ECommerce.WebApi.Identity;

internal sealed class BuyerNameSynchronization(
    IServiceScopeFactory scopes, ILogger<BuyerNameSynchronization> logger) : BackgroundService
{
    private static readonly TimeProvider Clock = TimeProvider.System;

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromSeconds(5), Clock);
        while (await timer.WaitForNextTickAsync(stoppingToken))
        {
            try
            {
                await DeliverBatchAsync(stoppingToken);
            }
            catch (Exception error) when (!stoppingToken.IsCancellationRequested)
            {
                logger.LogWarning("Buyer name synchronization failed ({ErrorType}).", error.GetType().Name);
            }
        }
    }

    private async Task DeliverBatchAsync(CancellationToken token)
    {
        await using var scope = scopes.CreateAsyncScope();
        var db = scope.ServiceProvider.GetRequiredService<BuyerDbContext>();
        var buyers = scope.ServiceProvider.GetRequiredService<IOdooBuyerDirectory>();
        var rpc = scope.ServiceProvider.GetRequiredService<OdooRpc>();
        var now = Clock.GetUtcNow().UtcTicks;
        var pending = await db.BuyerNameUpdates.AsNoTracking()
            .Where(row => row.RetryAfterUtcTicks <= now)
            .OrderBy(row => row.RetryAfterUtcTicks).ThenBy(row => row.OwnerId)
            .Select(row => new {
                row.OwnerId,
                row.Revision,
                Name = db.UserClaims.Where(claim => claim.UserId == row.OwnerId && claim.ClaimType == ClaimTypes.GivenName)
                    .OrderBy(claim => claim.Id).Select(claim => claim.ClaimValue).FirstOrDefault()
            }).Take(8).ToListAsync(token);

        foreach (var update in pending)
        {
            var revision = db.BuyerNameUpdates.Where(row => row.OwnerId == update.OwnerId && row.Revision == update.Revision);
            try
            {
                var partner = await buyers.GetPartnerAsync(update.OwnerId, token);
                if (update.Name is { } name)
                {
                    using var result = await rpc.CallAsync("res.partner", "mobile_update_buyer_name",
                        new { partner_id = partner, owner_id = update.OwnerId, name }, token);
                    if (result.RootElement.ValueKind != JsonValueKind.True)
                        throw new OdooRpcException();
                }
                await revision.ExecuteDeleteAsync(token);
            }
            catch (Exception error) when (error is OdooRpcException or BuyerProvisioningPendingException or OperationConflictException)
            {
                var retryAt = Clock.GetUtcNow().AddMinutes(1).UtcTicks;
                await revision.ExecuteUpdateAsync(setters => setters.SetProperty(row => row.RetryAfterUtcTicks, retryAt), token);
                logger.LogWarning("Odoo contact name update will be retried ({ErrorType}).", error.GetType().Name);
            }
        }
    }
}
