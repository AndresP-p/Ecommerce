using System.Text.Json;
using ECommerce.Application.Orders;
namespace ECommerce.Infrastructure.Odoo;

internal static class OdooOrderBoundary
{
    internal static async Task<T> ProtectAsync<T>(Func<Task<T>> action)
    {
        try { return await action(); }
        catch (OdooRpcException) { throw new OrderProviderUnavailableException(); }
        catch (JsonException) { throw new OrderProviderUnavailableException(); }
        catch (KeyNotFoundException) { throw new OrderProviderUnavailableException(); }
        catch (InvalidOperationException) { throw new OrderProviderUnavailableException(); }
        catch (FormatException) { throw new OrderProviderUnavailableException(); }
        catch (OverflowException) { throw new OrderProviderUnavailableException(); }
    }
}
