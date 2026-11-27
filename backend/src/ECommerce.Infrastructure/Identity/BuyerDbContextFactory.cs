using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Design;
namespace ECommerce.Infrastructure.Identity;
public sealed class BuyerDbContextFactory : IDesignTimeDbContextFactory<BuyerDbContext>
{
    public BuyerDbContext CreateDbContext(string[] args) => new(
        new DbContextOptionsBuilder<BuyerDbContext>()
            .UseSqlite(Environment.GetEnvironmentVariable("Identity__ConnectionString") ?? "Data Source=design-time-only.db")
            .Options);
}
