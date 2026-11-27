namespace ECommerce.Domain.Catalog;

public sealed record ProductAttributeValue(int AttributeId, string Attribute, int ValueId, string Value);
