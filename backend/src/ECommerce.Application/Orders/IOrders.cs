using ECommerce.Domain.Orders;
namespace ECommerce.Application.Orders;
// Implementations must persist operation identity and reconcile uncertain outcomes.
public interface IOrders
{
    Task<Order> CreateAsync(string ownerId, Guid operationId, IReadOnlyList<OrderLine> lines, CancellationToken token, string? acceptedSignature = null);
    Task<Order?> FindAsync(string ownerId, int orderId, CancellationToken token);
}
public interface ICurrentBuyer { string? Id { get; } }
public sealed class BuyerRequiredException : Exception { }
