using ECommerce.Application.Orders;
using ECommerce.WebApi.Documentation;
using ECommerce.Domain.Orders;
using ECommerce.Infrastructure.Odoo;
using ECommerce.WebApi.Payments;
namespace ECommerce.WebApi.Orders;

public static class CheckoutEndpoints
{
    public sealed record QuoteResponse(string Currency, int Precision, decimal Untaxed, decimal Tax, decimal Total, string AcceptanceToken, DateTimeOffset ExpiresAt);
    public sealed record PendingResponse(Guid OperationId, string State);
    public sealed record QuoteRequest(IReadOnlyList<OrderLine> Lines);
    public sealed record ConfirmRequest(Guid OperationId, IReadOnlyList<OrderLine> Lines, string AcceptanceToken, string? StripeSessionId = null);

    public static void MapCheckout(this WebApplication app)
    {
        app.MapPost("/api/checkout/quote", async (QuoteRequest request, QuoteOrder useCase,
            ICurrentBuyer buyer, QuoteAcceptance acceptance, HttpContext context, CancellationToken token) =>
        {
            try
            {
                var lines = request.Lines?.ToArray()!;
                var quote = await useCase.ExecuteAsync(lines, token);
                var accepted = acceptance.Issue(buyer.Id!, lines, quote);
                return Results.Ok(new QuoteResponse(quote.Currency, quote.Precision, quote.Untaxed, quote.Tax, quote.Total, accepted.Token, accepted.ExpiresAt));
            }
            catch (BuyerRequiredException) { return Results.Unauthorized(); }
            catch (ArgumentException) { return Results.Problem(statusCode: 400, title: "Carrito inválido"); }
            catch (BuyerProvisioningPendingException) { return Results.Problem(statusCode: 503, title: "La cuenta se está preparando. Inténtalo nuevamente."); }
            catch (OrderProviderUnavailableException) { return Results.Problem(statusCode: 503, title: "No se pudo calcular la cotización. Inténtalo nuevamente."); }
        }).RequireAuthorization().Produces<QuoteResponse>().Document("QuoteOrder", "Calcular importes vigentes sin crear el pedido", 400, 401, 403, 413, 415, 503);

        app.MapPost("/api/checkout/confirm", (ConfirmRequest request, CreateOrder useCase,
            ICurrentBuyer buyer, QuoteAcceptance acceptance, QuoteOrder quotes, StripeCheckout stripe, OdooRpc rpc,
            HttpContext context, CancellationToken token) =>
            SubmitAsync(async () =>
            {
                var lines = request.Lines?.ToArray()!;
                var signature = acceptance.Read(buyer.Id!, lines, request.AcceptanceToken);
                string? payment = null;
                if (request.StripeSessionId is { } session)
                    payment = await StripeEndpoints.RequirePaidAsync(session, buyer.Id!, lines, stripe, quotes, token);
                var order = await useCase.ExecuteAsync(request.OperationId, lines, token, signature);
                if (order is not null && payment is not null)
                    await StripeEndpoints.RecordInOdooAsync(rpc, order, payment, token);
                return order;
            }, context)).RequireAuthorization().Produces<Order>().Produces<PendingResponse>(202).Document("ConfirmOrder", "Confirmar una compra con clave idempotente y cotización aceptada", 400, 401, 403, 404, 409, 413, 415, 422, 503);

        app.MapPost("/api/checkout/operations/{id:guid}/retry", (Guid id, RetryAcceptedOrder useCase,
            HttpContext context, CancellationToken token) =>
            SubmitAsync(() => useCase.ExecuteAsync(id, token), context)).RequireAuthorization().Produces<Order>().Produces<PendingResponse>(202).Document("RetryOwnOrder", "Reconciliar la misma operación sin generar otra clave", 400, 401, 403, 404, 409, 422, 503);

        app.MapGet("/api/checkout/operations/{id:guid}", async (Guid id, FindOwnOperation useCase,
            HttpContext context, CancellationToken token) =>
        {
            try
            {
                var status = await useCase.ExecuteAsync(id, token);
                return status is null ? Results.NotFound() : Results.Ok(status);
            }
            catch (BuyerRequiredException) { return Results.Unauthorized(); }
            catch (ArgumentException) { return Results.Problem(statusCode: 400, title: "Operación inválida"); }
            catch (OperationConflictException) { return Results.Problem(statusCode: 409, title: "No se pudo verificar el resultado de la operación."); }
            catch (OrderProviderUnavailableException) { return Results.Problem(statusCode: 503, title: "No se pudo consultar el resultado. Conserva la misma operación e inténtalo nuevamente."); }
            catch (BuyerProvisioningPendingException) { return Results.Problem(statusCode: 503, title: "La cuenta se está preparando. Inténtalo nuevamente."); }
        }).RequireAuthorization().Produces<OrderOperationStatus>().Document("FindOwnOperation", "Consultar el resultado de una operación propia", 400, 401, 403, 404, 409, 503);
    }

    private static async Task<IResult> SubmitAsync(Func<Task<Order?>> action, HttpContext context)
    {
        try
        {
            var order = await action();
            return order is null ? Results.NotFound() : Results.Ok(order);
        }
        catch (BuyerRequiredException) { return Results.Unauthorized(); }
        catch (PaymentNotCompletedException) { return Results.Problem(statusCode: 402, title: "El pago con tarjeta no se completó. No se creó el pedido."); }
        catch (StripeUnavailableException) { return Results.Problem(statusCode: 503, title: "No se pudo verificar el pago con Stripe. Inténtalo nuevamente."); }
        catch (InvalidQuoteException) { return Results.Problem(statusCode: 409, title: "La cotización ya no es válida. Consulta primero el estado de tu operación."); }
        catch (ArgumentException) { return Results.Problem(statusCode: 400, title: "Pedido inválido"); }
        catch (OrderPriceChangedException) { return Results.Problem(statusCode: 409, title: "Los importes cambiaron. Revisa una nueva cotización antes de comprar."); }
        catch (OperationConflictException) { return Results.Problem(statusCode: 409, title: "La operación pertenece a otra confirmación. Consulta su estado."); }
        catch (OrderRejectedException) { return Results.Problem(statusCode: 422, title: "No se pudo confirmar el pedido. Revisa los productos y su disponibilidad."); }
        catch (OrderPendingException pending)
        {
            return Results.Accepted($"{context.Request.PathBase}/api/checkout/operations/{pending.OperationId:D}",
                new PendingResponse(pending.OperationId, "Pending"));
        }
        catch (BuyerProvisioningPendingException) { return Results.Problem(statusCode: 503, title: "La cuenta se está preparando. Inténtalo nuevamente."); }
    }
}
