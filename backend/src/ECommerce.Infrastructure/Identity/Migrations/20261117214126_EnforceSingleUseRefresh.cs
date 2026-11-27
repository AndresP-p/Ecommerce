using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace ECommerce.Infrastructure.Identity.Migrations
{
    /// <inheritdoc />
    public partial class EnforceSingleUseRefresh : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "RefreshTokenRedemptions",
                columns: table => new
                {
                    TokenHash = table.Column<string>(type: "TEXT", maxLength: 64, nullable: false),
                    OwnerId = table.Column<string>(type: "TEXT", maxLength: 128, nullable: false),
                    ExpiresUtcTicks = table.Column<long>(type: "INTEGER", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_RefreshTokenRedemptions", x => x.TokenHash);
                    table.CheckConstraint("CK_Refresh_Expiry", "typeof(ExpiresUtcTicks) = 'integer' AND ExpiresUtcTicks > 0");
                    table.CheckConstraint("CK_Refresh_Hash", "typeof(TokenHash) = 'text' AND length(TokenHash) = 64 AND TokenHash NOT GLOB '*[^0-9A-F]*'");
                    table.CheckConstraint("CK_Refresh_Owner", "typeof(OwnerId) = 'text' AND length(OwnerId) BETWEEN 1 AND 128");
                    table.ForeignKey(
                        name: "FK_RefreshTokenRedemptions_AspNetUsers_OwnerId",
                        column: x => x.OwnerId,
                        principalTable: "AspNetUsers",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                });

            migrationBuilder.CreateIndex(
                name: "IX_RefreshTokenRedemptions_ExpiresUtcTicks",
                table: "RefreshTokenRedemptions",
                column: "ExpiresUtcTicks");

            migrationBuilder.CreateIndex(
                name: "IX_RefreshTokenRedemptions_OwnerId",
                table: "RefreshTokenRedemptions",
                column: "OwnerId");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "RefreshTokenRedemptions");
        }
    }
}
