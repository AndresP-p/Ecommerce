using System.Text.Json;
using ECommerce.Application.Orders;
using ECommerce.Domain.Orders;
using ECommerce.Infrastructure.Identity;
using ECommerce.Infrastructure.Odoo;
using ECommerce.Infrastructure.Orders;
using Microsoft.EntityFrameworkCore;
using Microsoft.AspNetCore.Identity;
namespace ECommerce.IntegrationTests;
public sealed class LiveOdooTheoryAttribute : TheoryAttribute
{
    public LiveOdooTheoryAttribute()
    {
        if (Environment.GetEnvironmentVariable("ECOMMERCE_LIVE_ODOO") != "1")
            Skip = "Not executed: real Odoo integration requires explicit environment configuration.";
    }
}
public sealed class LiveOdooOrderTests
{
    [LiveOdooTheory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task FailureBeforeOrAfterRealOdooCreateRecoversToOneOrder(bool failAfterCommit)
    {
        string Config(string name) => Environment.GetEnvironmentVariable(name) ?? throw new InvalidOperationException($"Missing {name}");
        using var http = new HttpClient { BaseAddress = new Uri(Config("ECOMMERCE_ODOO_URL")), Timeout = TimeSpan.FromSeconds(30), MaxResponseContentBufferSize = 2*1024*1024 };
        var rpc = new OdooRpc(http, Config("ECOMMERCE_ODOO_DATABASE"), Config("ECOMMERCE_ODOO_KEY"));
        var productId = int.Parse(Config("ECOMMERCE_ODOO_PRODUCT"));
        var owner = Guid.NewGuid().ToString(); var operation = Guid.NewGuid();
        var file = Path.Combine(Path.GetTempPath(), "ecommerce-live-" + Guid.NewGuid() + ".db");
        var options = new DbContextOptionsBuilder<BuyerDbContext>().UseSqlite($"Data Source={file};Pooling=False").Options;
        try {
            await using (var first = new BuyerDbContext(options)) {
                await first.Database.MigrateAsync();
                first.Users.Add(new IdentityUser { Id = owner });
                await first.SaveChangesAsync();
                var directory = new SqliteOdooBuyerDirectory(first, rpc);
                await directory.GetPartnerAsync(owner, default);
                var initialRemote = new OdooRemoteOrders(rpc, directory);
                var quote = await new OdooOrderQuotes(rpc,directory).QuoteAsync(owner,[new(productId,1)],default);
                var service = new CoordinatedOrders(new SqliteOrderOperations(first), new LostReply(initialRemote, failAfterCommit));
                await Assert.ThrowsAsync<OrderPendingException>(() => service.CreateAsync(owner, operation, [new(productId,1)], default,quote.Signature));
            }
            await using var resumed = new BuyerDbContext(options);
            var remote = new OdooRemoteOrders(rpc, new SqliteOdooBuyerDirectory(resumed, rpc));
            var resumedStore = new SqliteOrderOperations(resumed);
            var buyer = new Buyer(owner);
            var retry = new RetryAcceptedOrder(resumedStore,
                new CreateOrder(new CoordinatedOrders(resumedStore,remote),buyer),buyer);
            // Original quote token is deliberately absent after the restart.
            var order = (await retry.ExecuteAsync(operation,default))!;
            Assert.True(order.Id > 0); Assert.Equal("sale", order.State);
            using var orders = await rpc.CallAsync("sale.order", "search_read", new {
                domain = new object[] { new object[] { "client_order_ref", "=", $"mobile:{owner}:{operation:D}" } },
                fields = new[] { "id", "name", "state", "amount_total" }, limit = 10
            }, default);
            Assert.Equal(1, orders.RootElement.GetArrayLength());
            Assert.Equal(order.Id, orders.RootElement[0].GetProperty("id").GetInt32());
            var report = Environment.GetEnvironmentVariable("ECOMMERCE_REPORT_DIR");
            if (report is not null) {
                Directory.CreateDirectory(report);
                await File.WriteAllTextAsync(Path.Combine(report,$"odoo-order-reconciliation-{failAfterCommit}.json"), orders.RootElement.GetRawText());
            }
        } finally { File.Delete(file); }
    }
    private sealed record Buyer(string? Id) : ICurrentBuyer;
    private sealed class LostReply(IRemoteOrders inner, bool failAfterCommit) : IRemoteOrders
    {
        public async Task<Order> CreateAsync(string ownerId,Guid operationId,IReadOnlyList<OrderLine> lines,CancellationToken token, string? acceptedSignature = null)
        { if (failAfterCommit) await inner.CreateAsync(ownerId,operationId,lines,token,acceptedSignature); throw new OrderProviderUnavailableException(); }
        public Task<Order?> ResolveAsync(string ownerId,Guid operationId,CancellationToken token) => inner.ResolveAsync(ownerId,operationId,token);
        public Task<Order?> FindAsync(string ownerId,int id,CancellationToken token) => inner.FindAsync(ownerId,id,token);
    }
}
