using Microsoft.AspNetCore.Diagnostics;

namespace ECommerce.WebApi.Hosting;

/// Preserves an error signal without serializing exception messages or stacks.
public sealed class StoreExceptionHandler(ILogger<StoreExceptionHandler> logger) : IExceptionHandler
{
    public async ValueTask<bool> TryHandleAsync(HttpContext context, Exception exception, CancellationToken token)
    {
        var status = exception is BadHttpRequestException bad ? bad.StatusCode : 500;
        var code = status >= 500 ? "unexpected" : "invalid_request";
        var correlation = context.Items[typeof(StoreRequestDiagnostics)] as string ?? Guid.NewGuid().ToString("N");
        context.Response.Headers["X-Correlation-ID"] = correlation;
        logger.Log(status >= 500 ? LogLevel.Error : LogLevel.Information, new EventId(1001,"RequestFailure"),
            "Request failure {Code} status {StatusCode} correlation {CorrelationId}",code,status,correlation);
        await Results.Problem(statusCode: status,
            title: status >= 500 ? "No se pudo completar la solicitud" : "Solicitud inválida",
            extensions: new Dictionary<string,object?> { ["correlationId"] = correlation }).ExecuteAsync(context);
        return true;
    }
}
