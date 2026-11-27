using ECommerce.Infrastructure.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.AspNetCore.Identity;
namespace ECommerce.IntegrationTests;
public sealed class IdentitySchemaTests
{
    [Fact]
    public async Task SchemaUpgradeIsRepeatableAndPreservesAccounts()
    {
        var file = Path.Combine(Path.GetTempPath(), "ecommerce-schema-" + Guid.NewGuid() + ".db");
        try {
            var options = new DbContextOptionsBuilder<BuyerDbContext>().UseSqlite($"Data Source={file};Pooling=False").Options;
            await using (var first = new BuyerDbContext(options)) {
                Assert.NotEmpty(first.Database.GetMigrations());
                await first.Database.MigrateAsync();
                first.Users.Add(new IdentityUser { Id = "buyer", UserName = "buyer@example.com", NormalizedUserName = "BUYER@EXAMPLE.COM" });
                await first.SaveChangesAsync();
            }
            await using var second = new BuyerDbContext(options);
            await second.Database.MigrateAsync();
            Assert.Equal("buyer@example.com", (await second.Users.SingleAsync()).UserName);
            Assert.Empty(await second.Database.GetPendingMigrationsAsync());
        } finally { File.Delete(file); }
    }
}
