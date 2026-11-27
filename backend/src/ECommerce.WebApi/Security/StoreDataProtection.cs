using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.DataProtection.KeyManagement;
using Microsoft.Extensions.Options;

namespace ECommerce.WebApi.Security;

public static class StoreDataProtection
{
    public const string ApplicationName = "ecommerce-movil-odoo.v1";
    private const UnixFileMode PrivateDirectory = UnixFileMode.UserRead | UnixFileMode.UserWrite | UnixFileMode.UserExecute;
    private const UnixFileMode SharedPermissions = UnixFileMode.GroupRead | UnixFileMode.GroupWrite | UnixFileMode.GroupExecute |
        UnixFileMode.OtherRead | UnixFileMode.OtherWrite | UnixFileMode.OtherExecute;

    /// The host owns the returned certificate material for its entire lifetime.
    public static IDisposable? ConfigureStoreDataProtection(this WebApplicationBuilder builder)
    {
        var section = builder.Configuration.GetSection("DataProtection");
        var keys = section["KeyDirectory"];
        var previous = section.GetSection("PreviousCertificates").GetChildren().ToArray();
        var protection = builder.Services.AddDataProtection();
        if (builder.Environment.IsDevelopment() && keys is null && section["CertificatePath"] is null &&
            section["CertificatePasswordFile"] is null && previous.Length == 0) return null;

        keys = AbsolutePath(keys);
        RequireOutsideRelease(builder, keys);
        if (previous.Length > 5) throw new InvalidOperationException("At most five previous Data Protection certificates are supported.");
        var certificates = new List<X509Certificate2>();
        try
        {
            certificates.Add(LoadCertificate(builder, section, requireCurrent: true));
            foreach (var source in previous) certificates.Add(LoadCertificate(builder, source, requireCurrent: false));
            if (OperatingSystem.IsWindows()) Directory.CreateDirectory(keys);
            else Directory.CreateDirectory(keys, PrivateDirectory);
            RequirePrivatePermissions(keys);
            VerifyWritableKeyDirectory(keys);
            protection.SetApplicationName(ApplicationName).PersistKeysToFileSystem(new DirectoryInfo(keys))
                .ProtectKeysWithCertificate(certificates[0])
                .UnprotectKeysWithAnyCertificate(certificates.DistinctBy(value => value.Thumbprint).ToArray());
            return new CertificateLifetime(certificates);
        }
        catch
        {
            foreach (var certificate in certificates) certificate.Dispose();
            throw;
        }
    }

    private static X509Certificate2 LoadCertificate(WebApplicationBuilder builder, IConfigurationSection source, bool requireCurrent)
    {
        var path = AbsolutePath(source["CertificatePath"]);
        var passwordFile = AbsolutePath(source["CertificatePasswordFile"]);
        RequireOutsideRelease(builder, path);
        RequireOutsideRelease(builder, passwordFile);
        X509Certificate2? certificate = null;
        try
        {
            if (new FileInfo(path).Length > 128 * 1024 || new FileInfo(passwordFile).Length > 4096)
                throw new InvalidOperationException("Data Protection certificate configuration exceeds its allowed size.");
            RequirePrivatePermissions(path);
            RequirePrivatePermissions(passwordFile);
            var password = File.ReadAllText(passwordFile).TrimEnd('\r', '\n');
            if (password.Length < 16) throw new InvalidOperationException("A protected certificate password file is required.");
            certificate = X509CertificateLoader.LoadPkcs12FromFile(path, password, X509KeyStorageFlags.EphemeralKeySet);
            using var key = certificate.GetRSAPrivateKey();
            if (key is null || key.KeySize < 2048 || (requireCurrent &&
                (certificate.NotAfter.ToUniversalTime() <= DateTime.UtcNow || certificate.NotBefore.ToUniversalTime() > DateTime.UtcNow)))
                throw new InvalidOperationException("A suitable RSA certificate with a private key is required.");
            return certificate;
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException or CryptographicException)
        {
            certificate?.Dispose();
            throw new InvalidOperationException("Data Protection certificate could not be loaded.", error);
        }
        catch
        {
            certificate?.Dispose();
            throw;
        }
    }

    private static void RequireOutsideRelease(WebApplicationBuilder builder, string path)
    {
        if (!builder.Environment.IsDevelopment() && IsInside(path, builder.Environment.ContentRootPath))
            throw new InvalidOperationException("Data Protection material must be outside the application release directory.");
    }

    private sealed class CertificateLifetime(IReadOnlyList<X509Certificate2> certificates) : IDisposable
    {
        public void Dispose()
        {
            foreach (var certificate in certificates) certificate.Dispose();
        }
    }

    public static void VerifyStoreDataProtection(this WebApplication app)
    {
        if (app.Configuration["DataProtection:KeyDirectory"] is null) return;
        try
        {
            foreach (var key in app.Services.GetRequiredService<IKeyManager>().GetAllKeys().Where(key => !key.IsRevoked))
                _ = key.CreateEncryptor() ?? throw new InvalidOperationException("An existing key has no supported encryptor.");
        }
        catch (Exception error) when (error is CryptographicException or InvalidOperationException or IOException or System.Xml.XmlException)
        {
            throw new InvalidOperationException("Existing Data Protection keys could not be decrypted; no replacement keys were created.", error);
        }
        var protector = app.Services.GetRequiredService<IDataProtectionProvider>().CreateProtector("Startup.PersistenceCheck.v1");
        var protectedValue = protector.Protect("startup");
        if (protector.Unprotect(protectedValue) != "startup")
            throw new InvalidOperationException("Persistent Data Protection verification failed.");
    }

    internal static void RotateStoreDataProtectionKey(this WebApplication app)
    {
        if (app.Configuration["DataProtection:KeyDirectory"] is null)
            throw new InvalidOperationException("Manual rotation requires an explicitly configured private key directory.");
        var now = DateTimeOffset.UtcNow;
        var lifetime = app.Services.GetRequiredService<IOptions<KeyManagementOptions>>().Value.NewKeyLifetime;
        app.Services.GetRequiredService<IKeyManager>().CreateNewKey(now, now.Add(lifetime));
    }

    private static void VerifyWritableKeyDirectory(string directory)
    {
        if (!OperatingSystem.IsWindows() && (File.GetUnixFileMode(directory) & PrivateDirectory) != PrivateDirectory)
            throw new InvalidOperationException("The private key directory must grant its owner read, write and traverse permissions.");
        try
        {
            using var probe = new FileStream(Path.Combine(directory, ".write-check-" + Guid.NewGuid().ToString("N")),
                FileMode.CreateNew, FileAccess.Write, FileShare.None, 1, FileOptions.DeleteOnClose);
        }
        catch (Exception error) when (error is IOException or UnauthorizedAccessException)
        {
            throw new InvalidOperationException("The private key directory must be writable by the service account.", error);
        }
    }

    private static string AbsolutePath(string? path) => !string.IsNullOrWhiteSpace(path) && Path.IsPathFullyQualified(path)
        ? Path.GetFullPath(path) : throw new InvalidOperationException("Explicit absolute Data Protection paths are required.");

    private static bool IsInside(string path, string directory)
    {
        var relative = Path.GetRelativePath(Path.GetFullPath(directory), path);
        return !Path.IsPathRooted(relative) && relative != ".." && !relative.StartsWith(".." + Path.DirectorySeparatorChar);
    }

    private static void RequirePrivatePermissions(string path)
    {
        if (!OperatingSystem.IsWindows() && (File.GetUnixFileMode(path) & SharedPermissions) != 0)
            throw new InvalidOperationException("Data Protection files/directories must not grant group or other-user permissions.");
    }
}
