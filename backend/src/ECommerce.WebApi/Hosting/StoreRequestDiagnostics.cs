using System.Diagnostics;
using Microsoft.AspNetCore.Routing;

namespace ECommerce.WebApi.Hosting;

public static class StoreRequestDiagnostics
{
    public static void UseStoreRequestDiagnostics(this WebApplication app)
    {
        var logger=app.Services.GetRequiredService<ILoggerFactory>().CreateLogger("ECommerce.RequestDiagnostics");
        app.Use(async (context,next)=>
        {
            // Never accept a client-controlled diagnostic identifier or query fields.
            var correlation=Guid.NewGuid().ToString("N");
            context.Items[typeof(StoreRequestDiagnostics)]=correlation;
            var started=Stopwatch.GetTimestamp();
            context.Response.OnStarting(()=>
            {
                context.Response.Headers["X-Correlation-ID"]=correlation;
                return Task.CompletedTask;
            });
            context.Response.OnCompleted(()=>
            {
                var endpoint=context.GetEndpoint();
                var operation=endpoint?.Metadata.GetMetadata<IEndpointNameMetadata>()?.EndpointName
                    ?? (endpoint is null ? "Unmatched" : "UnnamedEndpoint");
                var status=context.Response.StatusCode;
                var level=status>=500 ? LogLevel.Error : LogLevel.Information;
                logger.Log(level,new EventId(1000,"RequestCompleted"),
                    "Request {Operation} status {StatusCode} duration_ms {DurationMilliseconds} correlation {CorrelationId}",
                    operation,status,Stopwatch.GetElapsedTime(started).TotalMilliseconds,correlation);
                return Task.CompletedTask;
            });
            await next(context);
        });
    }
}
