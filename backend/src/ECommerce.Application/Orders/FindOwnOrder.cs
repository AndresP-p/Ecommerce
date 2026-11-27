using ECommerce.Domain.Orders;
namespace ECommerce.Application.Orders;
public sealed class FindOwnOrder(IOrders orders, ICurrentBuyer buyer)
{
    public async Task<Order?> ExecuteAsync(int orderId, CancellationToken token)
    {
        var owner = buyer.Id;
        if (string.IsNullOrWhiteSpace(owner)) throw new BuyerRequiredException();
        if (orderId <= 0) throw new ArgumentOutOfRangeException(nameof(orderId));
        var order = await orders.FindAsync(owner, orderId, token);
        // Defense in depth: a faulty adapter must not disclose another owner's order.
        return order?.OwnerId == owner && order.Id == orderId ? order : null;
    }
}
