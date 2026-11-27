using ECommerce.Application.Orders;
using ECommerce.Domain.Orders;
using ECommerce.WebApi.Documentation;
namespace ECommerce.WebApi.Orders;

public static class OrderEndpoints
{
    public static void MapOrderHistory(this WebApplication app)
    {
        var group = app.MapGroup("/api/orders").RequireAuthorization();
        group.MapGet("/", (int? offset, int? limit, DateTimeOffset? issuedFrom, DateTimeOffset? issuedBefore, string? reference, string? state, ListOwnOrders useCase, CancellationToken token) =>
            ReadAsync(async () => Results.Ok(await useCase.ExecuteAsync(offset ?? 0, limit ?? 20, token, new(issuedFrom, issuedBefore, reference, state)))))
            .Produces<OrderHistoryPage>().Document("ListOwnOrders", "Consultar pedidos propios; intervalo UTC con fin excluido", 400, 401, 403, 503);
        group.MapGet("/{id:int}", (int id, FindOwnOrderDetails useCase, CancellationToken token) => ReadAsync(async () =>
        {
            var detail = await useCase.ExecuteAsync(id, token);
            return detail is null ? Results.NotFound() : Results.Ok(detail);
        })).Produces<OrderDetails>().Document("FindOwnOrder", "Consultar detalle de un pedido propio", 400, 401, 403, 404, 503);
    }
    private static async Task<IResult> ReadAsync(Func<Task<IResult>> action)
    {
        try { return await action(); }
        catch (BuyerRequiredException) { return Results.Unauthorized(); }
        catch (ArgumentException) { return Results.Problem(statusCode: 400, title: "Consulta de pedidos inválida"); }
        catch (BuyerProvisioningPendingException) { return Results.Problem(statusCode: 503, title: "La cuenta se está preparando. Inténtalo nuevamente."); }
        catch (OrderProviderUnavailableException) { return Results.Problem(statusCode: 503, title: "Pedidos temporalmente no disponibles"); }
    }
}
