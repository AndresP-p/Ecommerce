using ECommerce.Infrastructure.Identity;
using ECommerce.Application.Orders;
using Microsoft.EntityFrameworkCore;
using Microsoft.Data.Sqlite;
using System.Text.Json;
namespace ECommerce.Infrastructure.Odoo;
public sealed class SqliteOdooBuyerDirectory(BuyerDbContext db, OdooRpc rpc) : IOdooBuyerDirectory
{
    public async Task<int?> FindPartnerAsync(string ownerId, CancellationToken token)
    {
        await RequireBuyerAsync(ownerId,token);
        var cached = await db.BuyerLinks.AsNoTracking().SingleOrDefaultAsync(row => row.OwnerId == ownerId,token);
        return cached?.PartnerId ?? await FindRemoteAsync(ownerId,token);
    }
    private async Task RequireBuyerAsync(string ownerId,CancellationToken token)
    {
        if (!await db.Users.AsNoTracking().AnyAsync(user => user.Id == ownerId, token)) throw new BuyerRequiredException();
    }
    private async Task<int?> FindRemoteAsync(string ownerId,CancellationToken token)
    {
        var reference = $"mobile-buyer:{ownerId}";
        try {
            using var found = await rpc.CallAsync("res.partner", "search_read", new {
                domain = new object[] { new object[] { "ref", "=", reference } },
                fields = new[] { "id", "ref" }, limit = 2,
                context = new { active_test = false }
            }, token);
            var rows = found.RootElement;
            if (rows.ValueKind != JsonValueKind.Array) throw new BuyerProvisioningPendingException();
            if (rows.GetArrayLength() > 1) throw new OperationConflictException();
            if (rows.GetArrayLength() == 0) return null;
            if (rows[0].ValueKind != JsonValueKind.Object || !rows[0].TryGetProperty("ref",out var savedReference) ||
                savedReference.ValueKind != JsonValueKind.String || savedReference.GetString() != reference)
                throw new OperationConflictException();
            if (!rows[0].TryGetProperty("id",out var savedId) || savedId.ValueKind != JsonValueKind.Number ||
                !savedId.TryGetInt32(out var partner) || partner <= 0) throw new BuyerProvisioningPendingException();
            return partner;
        } catch (OdooRpcException) { throw new BuyerProvisioningPendingException(); }
    }
    public async Task<bool> IsActiveAsync(string ownerId, CancellationToken token)
    {
        var partner = await GetPartnerAsync(ownerId, token);
        try
        {
            using var result = await rpc.CallAsync("res.partner", "search_read", new
            {
                domain = new object[] {
                    new object[] { "id", "=", partner },
                    new object[] { "ref", "=", $"mobile-buyer:{ownerId}" },
                    new object[] { "active", "=", true }
                },
                fields = new[] { "id" }, limit = 1
            }, token);
            return result.RootElement.ValueKind == JsonValueKind.Array &&
                result.RootElement.GetArrayLength() == 1 &&
                result.RootElement[0].GetProperty("id").GetInt32() == partner;
        }
        catch (OdooRpcException) { throw new BuyerProvisioningPendingException(); }
    }
    public async Task<int> GetPartnerAsync(string ownerId, CancellationToken token)
    {
        await RequireBuyerAsync(ownerId,token);
        var existing = await db.BuyerLinks.AsNoTracking().SingleOrDefaultAsync(row => row.OwnerId == ownerId, token);
        if (existing?.PartnerId is int cached) return cached;
        var acquired = false;
        if (existing is null) {
            var claim = new BuyerLink { OwnerId = ownerId };
            db.BuyerLinks.Add(claim);
            try { await db.SaveChangesAsync(token); acquired = true; }
            catch (DbUpdateException error) when (error.InnerException is SqliteException { SqliteExtendedErrorCode: 1555 or 2067 }) { }
            finally { db.Entry(claim).State = EntityState.Detached; }
        }
        // The committed claim prevents a second create after an uncertain remote reply.
        var reference = $"mobile-buyer:{ownerId}";
        try {
            int? resolved;
            try { resolved = await FindRemoteAsync(ownerId,token); }
            catch (BuyerProvisioningPendingException) when (acquired)
            {
                // Nothing was sent to create a contact. A later request may safely claim it again.
                await db.BuyerLinks.Where(row => row.OwnerId == ownerId && row.PartnerId == null)
                    .ExecuteDeleteAsync(token);
                throw;
            }
            int partner;
            if (resolved is int foundPartner) partner = foundPartner;
            else {
                if (!acquired) throw new BuyerProvisioningPendingException();
                var name = await db.UserClaims.AsNoTracking()
                    .Where(claim => claim.UserId == ownerId && claim.ClaimType == System.Security.Claims.ClaimTypes.GivenName)
                    .Select(claim => claim.ClaimValue).FirstOrDefaultAsync(token);
                var contact = new Dictionary<string, object> {
                    ["name"] = name ?? $"Mobile buyer {ownerId}",
                    ["ref"] = reference,
                    ["customer_rank"] = 1
                };
                var email = await db.Users.AsNoTracking().Where(user => user.Id == ownerId)
                    .Select(user => user.Email).SingleAsync(token);
                if (!string.IsNullOrEmpty(email)) contact["email"] = email;
                using var created = await rpc.CallAsync("res.partner", "create", new {
                    vals_list = new[] { contact }
                }, token);
                var result = created.RootElement;
                if (result.ValueKind != JsonValueKind.Array || result.GetArrayLength() != 1 ||
                    result[0].ValueKind != JsonValueKind.Number || !result[0].TryGetInt32(out partner))
                    throw new BuyerProvisioningPendingException();
            }
            if (partner <= 0) throw new OperationConflictException();
            var changed = await db.BuyerLinks.Where(row => row.OwnerId == ownerId && (row.PartnerId == null || row.PartnerId == partner))
                .ExecuteUpdateAsync(update => update.SetProperty(row => row.PartnerId, partner), token);
            if (changed != 1) throw new OperationConflictException();
            return partner;
        } catch (OdooRpcException) { throw new BuyerProvisioningPendingException(); }
    }
}
