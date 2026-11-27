using System.Net;
using System.Text.Json;
using ECommerce.Application.Orders;
using ECommerce.Infrastructure.Odoo;
namespace ECommerce.UnitTests;

public sealed class OdooPurchaseHistoryTests
{
    private const string Summary = """{"id":42,"reference":"S42","state":"sale","issued_at":"2026-11-12T12:00:00Z","currency":"USD","total":11.5,"invoice_state":"no"}""";
    [Fact]
    public async Task MapsRealAmountsAndUsesOnlyServerAssociatedPartner()
    {
        using var handler = new Handler(async request => {
            using var body = JsonDocument.Parse(await request.Content!.ReadAsStringAsync());
            Assert.Equal(17, body.RootElement.GetProperty("partner_id").GetInt32());
            if (request.RequestUri!.AbsolutePath.EndsWith("mobile_order_history"))
                return Reply("{\"items\":["+Summary+"],\"total_count\":1}");
            Assert.Equal(42,body.RootElement.GetProperty("order_id").GetInt32());
            return Reply(Summary[..^1]+""", "untaxed":10,"tax":1.5,"lines":[{"product_id":1,"name":"Product","quantity":2,"unit_price":5,"discount_percent":0,"subtotal":10,"tax":1.5,"total":11.5}],"transfers":[{"reference":"OUT/1","state":"assigned"}]}""");
        });
        using var http = new HttpClient(handler) { BaseAddress = new Uri("https://odoo.example/") };
        var source = new OdooPurchaseHistory(new OdooRpc(http,"db","key"),new Directory());
        var page = await source.ListAsync("alice",0,20,default);
        Assert.Equal(1,page.TotalCount);
        Assert.Equal("alice",Assert.Single(page.Items).OwnerId);
        var order = await source.FindAsync("alice",42,default);
        Assert.NotNull(order);
        Assert.Equal(11.5m,order.Header.Total);
        Assert.Equal(1.5m,order.Tax);
        Assert.Equal(2m,Assert.Single(order.Lines).Quantity);
        Assert.Equal("assigned",Assert.Single(order.Transfers).State);
        Assert.Equal(TimeSpan.Zero,order.Header.IssuedAt.Offset);
    }
    [Theory]
    [InlineData("{}")]
    [InlineData("{\"items\":[],\"total_count\":-1}")]
    public async Task MalformedHistoryIsAnErrorInsteadOfAnEmptyHistory(string json)
    {
        using var handler = new Handler(_ => Task.FromResult(Reply(json)));
        using var http = new HttpClient(handler) { BaseAddress = new Uri("https://odoo.example/") };
        await Assert.ThrowsAsync<OrderProviderUnavailableException>(() => new OdooPurchaseHistory(new OdooRpc(http,"db","key"),new Directory()).ListAsync("alice",0,20,default));
    }
    [Fact]
    public async Task AbsentOrForeignIdIsNeverReturnedAsAnOwnedOrder()
    {
        foreach (var json in new[]{"null", Summary[..^1]+""", "untaxed":10,"tax":1.5,"lines":[],"transfers":[]}"""}) {
            using var handler = new Handler(_ => Task.FromResult(Reply(json)));
            using var http = new HttpClient(handler) { BaseAddress = new Uri("https://odoo.example/") };
            Assert.Null(await new OdooPurchaseHistory(new OdooRpc(http,"db","key"),new Directory()).FindAsync("alice",99,default));
        }
    }
    [Fact]
    public async Task FilterPayloadUsesUtcAndServerPartnerWithoutChangingCountContract()
    {
        using var handler = new Handler(async request => {
            using var body = JsonDocument.Parse(await request.Content!.ReadAsStringAsync());
            var root=body.RootElement;
            Assert.Equal(17,root.GetProperty("partner_id").GetInt32());
            Assert.Equal("2026-01-01 05:00:00",root.GetProperty("issued_from").GetString());
            Assert.Equal("2026-01-02 05:00:00",root.GetProperty("issued_before").GetString());
            Assert.Equal("S%_",root.GetProperty("reference").GetString());
            Assert.Equal("sale",root.GetProperty("state").GetString());
            return Reply("{\"items\":[],\"total_count\":0}");
        });
        using var http = new HttpClient(handler) { BaseAddress=new Uri("https://odoo.example/") };
        var filter=new OrderHistoryFilter(new(2026,1,1,0,0,0,TimeSpan.FromHours(-5)),new(2026,1,2,0,0,0,TimeSpan.FromHours(-5)),"S%_","sale");
        var page=await new OdooPurchaseHistory(new OdooRpc(http,"db","key"),new Directory()).ListAsync("alice",0,20,default,filter);
        Assert.Empty(page.Items);
    }
    private static HttpResponseMessage Reply(string body) => new(HttpStatusCode.OK) { Content = new StringContent(body) };
    private sealed class Directory : IOdooBuyerDirectory
    { public Task<int?> FindPartnerAsync(string ownerId,CancellationToken token)=>Task.FromResult<int?>(17); public Task<int> GetPartnerAsync(string ownerId,CancellationToken token) => Task.FromResult(17); }
    private sealed class Handler(Func<HttpRequestMessage,Task<HttpResponseMessage>> action) : HttpMessageHandler
    { protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request,CancellationToken token) => action(request); }
}
