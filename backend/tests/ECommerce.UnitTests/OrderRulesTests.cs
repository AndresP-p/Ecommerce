using ECommerce.Application.Orders;
using ECommerce.Domain.Orders;
namespace ECommerce.UnitTests;
public sealed class OrderRulesTests
{
    [Fact]
    public async Task PA03_InvalidOrdersNeverCreate()
    {
        var gateway = new Gateway();
        var useCase = new CreateOrder(gateway, new Buyer("alice"));
        IReadOnlyList<OrderLine>[] invalid = [[], [new(1, 0)], [new(1, -1)], [new(0, 1)], [new(1, 1000)], [new(1,1), new(1,2)]];
        foreach (var lines in invalid)
            await Assert.ThrowsAsync<ArgumentException>(async () => await useCase.ExecuteAsync(Guid.NewGuid(), lines, default));
        Assert.Equal(0, gateway.Creates);
    }
    [Fact]
    public async Task PA04_ForeignOrderIsNeverReturned()
    {
        var gateway = new Gateway();
        var result = await new FindOwnOrder(gateway, new Buyer("alice")).ExecuteAsync(7, default);
        Assert.Null(result);
        Assert.Equal("alice", gateway.RequestedOwner);
    }
    [Fact]
    public async Task AnonymousBuyerCannotCreateOrRead()
    {
        var gateway = new Gateway();
        await Assert.ThrowsAsync<BuyerRequiredException>(async () => await new CreateOrder(gateway, new Buyer(null)).ExecuteAsync(Guid.NewGuid(), [new(1,1)], default));
        await Assert.ThrowsAsync<BuyerRequiredException>(async () => await new FindOwnOrder(gateway, new Buyer(null)).ExecuteAsync(7, default));
        Assert.Equal(0, gateway.Creates);
        Assert.Null(gateway.RequestedOwner);
    }
    private sealed record Buyer(string? Id) : ICurrentBuyer;
    private sealed class Gateway : IOrders
    {
        public int Creates;
        public string? RequestedOwner;
        public Task<Order> CreateAsync(string ownerId, Guid operationId, IReadOnlyList<OrderLine> lines, CancellationToken token, string? acceptedSignature = null)
        { Creates++; return Task.FromResult(new Order(7, ownerId, "TEST", "sale")); }
        public Task<Order?> FindAsync(string ownerId, int orderId, CancellationToken token)
        { RequestedOwner = ownerId; return Task.FromResult<Order?>(new Order(7,"bob","PRIVATE","sale")); }
    }
}
