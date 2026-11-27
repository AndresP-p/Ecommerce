using ECommerce.Domain.Orders;
namespace ECommerce.Application.Orders;

public sealed class RetryAcceptedOrder(IOrderOperationReader reader, CreateOrder create, ICurrentBuyer buyer)
{
    public async Task<Order?> ExecuteAsync(Guid operationId, CancellationToken token)
    {
        var owner=buyer.Id;
        if (string.IsNullOrWhiteSpace(owner)) throw new BuyerRequiredException();
        if (operationId == Guid.Empty) throw new ArgumentException("Invalid operation");
        var claim=await reader.ReadAsync(owner,operationId,token);
        if (claim is null) return null;
        var acceptance=claim.Acceptance ?? throw new OperationConflictException();
        // Initial acceptance was committed before the first remote request.
        // The caller supplies neither a new cart nor a replacement price.
        return await create.ExecuteAsync(operationId,acceptance.Lines,token,acceptance.Signature);
    }
}
