namespace ECommerce.Domain.Catalog;
public sealed record ProductImage(ReadOnlyMemory<byte> Content, string ContentType);
