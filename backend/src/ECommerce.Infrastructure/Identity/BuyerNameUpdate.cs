namespace ECommerce.Infrastructure.Identity;

public sealed class BuyerNameUpdate
{
    public required string OwnerId { get; init; }
    public Guid Revision { get; set; }
    public long RetryAfterUtcTicks { get; set; }
}
