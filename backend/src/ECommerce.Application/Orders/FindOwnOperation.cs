using ECommerce.Domain.Orders;
namespace ECommerce.Application.Orders;

public interface IOrderOperationReader
{
    Task<OperationClaim?> ReadAsync(string ownerId, Guid operationId, CancellationToken token);
}
public sealed record OrderOperationStatus(Guid OperationId, string State, Order? Order);

public sealed class FindOwnOperation(IOrderOperationReader reader, IOrderOperations operations,
    IRemoteOrders remote, ICurrentBuyer buyer)
{
    public async Task<OrderOperationStatus?> ExecuteAsync(Guid operationId, CancellationToken token)
    {
        var owner = buyer.Id;
        if (string.IsNullOrWhiteSpace(owner)) throw new BuyerRequiredException();
        if (operationId == Guid.Empty) throw new ArgumentException("Invalid operation");
        var claim = await reader.ReadAsync(owner, operationId, token);
        if (claim is null) return null;
        if (claim.State == "Rejected") return new(operationId,"Rejected",null);
        var order = claim.State == "Confirmed" && claim.OrderId is { } id
            ? await remote.FindAsync(owner,id,token)
            : await remote.ResolveAsync(owner,operationId,token);
        if (order is null) return new(operationId,"Pending",null);
        if (order.OwnerId != owner || order.Id <= 0) throw new OperationConflictException();
        if (claim.State != "Confirmed") {
            if (order.State != "sale") return new(operationId,"Pending",null);
            await operations.ConfirmAsync(owner,operationId,order.Id,token);
        }
        return new(operationId,"Confirmed",order);
    }
}
