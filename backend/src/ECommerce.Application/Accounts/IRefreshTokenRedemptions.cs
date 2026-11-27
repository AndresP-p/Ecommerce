namespace ECommerce.Application.Accounts;

public interface IRefreshTokenRedemptions
{
    Task<bool> TryRedeemAsync(string ownerId, string tokenHash, long expiresUtcTicks, long nowUtcTicks, CancellationToken token);
}
