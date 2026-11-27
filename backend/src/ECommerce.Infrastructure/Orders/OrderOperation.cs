namespace ECommerce.Infrastructure.Orders;
public sealed class OrderOperation
{
    public string OwnerId { get; set; } = "";
    public Guid OperationId { get; set; }
    public string Fingerprint { get; set; } = "";
    public string State { get; set; } = "Pending";
    public int? OrderId { get; set; }
    public string? AcceptedSignature { get; set; }
    public List<OrderOperationLine> Lines { get; set; } = [];
    public DateTimeOffset CreatedAt { get; set; } = DateTimeOffset.UtcNow;
}
