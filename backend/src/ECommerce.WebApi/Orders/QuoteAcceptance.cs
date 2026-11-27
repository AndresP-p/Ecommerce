using System.Security.Cryptography;
using System.Text.Json;
using ECommerce.Domain.Orders;
using Microsoft.AspNetCore.DataProtection;
namespace ECommerce.WebApi.Orders;

public sealed class InvalidQuoteException : Exception;
public sealed record AcceptedQuote(string Token, DateTimeOffset ExpiresAt);

public sealed class QuoteAcceptance(IDataProtectionProvider provider)
{
    private readonly ITimeLimitedDataProtector protector = provider
        .CreateProtector("ECommerce.Checkout.Acceptance.v1").ToTimeLimitedDataProtector();

    public AcceptedQuote Issue(string owner, IReadOnlyList<OrderLine> lines, OrderQuote quote)
    {
        var expires = DateTimeOffset.UtcNow.AddMinutes(10);
        var payload = JsonSerializer.Serialize(new Payload(owner, CartIdentity(lines), quote.Signature));
        return new(protector.Protect(payload, expires), expires);
    }

    public string Read(string owner, IReadOnlyList<OrderLine> lines, string token)
    {
        if (string.IsNullOrWhiteSpace(owner) || string.IsNullOrWhiteSpace(token) || token.Length > 16384 ||
            lines is null || lines.Any(line => line is null))
            throw new InvalidQuoteException();
        try {
            var payload = JsonSerializer.Deserialize<Payload>(protector.Unprotect(token));
            if (payload is null || payload.Owner != owner || payload.Cart != CartIdentity(lines) ||
                payload.Signature is null || payload.Signature.Length != 64 ||
                payload.Signature.Any(character => !char.IsAsciiHexDigitLower(character)))
                throw new InvalidQuoteException();
            return payload.Signature;
        } catch (CryptographicException) { throw new InvalidQuoteException(); }
        catch (JsonException) { throw new InvalidQuoteException(); }
    }

    private static string CartIdentity(IReadOnlyList<OrderLine> lines) => Convert.ToHexString(
        SHA256.HashData(JsonSerializer.SerializeToUtf8Bytes(lines.OrderBy(line => line.ProductId).ToArray())));
    private sealed record Payload(string Owner, string Cart, string Signature);
}
