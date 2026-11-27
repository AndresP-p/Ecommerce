using ECommerce.Domain.Orders;
namespace ECommerce.Application.Orders;
public sealed class CreateOrder(IOrders orders, ICurrentBuyer buyer)
{
    public Task<Order> ExecuteAsync(Guid operationId, IReadOnlyList<OrderLine> lines, CancellationToken token, string? acceptedSignature = null)
    {
        var owner = buyer.Id;
        if (string.IsNullOrWhiteSpace(owner)) throw new BuyerRequiredException();
        if (operationId == Guid.Empty)
            throw new ArgumentException("Invalid order");
        if (acceptedSignature is not null && (acceptedSignature.Length != 64 ||
            acceptedSignature.Any(character => !char.IsAsciiHexDigitLower(character))))
            throw new ArgumentException("Invalid accepted price");
        // Snapshot before asynchronous infrastructure work; callers cannot alter accepted lines.
        return orders.CreateAsync(owner, operationId, OrderInput.Snapshot(lines), token, acceptedSignature);
    }
}
