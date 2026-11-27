using ECommerce.Domain.Catalog;
namespace ECommerce.Application.Catalog;
public interface ICatalog
{
    Task<IReadOnlyList<Category>> CategoriesAsync(CancellationToken token, int? afterId = null, int limit = 100);
    Task<Product?> FindAsync(int id, CancellationToken cancellationToken);
    Task<IReadOnlyList<Product>> ListAsync(int offset, int limit, CancellationToken cancellationToken, int? categoryId = null, string? search = null, int? afterId = null, int? templateId = null);
}
public sealed class CatalogUnavailableException : Exception
{
    public CatalogUnavailableException() : base("Catalog provider unavailable.") { }
}
