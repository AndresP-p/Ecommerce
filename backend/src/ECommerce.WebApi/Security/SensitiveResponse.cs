namespace ECommerce.WebApi.Security;

/// Marks public session endpoints whose responses must never be stored by HTTP caches.
public sealed record SensitiveResponse;
