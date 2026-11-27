namespace ECommerce.Application.Orders;

/// UTC instants: From is inclusive and Before is exclusive.
public sealed record OrderHistoryFilter(DateTimeOffset? From = null, DateTimeOffset? Before = null,
    string? Reference = null, string? State = null)
{
    public OrderHistoryFilter Validate(DateTimeOffset now)
    {
        var reference = Reference?.Trim();
        if (reference?.Length == 0) reference = null;
        if ((From.HasValue && From.Value.Ticks % TimeSpan.TicksPerSecond != 0) ||
            (Before.HasValue && Before.Value.Ticks % TimeSpan.TicksPerSecond != 0) ||
            From > now || Before > now.AddDays(1) ||
            (From.HasValue && Before.HasValue && From >= Before) ||
            reference?.Length > 64 || reference?.Any(char.IsControl) == true ||
            State is not (null or "draft" or "sent" or "sale" or "cancel"))
            throw new ArgumentException("Invalid order history filter");
        return this with { From = From?.ToUniversalTime(), Before = Before?.ToUniversalTime(), Reference = reference };
    }
}
