using ECommerce.Infrastructure.Identity;
using ECommerce.Infrastructure.Orders;
using ECommerce.Application.Orders;
using Microsoft.EntityFrameworkCore;
using Microsoft.AspNetCore.Identity;
namespace ECommerce.IntegrationTests;
public sealed class OrderOperationTests
{
    [Fact]
    public async Task RejectionSurvivesRestartAndCannotOverwriteConfirmation()
    {
        var file = Path.Combine(Path.GetTempPath(), "ecommerce-rejected-" + Guid.NewGuid() + ".db");
        var options = new DbContextOptionsBuilder<BuyerDbContext>().UseSqlite($"Data Source={file};Pooling=False").Options;
        var rejected = Guid.NewGuid(); var confirmed = Guid.NewGuid();
        try {
            await using (var db = new BuyerDbContext(options)) {
                await db.Database.MigrateAsync();
                db.Users.AddRange(new IdentityUser {Id="alice"},new IdentityUser {Id="bob"});
                await db.SaveChangesAsync();
                var store = new SqliteOrderOperations(db);
                await store.BeginAsync("alice", rejected, new string('A',64), default);
                await store.MarkUnknownAsync("alice", rejected, default);
                await store.RejectAsync("alice", rejected, default);
                await store.BeginAsync("alice", confirmed, new string('A',64), default);
                await store.ConfirmAsync("alice", confirmed, 42, default);
                await Assert.ThrowsAsync<OperationConflictException>(() => store.RejectAsync("alice", confirmed, default));
            }
            await using var reopened = new BuyerDbContext(options);
            var resumed = new SqliteOrderOperations(reopened);
            Assert.Null(await resumed.ReadAsync("bob",confirmed,default));
            Assert.Equal("Rejected",(await resumed.ReadAsync("alice",rejected,default))!.State);
            var persistedConfirmation = await resumed.ReadAsync("alice",confirmed,default);
            Assert.Equal("Confirmed",persistedConfirmation!.State);
            Assert.Equal(42,persistedConfirmation.OrderId);
            var claim = await resumed.BeginAsync("alice", rejected, new string('A',64), default);
            Assert.False(claim.Acquired);
            Assert.Equal("Rejected", claim.State);
            await resumed.RejectAsync("alice", rejected, default);
            await Assert.ThrowsAsync<OperationConflictException>(() => resumed.ConfirmAsync("alice", rejected, 43, default));
        } finally { File.Delete(file); }
    }
    [Fact]
    public async Task ConcurrentRetryHasOneOwnerAndPersistsAcrossContexts()
    {
        var file = Path.Combine(Path.GetTempPath(), "ecommerce-operations-" + Guid.NewGuid() + ".db");
        var options = new DbContextOptionsBuilder<BuyerDbContext>().UseSqlite($"Data Source={file};Pooling=False").Options;
        try {
            await using (var setup = new BuyerDbContext(options)) { await setup.Database.MigrateAsync(); setup.Users.AddRange(new IdentityUser {Id="alice"},new IdentityUser {Id="bob"}); await setup.SaveChangesAsync(); }
            var operation = Guid.NewGuid();
            var gate = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
            Task<OperationClaim> Start() => Task.Run(async () => {
                await gate.Task;
                await using var db = new BuyerDbContext(options);
                return await new SqliteOrderOperations(db).BeginAsync("alice", operation, new string('A',64), default);
            });
            var first = Start(); var second = Start(); gate.SetResult();
            var claims = await Task.WhenAll(first, second);
            Assert.Single(claims, result => result.Acquired);
            await using var reopened = new BuyerDbContext(options);
            var store = new SqliteOrderOperations(reopened);
            Assert.False((await store.BeginAsync("alice", operation, new string('A',64), default)).Acquired);
            await Assert.ThrowsAsync<OperationConflictException>(async () => await store.BeginAsync("alice", operation, new string('B',64), default));
            Assert.True((await store.BeginAsync("bob", operation, new string('A',64), default)).Acquired);
        } finally { File.Delete(file); }
    }
    [Fact]
    public async Task UnknownAndConfirmedOutcomesSurviveRestartWithoutReacquiring()
    {
        var file=Path.Combine(Path.GetTempPath(), "ecommerce-outcome-"+Guid.NewGuid()+".db");
        var options=new DbContextOptionsBuilder<BuyerDbContext>().UseSqlite($"Data Source={file};Pooling=False").Options;
        var operation=Guid.NewGuid();
        try {
            await using (var db=new BuyerDbContext(options)) {
                await db.Database.MigrateAsync();
                db.Users.AddRange(new IdentityUser {Id="alice"},new IdentityUser {Id="bob"});
                await db.SaveChangesAsync();
                var store=new SqliteOrderOperations(db);
                Assert.True((await store.BeginAsync("alice",operation,new string('A',64),default)).Acquired);
                await store.MarkUnknownAsync("alice",operation,default);
            }
            await using var reopened=new BuyerDbContext(options);
            var resumed=new SqliteOrderOperations(reopened);
            var uncertain=await resumed.BeginAsync("alice",operation,new string('A',64),default);
            Assert.False(uncertain.Acquired);
            Assert.Equal("Unknown",uncertain.State);
            await resumed.ConfirmAsync("alice",operation,42,default);
            await resumed.MarkUnknownAsync("alice",operation,default);
            var confirmed=await resumed.BeginAsync("alice",operation,new string('A',64),default);
            Assert.Equal("Confirmed",confirmed.State);
            Assert.Equal(42,confirmed.OrderId);
            await Assert.ThrowsAsync<OperationConflictException>(() => resumed.ConfirmAsync("alice",operation,43,default));
        } finally { File.Delete(file); }
    }
}
