using ECommerce.Domain.Orders;
namespace ECommerce.Application.Orders;

public interface IPurchaseHistory
{
    Task<OrderHistoryPage> ListAsync(string ownerId, int offset, int limit, CancellationToken token, OrderHistoryFilter? filter = null);
    Task<OrderDetails?> FindAsync(string ownerId, int orderId, CancellationToken token);
}
