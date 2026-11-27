namespace ECommerce.Infrastructure.Odoo;

public sealed class BuyerLink
{
    public required string OwnerId { get; set; }
    public int? PartnerId { get; set; }
}
