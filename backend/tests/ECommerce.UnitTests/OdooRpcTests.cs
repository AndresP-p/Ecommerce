using System.Net;
using System.Text.Json;
using ECommerce.Infrastructure.Odoo;
namespace ECommerce.UnitTests;
public sealed class OdooRpcTests
{
    [Fact]
    public async Task RpcPreservesArgumentsAndUsesBearerHeader()
    {
        using var handler=new Handler(async request => {
            Assert.Equal("/prefix/json/2/sale.order/action_confirm",request.RequestUri!.AbsolutePath);
            Assert.Equal("bearer",request.Headers.Authorization!.Scheme);
            Assert.Equal("test-key",request.Headers.Authorization.Parameter);
            Assert.Equal("test-db",request.Headers.GetValues("X-Odoo-Database").Single());
            Assert.True(request.Content!.Headers.ContentLength > 0);
            using var body=JsonDocument.Parse(await request.Content.ReadAsStringAsync());
            Assert.Equal(42,body.RootElement.GetProperty("ids")[0].GetInt32());
            return new HttpResponseMessage(HttpStatusCode.OK) { Content=new StringContent("true") };
        });
        using var http=new HttpClient(handler) { BaseAddress=new Uri("https://odoo.example/prefix/") };
        using var result=await new OdooRpc(http,"test-db","test-key").CallAsync("sale.order","action_confirm",new { ids=new[]{42} },default);
        Assert.True(result.RootElement.GetBoolean());
    }
    [Theory]
    [InlineData(500,"private-provider-trace")]
    [InlineData(401,"private-provider-trace")]
    [InlineData(200,"malformed-provider-body")]
    public async Task RpcDoesNotLeakProviderBodyOrRetry(int status,string content)
    {
        var calls=0;
        using var handler=new Handler(request => {
            calls++;
            return Task.FromResult(new HttpResponseMessage((HttpStatusCode)status) { Content=new StringContent(content) });
        });
        using var http=new HttpClient(handler) { BaseAddress=new Uri("https://odoo.example/") };
        var error=await Assert.ThrowsAsync<OdooRpcException>(() => new OdooRpc(http,"db","key").CallAsync("sale.order","create",new{},default));
        Assert.DoesNotContain(content,error.ToString());
        Assert.Equal(1,calls);
    }
    private sealed class Handler(Func<HttpRequestMessage,Task<HttpResponseMessage>> action) : HttpMessageHandler
    {
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request,CancellationToken token) => action(request);
    }
}
