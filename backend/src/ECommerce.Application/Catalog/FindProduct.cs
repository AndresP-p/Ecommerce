using ECommerce.Domain.Catalog;
namespace ECommerce.Application.Catalog;
public sealed class FindProduct(ICatalog catalog)
{
    public Task<Product?> ExecuteAsync(int id, CancellationToken token)
    {
        if (id <= 0) throw new ArgumentOutOfRangeException(nameof(id));
        return catalog.FindAsync(id, token);
    }
}
