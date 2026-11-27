using System.Net;
using System.Text.Json;
using ECommerce.Application.Orders;
using ECommerce.Infrastructure.Odoo;
namespace ECommerce.UnitTests;

public sealed class OdooOrderQuotesTests
{
    [Theory]
    [InlineData(17,23,"USD",true)]
    [InlineData(99,23,"USD",false)]
    [InlineData(17,24,"USD",false)]
    [InlineData(17,23,"",false)]
    public async Task QuoteUsesServerBuyerAndRejectsInconsistentProviderData(int partner, decimal total, string currency, bool valid)
    {
        using var handler = new Handler(async request => {
            Assert.EndsWith("/sale.order/mobile_quote", request.RequestUri!.AbsolutePath);
            using var body = JsonDocument.Parse(await request.Content!.ReadAsStringAsync());
            Assert.Equal(17, body.RootElement.GetProperty("partner_id").GetInt32());
            Assert.Equal(2, body.RootElement.GetProperty("lines")[0].GetProperty("quantity").GetInt32());
            return new HttpResponseMessage(HttpStatusCode.OK) { Content = new StringContent(JsonSerializer.Serialize(new {
                partner_id=partner, currency, precision=2, untaxed=20, tax=3, total, signature=new string('a',64)
            })) };
        });
        using var http = new HttpClient(handler) { BaseAddress = new Uri("https://odoo.example/") };
        var quotes = new OdooOrderQuotes(new OdooRpc(http,"db","key"), new Directory());
        if (valid) {
            var quote = await quotes.QuoteAsync("alice", [new(7,2)], default);
            Assert.Equal(23, quote.Total);
            Assert.Equal("USD", quote.Currency);
        } else await Assert.ThrowsAsync<OrderProviderUnavailableException>(() => quotes.QuoteAsync("alice", [new(7,2)], default));
    }
    private sealed class Directory : IOdooBuyerDirectory
    {
        public Task<int?> FindPartnerAsync(string ownerId,CancellationToken token)=>Task.FromResult<int?>(17);
        public Task<int> GetPartnerAsync(string ownerId,CancellationToken token)=>Task.FromResult(17);
    }
    private sealed class Handler(Func<HttpRequestMessage,Task<HttpResponseMessage>> action) : HttpMessageHandler
    {
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request,CancellationToken token)=>action(request);
    }
}
