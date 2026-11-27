using System.Net;
using System.Text.Json;
using ECommerce.Application.Catalog;
using ECommerce.Infrastructure.Odoo;

namespace ECommerce.UnitTests;

public sealed class CatalogImageRevisionTests
{
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task Revision_is_mapped_and_malformed_revisions_fail_closed(bool valid)
    {
        var revision = valid ? new string('a', 64) : "https://foreign.test/image";
        using var http = new HttpClient(new Handler(revision)) { BaseAddress = new Uri("https://erp.test/") };
        var catalog = new OdooCatalog(http, "db", "key");
        if (valid)
            Assert.Equal(revision, (await catalog.ListAsync(0, 20, default)).Single().ImageRevision);
        else
            await Assert.ThrowsAsync<CatalogUnavailableException>(() => catalog.ListAsync(0, 20, default));
    }

    private sealed class Handler(string revision) : HttpMessageHandler
    {
        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
        {
            using var body = JsonDocument.Parse(await request.Content!.ReadAsStringAsync(token));
            Assert.Contains(body.RootElement.GetProperty("fields").EnumerateArray(), field => field.GetString() == "mobile_image_revision");
            return new(HttpStatusCode.OK) { Content = new StringContent(JsonSerializer.Serialize(new[] {
                new { id = 7, name = "Test", mobile_variant_attributes = Array.Empty<object>(), mobile_is_new = false, product_tmpl_id = new object[] {42, "Test"}, lst_price = 1, currency_id = new object[] {1, "USD"}, description_sale = false, mobile_image_revision = revision }
            })) };
        }
    }
}
