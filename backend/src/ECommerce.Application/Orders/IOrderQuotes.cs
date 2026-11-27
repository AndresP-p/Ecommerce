using ECommerce.Domain.Orders;
namespace ECommerce.Application.Orders;

public interface IOrderQuotes
{
    Task<OrderQuote> QuoteAsync(string ownerId, IReadOnlyList<OrderLine> lines, CancellationToken token);
}
