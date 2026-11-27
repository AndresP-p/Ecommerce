using ECommerce.Application.Orders;
namespace ECommerce.UnitTests;

public sealed class OrderHistoryFilterTests
{
    private static readonly DateTimeOffset Now = new(2026,11,14,20,0,0,TimeSpan.Zero);
    [Fact]
    public void PreservesUtcIntervalAndNormalizesReference()
    {
        var filter = new OrderHistoryFilter(Now.AddDays(-1), Now.AddHours(4), " S00105 ", "sale");
        var result = filter.Validate(Now);
        Assert.Equal("S00105", result.Reference);
        Assert.Equal(Now.AddDays(-1), result.From);
        Assert.Equal(Now.AddHours(4), result.Before);
    }
    [Fact]
    public void RejectsReversedFutureAndUnboundedInput()
    {
        Assert.Throws<ArgumentException>(() => new OrderHistoryFilter(Now,Now).Validate(Now));
        Assert.Throws<ArgumentException>(() => new OrderHistoryFilter(Now.AddMilliseconds(-1),null).Validate(Now));
        Assert.Throws<ArgumentException>(() => new OrderHistoryFilter(Now.AddDays(1),null).Validate(Now));
        Assert.Throws<ArgumentException>(() => new OrderHistoryFilter(null,Now.AddDays(2)).Validate(Now));
        Assert.Throws<ArgumentException>(() => new OrderHistoryFilter(Reference:new string('a',65)).Validate(Now));
        Assert.Throws<ArgumentException>(() => new OrderHistoryFilter(Reference:"S\n42").Validate(Now));
        Assert.Throws<ArgumentException>(() => new OrderHistoryFilter(State:"unknown").Validate(Now));
    }
    [Fact]
    public void AllowsEmptyFiltersAndLocalEndOfTodayInUtc()
    {
        Assert.Equal(new OrderHistoryFilter(),new OrderHistoryFilter().Validate(Now));
        var endOfLocalDay = new DateTimeOffset(2026,11,15,0,0,0,TimeSpan.FromHours(-5));
        Assert.Equal(endOfLocalDay.ToUniversalTime(),new OrderHistoryFilter(Before:endOfLocalDay).Validate(Now).Before);
    }
}
