using ECommerce.Domain.Orders;
namespace ECommerce.Application.Orders;

public static class OrderInput
{
    public static OrderLine[] Snapshot(IReadOnlyList<OrderLine> lines)
    {
        if (lines is null || lines.Count is < 1 or > 100 ||
            lines.Any(line => line is null || line.ProductId <= 0 || line.Quantity is < 1 or > 999) ||
            lines.Select(line => line.ProductId).Distinct().Count() != lines.Count)
            throw new ArgumentException("Invalid order");
        return lines.ToArray();
    }
}
