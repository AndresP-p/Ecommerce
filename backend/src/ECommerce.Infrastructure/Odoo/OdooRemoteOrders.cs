using System.Text.Json;
using static ECommerce.Infrastructure.Odoo.OdooOrderBoundary;
using ECommerce.Application.Orders;
using ECommerce.Domain.Orders;
namespace ECommerce.Infrastructure.Odoo;
public sealed class OdooRemoteOrders(OdooRpc rpc, IOdooBuyerDirectory buyers) : IRemoteOrders
{
    private static readonly string[] Fields = ["id", "name", "state", "client_order_ref", "partner_id"];
    private static string Prefix(string ownerId) => $"mobile:{ownerId}:";
    private static string Reference(string ownerId, Guid operationId) => Prefix(ownerId) + operationId.ToString("D");
    public Task<Order> CreateAsync(string ownerId, Guid operationId, IReadOnlyList<OrderLine> lines, CancellationToken token, string? acceptedSignature = null) => ProtectAsync(async () => {
        var partner = await buyers.GetPartnerAsync(ownerId, token);
        if (partner <= 0) throw new OrderProviderUnavailableException();
        using var created = await rpc.CallAsync("sale.order", "mobile_checkout", new {
            partner_id = partner, operation_key = operationId.ToString("D"), accepted_signature = acceptedSignature,
            lines = lines.Select(line => new { product_id = line.ProductId, quantity = line.Quantity }).ToArray()
        }, token);
        switch (created.RootElement.GetProperty("status").GetString()) {
            case "rejected": throw new OrderRejectedException();
            case "price_changed": throw new OrderPriceChangedException();
            case "busy": throw new OrderBusyException();
            case "conflict": throw new OperationConflictException();
            case "confirmed": break;
            default: throw new OrderProviderUnavailableException();
        }
        var orderId = created.RootElement.GetProperty("id").GetInt32();
        if (orderId <= 0 || created.RootElement.GetProperty("state").GetString() != "sale")
            throw new OrderProviderUnavailableException();
        return await FindAsync(ownerId, orderId, token) ?? throw new OrderProviderUnavailableException();
    });
    public Task<Order?> ResolveAsync(string ownerId, Guid operationId, CancellationToken token) => ProtectAsync<Order?>(async () => {
        var partner = await buyers.GetPartnerAsync(ownerId, token);
        var reference = Reference(ownerId, operationId);
        using var response = await rpc.CallAsync("sale.order", "search_read", new {
            domain = new object[] { new object[] { "client_order_ref", "=", reference }, new object[] { "partner_id", "=", partner } },
            fields = Fields, limit = 2
        }, token);
        var rows = response.RootElement.EnumerateArray().ToArray();
        if (rows.Length > 1) throw new OperationConflictException();
        if (rows.Length == 0) return null;
        var order = MapOwned(rows[0], ownerId, partner);
        if (order is null || rows[0].GetProperty("client_order_ref").GetString() != reference) return null;
        // Legacy drafts must not bypass the atomic reservation policy.
        return order;
    });
    public Task<Order?> FindAsync(string ownerId, int orderId, CancellationToken token) => ProtectAsync<Order?>(async () => {
        var partner = await buyers.GetPartnerAsync(ownerId, token);
        using var response = await rpc.CallAsync("sale.order", "search_read", new {
            domain = new object[] { new object[] { "id", "=", orderId }, new object[] { "partner_id", "=", partner } },
            fields = Fields, limit = 1
        }, token);
        var rows = response.RootElement.EnumerateArray().ToArray();
        if (rows.Length == 0) return null;
        var order = MapOwned(rows[0], ownerId, partner);
        return order?.Id == orderId ? order : null;
    });
    private static Order? MapOwned(JsonElement row, string ownerId, int partner)
    {
        var reference = row.GetProperty("client_order_ref");
        if (reference.ValueKind != JsonValueKind.String || !reference.GetString()!.StartsWith(Prefix(ownerId), StringComparison.Ordinal) ||
            row.GetProperty("partner_id")[0].GetInt32() != partner) return null;
        return new Order(row.GetProperty("id").GetInt32(), ownerId, row.GetProperty("name").GetString()!, row.GetProperty("state").GetString()!);
    }
}
