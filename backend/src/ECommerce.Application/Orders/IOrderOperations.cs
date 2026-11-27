using ECommerce.Domain.Orders;
namespace ECommerce.Application.Orders;
public sealed record AcceptedOrder(string Signature, IReadOnlyList<OrderLine> Lines);
public sealed record OperationClaim(bool Acquired, string State, int? OrderId, AcceptedOrder? Acceptance = null);
public sealed class OperationConflictException : Exception { }
public interface IOrderOperations
{
    Task RejectAsync(string ownerId, Guid operationId, CancellationToken token);
    Task MarkUnknownAsync(string ownerId, Guid operationId, CancellationToken token);
    Task ConfirmAsync(string ownerId, Guid operationId, int orderId, CancellationToken token);
    Task<OperationClaim> BeginAsync(string ownerId, Guid operationId, string fingerprint, CancellationToken token, AcceptedOrder? acceptance = null);
}
