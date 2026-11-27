using ECommerce.Application.Orders;
using ECommerce.Domain.Orders;
namespace ECommerce.UnitTests;

public sealed class RetryAcceptedOrderTests
{
    [Fact]
    public async Task RetryUsesOnlyPersistedAcceptanceWithoutQuoteToken()
    {
        var reader=new Reader(); var orders=new Orders(); var buyer=new Buyer("alice");
        var useCase=new RetryAcceptedOrder(reader,new CreateOrder(orders,buyer),buyer);
        var id=Guid.NewGuid();
        var result=await useCase.ExecuteAsync(id,default);
        Assert.Equal(42,result!.Id);
        Assert.Equal("alice",reader.Owner);
        Assert.Equal(id,orders.Id);
        Assert.Equal(new string('a',64),orders.Signature);
        Assert.Equal(new OrderLine(7,2),Assert.Single(orders.Lines!));
    }
    [Fact]
    public async Task AbsentForeignOrLegacyOperationsCannotStartANewPurchase()
    {
        var reader=new Reader { Claim=null }; var orders=new Orders(); var buyer=new Buyer("bob");
        var useCase=new RetryAcceptedOrder(reader,new CreateOrder(orders,buyer),buyer);
        Assert.Null(await useCase.ExecuteAsync(Guid.NewGuid(),default));
        reader.Claim=new(false,"Unknown",null);
        await Assert.ThrowsAsync<OperationConflictException>(() => useCase.ExecuteAsync(Guid.NewGuid(),default));
        Assert.Null(orders.Lines);
    }
    private sealed record Buyer(string? Id) : ICurrentBuyer;
    private sealed class Reader : IOrderOperationReader
    {
        public string? Owner;
        public OperationClaim? Claim=new(false,"Unknown",null,new(new string('a',64),[new(7,2)]));
        public Task<OperationClaim?> ReadAsync(string ownerId,Guid id,CancellationToken token)
        { Owner=ownerId; return Task.FromResult(Claim); }
    }
    private sealed class Orders : IOrders
    {
        public Guid Id;
        public string? Signature;
        public IReadOnlyList<OrderLine>? Lines;
        public Task<Order> CreateAsync(string ownerId,Guid id,IReadOnlyList<OrderLine> lines,CancellationToken token,string? acceptedSignature=null)
        { Id=id; Lines=lines; Signature=acceptedSignature; return Task.FromResult(new Order(42,ownerId,"S42","sale")); }
        public Task<Order?> FindAsync(string ownerId,int id,CancellationToken token)=>throw new InvalidOperationException();
    }
}
