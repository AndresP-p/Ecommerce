using ECommerce.Application.Orders;
using ECommerce.Domain.Orders;
namespace ECommerce.UnitTests;

public sealed class FindOwnOperationTests
{
    [Fact]
    public async Task UnknownOutcomeIsReconciledWithoutCreatingOrRequiringQuoteToken()
    {
        var store = new Store(); var remote = new Remote();
        var result = await new FindOwnOperation(store,store,remote,new Buyer("alice")).ExecuteAsync(Guid.NewGuid(),default);
        Assert.Equal("Confirmed",result!.State);
        Assert.Equal(42,result.Order!.Id);
        Assert.Equal("alice",store.Owner);
        Assert.Equal(42,store.Confirmed);
    }
    [Fact]
    public async Task MissingAndForeignOperationsRevealNothing()
    {
        var store = new Store { Claim=null }; var remote = new Remote();
        Assert.Null(await new FindOwnOperation(store,store,remote,new Buyer("bob")).ExecuteAsync(Guid.NewGuid(),default));
        Assert.Equal(0,remote.Reads);
        await Assert.ThrowsAsync<BuyerRequiredException>(() => new FindOwnOperation(store,store,remote,new Buyer(null)).ExecuteAsync(Guid.NewGuid(),default));
    }
    private sealed record Buyer(string? Id) : ICurrentBuyer;
    private sealed class Store : IOrderOperationReader, IOrderOperations
    {
        public OperationClaim? Claim=new(false,"Unknown",null);
        public string? Owner;
        public int? Confirmed;
        public Task<OperationClaim?> ReadAsync(string ownerId,Guid id,CancellationToken token)
        { Owner=ownerId; return Task.FromResult(Claim); }
        public Task ConfirmAsync(string ownerId,Guid id,int orderId,CancellationToken token)
        { Confirmed=orderId; return Task.CompletedTask; }
        public Task RejectAsync(string ownerId,Guid id,CancellationToken token)=>throw new InvalidOperationException();
        public Task MarkUnknownAsync(string ownerId,Guid id,CancellationToken token)=>throw new InvalidOperationException();
        public Task<OperationClaim> BeginAsync(string ownerId,Guid id,string fingerprint,CancellationToken token, AcceptedOrder? acceptance = null)=>throw new InvalidOperationException();
    }
    private sealed class Remote : IRemoteOrders
    {
        public int Reads;
        public Task<Order> CreateAsync(string ownerId,Guid id,IReadOnlyList<OrderLine> lines,CancellationToken token,string? acceptedSignature=null)=>throw new InvalidOperationException("Status must never create");
        public Task<Order?> ResolveAsync(string ownerId,Guid id,CancellationToken token)
        { Reads++; return Task.FromResult<Order?>(new(42,ownerId,"S42","sale")); }
        public Task<Order?> FindAsync(string ownerId,int id,CancellationToken token)=>throw new InvalidOperationException();
    }
}
