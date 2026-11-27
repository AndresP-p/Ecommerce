using Microsoft.OpenApi;

namespace ECommerce.IntegrationTests;

public sealed class OpenApiContractTests
{
    [Fact]
    public void ExportedContractParsesAndPassesOfficialValidation()
    {
        var input = File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "openapi.json"));
        var result = OpenApiDocument.Parse(input, "json");
        Assert.NotNull(result.Document);
        Assert.NotNull(result.Diagnostic);
        Assert.Empty(result.Diagnostic.Errors);
        Assert.Empty(result.Document.Validate(ValidationRuleSet.GetDefaultRuleSet()));
        Assert.Equal(15, result.Document.Paths.Count);
    }
}
