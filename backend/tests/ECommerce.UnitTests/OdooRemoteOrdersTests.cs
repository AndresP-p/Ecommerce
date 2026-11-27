using System.Net;
using System.Text.Json;
using ECommerce.Infrastructure.Odoo;
using ECommerce.Domain.Orders;
namespace ECommerce.UnitTests;
public sealed class OdooRemoteOrdersTests
{
    [Theory]
    [InlineData("rejected", typeof(ECommerce.Application.Orders.OrderRejectedException))]
    [InlineData("price_changed", typeof(ECommerce.Application.Orders.OrderPriceChangedException))]
    [InlineData("busy", typeof(ECommerce.Application.Orders.OrderBusyException))]
    [InlineData("conflict", typeof(ECommerce.Application.Orders.OperationConflictException))]
    [InlineData("unexpected", typeof(ECommerce.Application.Orders.OrderProviderUnavailableException))]
    public async Task CheckoutOutcomesAreExplicit(string status, Type expected)
    {
        using var handler = new Handler(_ => Task.FromResult(Reply(JsonSerializer.Serialize(new { status }))));
        using var http = new HttpClient(handler) { BaseAddress = new Uri("https://odoo.example/") };
        var remote = new OdooRemoteOrders(new OdooRpc(http,"db","key"), new Directory());
        var error = await Record.ExceptionAsync(() => remote.CreateAsync("alice", Guid.NewGuid(), [new(1, 1)], default));
        Assert.IsType(expected, error);
    }
    [Fact]
    public async Task CreatesWithServerPartnerAndOdooPricesThenReadsConfirmedOrder()
    {
        var operation=Guid.NewGuid(); var reference=$"mobile:alice:{operation:D}";
        var confirmed=false;
        using var handler=new Handler(async request => {
            using var body=JsonDocument.Parse(await request.Content!.ReadAsStringAsync());
            var path=request.RequestUri!.AbsolutePath;
            if(path.EndsWith("/mobile_checkout")) {
                var values=body.RootElement;
                Assert.Equal(17,values.GetProperty("partner_id").GetInt32());
                Assert.Equal(operation.ToString("D"),values.GetProperty("operation_key").GetString());
                Assert.Equal(new string('a',64),values.GetProperty("accepted_signature").GetString());
                var line=values.GetProperty("lines")[0];
                Assert.False(line.TryGetProperty("price_unit",out _));
                Assert.Equal(2,line.GetProperty("quantity").GetInt32());
                confirmed=true; return Reply("{\"status\":\"confirmed\",\"id\":42,\"state\":\"sale\"}");
            }
            Assert.EndsWith("/search_read",path);
            Assert.True(confirmed);
            return Reply(JsonSerializer.Serialize(new[]{new { id=42,name="S0042",state="sale",client_order_ref=reference,partner_id=new object[]{17,"Buyer"} }}));
        });
        using var http=new HttpClient(handler){BaseAddress=new Uri("https://odoo.example/")};
        var order=await new OdooRemoteOrders(new OdooRpc(http,"db","key"),new Directory()).CreateAsync("alice",operation,[new OrderLine(1,2)],default,new string('a',64));
        Assert.Equal(42,order.Id); Assert.Equal("sale",order.State);
    }
    [Fact]
    public async Task ForeignReferenceIsNeverReturned()
    {
        using var handler=new Handler(_ => Task.FromResult(Reply(JsonSerializer.Serialize(new[]{new { id=42,name="PRIVATE",state="sale",client_order_ref="mobile:bob:operation",partner_id=new object[]{17,"Buyer"} }}))));
        using var http=new HttpClient(handler){BaseAddress=new Uri("https://odoo.example/")};
        Assert.Null(await new OdooRemoteOrders(new OdooRpc(http,"db","key"),new Directory()).FindAsync("alice",42,default));
    }
    private static HttpResponseMessage Reply(string body) => new(HttpStatusCode.OK){Content=new StringContent(body)};
    private sealed class Directory : IOdooBuyerDirectory { public Task<int?> FindPartnerAsync(string ownerId,CancellationToken token)=>Task.FromResult<int?>(17); public Task<int> GetPartnerAsync(string ownerId,CancellationToken token)=>Task.FromResult(17); }
    private sealed class Handler(Func<HttpRequestMessage,Task<HttpResponseMessage>> action):HttpMessageHandler
    { protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request,CancellationToken token)=>action(request); }
}
