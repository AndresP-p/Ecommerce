using ECommerce.Infrastructure.Identity;
using ECommerce.Infrastructure.Odoo;
using ECommerce.Application.Orders;
using Microsoft.EntityFrameworkCore;
using ECommerce.WebApi.Documentation;
using ECommerce.WebApi.Security;
using Microsoft.AspNetCore.Authentication.BearerToken;
using Microsoft.Extensions.Options;
using System.Security.Claims;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Authentication;
using ECommerce.Application.Accounts;
using System.Security.Cryptography;
using System.Text;
namespace ECommerce.WebApi.Identity;

public sealed record SessionRefresh(string RefreshToken);
public sealed record Registration(string Email, string Password, string? Name);
public sealed record Credentials(string Email, string Password);
public sealed record AccountMessage(string Message);
public sealed record BuyerProfile(string Id, string? Name, string? Email);
public sealed record BuyerProfileUpdate(string? Name);
public static class AccountEndpoints
{
    private static bool IsValidName(string name) =>
        name.Length <= 120 && !string.IsNullOrWhiteSpace(name) && !name.Any(char.IsControl);

    private static async Task QueueContactNameAsync(BuyerDbContext db, string ownerId, CancellationToken token)
    {
        var pending = await db.BuyerNameUpdates.FindAsync([ownerId], token);
        if (pending is null)
        {
            pending = new BuyerNameUpdate { OwnerId = ownerId };
            db.BuyerNameUpdates.Add(pending);
        }
        pending.Revision = Guid.NewGuid();
        pending.RetryAfterUtcTicks = 0;
        await db.SaveChangesAsync(token);
    }

    public static void MapAccounts(this WebApplication app)
    {
        var group = app.MapGroup("/api/auth").WithMetadata(new SensitiveResponse()).RequireRateLimiting("identity");
        group.MapPost("/register", async (Registration credentials, UserManager<IdentityUser> users, BuyerDbContext db, IOdooBuyerDirectory buyers, CancellationToken token) =>
        {
            if (string.IsNullOrWhiteSpace(credentials.Email) || credentials.Email.Length > 254 || string.IsNullOrEmpty(credentials.Password) || credentials.Password.Length > 128)
                return Results.Problem(statusCode: 400, title: "Datos de cuenta inválidos");
            var name = credentials.Name?.Trim();
            if (credentials.Name is { } raw && !IsValidName(raw))
                return Results.Problem(statusCode: 400, title: "Nombre inválido");
            var user = new IdentityUser { UserName = credentials.Email.Trim(), Email = credentials.Email.Trim() };
            await using (var transaction = await db.Database.BeginTransactionAsync(token))
            {
                var result = await users.CreateAsync(user, credentials.Password);
                if (result.Succeeded && name is not null)
                    result = await users.AddClaimAsync(user, new Claim(ClaimTypes.GivenName, name));
                if (!result.Succeeded)
                    return Results.Problem(statusCode: 400, title: "No se pudo crear la cuenta. Revisa los datos o inicia sesión si ya tienes cuenta.");
                await QueueContactNameAsync(db, user.Id, token);
                await transaction.CommitAsync(token);
            }
            try { await buyers.GetPartnerAsync(user.Id, token); }
            catch (BuyerProvisioningPendingException)
            {
                // The committed queue will retry provisioning independently of the buyer.
            }
            return Results.Ok();
        }).Produces(200).Produces<AccountMessage>(429).Document("RegisterBuyer", "Crear cuenta", 400, 413, 415);
        group.MapPost("/login", async (Credentials credentials, SignInManager<IdentityUser> signIn, UserManager<IdentityUser> users, SqliteOdooBuyerDirectory buyers, CancellationToken token) =>
        {
            if (string.IsNullOrWhiteSpace(credentials.Email) || string.IsNullOrEmpty(credentials.Password) || credentials.Email.Length > 254 || credentials.Password.Length > 128)
                return Results.Unauthorized();
            var account = await users.FindByNameAsync(credentials.Email.Trim());
            if (account is null || !(await signIn.CheckPasswordSignInAsync(account, credentials.Password, lockoutOnFailure: true)).Succeeded)
                return Results.Unauthorized();
            var denied = await CheckBuyerAccessAsync(buyers, account.Id, token);
            if (denied is not null) return denied;
            return Results.SignIn(await signIn.CreateUserPrincipalAsync(account), authenticationScheme: IdentityConstants.BearerScheme);
        }).Produces<AccessTokenResponse>().Produces<AccountMessage>(429).Document("LoginBuyer", "Iniciar sesión", 400, 401, 413, 415);
        group.MapPost("/refresh", async (SessionRefresh input, IOptionsMonitor<BearerTokenOptions> settings, SignInManager<IdentityUser> manager, UserManager<IdentityUser> users, IRefreshTokenRedemptions redemptions, TimeProvider clock, SqliteOdooBuyerDirectory buyers, CancellationToken token) =>
        {
            if (string.IsNullOrWhiteSpace(input.RefreshToken) || input.RefreshToken.Length > 16384) return Results.Unauthorized();
            var ticket = settings.Get(IdentityConstants.BearerScheme).RefreshTokenProtector.Unprotect(input.RefreshToken);
            if (ticket is null || ticket.Properties.ExpiresUtc is null || ticket.Properties.ExpiresUtc <= clock.GetUtcNow()) return Results.Unauthorized();
            var account = await manager.ValidateSecurityStampAsync(ticket.Principal);
            if (account is null) return Results.Unauthorized();
            if (await users.IsLockedOutAsync(account)) return Results.Unauthorized();
            var denied = await CheckBuyerAccessAsync(buyers, account.Id, token);
            if (denied is not null) return denied;
            var hash = Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(input.RefreshToken)));
            if (!await redemptions.TryRedeemAsync(account.Id, hash, ticket.Properties.ExpiresUtc.Value.UtcTicks, clock.GetUtcNow().UtcTicks, token))
            {
                var revoked = await users.UpdateSecurityStampAsync(account);
                return revoked.Succeeded ? Results.Unauthorized() : Results.Problem(statusCode: 503, title: "No se pudo verificar la sesión");
            }
            var principal = await manager.CreateUserPrincipalAsync(account);
            return Results.SignIn(principal, authenticationScheme: IdentityConstants.BearerScheme);
        }).Produces<AccessTokenResponse>().Produces<AccountMessage>(429).Document("RefreshSession", "Renovar sesión", 400, 401, 413, 415, 503);
        group.MapPost("/logout", async (ClaimsPrincipal principal, UserManager<IdentityUser> users) =>
        {
            var user = await users.GetUserAsync(principal);
            if (user is null) return Results.Unauthorized();
            var result = await users.UpdateSecurityStampAsync(user);
            return result.Succeeded ? Results.Ok() : Results.Problem(statusCode: 503, title: "No se pudo cerrar la sesión");
        }).RequireAuthorization().Produces(200).Produces<AccountMessage>(429).Document("LogoutBuyer", "Cerrar las sesiones de la cuenta", 400, 401, 403, 503);
        group.MapGet("/me", async (ClaimsPrincipal principal, UserManager<IdentityUser> users) =>
        {
            var user = await users.GetUserAsync(principal);
            if (user is null) return Results.Unauthorized();
            var claims = await users.GetClaimsAsync(user);
            var name = claims.FirstOrDefault(claim => claim.Type == ClaimTypes.GivenName)?.Value;
            return Results.Ok(new BuyerProfile(user.Id, name, user.Email));
        }).RequireAuthorization().Produces<BuyerProfile>().Produces<AccountMessage>(429).Document("FindCurrentBuyer", "Consultar perfil de la sesión", 401, 403);
        group.MapPatch("/me", async (BuyerProfileUpdate input, ClaimsPrincipal principal, UserManager<IdentityUser> users, BuyerDbContext db, CancellationToken token) =>
        {
            if (input.Name is not { } raw || !IsValidName(raw))
                return Results.Problem(statusCode: 400, title: "Nombre inválido");

            await using var transaction = await db.Database.BeginTransactionAsync(token);
            var user = await users.GetUserAsync(principal);
            if (user is null) return Results.Unauthorized();
            var name = raw.Trim();
            var claims = await users.GetClaimsAsync(user);
            var prior = claims.FirstOrDefault(claim => claim.Type == ClaimTypes.GivenName);
            var replacement = new Claim(ClaimTypes.GivenName, name);
            if (prior?.Value != name)
            {
                var result = prior is null
                    ? await users.AddClaimAsync(user, replacement)
                    : await users.ReplaceClaimAsync(user, prior, replacement);
                if (!result.Succeeded)
                    return Results.Problem(statusCode: 409, title: "No se pudo guardar el nombre. Vuelve a intentarlo.");

                await QueueContactNameAsync(db, user.Id, token);
            }
            await transaction.CommitAsync(token);
            return Results.Ok(new BuyerProfile(user.Id, name, user.Email));
        }).RequireAuthorization().Produces<BuyerProfile>().Produces<AccountMessage>(429)
            .Document("UpdateCurrentBuyer", "Actualizar el nombre del comprador", 400, 401, 403, 409, 413, 415);
    }

    internal static async Task<IResult?> CheckBuyerAccessAsync(SqliteOdooBuyerDirectory buyers, string? ownerId, CancellationToken token)
    {
        if (string.IsNullOrEmpty(ownerId)) return Results.Unauthorized();
        try { return await buyers.IsActiveAsync(ownerId, token) ? null : Results.Unauthorized(); }
        catch (BuyerRequiredException) { return Results.Unauthorized(); }
        catch (BuyerProvisioningPendingException) { return Results.Problem(statusCode: 503, title: "No se pudo verificar la cuenta. Inténtalo nuevamente."); }
    }
}
