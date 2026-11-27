using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace ECommerce.Infrastructure.Identity.Migrations
{
    /// <inheritdoc />
    public partial class PersistAcceptedOrder : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "AcceptedSignature",
                table: "OrderOperations",
                type: "TEXT",
                maxLength: 64,
                nullable: true);

            migrationBuilder.CreateTable(
                name: "OrderOperationLines",
                columns: table => new
                {
                    OwnerId = table.Column<string>(type: "TEXT", nullable: false),
                    OperationId = table.Column<Guid>(type: "TEXT", nullable: false),
                    ProductId = table.Column<int>(type: "INTEGER", nullable: false),
                    Quantity = table.Column<int>(type: "INTEGER", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_OrderOperationLines", x => new { x.OwnerId, x.OperationId, x.ProductId });
                    table.CheckConstraint("CK_OperationLine_Product", "typeof(ProductId) = 'integer' AND ProductId > 0");
                    table.CheckConstraint("CK_OperationLine_Quantity", "typeof(Quantity) = 'integer' AND Quantity BETWEEN 1 AND 999");
                    table.ForeignKey(
                        name: "FK_OrderOperationLines_OrderOperations_OwnerId_OperationId",
                        columns: x => new { x.OwnerId, x.OperationId },
                        principalTable: "OrderOperations",
                        principalColumns: new[] { "OwnerId", "OperationId" },
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.AddCheckConstraint(
                name: "CK_Operation_AcceptedSignature",
                table: "OrderOperations",
                sql: "AcceptedSignature IS NULL OR (typeof(AcceptedSignature) = 'text' AND length(AcceptedSignature) = 64 AND AcceptedSignature NOT GLOB '*[^0-9a-f]*')");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "OrderOperationLines");

            migrationBuilder.DropCheckConstraint(
                name: "CK_Operation_AcceptedSignature",
                table: "OrderOperations");

            migrationBuilder.DropColumn(
                name: "AcceptedSignature",
                table: "OrderOperations");
        }
    }
}
