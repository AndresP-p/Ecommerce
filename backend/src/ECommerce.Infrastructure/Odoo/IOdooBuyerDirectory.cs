namespace ECommerce.Infrastructure.Odoo;
public interface IOdooBuyerDirectory
{
    Task<int?> FindPartnerAsync(string ownerId, CancellationToken token);
    Task<int> GetPartnerAsync(string ownerId, CancellationToken token);
}
