using ECommerce.Domain.Orders;
namespace ECommerce.Application.Orders;
public interface IRemoteOrders
{
    // Requires provider-side atomic idempotency: identical key/body never creates twice.
    Task<Order> CreateAsync(string ownerId, Guid operationId, IReadOnlyList<OrderLine> lines, CancellationToken token, string? acceptedSignature = null);
    Task<Order?> ResolveAsync(string ownerId, Guid operationId, CancellationToken token);
    Task<Order?> FindAsync(string ownerId, int orderId, CancellationToken token);
}
public sealed class OrderRejectedException : Exception { }
public sealed class OrderPriceChangedException : Exception { }
public sealed class OrderBusyException : Exception { }
public sealed class OrderProviderUnavailableException : Exception { }
public sealed class OrderPendingException(Guid operationId) : Exception
{
    public Guid OperationId { get; } = operationId;
}
