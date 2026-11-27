using ECommerce.Application.Orders;
using ECommerce.Infrastructure.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Data.Sqlite;
using ECommerce.Domain.Orders;
namespace ECommerce.Infrastructure.Orders;
public sealed class SqliteOrderOperations(BuyerDbContext db) : IOrderOperations, IOrderOperationReader
{
    public async Task<OperationClaim?> ReadAsync(string ownerId, Guid operationId, CancellationToken token)
    {
        var row = await db.OrderOperations.AsNoTracking().Include(item => item.Lines).SingleOrDefaultAsync(
            item => item.OwnerId == ownerId && item.OperationId == operationId, token);
        return row is null ? null : Claim(row,false);
    }
    private static OperationClaim Claim(OrderOperation row,bool acquired) => new(acquired,row.State,row.OrderId,
        row.AcceptedSignature is null ? null : new(row.AcceptedSignature,
            row.Lines.OrderBy(line => line.ProductId).Select(line => new OrderLine(line.ProductId,line.Quantity)).ToArray()));
    public async Task RejectAsync(string ownerId, Guid operationId, CancellationToken token)
    {
        var changed = await db.OrderOperations.Where(row => row.OwnerId == ownerId && row.OperationId == operationId &&
                row.State == "Unknown" && row.OrderId == null)
            .ExecuteUpdateAsync(update => update.SetProperty(row => row.State, "Rejected"), token);
        if (changed == 1) return;
        var existing = await db.OrderOperations.AsNoTracking().SingleOrDefaultAsync(row => row.OwnerId == ownerId && row.OperationId == operationId, token);
        if (existing?.State != "Rejected") throw new OperationConflictException();
    }
    public async Task MarkUnknownAsync(string ownerId, Guid operationId, CancellationToken token)
    {
        await db.OrderOperations.Where(row => row.OwnerId == ownerId && row.OperationId == operationId && row.State == "Pending")
            .ExecuteUpdateAsync(update => update.SetProperty(row => row.State, "Unknown"), token);
    }
    public async Task ConfirmAsync(string ownerId, Guid operationId, int orderId, CancellationToken token)
    {
        if (orderId <= 0) throw new ArgumentOutOfRangeException(nameof(orderId));
        int changed;
        try {
            changed = await db.OrderOperations.Where(row => row.OwnerId == ownerId && row.OperationId == operationId &&
                (row.State == "Pending" || row.State == "Unknown") && (row.OrderId == null || row.OrderId == orderId))
            .ExecuteUpdateAsync(update => update.SetProperty(row => row.State, "Confirmed").SetProperty(row => row.OrderId, orderId), token);
        } catch (SqliteException error) when (error.SqliteExtendedErrorCode is 1555 or 2067) {
            throw new OperationConflictException();
        }
        if (changed == 1) return;
        var existing = await db.OrderOperations.AsNoTracking().SingleOrDefaultAsync(row => row.OwnerId == ownerId && row.OperationId == operationId, token);
        if (existing?.State != "Confirmed" || existing.OrderId != orderId) throw new OperationConflictException();
    }
    public async Task<OperationClaim> BeginAsync(string ownerId, Guid operationId, string fingerprint, CancellationToken token, AcceptedOrder? acceptance = null)
    {
        if (string.IsNullOrWhiteSpace(ownerId) || ownerId.Length > 128 || operationId == Guid.Empty || fingerprint is null ||
            fingerprint.Length != 64 || !fingerprint.All(value => value is >= '0' and <= '9' or >= 'A' and <= 'F'))
            throw new ArgumentException("Invalid operation identity");
        OrderLine[]? acceptedLines = null;
        if (acceptance is not null) {
            if (acceptance.Signature is null || acceptance.Signature.Length != 64 ||
                acceptance.Signature.Any(character => !char.IsAsciiHexDigitLower(character)))
                throw new ArgumentException("Invalid accepted signature");
            acceptedLines = OrderInput.Snapshot(acceptance.Lines);
        }
        var row = new OrderOperation { OwnerId = ownerId, OperationId = operationId, Fingerprint = fingerprint,
            AcceptedSignature=acceptance?.Signature,
            Lines=acceptedLines?.Select(line => new OrderOperationLine {
                OwnerId=ownerId,OperationId=operationId,ProductId=line.ProductId,Quantity=line.Quantity }).ToList() ?? [] };
        db.OrderOperations.Add(row);
        try {
            await db.SaveChangesAsync(token);
            var claim = Claim(row,true);
            Detach(row);
            return claim;
        } catch (DbUpdateException error) when (error.InnerException is SqliteException { SqliteExtendedErrorCode: 1555 or 2067 }) {
            Detach(row);
            var existing = await db.OrderOperations.AsNoTracking().Include(item => item.Lines).SingleAsync(item => item.OwnerId == ownerId && item.OperationId == operationId, token);
            if (!string.Equals(existing.Fingerprint, fingerprint, StringComparison.Ordinal)) throw new OperationConflictException();
            return Claim(existing,false);
        }
    }
    private void Detach(OrderOperation row)
    {
        foreach (var line in row.Lines.ToArray()) db.Entry(line).State=EntityState.Detached;
        db.Entry(row).State=EntityState.Detached;
    }
}
