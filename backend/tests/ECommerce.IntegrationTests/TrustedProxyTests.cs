using System.Net;
using ECommerce.WebApi.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;

namespace ECommerce.IntegrationTests;

public sealed class TrustedProxyTests
{
    [Fact]
    public void NoProxyIsTrustedWithoutConfiguration()
        => Assert.Null(StoreProxy.CreateOptions(null));

    [Theory]
    [InlineData("*")]
    [InlineData("0.0.0.0")]
    [InlineData("::")]
    [InlineData("127.0.0.0/8")]
    [InlineData("proxy.example")]
    [InlineData("127.0.0.1,10.0.0.1")]
    public void RejectsWildcardNetworksAndHostnames(string value)
        => Assert.Throws<InvalidOperationException>(()=>StoreProxy.CreateOptions(value));

    [Theory]
    [InlineData("127.0.0.1",true)]
    [InlineData("192.0.2.11",false)]
    public async Task OnlyExplicitProxyCanForwardClientAndScheme(string sender,bool trusted)
    {
        var options=StoreProxy.CreateOptions("127.0.0.1")!;
        var middleware=new ForwardedHeadersMiddleware(_=>Task.CompletedTask,NullLoggerFactory.Instance,Options.Create(options));
        var context=new DefaultHttpContext();
        context.Connection.RemoteIpAddress=IPAddress.Parse(sender);
        context.Request.Scheme="http";
        context.Request.Host=new HostString("api.example.test");
        context.Request.Headers["X-Forwarded-For"]="203.0.113.9";
        context.Request.Headers["X-Forwarded-Proto"]="https";
        context.Request.Headers["X-Forwarded-Host"]="attacker.example";
        context.Request.Headers["X-Forwarded-Prefix"]="/attacker";
        await middleware.Invoke(context);
        Assert.Equal(trusted?"203.0.113.9":sender,context.Connection.RemoteIpAddress!.ToString());
        Assert.Equal(trusted?"https":"http",context.Request.Scheme);
        Assert.Equal("api.example.test",context.Request.Host.Value);
        Assert.False(context.Request.PathBase.HasValue);
    }
}
