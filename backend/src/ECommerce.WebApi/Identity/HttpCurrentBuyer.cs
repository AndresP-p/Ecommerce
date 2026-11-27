using System.Security.Claims;
using ECommerce.Application.Orders;
namespace ECommerce.WebApi.Identity;

public sealed class HttpCurrentBuyer(IHttpContextAccessor context) : ICurrentBuyer
{
    public string? Id => context.HttpContext?.User is { Identity.IsAuthenticated: true } user
        ? user.FindFirstValue(ClaimTypes.NameIdentifier) : null;
}
