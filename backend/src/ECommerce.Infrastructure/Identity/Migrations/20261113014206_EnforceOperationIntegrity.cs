using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace ECommerce.Infrastructure.Identity.Migrations
{
    /// <inheritdoc />
    public partial class EnforceOperationIntegrity : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateIndex(
                name: "IX_OrderOperations_OrderId",
                table: "OrderOperations",
                column: "OrderId",
                unique: true);

            migrationBuilder.AddCheckConstraint(
                name: "CK_Operation_Fingerprint",
                table: "OrderOperations",
                sql: "typeof(Fingerprint) = 'text' AND length(Fingerprint) = 64 AND Fingerprint NOT GLOB '*[^0-9A-F]*'");

            migrationBuilder.AddCheckConstraint(
                name: "CK_Operation_Key",
                table: "OrderOperations",
                sql: "length(OperationId) = 36 AND substr(OperationId,9,1) = '-' AND substr(OperationId,14,1) = '-' AND substr(OperationId,19,1) = '-' AND substr(OperationId,24,1) = '-' AND length(replace(OperationId,'-','')) = 32 AND replace(OperationId,'-','') NOT GLOB '*[^0-9A-Fa-f]*' AND OperationId <> '00000000-0000-0000-0000-000000000000'");

            migrationBuilder.AddCheckConstraint(
                name: "CK_Operation_Outcome",
                table: "OrderOperations",
                sql: "(State = 'Confirmed' AND OrderId IS NOT NULL AND typeof(OrderId) = 'integer' AND OrderId > 0) OR (State IN ('Pending','Unknown','Rejected') AND OrderId IS NULL)");

            migrationBuilder.AddCheckConstraint(
                name: "CK_Operation_Owner",
                table: "OrderOperations",
                sql: "typeof(OwnerId) = 'text' AND length(OwnerId) BETWEEN 1 AND 128");

            migrationBuilder.AddForeignKey(
                name: "FK_OrderOperations_AspNetUsers_OwnerId",
                table: "OrderOperations",
                column: "OwnerId",
                principalTable: "AspNetUsers",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_OrderOperations_AspNetUsers_OwnerId",
                table: "OrderOperations");

            migrationBuilder.DropIndex(
                name: "IX_OrderOperations_OrderId",
                table: "OrderOperations");

            migrationBuilder.DropCheckConstraint(
                name: "CK_Operation_Fingerprint",
                table: "OrderOperations");

            migrationBuilder.DropCheckConstraint(
                name: "CK_Operation_Key",
                table: "OrderOperations");

            migrationBuilder.DropCheckConstraint(
                name: "CK_Operation_Outcome",
                table: "OrderOperations");

            migrationBuilder.DropCheckConstraint(
                name: "CK_Operation_Owner",
                table: "OrderOperations");
        }
    }
}
