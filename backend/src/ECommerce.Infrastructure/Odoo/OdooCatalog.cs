using System.Text.Json;
using ECommerce.Application.Catalog;
using ECommerce.Domain.Catalog;
namespace ECommerce.Infrastructure.Odoo;
public sealed class OdooCatalog(HttpClient http, string database, string apiKey) : ICatalog
{
    public Task<IReadOnlyList<Product>> ListAsync(int offset, int limit, CancellationToken cancellationToken, int? categoryId = null, string? search = null, int? afterId = null, int? templateId = null)
        => QueryAsync(offset, limit, null, cancellationToken, categoryId, search, afterId, templateId);
    public async Task<Product?> FindAsync(int id, CancellationToken cancellationToken)
        => (await QueryAsync(0, 1, id, cancellationToken)).SingleOrDefault(product => product.Id == id);
    private async Task<IReadOnlyList<Product>> QueryAsync(int offset, int limit, int? id, CancellationToken cancellationToken, int? categoryId = null, string? search = null, int? afterId = null, int? templateId = null)
    {
        var domain = new List<object> { new object[] { "sale_ok", "=", true }, new object[] { "active", "=", true } };
        if (categoryId.HasValue) domain.Add(new object[] { "categ_id", "=", categoryId.Value });
        if (templateId.HasValue) domain.Add(new object[] { "product_tmpl_id", "=", templateId.Value });
        if (id.HasValue) domain.Add(new object[] { "id", "=", id.Value });
        if (afterId.HasValue) domain.Add(new object[] { "id", ">", afterId.Value });
        if (!templateId.HasValue && !id.HasValue && string.IsNullOrEmpty(search))
            domain.Add(new object[] { "mobile_catalog_primary", "=", true });
        if (!string.IsNullOrEmpty(search))
        {
            var literal = "%" + search.Replace("\\", "\\\\").Replace("%", "\\%").Replace("_", "\\_") + "%";
            domain.Add("|");
            domain.Add(new object[] { "name", "=ilike", literal });
            domain.Add(new object[] { "default_code", "=ilike", literal });
        }
        var fields = new List<string> { "id", "name", "lst_price", "currency_id", "description_sale", "mobile_image_revision", "product_tmpl_id", "mobile_is_new", "mobile_variant_attributes" };
        if (templateId.HasValue)
            fields.AddRange(["is_storable", "free_qty"]);
        if (id.HasValue)
            fields.Add("mobile_gallery_image_ids");
        using var data = await ReadAsync("product.product", new {
            domain,
            fields, offset, limit, order = "id asc"
        }, cancellationToken);
        try
        {
            return data.RootElement.EnumerateArray().Select(row => new Product(
                row.GetProperty("id").GetInt32(), row.GetProperty("name").GetString()!,
                row.GetProperty("lst_price").GetDecimal(), row.GetProperty("currency_id")[1].GetString()!,
                row.GetProperty("description_sale").ValueKind == JsonValueKind.String ? row.GetProperty("description_sale").GetString()! : "",
                ReadImageRevision(row), ReadTemplateId(row), row.GetProperty("mobile_is_new").GetBoolean(), ReadAttributes(row), ReadAvailablePairs(row), ReadGallery(row))).ToArray();
        }
        catch (Exception error) when (error is KeyNotFoundException or InvalidOperationException or FormatException or OverflowException)
        {
            throw new CatalogUnavailableException();
        }
    }
    private static IReadOnlyList<int>? ReadGallery(JsonElement row)
    {
        if (!row.TryGetProperty("mobile_gallery_image_ids", out var gallery) ||
            gallery.ValueKind == JsonValueKind.False)
            return null;
        var ids = gallery.EnumerateArray().Select(value => value.GetInt32()).ToArray();
        if (ids.Length > 12 || ids.Any(id => id <= 0) || ids.Distinct().Count() != ids.Length)
            throw new FormatException();
        return ids;
    }

    private static int? ReadAvailablePairs(JsonElement row)
    {
        if (!row.TryGetProperty("is_storable", out var storable) || !storable.GetBoolean())
            return null;
        return (int)Math.Clamp(decimal.Floor(row.GetProperty("free_qty").GetDecimal()), 0, int.MaxValue);
    }

    private static int ReadTemplateId(JsonElement row)
    {
        var relation = row.GetProperty("product_tmpl_id");
        if (relation.ValueKind != JsonValueKind.Array || relation.GetArrayLength() != 2 ||
            !relation[0].TryGetInt32(out var id) || id <= 0)
            throw new FormatException();
        return id;
    }

    private static IReadOnlyList<ProductAttributeValue> ReadAttributes(JsonElement row)
    {
        var values = row.GetProperty("mobile_variant_attributes");
        // Odoo serializes an unset/empty JSON field as false, including computed [].
        if (values.ValueKind == JsonValueKind.False) return Array.Empty<ProductAttributeValue>();
        if (values.ValueKind != JsonValueKind.Array) throw new FormatException();
        var result = new List<ProductAttributeValue>();
        var seen = new HashSet<int>();
        foreach (var value in values.EnumerateArray())
        {
            var attributeId = value.GetProperty("attributeId").GetInt32();
            var valueId = value.GetProperty("valueId").GetInt32();
            var attribute = value.GetProperty("attribute").GetString();
            var label = value.GetProperty("value").GetString();
            if (attributeId <= 0 || valueId <= 0 || !seen.Add(attributeId) ||
                string.IsNullOrWhiteSpace(attribute) || string.IsNullOrWhiteSpace(label))
                throw new FormatException();
            result.Add(new(attributeId, attribute, valueId, label));
        }
        return result.AsReadOnly();
    }

    private static string ReadImageRevision(JsonElement row)
    {
        var revision = row.GetProperty("mobile_image_revision").GetString();
        if (revision is null || revision.Length != 64 || revision.Any(c => !(c is >= '0' and <= '9' or >= 'a' and <= 'f')))
            throw new FormatException();
        return revision;
    }
    private async Task<JsonDocument> ReadAsync(string model, object body, CancellationToken cancellationToken)
    {
        try { return await new OdooRpc(http, database, apiKey).CallAsync(model, "search_read", body, cancellationToken); }
        catch (OdooRpcException) { throw new CatalogUnavailableException(); }
    }

    public async Task<IReadOnlyList<Category>> CategoriesAsync(CancellationToken token, int? afterId = null, int limit = 100)
    {
        var domain = new List<object>
        {
            new object[] { "mobile_product_template_ids", "any", new object[]
            {
                new object[] { "sale_ok", "=", true },
                new object[] { "active", "=", true }
            } }
        };
        if (afterId.HasValue) domain.Add(new object[] { "id", ">", afterId.Value });
        using var data = await ReadAsync("product.category", new { domain, fields = new[] { "id", "display_name" }, limit, order = "id asc" }, token);
        try
        {
            if (data.RootElement.GetArrayLength() > limit) throw new FormatException();
            var result = new List<Category>();
            var previous = afterId ?? 0;
            foreach (var row in data.RootElement.EnumerateArray())
            {
                var id = row.GetProperty("id").GetInt32();
                var name = row.GetProperty("display_name").GetString();
                if (id <= previous || string.IsNullOrWhiteSpace(name)) throw new FormatException();
                result.Add(new Category(id, name));
                previous = id;
            }
            return result;
        }
        catch (Exception error) when (error is KeyNotFoundException or InvalidOperationException or FormatException or OverflowException)
        {
            throw new CatalogUnavailableException();
        }
    }
}
