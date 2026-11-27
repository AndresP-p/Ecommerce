using ECommerce.Application.Orders;
using ECommerce.Infrastructure.Identity;
using ECommerce.Infrastructure.Orders;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
namespace ECommerce.IntegrationTests;

public sealed class TechnicalIntegrityTests
{
    private static readonly string Fingerprint = new('A',64);
    private static async Task<BuyerDbContext> OpenAsync()
    {
        var db = new BuyerDbContext(new DbContextOptionsBuilder<BuyerDbContext>().UseSqlite("Data Source=:memory:").Options);
        await db.Database.OpenConnectionAsync();
        await db.Database.MigrateAsync();
        db.Users.AddRange(new IdentityUser { Id="alice" },new IdentityUser { Id="bob" });
        await db.SaveChangesAsync();
        return db;
    }
    [Fact]
    public async Task OperationCannotReferenceAnAbsentBuyer()
    {
        await using var db = await OpenAsync();
        await Assert.ThrowsAsync<DbUpdateException>(() => new SqliteOrderOperations(db).BeginAsync("missing",Guid.NewGuid(),Fingerprint,default));
    }
    [Fact]
    public async Task DatabaseRejectsEmptyOperationKeyAndMalformedDigest()
    {
        await using var db = await OpenAsync();
        foreach (var row in new[] {
            new OrderOperation {OwnerId="alice",OperationId=Guid.Empty,Fingerprint=Fingerprint},
            new OrderOperation {OwnerId="alice",OperationId=Guid.NewGuid(),Fingerprint=new string('Z',64)},
            new OrderOperation {OwnerId="alice",OperationId=Guid.NewGuid(),Fingerprint=new string('A',63)},
        }) {
            db.OrderOperations.Add(row);
            await Assert.ThrowsAsync<DbUpdateException>(() => db.SaveChangesAsync());
            db.ChangeTracker.Clear();
        }
    }
    [Theory]
    [InlineData("Confirmed",null)]
    [InlineData("Unknown",42)]
    [InlineData("Other",null)]
    public async Task DatabaseRejectsImpossibleOperationOutcomes(string state,int? orderId)
    {
        await using var db = await OpenAsync();
        db.OrderOperations.Add(new OrderOperation {OwnerId="alice",OperationId=Guid.NewGuid(),Fingerprint=Fingerprint,State=state,OrderId=orderId});
        await Assert.ThrowsAsync<DbUpdateException>(() => db.SaveChangesAsync());
    }
    [Fact]
    public async Task OneErpOrderCannotBeConfirmedForTwoTechnicalOperations()
    {
        await using var db = await OpenAsync();
        var store = new SqliteOrderOperations(db);
        var first=Guid.NewGuid();var second=Guid.NewGuid();
        await store.BeginAsync("alice",first,Fingerprint,default);
        await store.ConfirmAsync("alice",first,42,default);
        await store.BeginAsync("bob",second,Fingerprint,default);
        await Assert.ThrowsAsync<OperationConflictException>(() => store.ConfirmAsync("bob",second,42,default));
    }
}
