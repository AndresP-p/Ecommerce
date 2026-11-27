using ECommerce.Domain.Catalog;
namespace ECommerce.Application.Catalog;
public sealed class ListCategories(ICatalog catalog)
{
    public Task<IReadOnlyList<Category>> ExecuteAsync(CancellationToken token, int? afterId = null, int limit = 100)
    {
        if (afterId is <= 0) throw new ArgumentOutOfRangeException(nameof(afterId));
        if (limit is < 1 or > 100) throw new ArgumentOutOfRangeException(nameof(limit));
        return catalog.CategoriesAsync(token, afterId, limit);
    }
}
