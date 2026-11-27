using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Xml.Linq;
using ECommerce.Domain.Orders;
using ECommerce.WebApi.Orders;
using ECommerce.WebApi.Security;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;

namespace ECommerce.IntegrationTests;

public sealed class DataProtectionConfigurationTests : IDisposable
{
    private readonly string root = Path.Combine(Path.GetTempPath(), "ecommerce-keys-" + Guid.NewGuid());
    private readonly string password = Guid.NewGuid().ToString("N") + "Aa1!";
    public DataProtectionConfigurationTests() => Directory.CreateDirectory(Path.Combine(root, "app"));

    [Fact]
    public void ProductionRejectsImplicitOrReleaseLocalKeys()
    {
        var builder = Builder();
        Assert.Throws<InvalidOperationException>(() => builder.ConfigureStoreDataProtection());
        PrepareCertificate();
        builder = Builder(Path.Combine(root, "app", "keys"));
        Assert.Throws<InvalidOperationException>(() => builder.ConfigureStoreDataProtection());
    }

    [Fact]
    public void RebuiltProviderReadsAcceptedQuoteAndKeyFileIsEncrypted()
    {
        PrepareCertificate();
        var lines = new OrderLine[] { new(7, 2) };
        AcceptedQuote accepted;
        {
            var builder = Builder(Path.Combine(root, "keys"));
            using var certificate = builder.ConfigureStoreDataProtection();
            using var services = builder.Services.BuildServiceProvider();
            accepted = new QuoteAcceptance(services.GetRequiredService<IDataProtectionProvider>()).Issue("alice", lines,
                new OrderQuote("USD", 2, 20, 3, 23, new string('a', 64)));
        }
        var files = Directory.GetFiles(Path.Combine(root, "keys"), "key-*.xml");
        Assert.NotEmpty(files);
        foreach (var file in files)
        {
            var xml = XDocument.Load(file);
            Assert.Contains(xml.Descendants(), element => element.Name.LocalName == "encryptedSecret");
            Assert.DoesNotContain(xml.Descendants(), element => element.Name.LocalName == "masterKey");
        }
        {
            var builder = Builder(Path.Combine(root, "keys"));
            using var certificate = builder.ConfigureStoreDataProtection();
            using var services = builder.Services.BuildServiceProvider();
            var quotes = new QuoteAcceptance(services.GetRequiredService<IDataProtectionProvider>());
            Assert.Equal(new string('a', 64), quotes.Read("alice", lines, accepted.Token));
            Assert.Throws<InvalidQuoteException>(() => quotes.Read("bob", lines, accepted.Token));
        }
    }

    [Fact]
    public void PreviousCertificateKeepsOldPayloadReadableDuringRotation()
    {
        PrepareCertificate();
        var previous = Path.Combine(root, "previous.pfx");
        File.Copy(Path.Combine(root, "certificate.pfx"), previous);
        if (!OperatingSystem.IsWindows()) File.SetUnixFileMode(previous, UnixFileMode.UserRead | UnixFileMode.UserWrite);
        var lines = new OrderLine[] { new(7, 2) };
        AcceptedQuote accepted;
        {
            var builder = Builder(Path.Combine(root, "keys"));
            using var certificates = builder.ConfigureStoreDataProtection();
            using var services = builder.Services.BuildServiceProvider();
            accepted = new QuoteAcceptance(services.GetRequiredService<IDataProtectionProvider>()).Issue("alice", lines,
                new OrderQuote("USD", 2, 20, 3, 23, new string('a', 64)));
        }
        PrepareCertificate();
        var next = Builder(Path.Combine(root, "keys"));
        next.Configuration.AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["DataProtection:PreviousCertificates:0:CertificatePath"] = previous,
            ["DataProtection:PreviousCertificates:0:CertificatePasswordFile"] = Path.Combine(root, "password"),
        });
        using var material = next.ConfigureStoreDataProtection();
        using var rebuilt = next.Services.BuildServiceProvider();
        Assert.Equal(new string('a', 64), new QuoteAcceptance(rebuilt.GetRequiredService<IDataProtectionProvider>()).Read("alice", lines, accepted.Token));
    }

    [Fact]
    public void WrongCertificatePasswordFailsWithoutPrintingIt()
    {
        PrepareCertificate();
        var wrong = Guid.NewGuid().ToString("N");
        File.WriteAllText(Path.Combine(root, "password"), wrong);
        var error = Assert.Throws<InvalidOperationException>(() => Builder(Path.Combine(root, "keys")).ConfigureStoreDataProtection());
        Assert.DoesNotContain(wrong, error.ToString());
    }

    [Fact]
    public void RelativePathsAndOversizedSecretFilesAreRejected()
    {
        PrepareCertificate();
        Assert.Throws<InvalidOperationException>(() => Builder("relative-keys").ConfigureStoreDataProtection());
        File.WriteAllText(Path.Combine(root, "password"), new string('a', 4097));
        Assert.Throws<InvalidOperationException>(() => Builder(Path.Combine(root, "keys")).ConfigureStoreDataProtection());
        PrepareCertificate();
        File.WriteAllText(Path.Combine(root, "password"), "short");
        Assert.Throws<InvalidOperationException>(() => Builder(Path.Combine(root, "keys")).ConfigureStoreDataProtection());
        PrepareCertificate();
        File.WriteAllBytes(Path.Combine(root, "certificate.pfx"), new byte[128 * 1024 + 1]);
        Assert.Throws<InvalidOperationException>(() => Builder(Path.Combine(root, "keys")).ConfigureStoreDataProtection());
    }

    [Fact]
    public void CurrentCertificateMustHaveStrongPrivateKeyAndBeCurrent()
    {
        PrepareCertificate(keySize: 1024);
        Assert.Throws<InvalidOperationException>(() => Builder(Path.Combine(root, "keys")).ConfigureStoreDataProtection());
        PrepareCertificate(expired: true);
        Assert.Throws<InvalidOperationException>(() => Builder(Path.Combine(root, "keys")).ConfigureStoreDataProtection());
        PrepareCertificate();
        using (var original = X509CertificateLoader.LoadPkcs12FromFile(Path.Combine(root, "certificate.pfx"), password, X509KeyStorageFlags.EphemeralKeySet))
        using (var publicOnly = X509CertificateLoader.LoadCertificate(original.RawData))
            File.WriteAllBytes(Path.Combine(root, "certificate.pfx"), publicOnly.Export(X509ContentType.Pfx, password));
        Assert.Throws<InvalidOperationException>(() => Builder(Path.Combine(root, "keys")).ConfigureStoreDataProtection());
    }

    [Fact]
    public void ExcessivePreviousCertificatesAreRejectedBeforeLoadingThem()
    {
        PrepareCertificate();
        var builder = Builder(Path.Combine(root, "keys"));
        builder.Configuration.AddInMemoryCollection(Enumerable.Range(0, 6).ToDictionary(
            index => $"DataProtection:PreviousCertificates:{index}:CertificatePath", _ => (string?)"not-loaded"));
        Assert.Throws<InvalidOperationException>(() => builder.ConfigureStoreDataProtection());
    }

    [LinuxFact]
    [System.Runtime.Versioning.SupportedOSPlatform("linux")]
    public void SharedCertificateAndKeyDirectoryPermissionsAreRejected()
    {
        PrepareCertificate();
        var certificate = Path.Combine(root, "certificate.pfx");
        File.SetUnixFileMode(certificate, UnixFileMode.UserRead | UnixFileMode.UserWrite | UnixFileMode.GroupRead);
        Assert.Throws<InvalidOperationException>(() => Builder(Path.Combine(root, "keys")).ConfigureStoreDataProtection());
        File.SetUnixFileMode(certificate, UnixFileMode.UserRead | UnixFileMode.UserWrite);
        var directory = Path.Combine(root, "keys");
        Directory.CreateDirectory(directory);
        File.SetUnixFileMode(directory, UnixFileMode.UserRead | UnixFileMode.UserWrite | UnixFileMode.UserExecute | UnixFileMode.OtherRead);
        Assert.Throws<InvalidOperationException>(() => Builder(directory).ConfigureStoreDataProtection());
        File.SetUnixFileMode(directory, UnixFileMode.UserRead | UnixFileMode.UserExecute);
        Assert.Throws<InvalidOperationException>(() => Builder(directory).ConfigureStoreDataProtection());
    }

    private WebApplicationBuilder Builder(string? keys = null)
    {
        var builder = WebApplication.CreateBuilder(new WebApplicationOptions
        {
            EnvironmentName = "Production",
            ContentRootPath = Path.Combine(root, "app")
        });
        if (keys is not null) builder.Configuration.AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["DataProtection:KeyDirectory"] = keys,
            ["DataProtection:CertificatePath"] = Path.Combine(root, "certificate.pfx"),
            ["DataProtection:CertificatePasswordFile"] = Path.Combine(root, "password"),
        });
        return builder;
    }
    private void PrepareCertificate(int keySize = 2048, bool expired = false)
    {
        using var rsa = RSA.Create(keySize);
        var request = new CertificateRequest("CN=ECommerce test key encryption", rsa, HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1);
        using var certificate = request.CreateSelfSigned(expired ? DateTimeOffset.UtcNow.AddDays(-2) : DateTimeOffset.UtcNow.AddMinutes(-1), expired ? DateTimeOffset.UtcNow.AddDays(-1) : DateTimeOffset.UtcNow.AddDays(1));
        File.WriteAllBytes(Path.Combine(root, "certificate.pfx"), certificate.Export(X509ContentType.Pfx, password));
        File.WriteAllText(Path.Combine(root, "password"), password);
        if (!OperatingSystem.IsWindows())
        {
            File.SetUnixFileMode(Path.Combine(root, "certificate.pfx"), UnixFileMode.UserRead | UnixFileMode.UserWrite);
            File.SetUnixFileMode(Path.Combine(root, "password"), UnixFileMode.UserRead | UnixFileMode.UserWrite);
        }
    }
    public void Dispose() { if (Directory.Exists(root)) Directory.Delete(root, true); }
}

internal sealed class LinuxFactAttribute : FactAttribute
{
    public LinuxFactAttribute() { if (!OperatingSystem.IsLinux()) Skip = "Requires Linux Unix permission enforcement; not counted as approved on Windows."; }
}
