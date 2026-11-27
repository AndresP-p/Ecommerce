namespace ECommerce.WebApi.Documentation;

public static class EndpointDocumentation
{
    public static RouteHandlerBuilder Document(this RouteHandlerBuilder endpoint, string name, string summary, params int[] problems)
    {
        endpoint.WithName(name).WithSummary(summary);
        foreach (var status in problems.Append(500).Distinct()) endpoint.ProducesProblem(status);
        return endpoint;
    }
}
