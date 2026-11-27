namespace ECommerce.Infrastructure.Identity;

public sealed class RefreshTokenRedemption
{
    public required string TokenHash { get; set; }
    public required string OwnerId { get; set; }
    public long ExpiresUtcTicks { get; set; }
}
