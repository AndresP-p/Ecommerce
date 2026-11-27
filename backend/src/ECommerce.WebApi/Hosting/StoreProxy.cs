using System.Net;
using Microsoft.AspNetCore.HttpOverrides;

namespace ECommerce.WebApi.Hosting;

public static class StoreProxy
{
    public static ForwardedHeadersOptions? CreateOptions(string? configured)
    {
        if (string.IsNullOrEmpty(configured)) return null;
        if (!IPAddress.TryParse(configured,out var address) ||
            address.Equals(IPAddress.Any) || address.Equals(IPAddress.IPv6Any) ||
            address.Equals(IPAddress.Broadcast) || address.IsIPv6Multicast ||
            (address.AddressFamily == System.Net.Sockets.AddressFamily.InterNetwork && address.GetAddressBytes()[0] >= 224))
            throw new InvalidOperationException("Hosting:TrustedProxy must be one explicit unicast IP address, never a hostname, wildcard or network.");
        var options = new ForwardedHeadersOptions
        {
            ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto,
            ForwardLimit = 1,
            RequireHeaderSymmetry = true
        };
        options.KnownProxies.Clear();
        options.KnownIPNetworks.Clear();
        options.KnownProxies.Add(address);
        return options;
    }
}
