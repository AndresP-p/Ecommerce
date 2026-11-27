namespace ECommerce.Domain.Catalog;
// The public price is indicative; Odoo resolves the final order price and taxes.
public sealed record Product(int Id, string Name, decimal IndicativePrice, string Currency, string Description, string ImageRevision = "", int TemplateId = 0, bool IsNew = false, IReadOnlyList<ProductAttributeValue>? Attributes = null, int? AvailablePairs = null, IReadOnlyList<int>? GalleryImageIds = null);
