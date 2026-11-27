using ECommerce.Domain.Catalog;
namespace ECommerce.Application.Catalog;
public interface IProductImages
{
    Task<ProductImage?> FindAsync(int productId, CancellationToken token, int? photoId = null);
}
public sealed class FindProductImage(IProductImages images)
{
    public Task<ProductImage?> ExecuteAsync(int productId, CancellationToken token, int? photoId = null)
    {
        if (productId <= 0) throw new ArgumentOutOfRangeException(nameof(productId));
        if (photoId is <= 0) throw new ArgumentOutOfRangeException(nameof(photoId));
        return images.FindAsync(productId, token, photoId);
    }
}
