using System.Net;
using System.Text.Json;
using ECommerce.Infrastructure.Odoo;

namespace ECommerce.UnitTests;

public sealed class CatalogVariantPriceTests
{
    [Fact]
    public async Task Catalogue_uses_variant_price_including_attribute_extras()
    {
        using var handler = new VariantHandler();
        using var http = new HttpClient(handler) { BaseAddress = new Uri("https://erp.test/") };
        var product = await new OdooCatalog(http, "db", "key").FindAsync(7, default);
        Assert.NotNull(product);
        Assert.Equal(65.5m, product.IndicativePrice);
        Assert.Equal(42, product.TemplateId);
        Assert.True(product.IsNew);
        var attribute = Assert.Single(product.Attributes!);
        Assert.Equal(12, attribute.AttributeId);
        Assert.Equal("Talla", attribute.Attribute);
        Assert.Equal(91, attribute.ValueId);
        Assert.Equal("39", attribute.Value);
        Assert.Contains("product_tmpl_id", handler.RequestedFields);
        Assert.Contains("lst_price", handler.RequestedFields);
        Assert.DoesNotContain("list_price", handler.RequestedFields);
    }

    [Fact]
    public async Task Products_without_variants_accept_Odoo_false_for_empty_json_fields()
    {
        using var http = new HttpClient(new VariantHandler(true)) { BaseAddress = new Uri("https://erp.test/") };
        var product = await new OdooCatalog(http, "db", "key").FindAsync(7, default);
        Assert.NotNull(product);
        Assert.Empty(product.Attributes!);
    }

    private sealed class VariantHandler(bool empty = false) : HttpMessageHandler
    {
        public string[] RequestedFields { get; private set; } = [];

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
        {
            using var body = JsonDocument.Parse(await request.Content!.ReadAsStringAsync(token));
            RequestedFields = body.RootElement.GetProperty("fields").EnumerateArray().Select(x => x.GetString()!).ToArray();
            return new(HttpStatusCode.OK) { Content = new StringContent(JsonSerializer.Serialize(new[] {
                new { id = 7, name = "Derby", mobile_is_new = true, product_tmpl_id = new object[] {42, "Derby"}, list_price = 58m, lst_price = 65.5m,
                    mobile_variant_attributes = empty ? (object)false : new[] {new {attributeId = 12, attribute = "Talla", valueId = 91, value = "39"}},
                    currency_id = new object[] { 1, "USD" }, description_sale = false,
                    mobile_image_revision = new string('a', 64) }
            })) };
        }
    }
}
