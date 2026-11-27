using System.Net;
using System.Text.Json;
using ECommerce.Application.Catalog;
using ECommerce.Infrastructure.Odoo;
namespace ECommerce.UnitTests;

public sealed class CatalogCursorTests
{
    [Fact]
    public async Task CursorUsesStableNativeIdWithoutGrowingOffset()
    {
        using var recorder = new Recorder();
        using var http = new HttpClient(recorder) { BaseAddress = new Uri("https://odoo.example/") };
        await new ListProducts(new OdooCatalog(http,"db","key")).ExecuteAsync(0,21,default,3,"Café",afterId:15000);
        using var body = JsonDocument.Parse(recorder.Body!);
        Assert.Equal(0,body.RootElement.GetProperty("offset").GetInt32());
        Assert.Equal("id asc",body.RootElement.GetProperty("order").GetString());
        Assert.Contains(body.RootElement.GetProperty("domain").EnumerateArray(), x=>
            x.ValueKind==JsonValueKind.Array && x[0].GetString()=="id" && x[1].GetString()==">" && x[2].GetInt32()==15000);
    }

    [Theory]
    [InlineData(0,0)]
    [InlineData(0,-1)]
    [InlineData(20,10)]
    public async Task InvalidOrConflictingCursorDoesNotReachProvider(int offset,int afterId)
    {
        using var recorder = new Recorder();
        using var http = new HttpClient(recorder) { BaseAddress = new Uri("https://odoo.example/") };
        await Assert.ThrowsAsync<ArgumentOutOfRangeException>(()=>new ListProducts(new OdooCatalog(http,"db","key"))
            .ExecuteAsync(offset,21,default,afterId:afterId));
        Assert.Null(recorder.Body);
    }
    private sealed class Recorder:HttpMessageHandler
    {
        public string? Body;
        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request,CancellationToken token)
        {
            Body=await request.Content!.ReadAsStringAsync(token);
            return new(HttpStatusCode.OK) { Content=new StringContent("[]") };
        }
    }
}
