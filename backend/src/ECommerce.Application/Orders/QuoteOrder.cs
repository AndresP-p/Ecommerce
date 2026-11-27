using ECommerce.Domain.Orders;
namespace ECommerce.Application.Orders;

public sealed class QuoteOrder(IOrderQuotes quotes, ICurrentBuyer buyer)
{
    public Task<OrderQuote> ExecuteAsync(IReadOnlyList<OrderLine> lines, CancellationToken token)
    {
        var owner = buyer.Id;
        if (string.IsNullOrWhiteSpace(owner)) throw new BuyerRequiredException();
        return quotes.QuoteAsync(owner, OrderInput.Snapshot(lines), token);
    }
}
