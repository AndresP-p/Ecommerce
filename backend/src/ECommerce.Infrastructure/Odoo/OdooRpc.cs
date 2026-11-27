using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
namespace ECommerce.Infrastructure.Odoo;
public sealed class OdooRpcException : Exception { }
public sealed class OdooRpc(HttpClient http, string database, string apiKey)
{
    public async Task<JsonDocument> CallAsync(string model, string method, object body, CancellationToken token)
    {
        if (!SafeName(model) || !SafeName(method)) throw new ArgumentException("Invalid RPC name");
        using var request = new HttpRequestMessage(HttpMethod.Post, $"json/2/{model}/{method}");
        request.Headers.Authorization = new AuthenticationHeaderValue("bearer", apiKey);
        request.Headers.Add("X-Odoo-Database", database);
        request.Content = JsonContent.Create(body);
        try {
            await request.Content.LoadIntoBufferAsync(token);
            using var response = await http.SendAsync(request, token);
            if (!response.IsSuccessStatusCode) throw new OdooRpcException();
            return await JsonDocument.ParseAsync(await response.Content.ReadAsStreamAsync(token), cancellationToken: token);
        } catch (OperationCanceledException) when (!token.IsCancellationRequested) { throw new OdooRpcException(); }
        catch (HttpRequestException) { throw new OdooRpcException(); }
        catch (JsonException) { throw new OdooRpcException(); }
    }
    private static bool SafeName(string name) => !string.IsNullOrEmpty(name) && name.Length <= 100 &&
        char.IsAsciiLetter(name[0]) && name.All(character => char.IsAsciiLetterOrDigit(character) || character is '_' or '.');
}
