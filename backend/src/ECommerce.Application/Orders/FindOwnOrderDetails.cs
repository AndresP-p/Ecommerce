using ECommerce.Domain.Orders;
namespace ECommerce.Application.Orders;

public sealed class FindOwnOrderDetails(IPurchaseHistory history, ICurrentBuyer buyer)
{
    public async Task<OrderDetails?> ExecuteAsync(int id, CancellationToken token)
    {
        var owner = buyer.Id;
        if (string.IsNullOrWhiteSpace(owner)) throw new BuyerRequiredException();
        if (id <= 0) throw new ArgumentOutOfRangeException(nameof(id));
        var detail = await history.FindAsync(owner, id, token);
        return detail?.Header.OwnerId == owner && detail.Header.Id == id ? detail : null;
    }
}
