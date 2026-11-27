using ECommerce.Application.Orders;
using ECommerce.Domain.Orders;
using static ECommerce.Infrastructure.Odoo.OdooOrderBoundary;
namespace ECommerce.Infrastructure.Odoo;

public sealed class OdooOrderQuotes(OdooRpc rpc, IOdooBuyerDirectory buyers) : IOrderQuotes
{
    public Task<OrderQuote> QuoteAsync(string ownerId, IReadOnlyList<OrderLine> lines, CancellationToken token) => ProtectAsync(async () => {
        var partner = await buyers.GetPartnerAsync(ownerId, token);
        if (partner <= 0) throw new OrderProviderUnavailableException();
        using var response = await rpc.CallAsync("sale.order", "mobile_quote", new {
            partner_id = partner,
            lines = lines.Select(line => new { product_id = line.ProductId, quantity = line.Quantity }).ToArray()
        }, token);
        var row = response.RootElement;
        var quote = new OrderQuote(row.GetProperty("currency").GetString()!,
            row.GetProperty("precision").GetInt32(), row.GetProperty("untaxed").GetDecimal(),
            row.GetProperty("tax").GetDecimal(), row.GetProperty("total").GetDecimal(),
            row.GetProperty("signature").GetString()!);
        if (row.GetProperty("partner_id").GetInt32() != partner ||
            string.IsNullOrWhiteSpace(quote.Currency) || quote.Currency.Length > 10 ||
            quote.Precision is < 0 or > 6 || quote.Untaxed < 0 || quote.Total < 0 ||
            decimal.Round(quote.Untaxed + quote.Tax - quote.Total, quote.Precision, MidpointRounding.AwayFromZero) != 0 ||
            quote.Signature is null || quote.Signature.Length != 64 ||
            quote.Signature.Any(character => !char.IsAsciiHexDigitLower(character)))
            throw new OrderProviderUnavailableException();
        return quote;
    });
}
