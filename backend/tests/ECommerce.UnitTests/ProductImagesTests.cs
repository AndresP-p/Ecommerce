using System.Net;
using System.Text;
using System.Text.Json;
using ECommerce.Application.Catalog;
using ECommerce.Infrastructure.Odoo;
namespace ECommerce.UnitTests;
public sealed class ProductImagesTests
{
    [Fact]
    public async Task Only_the_requested_sellable_product_image_is_returned()
    {
        const string png = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jgXcAAAAASUVORK5CYII=";
        var handler = new ImageHandler(JsonSerializer.Serialize(new[] { new { id = 7, mobile_image_512 = new { content = png, size = Convert.FromBase64String(png).Length } } }));
        var useCase = new FindProductImage(new OdooProductImages(new OdooRpc(new HttpClient(handler){BaseAddress=new Uri("https://erp.test/")},"erp","secret")));
        var image = await useCase.ExecuteAsync(7,default);
        Assert.NotNull(image);
        Assert.Equal("image/png",image.ContentType);
        Assert.Equal(Convert.FromBase64String(png),image.Content.ToArray());
        using var body = JsonDocument.Parse(handler.Body!);
        Assert.Contains(body.RootElement.GetProperty("fields").EnumerateArray(), row => row.GetString()=="mobile_image_512");
        Assert.Contains(body.RootElement.GetProperty("domain").EnumerateArray(), row => row[0].GetString()=="sale_ok" && row[2].GetBoolean());
        Assert.Contains(body.RootElement.GetProperty("domain").EnumerateArray(), row => row[0].GetString()=="active" && row[2].GetBoolean());
    }
    [Theory]
    [InlineData("[]")]
    [InlineData("[{\"id\":7,\"mobile_image_512\":false}]")]
    public async Task Absent_image_is_not_a_provider_failure(string body)
    {
        var images = Reader(body);
        Assert.Null(await images.FindAsync(7,default));
    }
    [Theory]
    [InlineData("[{\"id\":8,\"mobile_image_512\":false}]")]
    [InlineData("[{\"id\":7,\"mobile_image_512\":\"not-base64\"}]")]
    [InlineData("[{\"id\":7,\"mobile_image_512\":\"PHN2Zz48L3N2Zz4=\"}]")]
    public async Task Foreign_or_malformed_data_is_never_served(string body)
    {
        await Assert.ThrowsAsync<CatalogUnavailableException>(() => Reader(body).FindAsync(7,default));
    }
    [Fact]
    public async Task Invalid_id_never_contacts_provider()
    {
        var handler = new ImageHandler("[]");
        var useCase = new FindProductImage(new OdooProductImages(new OdooRpc(new HttpClient(handler){BaseAddress=new Uri("https://erp.test/")},"erp","secret")));
        await Assert.ThrowsAsync<ArgumentOutOfRangeException>(() => useCase.ExecuteAsync(0,default));
        Assert.Null(handler.Body);
    }
    private static OdooProductImages Reader(string body) => new(new OdooRpc(new HttpClient(new ImageHandler(body)){BaseAddress=new Uri("https://erp.test/")},"erp","secret"));
    private sealed class ImageHandler(string response) : HttpMessageHandler
    {
        public string? Body;
        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request,CancellationToken token)
        {
            Body=await request.Content!.ReadAsStringAsync(token);
            return new HttpResponseMessage(HttpStatusCode.OK){Content=new StringContent(response,Encoding.UTF8,"application/json")};
        }
    }
}
