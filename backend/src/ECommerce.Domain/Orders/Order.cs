namespace ECommerce.Domain.Orders;
public sealed record OrderLine(int ProductId, int Quantity);
public sealed record Order(int Id, string OwnerId, string Reference, string State);
