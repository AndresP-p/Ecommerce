using ECommerce.Application.Orders;
using ECommerce.Domain.Orders;
namespace ECommerce.UnitTests;

public sealed class OrderHistoryRulesTests
{
    [Fact]
    public async Task RequiresBuyerAndValidPaginationBeforeReading()
    {
        var source = new History();
        await Assert.ThrowsAsync<BuyerRequiredException>(() => new ListOwnOrders(source, new Buyer(null)).ExecuteAsync(0,20,default));
        await Assert.ThrowsAsync<ArgumentOutOfRangeException>(() => new ListOwnOrders(source, new Buyer("alice")).ExecuteAsync(-1,20,default));
        Assert.Equal(0, source.Reads);
        var page = await new ListOwnOrders(source, new Buyer("alice")).ExecuteAsync(0,20,default);
        Assert.Empty(page.Items);
        Assert.Equal("alice",source.RequestedOwner);
    }
    [Fact]
    public async Task FaultyAdapterCannotExposeForeignSummaryOrDetail()
    {
        var source = new History { Foreign = true };
        await Assert.ThrowsAsync<OrderProviderUnavailableException>(() => new ListOwnOrders(source, new Buyer("alice")).ExecuteAsync(0,20,default));
        Assert.Null(await new FindOwnOrderDetails(source,new Buyer("alice")).ExecuteAsync(42,default));
        await Assert.ThrowsAsync<ArgumentOutOfRangeException>(() => new FindOwnOrderDetails(source,new Buyer("alice")).ExecuteAsync(0,default));
    }
    [Fact]
    public async Task FiltersAreValidatedBeforeReadAndStayBoundToAuthenticatedOwner()
    {
        var source = new History();
        var query = new ListOwnOrders(source,new Buyer("alice"));
        await Assert.ThrowsAsync<ArgumentException>(() => query.ExecuteAsync(0,20,default,new(State:"unknown")));
        Assert.Equal(0,source.Reads);
        var from = DateTimeOffset.FromUnixTimeSeconds(DateTimeOffset.UtcNow.AddDays(-2).ToUnixTimeSeconds());
        await query.ExecuteAsync(0,20,default,new(from,Reference:" S42 ",State:"sale"));
        Assert.Equal("alice",source.RequestedOwner);
        Assert.Equal(from,source.RequestedFilter!.From);
        Assert.Equal("S42",source.RequestedFilter.Reference);
        Assert.Equal("sale",source.RequestedFilter.State);
    }
    private sealed record Buyer(string? Id) : ICurrentBuyer;
    private sealed class History : IPurchaseHistory
    {
        public int Reads;
        public bool Foreign;
        public string? RequestedOwner;
        public OrderHistoryFilter? RequestedFilter;
        private static OrderSummary Summary => new(42,"bob","S42","sale",DateTimeOffset.UtcNow,"USD",10,"no");
        public Task<OrderHistoryPage> ListAsync(string ownerId,int offset,int limit,CancellationToken token, OrderHistoryFilter? filter = null)
        { Reads++; RequestedOwner=ownerId; RequestedFilter=filter; return Task.FromResult(new OrderHistoryPage(Foreign?[Summary]:[],Foreign?1:0)); }
        public Task<OrderDetails?> FindAsync(string ownerId,int id,CancellationToken token)
        { Reads++; return Task.FromResult<OrderDetails?>(new(Summary,10,0,[],[])); }
    }
}
