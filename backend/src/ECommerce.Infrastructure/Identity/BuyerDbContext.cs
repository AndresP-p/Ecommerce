using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Identity.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore;
namespace ECommerce.Infrastructure.Identity;
public sealed class BuyerDbContext(DbContextOptions<BuyerDbContext> options) : IdentityDbContext<IdentityUser>(options)
{
    public DbSet<RefreshTokenRedemption> RefreshTokenRedemptions => Set<RefreshTokenRedemption>();
    public DbSet<BuyerNameUpdate> BuyerNameUpdates => Set<BuyerNameUpdate>();
    public DbSet<ECommerce.Infrastructure.Odoo.BuyerLink> BuyerLinks => Set<ECommerce.Infrastructure.Odoo.BuyerLink>();
    public DbSet<ECommerce.Infrastructure.Orders.OrderOperation> OrderOperations => Set<ECommerce.Infrastructure.Orders.OrderOperation>();
    protected override void OnModelCreating(ModelBuilder model)
    {
        base.OnModelCreating(model);
        var nameUpdates = model.Entity<BuyerNameUpdate>();
        nameUpdates.HasKey(row => row.OwnerId);
        nameUpdates.HasIndex(row => row.RetryAfterUtcTicks);
        nameUpdates.HasOne<IdentityUser>().WithMany().HasForeignKey(row => row.OwnerId)
            .OnDelete(DeleteBehavior.Cascade);
        var redemptions = model.Entity<RefreshTokenRedemption>();
        redemptions.HasKey(row => row.TokenHash);
        redemptions.HasIndex(row => row.ExpiresUtcTicks);
        redemptions.Property(row => row.TokenHash).HasMaxLength(64);
        redemptions.Property(row => row.OwnerId).HasMaxLength(128);
        redemptions.HasOne<IdentityUser>().WithMany().HasForeignKey(row => row.OwnerId).OnDelete(DeleteBehavior.Cascade);
        redemptions.ToTable(table => {
            table.HasCheckConstraint("CK_Refresh_Hash", "typeof(TokenHash) = 'text' AND length(TokenHash) = 64 AND TokenHash NOT GLOB '*[^0-9A-F]*'");
            table.HasCheckConstraint("CK_Refresh_Owner", "typeof(OwnerId) = 'text' AND length(OwnerId) BETWEEN 1 AND 128");
            table.HasCheckConstraint("CK_Refresh_Expiry", "typeof(ExpiresUtcTicks) = 'integer' AND ExpiresUtcTicks > 0");
        });
        var links = model.Entity<ECommerce.Infrastructure.Odoo.BuyerLink>();
        links.HasKey(row => row.OwnerId);
        links.HasIndex(row => row.PartnerId).IsUnique();
        links.HasOne<IdentityUser>().WithMany().HasForeignKey(row => row.OwnerId).OnDelete(DeleteBehavior.Restrict);
        var operations = model.Entity<ECommerce.Infrastructure.Orders.OrderOperation>();
        operations.HasKey(row => new { row.OwnerId, row.OperationId });
        operations.HasOne<IdentityUser>().WithMany().HasForeignKey(row => row.OwnerId).OnDelete(DeleteBehavior.Restrict);
        operations.HasIndex(row => row.OrderId).IsUnique();
        operations.ToTable(table => {
            table.HasCheckConstraint("CK_Operation_Owner", "typeof(OwnerId) = 'text' AND length(OwnerId) BETWEEN 1 AND 128");
            table.HasCheckConstraint("CK_Operation_Key", "length(OperationId) = 36 AND substr(OperationId,9,1) = '-' AND substr(OperationId,14,1) = '-' AND substr(OperationId,19,1) = '-' AND substr(OperationId,24,1) = '-' AND length(replace(OperationId,'-','')) = 32 AND replace(OperationId,'-','') NOT GLOB '*[^0-9A-Fa-f]*' AND OperationId <> '00000000-0000-0000-0000-000000000000'");
            table.HasCheckConstraint("CK_Operation_Fingerprint", "typeof(Fingerprint) = 'text' AND length(Fingerprint) = 64 AND Fingerprint NOT GLOB '*[^0-9A-F]*'");
            table.HasCheckConstraint("CK_Operation_Outcome", "(State = 'Confirmed' AND OrderId IS NOT NULL AND typeof(OrderId) = 'integer' AND OrderId > 0) OR (State IN ('Pending','Unknown','Rejected') AND OrderId IS NULL)");
            table.HasCheckConstraint("CK_Operation_AcceptedSignature", "AcceptedSignature IS NULL OR (typeof(AcceptedSignature) = 'text' AND length(AcceptedSignature) = 64 AND AcceptedSignature NOT GLOB '*[^0-9a-f]*')");
        });
        operations.Property(row => row.OwnerId).HasMaxLength(128);
        operations.Property(row => row.Fingerprint).HasMaxLength(64);
        operations.Property(row => row.State).HasMaxLength(24);
        operations.Property(row => row.AcceptedSignature).HasMaxLength(64);
        var lines = model.Entity<ECommerce.Infrastructure.Orders.OrderOperationLine>();
        lines.HasKey(row => new { row.OwnerId, row.OperationId, row.ProductId });
        lines.HasOne<ECommerce.Infrastructure.Orders.OrderOperation>().WithMany(row => row.Lines)
            .HasForeignKey(row => new { row.OwnerId, row.OperationId }).OnDelete(DeleteBehavior.Restrict);
        lines.ToTable("OrderOperationLines",table => {
            table.HasCheckConstraint("CK_OperationLine_Product", "typeof(ProductId) = 'integer' AND ProductId > 0");
            table.HasCheckConstraint("CK_OperationLine_Quantity", "typeof(Quantity) = 'integer' AND Quantity BETWEEN 1 AND 999");
        });
    }
}
