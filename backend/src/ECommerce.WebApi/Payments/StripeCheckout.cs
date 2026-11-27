using System.Globalization;
using System.Net.Http.Headers;
using System.Text.Json;

namespace ECommerce.WebApi.Payments;

public sealed record StripeSession(string Id, string Url);
public sealed record StripeSessionStatus(string Id, bool Paid, string OwnerId, long AmountMinor, string Currency, string? PaymentIntent);

public sealed class StripeUnavailableException(string? reason = null) : Exception(reason ?? "Stripe unavailable")
{
    public string? Reason { get; } = reason;
}

/// Crea y consulta sesiones de Stripe Checkout. La tarjeta se escribe en la página de Stripe,
/// nunca en la app ni en esta API.
public sealed class StripeCheckout(HttpClient http, string secretKey)
{
    public bool Enabled => !string.IsNullOrWhiteSpace(secretKey);

    public static long ToMinorUnits(decimal amount, int precision) =>
        (long)decimal.Round(amount * (decimal)Math.Pow(10, precision), 0, MidpointRounding.AwayFromZero);

    public async Task<StripeSession> CreateAsync(string ownerId, long amountMinor, string currency,
        string returnUrl, CancellationToken token)
    {
        var form = new Dictionary<string, string>
        {
            ["mode"] = "payment",
            ["line_items[0][quantity]"] = "1",
            ["line_items[0][price_data][currency]"] = currency.ToLowerInvariant(),
            ["line_items[0][price_data][unit_amount]"] = amountMinor.ToString(CultureInfo.InvariantCulture),
            ["line_items[0][price_data][product_data][name]"] = "Pedido de la tienda",
            ["allowed_payment_method_types[0]"] = "card",
            ["metadata[owner]"] = ownerId,
            ["success_url"] = returnUrl + "?resultado=pagado",
            ["cancel_url"] = returnUrl + "?resultado=cancelado",
        };
        using var document = await SendAsync(HttpMethod.Post, "v1/checkout/sessions", new FormUrlEncodedContent(form), token);
        var root = document.RootElement;
        return new StripeSession(root.GetProperty("id").GetString()!, root.GetProperty("url").GetString()!);
    }

    public async Task<StripeSessionStatus> ReadAsync(string sessionId, CancellationToken token)
    {
        if (!sessionId.StartsWith("cs_", StringComparison.Ordinal) || sessionId.Length > 200 ||
            !sessionId.All(c => char.IsAsciiLetterOrDigit(c) || c == '_'))
            throw new ArgumentException("Invalid Stripe session");
        using var document = await SendAsync(HttpMethod.Get, $"v1/checkout/sessions/{sessionId}", null, token);
        var root = document.RootElement;
        var owner = root.TryGetProperty("metadata", out var metadata) && metadata.TryGetProperty("owner", out var value)
            ? value.GetString() ?? "" : "";
        return new StripeSessionStatus(
            sessionId,
            root.GetProperty("payment_status").GetString() == "paid",
            owner,
            root.GetProperty("amount_total").GetInt64(),
            root.GetProperty("currency").GetString() ?? "",
            root.TryGetProperty("payment_intent", out var intent) && intent.ValueKind == JsonValueKind.String ? intent.GetString() : null);
    }

    private async Task<JsonDocument> SendAsync(HttpMethod method, string path, HttpContent? content, CancellationToken token)
    {
        if (!Enabled) throw new StripeUnavailableException();
        using var request = new HttpRequestMessage(method, path) { Content = content };
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", secretKey);
        try
        {
            using var response = await http.SendAsync(request, token);
            if (!response.IsSuccessStatusCode)
            {
                var detail = await response.Content.ReadAsStringAsync(token);
                throw new StripeUnavailableException($"Stripe {(int)response.StatusCode}: {detail[..Math.Min(detail.Length, 400)]}");
            }
            return await JsonDocument.ParseAsync(await response.Content.ReadAsStreamAsync(token), cancellationToken: token);
        }
        catch (HttpRequestException error) { throw new StripeUnavailableException(error.Message); }
    }
}
