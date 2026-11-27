using ECommerce.Infrastructure.Identity;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace ECommerce.IntegrationTests;

public sealed class RefreshTokenRedemptionTests
{
    [Fact]
    public async Task RedemptionSurvivesReopeningAndConcurrentUseHasOneWinner()
    {
        var file = Path.Combine(Path.GetTempPath(),"refresh-redemption-"+Guid.NewGuid()+".db");
        var options = new DbContextOptionsBuilder<BuyerDbContext>().UseSqlite($"Data Source={file};Pooling=False").Options;
        try
        {
            await using(var setup = new BuyerDbContext(options))
            {
                await setup.Database.MigrateAsync();
                setup.Users.Add(new IdentityUser { Id="buyer" });
                await setup.SaveChangesAsync();
            }
            var now = DateTimeOffset.UtcNow.UtcTicks;
            var hash = new string('A',64);
            async Task<bool> Redeem()
            {
                await using var db = new BuyerDbContext(options);
                return await new SqliteRefreshTokenRedemptions(db).TryRedeemAsync("buyer",hash,now+TimeSpan.TicksPerDay,now,default);
            }
            var results = await Task.WhenAll(Task.Run(Redeem),Task.Run(Redeem));
            Assert.Single(results,x=>x);
            Assert.False(await Redeem());
            await using var reopened = new BuyerDbContext(options);
            var row = await reopened.RefreshTokenRedemptions.SingleAsync();
            Assert.Equal(hash,row.TokenHash);
            Assert.Equal("buyer",row.OwnerId);
        }
        finally { File.Delete(file); }
    }

    [Fact]
    public async Task ExpiredRecordsAreRemovedWithoutRemovingLiveRedemptions()
    {
        var file = Path.Combine(Path.GetTempPath(),"refresh-expiry-"+Guid.NewGuid()+".db");
        var options = new DbContextOptionsBuilder<BuyerDbContext>().UseSqlite($"Data Source={file};Pooling=False").Options;
        try
        {
            await using var db = new BuyerDbContext(options);
            await db.Database.MigrateAsync();
            db.Users.Add(new IdentityUser { Id="buyer" });
            await db.SaveChangesAsync();
            var store = new SqliteRefreshTokenRedemptions(db);
            Assert.True(await store.TryRedeemAsync("buyer",new string('A',64),10,1,default));
            Assert.True(await store.TryRedeemAsync("buyer",new string('B',64),100,1,default));
            Assert.True(await store.TryRedeemAsync("buyer",new string('C',64),100,10,default));
            Assert.Equal(2,await db.RefreshTokenRedemptions.CountAsync());
            Assert.False(await store.TryRedeemAsync("buyer",new string('B',64),100,10,default));
        }
        finally { File.Delete(file); }
    }
}
