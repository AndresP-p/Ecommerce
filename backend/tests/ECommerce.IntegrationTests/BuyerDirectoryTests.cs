using System.Net;
using System.Text.Json;
using ECommerce.Infrastructure.Identity;
using ECommerce.Infrastructure.Odoo;
using ECommerce.Application.Orders;
using Microsoft.EntityFrameworkCore;
using Microsoft.AspNetCore.Identity;
namespace ECommerce.IntegrationTests;
public sealed class BuyerDirectoryTests
{
    [Fact]
    public async Task LookupDoesNotProvisionAnOdooContactOrClaim()
    {
        var file = Path.Combine(Path.GetTempPath(), "ecommerce-lookup-" + Guid.NewGuid() + ".db");
        var options = new DbContextOptionsBuilder<BuyerDbContext>().UseSqlite($"Data Source={file};Pooling=False").Options;
        using var handler = new Contacts();
        using var http = new HttpClient(handler) { BaseAddress = new Uri("https://odoo.example/") };
        try {
            await using var db = new BuyerDbContext(options);
            await db.Database.MigrateAsync();
            db.Users.Add(new IdentityUser { Id = "alice" });
            await db.SaveChangesAsync();
            var directory = new SqliteOdooBuyerDirectory(db,new OdooRpc(http,"db","key"));
            Assert.Null(await directory.FindPartnerAsync("alice",default));
            Assert.Equal(0,handler.Creates);
            Assert.Empty(await db.BuyerLinks.ToListAsync());
            Assert.Equal(17,await directory.GetPartnerAsync("alice",default));
            Assert.Equal(17,await directory.FindPartnerAsync("alice",default));
            Assert.Equal(1,handler.Creates);
        } finally { File.Delete(file); }
    }
    [Theory]
    [InlineData(null)]
    [InlineData("{}")]
    [InlineData("[]")]
    public async Task LostContactReplyIsRecoveredWithoutCreatingAnotherContact(string? malformedReply)
    {
        var file = Path.Combine(Path.GetTempPath(), "ecommerce-buyer-" + Guid.NewGuid() + ".db");
        var options = new DbContextOptionsBuilder<BuyerDbContext>().UseSqlite($"Data Source={file};Pooling=False").Options;
        using var handler = new Contacts { LoseReply = malformedReply is null, MalformedReply = malformedReply };
        using var http = new HttpClient(handler) { BaseAddress = new Uri("https://odoo.example/") };
        var rpc = new OdooRpc(http, "db", "key");
        try {
            await using (var db = new BuyerDbContext(options)) {
                await db.Database.MigrateAsync();
                db.Users.Add(new IdentityUser { Id = "alice" });
                await db.SaveChangesAsync();
                await Assert.ThrowsAsync<BuyerProvisioningPendingException>(() => new SqliteOdooBuyerDirectory(db, rpc).GetPartnerAsync("alice", default));
            }
            await using var reopened = new BuyerDbContext(options);
            Assert.Equal(17, await new SqliteOdooBuyerDirectory(reopened, rpc).GetPartnerAsync("alice", default));
            Assert.Equal(1, handler.Creates);
        } finally { File.Delete(file); }
    }
    [Fact]
    public async Task ConcurrentProvisioningCreatesOneContactAndPersistsItsMapping()
    {
        var file=Path.Combine(Path.GetTempPath(),"ecommerce-buyer-"+Guid.NewGuid()+".db");
        var options=new DbContextOptionsBuilder<BuyerDbContext>().UseSqlite($"Data Source={file};Pooling=False").Options;
        using var handler=new Contacts();
        using var http=new HttpClient(handler){BaseAddress=new Uri("https://odoo.example/")};
        var rpc=new OdooRpc(http,"db","key");
        try {
            await using(var setup=new BuyerDbContext(options)) {
                await setup.Database.MigrateAsync();
                setup.Users.Add(new IdentityUser{Id="alice",UserName="alice@example.com"});
                await setup.SaveChangesAsync();
            }
            var gate=new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
            Task<int?> Attempt()=>Task.Run(async()=>{
                await gate.Task;
                await using var db=new BuyerDbContext(options);
                try {return (int?)await new SqliteOdooBuyerDirectory(db,rpc).GetPartnerAsync("alice",default);}
                catch(BuyerProvisioningPendingException){return null;}
            });
            var first=Attempt();var second=Attempt();gate.SetResult();
            var results=await Task.WhenAll(first,second);
            Assert.Contains((int?)17,results);
            Assert.Equal(1,handler.Creates);
            await using var reopened=new BuyerDbContext(options);
            Assert.Equal(17,await new SqliteOdooBuyerDirectory(reopened,rpc).GetPartnerAsync("alice",default));
            await Assert.ThrowsAsync<BuyerRequiredException>(()=>new SqliteOdooBuyerDirectory(reopened,rpc).GetPartnerAsync("unknown",default));
            Assert.Equal(1,handler.Creates);
        } finally {File.Delete(file);}
    }
    private sealed class Contacts:HttpMessageHandler
    {
        public int Creates;
        public bool LoseReply;
        public string? MalformedReply;
        private int _visible;
        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request,CancellationToken token)
        {
            if(request.RequestUri!.AbsolutePath.EndsWith("/create")) {
                Interlocked.Increment(ref Creates);
                using var body=JsonDocument.Parse(await request.Content!.ReadAsStringAsync(token));
                var values=body.RootElement.GetProperty("vals_list")[0];
                Assert.Equal("mobile-buyer:alice",values.GetProperty("ref").GetString());
                Assert.False(values.TryGetProperty("email",out _));
                await Task.Delay(40,token);Volatile.Write(ref _visible,17);
                if (LoseReply) throw new HttpRequestException("Lost response");
                if (MalformedReply is not null) return new(HttpStatusCode.OK) { Content = new StringContent(MalformedReply) };
                return new(HttpStatusCode.OK){Content=new StringContent("[17]")};
            }
            var result=Volatile.Read(ref _visible)==17 ? JsonSerializer.Serialize(new[]{new {id=17,@ref="mobile-buyer:alice"}}) : "[]";
            return new(HttpStatusCode.OK){Content=new StringContent(result)};
        }
    }
}
