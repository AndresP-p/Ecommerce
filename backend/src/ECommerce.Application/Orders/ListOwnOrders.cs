using ECommerce.Domain.Orders;
namespace ECommerce.Application.Orders;

public sealed class ListOwnOrders(IPurchaseHistory history, ICurrentBuyer buyer, TimeProvider? clock = null)
{
    public async Task<OrderHistoryPage> ExecuteAsync(int offset, int limit, CancellationToken token, OrderHistoryFilter? filter = null)
    {
        var owner = buyer.Id;
        if (string.IsNullOrWhiteSpace(owner)) throw new BuyerRequiredException();
        if (offset is < 0 or > 10000 || limit is < 1 or > 50) throw new ArgumentOutOfRangeException(nameof(offset));
        filter = (filter ?? new()).Validate((clock ?? TimeProvider.System).GetUtcNow());
        var page = await history.ListAsync(owner, offset, limit, token, filter);
        if (page.TotalCount < 0 || page.Items.Count > limit || page.TotalCount < page.Items.Count ||
            page.Items.Any(order => order.OwnerId != owner || order.Id <= 0) ||
            page.Items.Select(order => order.Id).Distinct().Count() != page.Items.Count)
            throw new OrderProviderUnavailableException();
        return page;
    }
}
