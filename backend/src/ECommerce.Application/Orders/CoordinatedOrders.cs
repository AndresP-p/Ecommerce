using System.Security.Cryptography;
using System.Text.Json;
using ECommerce.Domain.Orders;
namespace ECommerce.Application.Orders;
public sealed class CoordinatedOrders(IOrderOperations operations, IRemoteOrders remote) : IOrders
{
    public async Task<Order> CreateAsync(string ownerId, Guid operationId, IReadOnlyList<OrderLine> lines, CancellationToken token, string? acceptedSignature = null)
    {
        var snapshot = lines.OrderBy(line => line.ProductId).ToArray();
        var canonical = acceptedSignature is null
            ? JsonSerializer.SerializeToUtf8Bytes(new { version = 1, lines = snapshot })
            : JsonSerializer.SerializeToUtf8Bytes(new { version = 2, lines = snapshot, acceptedSignature });
        var fingerprint = Convert.ToHexString(SHA256.HashData(canonical));
        var claim = await operations.BeginAsync(ownerId, operationId, fingerprint, token,
            acceptedSignature is null ? null : new AcceptedOrder(acceptedSignature,snapshot));
        if (claim.State == "Rejected") throw new OrderRejectedException();
        try {
            Order? order;
            if (claim.Acquired) {
                // Commit uncertainty before crossing the independent Odoo transaction boundary.
                await operations.MarkUnknownAsync(ownerId, operationId, token);
                order = await remote.CreateAsync(ownerId, operationId, snapshot, token, acceptedSignature);
            } else if (claim.State == "Confirmed" && claim.OrderId is { } confirmedId) {
                order = await remote.FindAsync(ownerId, confirmedId, token);
            } else {
                order = await remote.ResolveAsync(ownerId, operationId, token);
                if (order is null) {
                    // Safe only because the provider enforces the same key and cart atomically.
                    await operations.MarkUnknownAsync(ownerId, operationId, token);
                    order = await remote.CreateAsync(ownerId, operationId, snapshot, token, acceptedSignature);
                }
            }
            if (order is null) throw new OrderPendingException(operationId);
            if (order.Id <= 0 || order.OwnerId != ownerId) throw new OperationConflictException();
            if (claim.State != "Confirmed") {
                if (order.State != "sale") throw new OrderPendingException(operationId);
                await operations.ConfirmAsync(ownerId, operationId, order.Id, token);
            }
            return order;
        } catch (Exception error) when (claim.State != "Confirmed" && error is OrderRejectedException or OrderPriceChangedException) {
            await operations.RejectAsync(ownerId, operationId, token);
            throw;
        } catch (OrderProviderUnavailableException) {
            throw new OrderPendingException(operationId);
        } catch (OrderBusyException) {
            throw new OrderPendingException(operationId);
        }
    }
    public Task<Order?> FindAsync(string ownerId, int orderId, CancellationToken token) => remote.FindAsync(ownerId, orderId, token);
}
