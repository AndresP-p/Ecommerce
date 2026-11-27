using System.Net;
using System.Text.Json;
using ECommerce.Infrastructure.Odoo;
namespace ECommerce.UnitTests;
public class OdooCatalogTests
{
    [Fact]
    public async Task CategoryFilterIsSentWithKnownContentLength()
    {
        using var handler = new RecordingHandler();
        using var http = new HttpClient(handler) { BaseAddress = new Uri("https://odoo.example/") };
        var catalog = new OdooCatalog(http, "test_database", "test_key");
        var products = await catalog.ListAsync(20, 5, CancellationToken.None, 3);
        Assert.Empty(products);
        Assert.Equal("/json/2/product.product/search_read", handler.Path);
        Assert.True(handler.Length > 0);
        using var body = JsonDocument.Parse(handler.Body!);
        Assert.Equal(20, body.RootElement.GetProperty("offset").GetInt32());
        Assert.Equal(5, body.RootElement.GetProperty("limit").GetInt32());
        Assert.Contains(body.RootElement.GetProperty("domain").EnumerateArray(), condition => condition[0].GetString() == "categ_id" && condition[2].GetInt32() == 3);
    }
    private sealed class RecordingHandler : HttpMessageHandler
    {
        public string? Body;
        public string? Path;
        public long? Length;
        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
        {
            Length = request.Content!.Headers.ContentLength;
            Path = request.RequestUri!.AbsolutePath;
            Body = await request.Content.ReadAsStringAsync(token);
            return new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent("[]") };
        }
    }
}
