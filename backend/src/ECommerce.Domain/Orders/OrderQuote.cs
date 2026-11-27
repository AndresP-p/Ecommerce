namespace ECommerce.Domain.Orders;

public sealed record OrderQuote(string Currency, int Precision, decimal Untaxed,
    decimal Tax, decimal Total, string Signature);
