using System.Text.Json;
using ECommerce.Application.Catalog;
using ECommerce.Domain.Catalog;
namespace ECommerce.Infrastructure.Odoo;

/// Fetches only public catalogue raster media; never forwards an ERP URL or credential.
public sealed class OdooProductImages(OdooRpc rpc) : IProductImages
{
    private const int MaximumBytes = 512 * 1024;
    public async Task<ProductImage?> FindAsync(int productId, CancellationToken token, int? photoId = null)
    {
        try {
            using var response = photoId is int additional
                ? await rpc.CallAsync("product.product", "mobile_gallery_image", new { product_id = productId, photo_id = additional }, token)
                : await rpc.CallAsync("product.product", "search_read", new {
                domain = new object[] { new object[] { "id", "=", productId }, new object[] { "active", "=", true }, new object[] { "sale_ok", "=", true } },
                fields = new[] { "id", "mobile_image_512" }, limit = 1
            }, token);
            var rows = response.RootElement.EnumerateArray().ToArray();
            if (rows.Length == 0) return null;
            if (rows.Length != 1 || rows[0].GetProperty("id").GetInt32() != (photoId ?? productId)) throw new FormatException();
            var image = rows[0].GetProperty("mobile_image_512");
            if (image.ValueKind is JsonValueKind.False or JsonValueKind.Null) return null;
            int? declaredSize = null;
            if (image.ValueKind == JsonValueKind.Object) {
                declaredSize = image.GetProperty("size").GetInt32();
                if (declaredSize < 0 || declaredSize > MaximumBytes) throw new FormatException();
                image = image.GetProperty("content");
            }
            var encoded = image.GetString() ?? throw new FormatException();
            if (encoded.Length > (MaximumBytes + 2) / 3 * 4) throw new FormatException();
            var bytes = Convert.FromBase64String(encoded);
            if (bytes.Length > MaximumBytes || (declaredSize.HasValue && declaredSize != bytes.Length)) throw new FormatException();
            var mime = RasterType(bytes) ?? throw new FormatException();
            return new ProductImage(bytes, mime);
        } catch (OdooRpcException) { throw new CatalogUnavailableException(); }
        catch (Exception exception) when (exception is JsonException or FormatException or InvalidOperationException or KeyNotFoundException or OverflowException) {
            throw new CatalogUnavailableException();
        }
    }
    private static string? RasterType(ReadOnlySpan<byte> bytes)
    {
        if (bytes.Length >= 8 && bytes[..8].SequenceEqual(new byte[] {137,80,78,71,13,10,26,10})) return "image/png";
        if (bytes.Length >= 3 && bytes[0] == 255 && bytes[1] == 216 && bytes[2] == 255) return "image/jpeg";
        if (bytes.Length >= 12 && bytes[..4].SequenceEqual("RIFF"u8) && bytes.Slice(8,4).SequenceEqual("WEBP"u8)) return "image/webp";
        return null;
    }
}
