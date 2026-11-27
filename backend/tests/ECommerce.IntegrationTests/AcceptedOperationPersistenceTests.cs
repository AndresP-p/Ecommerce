using ECommerce.Application.Orders;
using ECommerce.Domain.Orders;
using ECommerce.Infrastructure.Identity;
using ECommerce.Infrastructure.Orders;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;
namespace ECommerce.IntegrationTests;

public sealed class AcceptedOperationPersistenceTests
{
    [Fact]
    public async Task MigrationPreservesExistingConfirmedOperationWithoutInventingAcceptance()
    {
        var file=Path.Combine(Path.GetTempPath(),"accepted-upgrade-"+Guid.NewGuid()+".db");
        var options=new DbContextOptionsBuilder<BuyerDbContext>().UseSqlite($"Data Source={file};Pooling=False").Options;
        var id=Guid.NewGuid(); var fingerprint=new string('A',64);
        try {
            await using(var previous=new BuyerDbContext(options)) {
                await previous.GetService<IMigrator>().MigrateAsync("20261113014206_EnforceOperationIntegrity");
                previous.Users.Add(new IdentityUser { Id="alice" }); await previous.SaveChangesAsync();
                await previous.Database.ExecuteSqlInterpolatedAsync($"INSERT INTO OrderOperations (OwnerId,OperationId,Fingerprint,State,OrderId,CreatedAt) VALUES ({"alice"},{id},{fingerprint},{"Confirmed"},{42},{DateTimeOffset.UtcNow})");
            }
            await using var upgraded=new BuyerDbContext(options);
            await upgraded.Database.MigrateAsync();
            var claim=await new SqliteOrderOperations(upgraded).ReadAsync("alice",id,default);
            Assert.Equal("Confirmed",claim!.State);
            Assert.Equal(42,claim.OrderId);
            Assert.Null(claim.Acceptance);
            Assert.Empty(await upgraded.Set<OrderOperationLine>().ToListAsync());
        } finally { File.Delete(file); }
    }
    [Fact]
    public async Task AcceptedCartSurvivesRestartAndIsScopedToItsBuyer()
    {
        var file=Path.Combine(Path.GetTempPath(),"accepted-operation-"+Guid.NewGuid()+".db");
        var options=new DbContextOptionsBuilder<BuyerDbContext>().UseSqlite($"Data Source={file};Pooling=False").Options;
        var key=Guid.NewGuid();
        try {
            await using(var db=new BuyerDbContext(options)) {
                await db.Database.MigrateAsync();
                db.Users.Add(new IdentityUser { Id="alice" }); await db.SaveChangesAsync();
                await new SqliteOrderOperations(db).BeginAsync("alice",key,new string('A',64),default,
                    new AcceptedOrder(new string('a',64),[new(7,2),new(3,1)]));
            }
            await using var reopened=new BuyerDbContext(options);
            var store=new SqliteOrderOperations(reopened);
            var claim=await store.ReadAsync("alice",key,default);
            Assert.Equal(new string('a',64),claim!.Acceptance!.Signature);
            Assert.Equal(new[]{new OrderLine(3,1),new OrderLine(7,2)},claim.Acceptance.Lines);
            Assert.Null(await store.ReadAsync("bob",key,default));
            Assert.Equal(2,await reopened.Set<OrderOperationLine>().CountAsync());
            await Assert.ThrowsAsync<DbUpdateException>(async () => {
                reopened.Set<OrderOperationLine>().Add(new OrderOperationLine { OwnerId="alice",OperationId=key,ProductId=9,Quantity=0 });
                await reopened.SaveChangesAsync();
            });
        } finally { File.Delete(file); }
    }
}
