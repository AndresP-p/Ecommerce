using ECommerce.Application.Accounts;
using Microsoft.EntityFrameworkCore;

namespace ECommerce.Infrastructure.Identity;

public sealed class SqliteRefreshTokenRedemptions(BuyerDbContext database) : IRefreshTokenRedemptions
{
    public async Task<bool> TryRedeemAsync(string ownerId, string tokenHash, long expiresUtcTicks, long nowUtcTicks, CancellationToken token)
    {
        if (string.IsNullOrWhiteSpace(ownerId) || ownerId.Length > 128) throw new ArgumentException("Invalid owner.");
        if (tokenHash.Length != 64 || tokenHash.Any(c => !(c is >= '0' and <= '9' or >= 'A' and <= 'F')))
            throw new ArgumentException("Invalid token fingerprint.");
        if (expiresUtcTicks <= nowUtcTicks) throw new ArgumentOutOfRangeException(nameof(expiresUtcTicks));
        await database.Database.ExecuteSqlInterpolatedAsync($"DELETE FROM RefreshTokenRedemptions WHERE ExpiresUtcTicks <= {nowUtcTicks}", token);
        // A unique key arbitrates across concurrent requests and API processes.
        var inserted = await database.Database.ExecuteSqlInterpolatedAsync(
            $"INSERT INTO RefreshTokenRedemptions (TokenHash,OwnerId,ExpiresUtcTicks) VALUES ({tokenHash},{ownerId},{expiresUtcTicks}) ON CONFLICT(TokenHash) DO NOTHING", token);
        return inserted == 1;
    }
}
