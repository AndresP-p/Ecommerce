using ECommerce.WebApi.Hosting;

namespace ECommerce.IntegrationTests;

public sealed class PathBaseConfigurationTests
{
    [Theory]
    [InlineData(null, "")]
    [InlineData("", "")]
    [InlineData("/", "")]
    [InlineData("/tienda", "/tienda")]
    [InlineData("/comercio/v2", "/comercio/v2")]
    public void ParsesExplicitPrefixOrRoot(string? configured, string expected)
        => Assert.Equal(expected, StorePathBase.Parse(configured).Value ?? "");

    [Theory]
    [InlineData("tienda")]
    [InlineData("//tienda")]
    [InlineData("/tienda/")]
    [InlineData("/a/../b")]
    [InlineData("/a%2Fb")]
    [InlineData("/a?b")]
    [InlineData("/a#b")]
    [InlineData("/a\\b")]
    [InlineData(" /a")]
    public void RejectsAmbiguousConfiguration(string configured)
        => Assert.Throws<InvalidOperationException>(() => StorePathBase.Parse(configured));
}
