namespace ECommerce.Infrastructure.Orders;

public sealed class OrderOperationLine
{
    public string OwnerId { get; set; } = "";
    public Guid OperationId { get; set; }
    public int ProductId { get; set; }
    public int Quantity { get; set; }
}
