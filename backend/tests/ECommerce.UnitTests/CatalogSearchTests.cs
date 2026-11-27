using System.Net;
using System.Text.Json;
using ECommerce.Application.Catalog;
using ECommerce.Infrastructure.Odoo;

namespace ECommerce.UnitTests;

public sealed class CatalogSearchTests
{
    [Fact]
    public async Task SearchMatchesNameOrCodeLiterallyAndKeepsCategoryAndVisibility()
    {
        using var handler = new Recorder();
        using var http = new HttpClient(handler) { BaseAddress = new Uri("https://odoo.example/") };
        await new ListProducts(new OdooCatalog(http, "db", "key"))
            .ExecuteAsync(20, 5, default, 3, "  Café_50%\\  ");
        using var body = JsonDocument.Parse(handler.Body!);
        var domain = body.RootElement.GetProperty("domain").EnumerateArray().ToArray();
        Assert.Contains(domain, x => x.ValueKind == JsonValueKind.String && x.GetString() == "|");
        foreach (var field in new[] { "name", "default_code" })
            Assert.Contains(domain, x => x.ValueKind == JsonValueKind.Array &&
                x[0].GetString() == field && x[1].GetString() == "=ilike" && x[2].GetString() == "%Café\\_50\\%\\\\%");
        Assert.Contains(domain, x => x.ValueKind == JsonValueKind.Array && x[0].GetString() == "categ_id" && x[2].GetInt32() == 3);
        foreach (var field in new[] { "active", "sale_ok" })
            Assert.Contains(domain, x => x.ValueKind == JsonValueKind.Array && x[0].GetString() == field && x[2].GetBoolean());
        Assert.Equal(20, body.RootElement.GetProperty("offset").GetInt32());
    }

    [Theory]
    [InlineData("\ncoffee")]
    [InlineData("coffee\u0000")]
    public async Task ControlCharactersNeverReachProvider(string search)
    {
        using var handler = new Recorder();
        using var http = new HttpClient(handler) { BaseAddress = new Uri("https://odoo.example/") };
        await Assert.ThrowsAsync<ArgumentOutOfRangeException>(() =>
            new ListProducts(new OdooCatalog(http,"db","key")).ExecuteAsync(0,20,default,null,search));
        Assert.Null(handler.Body);
    }

    [Fact]
    public async Task ExcessiveSearchNeverReachesProvider()
    {
        using var handler = new Recorder();
        using var http = new HttpClient(handler) { BaseAddress = new Uri("https://odoo.example/") };
        await Assert.ThrowsAsync<ArgumentOutOfRangeException>(() =>
            new ListProducts(new OdooCatalog(http,"db","key")).ExecuteAsync(0,20,default,null,new string('a',121)));
        Assert.Null(handler.Body);
    }

    private sealed class Recorder : HttpMessageHandler
    {
        public string? Body;
        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
        {
            Body = await request.Content!.ReadAsStringAsync(token);
            return new(HttpStatusCode.OK) { Content = new StringContent("[]") };
        }
    }
}
