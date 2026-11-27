using System.Net;
using System.Text.Json;
using ECommerce.Application.Catalog;
using ECommerce.Infrastructure.Odoo;
namespace ECommerce.UnitTests;

public sealed class CategoryCursorTests
{
    [Theory]
    [InlineData("{}")]
    [InlineData("[{\"id\":1}]")]
    [InlineData("[{\"id\":0,\"display_name\":\"A\"}]")]
    [InlineData("[{\"id\":2,\"display_name\":\" \"}]")]
    [InlineData("[{\"id\":3,\"display_name\":\"A\"},{\"id\":2,\"display_name\":\"B\"}]")]
    [InlineData("[{\"id\":2,\"display_name\":\"A\"},{\"id\":2,\"display_name\":\"A\"}]")]
    public async Task InvalidProviderPageIsUnavailable(string response)
    {
        using var recorder = new Recorder { Response = response };
        using var http = new HttpClient(recorder) { BaseAddress = new Uri("https://odoo.example/") };
        await Assert.ThrowsAsync<CatalogUnavailableException>(()=>
            new ListCategories(new OdooCatalog(http,"db","key")).ExecuteAsync(default));
    }
    [Fact]
    public async Task NativeCategoriesUseBoundedAscendingCursor()
    {
        using var recorder = new Recorder();
        using var http = new HttpClient(recorder) { BaseAddress = new Uri("https://odoo.example/") };
        await new ListCategories(new OdooCatalog(http,"db","key")).ExecuteAsync(default,afterId:100,limit:50);
        using var body = JsonDocument.Parse(recorder.Body!);
        Assert.Equal(50,body.RootElement.GetProperty("limit").GetInt32());
        Assert.Equal("id asc",body.RootElement.GetProperty("order").GetString());
        Assert.Contains(body.RootElement.GetProperty("domain").EnumerateArray(), x=>
            x[0].GetString()=="id" && x[1].GetString()==">" && x[2].GetInt32()==100);
    }

    [Theory]
    [InlineData(0,100)]
    [InlineData(-1,100)]
    [InlineData(1,0)]
    [InlineData(1,101)]
    public async Task InvalidCategoryPageDoesNotReachProvider(int cursor,int limit)
    {
        using var recorder = new Recorder();
        using var http = new HttpClient(recorder) { BaseAddress = new Uri("https://odoo.example/") };
        await Assert.ThrowsAsync<ArgumentOutOfRangeException>(()=>new ListCategories(new OdooCatalog(http,"db","key"))
            .ExecuteAsync(default,afterId:cursor,limit:limit));
        Assert.Null(recorder.Body);
    }
    private sealed class Recorder:HttpMessageHandler
    {
        public string? Body;
        public string Response = "[]";
        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request,CancellationToken token)
        {
            Body=await request.Content!.ReadAsStringAsync(token);
            return new(HttpStatusCode.OK) { Content=new StringContent(Response) };
        }
    }
}
