using ECommerce.Application.Orders;
using ECommerce.Domain.Orders;
namespace ECommerce.UnitTests;
public sealed class CoordinatedOrdersTests
{
    [Fact]
    public async Task AcceptedPriceIsForwardedAndChangesOperationIdentity()
    {
        var operations = new Operations();
        var remote = new AcceptedRemote();
        var service = new CoordinatedOrders(operations,remote);
        await service.CreateAsync("alice",Guid.NewGuid(),[new(1,2)],default,new string('a',64));
        var first = operations.Fingerprint;
        Assert.Equal(new string('a',64),remote.Signature);
        await service.CreateAsync("alice",Guid.NewGuid(),[new(1,2)],default,new string('b',64));
        Assert.NotEqual(first, operations.Fingerprint);
    }
    private sealed class AcceptedRemote : IRemoteOrders
    {
        public string? Signature;
        public Task<Order> CreateAsync(string ownerId, Guid id, IReadOnlyList<OrderLine> lines, CancellationToken token, string? acceptedSignature = null)
        { Signature=acceptedSignature; return Task.FromResult(new Order(42,ownerId,"S42","sale")); }
        public Task<Order?> ResolveAsync(string ownerId, Guid id, CancellationToken token) => Task.FromResult<Order?>(null);
        public Task<Order?> FindAsync(string ownerId, int id, CancellationToken token) => Task.FromResult<Order?>(null);
    }
    [Fact]
    public async Task DefinitiveRejectionIsRememberedOnRetry()
    {
        var operations = new Operations();
        var remote = new RejectedRemote();
        var service = new CoordinatedOrders(operations, remote);
        var id = Guid.NewGuid();
        await Assert.ThrowsAsync<OrderRejectedException>(() => service.CreateAsync("alice", id, [new(1, 2)], default));
        await Assert.ThrowsAsync<OrderRejectedException>(() => service.CreateAsync("alice", id, [new(1, 2)], default));
        Assert.Equal(1, remote.Creates);
    }
    private sealed class RejectedRemote : IRemoteOrders
    {
        public int Creates;
        public Task<Order> CreateAsync(string ownerId, Guid id, IReadOnlyList<OrderLine> lines, CancellationToken token, string? acceptedSignature = null)
        { Creates++; throw new OrderRejectedException(); }
        public Task<Order?> ResolveAsync(string ownerId, Guid id, CancellationToken token) => Task.FromResult<Order?>(null);
        public Task<Order?> FindAsync(string ownerId, int id, CancellationToken token) => Task.FromResult<Order?>(null);
    }
    [Fact]
    public async Task LostReplyReconcilesWithoutCreatingTwice()
    {
        var operations=new Operations(); var remote=new Remote(operations);
        var service=new CoordinatedOrders(operations,remote);
        var id=Guid.NewGuid();
        await Assert.ThrowsAsync<OrderPendingException>(() => service.CreateAsync("alice",id,[new(1,2)],default));
        Assert.True(operations.Unknown);
        var result=await service.CreateAsync("alice",id,[new(1,2)],default);
        Assert.Equal(42,result.Id);
        Assert.Equal(1,remote.Creates);
        Assert.Equal(42,operations.Confirmed);
    }
    [Fact]
    public async Task UnresolvedRetryUsesTheSameIdempotentRemoteOperation()
    {
        var operations=new Operations { First=false, Unknown=true };
        var remote=new Remote(operations);
        var service=new CoordinatedOrders(operations,remote);
        var key = Guid.NewGuid();
        await Assert.ThrowsAsync<OrderPendingException>(() => service.CreateAsync("alice",key,[new(1,2)],default));
        Assert.Equal(1,remote.Creates);
        Assert.Equal(42,(await service.CreateAsync("alice",key,[new(1,2)],default)).Id);
        Assert.Equal(1,remote.Creates);
    }
    private sealed class Operations : IOrderOperations
    {
        public bool First=true;
        public bool Unknown;
        public bool Rejected;
        public int? Confirmed;
        public string? Fingerprint;
        public Task<OperationClaim> BeginAsync(string ownerId, Guid id, string fingerprint, CancellationToken token, AcceptedOrder? acceptance = null)
        { Fingerprint=fingerprint; var acquired=First; First=false; return Task.FromResult(new OperationClaim(acquired,Rejected?"Rejected":Unknown?"Unknown":"Pending",Confirmed)); }
        public Task RejectAsync(string ownerId, Guid id, CancellationToken token) { Rejected=true; return Task.CompletedTask; }
        public Task MarkUnknownAsync(string ownerId, Guid id, CancellationToken token) { Unknown=true; return Task.CompletedTask; }
        public Task ConfirmAsync(string ownerId, Guid id, int orderId, CancellationToken token) { Confirmed=orderId; return Task.CompletedTask; }
    }
    private sealed class Remote(Operations operations) : IRemoteOrders
    {
        public int Creates;
        private Order? _saved;
        public Task<Order> CreateAsync(string ownerId, Guid id, IReadOnlyList<OrderLine> lines, CancellationToken token, string? acceptedSignature = null)
        {
            Assert.True(operations.Unknown);
            Creates++; _saved=new Order(42,ownerId,"S42","sale");
            throw new OrderProviderUnavailableException();
        }
        public Task<Order?> ResolveAsync(string ownerId, Guid id, CancellationToken token) => Task.FromResult(_saved);
        public Task<Order?> FindAsync(string ownerId, int orderId, CancellationToken token) => Task.FromResult(_saved);
    }
}
