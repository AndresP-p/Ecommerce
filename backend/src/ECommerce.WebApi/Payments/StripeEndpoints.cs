using ECommerce.Application.Orders;
using ECommerce.Domain.Orders;
using ECommerce.Infrastructure.Odoo;

namespace ECommerce.WebApi.Payments;

public static class StripeEndpoints
{
    public sealed record SessionRequest(IReadOnlyList<OrderLine> Lines);
    public sealed record SessionResponse(string SessionId, string Url);
    public sealed record SessionStatusResponse(string SessionId, bool Paid);

    public static void MapStripePayments(this WebApplication app)
    {
        app.MapPost("/api/payments/stripe/session", async (SessionRequest request, QuoteOrder quotes,
            StripeCheckout stripe, ICurrentBuyer buyer, HttpContext context, CancellationToken token) =>
        {
            if (!stripe.Enabled) return Results.Problem(statusCode: 503, title: "El pago con tarjeta no está configurado.");
            try
            {
                // El monto sale de Odoo, nunca de la app.
                var quote = await quotes.ExecuteAsync(request.Lines?.ToArray()!, token);
                var returnUrl = $"{context.Request.Scheme}://{context.Request.Host}{context.Request.PathBase}/api/payments/stripe/return";
                var session = await stripe.CreateAsync(buyer.Id!, StripeCheckout.ToMinorUnits(quote.Total, quote.Precision),
                    quote.Currency, returnUrl, token);
                return Results.Ok(new SessionResponse(session.Id, session.Url));
            }
            catch (BuyerRequiredException) { return Results.Unauthorized(); }
            catch (ArgumentException) { return Results.Problem(statusCode: 400, title: "Carrito inválido"); }
            catch (StripeUnavailableException error) { return Results.Problem(statusCode: 503, title: "No se pudo conectar con Stripe. Inténtalo nuevamente.",
                detail: context.RequestServices.GetRequiredService<IHostEnvironment>().IsDevelopment() ? error.Reason : null); }
            catch (OrderProviderUnavailableException) { return Results.Problem(statusCode: 503, title: "No se pudo calcular el total. Inténtalo nuevamente."); }
        }).RequireAuthorization();

        app.MapGet("/api/payments/stripe/session/{id}", async (string id, StripeCheckout stripe,
            ICurrentBuyer buyer, CancellationToken token) =>
        {
            try
            {
                var status = await stripe.ReadAsync(id, token);
                return status.OwnerId != buyer.Id ? Results.NotFound() : Results.Ok(new SessionStatusResponse(id, status.Paid));
            }
            catch (ArgumentException) { return Results.Problem(statusCode: 400, title: "Pago inválido"); }
            catch (StripeUnavailableException) { return Results.Problem(statusCode: 503, title: "No se pudo consultar Stripe."); }
        }).RequireAuthorization();

        // Página a la que vuelve el navegador después de pagar; solo indica regresar a la app.
        app.MapGet("/api/payments/stripe/return", (string? resultado) => Results.Content(
            $"""
            <!doctype html><html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
            <body style="font-family:sans-serif;text-align:center;padding:48px 24px">
            <h1>{(resultado == "pagado" ? "Pago recibido ✓" : "Pago cancelado")}</h1>
            <p>Vuelve a la app de la tienda para terminar tu pedido.</p></body></html>
            """, "text/html; charset=utf-8")).AllowAnonymous();
    }

    /// Comprueba que la sesión de Stripe esté pagada, sea de este comprador y cubra el total exacto.
    public static async Task<string> RequirePaidAsync(string sessionId, string ownerId, IReadOnlyList<OrderLine> lines,
        StripeCheckout stripe, QuoteOrder quotes, CancellationToken token)
    {
        var status = await stripe.ReadAsync(sessionId, token);
        var quote = await quotes.ExecuteAsync(lines.ToArray(), token);
        if (!status.Paid || status.OwnerId != ownerId ||
            status.AmountMinor != StripeCheckout.ToMinorUnits(quote.Total, quote.Precision) ||
            !string.Equals(status.Currency, quote.Currency, StringComparison.OrdinalIgnoreCase))
            throw new PaymentNotCompletedException();
        return status.PaymentIntent ?? status.Id;
    }

    /// Deja la referencia del cobro de Stripe visible en el pedido de Odoo (Referencia del cliente).
    public static async Task RecordInOdooAsync(OdooRpc rpc, Order order, string paymentReference, CancellationToken token)
    {
        try
        {
            using var _ = await rpc.CallAsync("sale.order", "write", new
            {
                ids = new[] { order.Id },
                vals = new Dictionary<string, object> { ["client_order_ref"] = $"Stripe {paymentReference}" }
            }, token);
        }
        catch (OdooRpcException) { /* El pedido ya existe; la referencia es informativa. */ }
    }
}

public sealed class PaymentNotCompletedException : Exception { }
