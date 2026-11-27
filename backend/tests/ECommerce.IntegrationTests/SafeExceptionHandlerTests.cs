using ECommerce.WebApi.Hosting;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Hosting.Server;
using Microsoft.AspNetCore.Hosting.Server.Features;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using System.Collections.Concurrent;

namespace ECommerce.IntegrationTests;

public sealed class SafeExceptionHandlerTests
{
    [Fact]
    public async Task UnexpectedFailureRemainsVisibleWithoutExceptionTextInLogsOrResponse()
    {
        var marker = "PRIVATE-EXCEPTION-"+Guid.NewGuid().ToString("N");
        var recorder = new Recorder();
        var builder = WebApplication.CreateBuilder();
        builder.WebHost.UseUrls("http://127.0.0.1:0");
        builder.Logging.ClearProviders();
        builder.Logging.AddFilter("Microsoft.AspNetCore.Hosting.Diagnostics",LogLevel.None);
        builder.Logging.AddProvider(recorder);
        builder.Services.AddProblemDetails();
        builder.Services.AddExceptionHandler<StoreExceptionHandler>();
        await using var app = builder.Build();
        app.UseExceptionHandler();
        app.UseStoreRequestDiagnostics();
        app.MapGet("/failure", (Func<string>)(()=>throw new InvalidOperationException(marker))).WithName("FailureProbe");
        await app.StartAsync();
        try
        {
            var address=app.Services.GetRequiredService<IServer>().Features.Get<IServerAddressesFeature>()!.Addresses.Single();
            using var http = new HttpClient();
            using var response=await http.GetAsync(address+"/failure");
            Assert.Equal(500,(int)response.StatusCode);
            var body=await response.Content.ReadAsStringAsync();
            Assert.DoesNotContain(marker,body);
            var correlation=response.Headers.GetValues("X-Correlation-ID").Single();
            Assert.Matches("^[0-9a-f]{32}$",correlation);
            Assert.Contains(correlation,body);
        }
        finally { await app.StopAsync(); }
        Assert.DoesNotContain(marker,string.Join("\n",recorder.Rows));
        Assert.Contains(recorder.Rows,row=>row.Contains("unexpected") && row.Contains("Error"));
    }

    private sealed class Recorder:ILoggerProvider
    {
        public ConcurrentQueue<string> Rows {get;} = new();
        public ILogger CreateLogger(string categoryName)=>new Capture(Rows);
        public void Dispose() {}
        private sealed class Capture(ConcurrentQueue<string> rows):ILogger
        {
            public IDisposable? BeginScope<TState>(TState state) where TState:notnull=>null;
            public bool IsEnabled(LogLevel logLevel)=>true;
            public void Log<TState>(LogLevel logLevel,EventId eventId,TState state,Exception? exception,Func<TState,Exception?,string> formatter)
                =>rows.Enqueue(logLevel+" "+formatter(state,exception)+" "+exception);
        }
    }
}
