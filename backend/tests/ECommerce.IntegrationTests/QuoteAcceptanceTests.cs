using ECommerce.Domain.Orders;
using ECommerce.WebApi.Orders;
using Microsoft.AspNetCore.DataProtection;
namespace ECommerce.IntegrationTests;

public sealed class QuoteAcceptanceTests
{
    [Fact]
    public void AcceptanceIsBoundToBuyerAndCanonicalCart()
    {
        var service = new QuoteAcceptance(new EphemeralDataProtectionProvider());
        OrderLine[] lines = [new(7,2),new(2,1)];
        var accepted = service.Issue("alice", lines, new OrderQuote("USD",2,20,3,23,new string('a',64)));
        Assert.Equal(new string('a',64), service.Read("alice", [new(2,1),new(7,2)], accepted.Token));
        Assert.Throws<InvalidQuoteException>(() => service.Read("bob", lines, accepted.Token));
        Assert.Throws<InvalidQuoteException>(() => service.Read("alice", [new(7,3),new(2,1)], accepted.Token));
        Assert.Throws<InvalidQuoteException>(() => service.Read("alice", lines, accepted.Token[..^8] + "changed!"));
        Assert.InRange(accepted.ExpiresAt - DateTimeOffset.UtcNow, TimeSpan.FromMinutes(9), TimeSpan.FromMinutes(11));
    }

    [Fact]
    public void ExpiredAndForeignPurposeTokensAreRejected()
    {
        var provider = new EphemeralDataProtectionProvider();
        var service = new QuoteAcceptance(provider);
        var expired = provider.CreateProtector("ECommerce.Checkout.Acceptance.v1")
            .ToTimeLimitedDataProtector().Protect("{}", DateTimeOffset.UtcNow.AddMinutes(-1));
        Assert.Throws<InvalidQuoteException>(() => service.Read("alice", [new(7,2)], expired));
        var foreign = provider.CreateProtector("OtherPurpose").Protect("{}");
        Assert.Throws<InvalidQuoteException>(() => service.Read("alice", [new(7,2)], foreign));
    }
}
