using ECommerce.Domain.Catalog;
namespace ECommerce.Application.Catalog;
public sealed class ListProducts(ICatalog catalog)
{
    public Task<IReadOnlyList<Product>> ExecuteAsync(int offset, int limit, CancellationToken cancellationToken, int? categoryId = null, string? search = null, int? afterId = null, int? templateId = null)
    {
        if (categoryId <= 0) throw new ArgumentOutOfRangeException(nameof(categoryId));
        if (templateId <= 0) throw new ArgumentOutOfRangeException(nameof(templateId));
        if (afterId <= 0 || (afterId.HasValue && offset != 0)) throw new ArgumentOutOfRangeException(nameof(afterId));
        if (offset < 0 || offset > 10000 || limit < 1 || limit > 50)
            throw new ArgumentOutOfRangeException(nameof(limit), "Offset must be 0–10000 and limit 1–50.");
        if (search is not null && (search.Length > 120 || search.Any(char.IsControl)))
            throw new ArgumentOutOfRangeException(nameof(search));
        return catalog.ListAsync(offset, limit, cancellationToken, categoryId, string.IsNullOrWhiteSpace(search) ? null : search.Trim(), afterId, templateId);
    }
}
