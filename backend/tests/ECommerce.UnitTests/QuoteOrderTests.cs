using ECommerce.Application.Orders;
using ECommerce.Domain.Orders;
namespace ECommerce.UnitTests;

public sealed class QuoteOrderTests
{
    [Fact]
    public async Task InvalidOrAnonymousRequestsNeverReachProvider()
    {
        var provider = new Quotes();
        await Assert.ThrowsAsync<BuyerRequiredException>(() =>
            new QuoteOrder(provider, new Buyer(null)).ExecuteAsync([new(1,1)], default));
        foreach (OrderLine[] invalid in new OrderLine[][] { [], [new(0,1)], [new(1,0)], [new(1,1000)], [new(1,1),new(1,2)] })
            await Assert.ThrowsAsync<ArgumentException>(() =>
                new QuoteOrder(provider, new Buyer("alice")).ExecuteAsync(invalid, default));
        Assert.Equal(0, provider.Calls);
    }

    [Fact]
    public async Task ProviderReceivesAuthenticatedOwnerAndIndependentSnapshot()
    {
        var provider = new Quotes();
        OrderLine[] lines = [new(7,2)];
        await new QuoteOrder(provider, new Buyer("alice")).ExecuteAsync(lines, default);
        lines[0] = new(9,1);
        Assert.Equal("alice", provider.Owner);
        Assert.Equal(new OrderLine(7,2), Assert.Single(provider.Lines!));
    }

    private sealed record Buyer(string? Id) : ICurrentBuyer;
    private sealed class Quotes : IOrderQuotes
    {
        public int Calls;
        public string? Owner;
        public IReadOnlyList<OrderLine>? Lines;
        public Task<OrderQuote> QuoteAsync(string ownerId, IReadOnlyList<OrderLine> lines, CancellationToken token)
        {
            Calls++; Owner = ownerId; Lines = lines;
            return Task.FromResult(new OrderQuote("USD",2,20,3,23,new string('a',64)));
        }
    }
}
