using ECommerce.Application.Orders;
using ECommerce.Domain.Orders;
using System.Globalization;
using System.Text.Json;
using static ECommerce.Infrastructure.Odoo.OdooOrderBoundary;
namespace ECommerce.Infrastructure.Odoo;

public sealed class OdooPurchaseHistory(OdooRpc rpc, IOdooBuyerDirectory buyers) : IPurchaseHistory
{
    public Task<OrderHistoryPage> ListAsync(string ownerId, int offset, int limit, CancellationToken token, OrderHistoryFilter? filter = null) => ProtectAsync(async () => {
        var partner = await buyers.FindPartnerAsync(ownerId, token);
        if (partner is null) return new OrderHistoryPage(Array.Empty<OrderSummary>(),0);
        using var result = await rpc.CallAsync("sale.order", "mobile_order_history", new { partner_id = partner, offset, limit, issued_from = filter?.From?.UtcDateTime.ToString("yyyy-MM-dd HH:mm:ss", CultureInfo.InvariantCulture), issued_before = filter?.Before?.UtcDateTime.ToString("yyyy-MM-dd HH:mm:ss", CultureInfo.InvariantCulture), reference = filter?.Reference, state = filter?.State }, token);
        var items = result.RootElement.GetProperty("items").EnumerateArray().Select(row => Summary(row,ownerId)).ToArray();
        var total = result.RootElement.GetProperty("total_count").GetInt32();
        if (total < items.Length || items.Length > limit || total < 0) throw new OrderProviderUnavailableException();
        return new OrderHistoryPage(Array.AsReadOnly(items), total);
    });
    public Task<OrderDetails?> FindAsync(string ownerId, int id, CancellationToken token) => ProtectAsync<OrderDetails?>(async () => {
        var partner = await buyers.FindPartnerAsync(ownerId, token);
        if (partner is null) return null;
        using var result = await rpc.CallAsync("sale.order", "mobile_order_detail", new { partner_id = partner, order_id = id }, token);
        var root = result.RootElement;
        if (root.ValueKind == JsonValueKind.Null) return null;
        var header = Summary(root,ownerId);
        if (header.Id != id) return null;
        var lines = root.GetProperty("lines").EnumerateArray().Select(row => new OrderItem(
            row.GetProperty("product_id").GetInt32(), Text(row,"name"), Money(row,"quantity"), Money(row,"unit_price"),
            Money(row,"discount_percent"), Money(row,"subtotal"), Money(row,"tax"), Money(row,"total"))).ToArray();
        if (lines.Any(line => line.ProductId <= 0 || line.Quantity <= 0)) throw new OrderProviderUnavailableException();
        var transfers = root.GetProperty("transfers").EnumerateArray().Select(row => new OrderTransfer(Text(row,"reference"),Text(row,"state"))).ToArray();
        return new OrderDetails(header,Money(root,"untaxed"),Money(root,"tax"),Array.AsReadOnly(lines),Array.AsReadOnly(transfers));
    });
    private static OrderSummary Summary(JsonElement row,string owner)
    {
        var id = row.GetProperty("id").GetInt32();
        var date = Text(row,"issued_at");
        if (id <= 0 || !date.EndsWith('Z') || !DateTimeOffset.TryParse(date,CultureInfo.InvariantCulture,DateTimeStyles.None,out var issued))
            throw new OrderProviderUnavailableException();
        return new OrderSummary(id,owner,Text(row,"reference"),Text(row,"state"),issued,Text(row,"currency"),Money(row,"total"),Text(row,"invoice_state"),
            row.TryGetProperty("delivery_state", out var delivery) && delivery.ValueKind == JsonValueKind.String
                ? delivery.GetString() : null,
            row.TryGetProperty("preview_product_id", out var preview) && preview.ValueKind == JsonValueKind.Number
                ? preview.GetInt32() : null);
    }
    private static string Text(JsonElement row,string field) => row.GetProperty(field).GetString() is { Length: > 0 } value
        ? value : throw new OrderProviderUnavailableException();
    private static decimal Money(JsonElement row,string field) => row.GetProperty(field).GetDecimal();
}
