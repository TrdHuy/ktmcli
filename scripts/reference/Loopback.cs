using System.Buffers.Binary;
using System.Net;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Text.Json;

// The original entry point must fail before listening when fixture arguments
// or application configuration are absent. No profile or key is supplied.
var main = typeof(GatewayOptions).Assembly.EntryPoint!;
foreach (string[] argsForTest in new[] { new[]{"--issue-fixture-ticket"}, Array.Empty<string>() }) {
    try {
        main.Invoke(null, new object[] { argsForTest });
        throw new InvalidDataException("Invalid arguments accepted");
    } catch (System.Reflection.TargetInvocationException error) when (error.InnerException is ArgumentException rejected) {
        if (!rejected.Message.StartsWith(argsForTest.Length==0 ? "Configure explicit zone" : "Supply the fixture"))
            throw;
    }
}
// A caller can supply the port of its own disposable local game fixture.
var ports = Console.IsInputRedirected ? Environment.GetEnvironmentVariable("QA_LOCAL_PORTS") : null;
var pair = ports?.Split(',');
using var stop = new CancellationTokenSource(TimeSpan.FromSeconds(pair == null ? 30 : 120));
using var upstream = pair == null ? new TcpListener(IPAddress.Loopback, 0) : null;
upstream?.Start(1);
int port = pair == null ? ((IPEndPoint)upstream!.LocalEndpoint).Port : int.Parse(pair[0]);
var builder = WebApplication.CreateBuilder();
builder.Logging.ClearProviders();
await using var app = builder.Build();
app.Urls.Add("http://127.0.0.1:0");
string origin = "http://127.0.0.1:" + (pair == null ? 23881 : int.Parse(pair[1]));
string key = Convert.ToBase64String(RandomNumberGenerator.GetBytes(32));
var issuer = new GatewayAdmission(key, ["fixture"]);
app.MapGameGateway(new GatewayOptions {
    Origins = [origin],
    Zones = new() { ["local"] = new() { Port = port } },
    MaxConnections = 1, AdmissionKey = key, AdmissionProfiles = ["fixture"]
});
await app.StartAsync(stop.Token);
var endpoint = app.Urls.Single().Replace("http:", "ws:") + "/game/local";
var ticket = issuer.Issue("headless", "fixture", "local", TimeSpan.FromSeconds(30));
// A one-use fixture passed through a private pipe, never printed by the runner.
Console.WriteLine(JsonSerializer.Serialize(new {port,origin,endpoint,ticket}));
if (pair != null) {
    await Console.In.ReadLineAsync(stop.Token);
    await app.StopAsync(stop.Token);
    return;
}
using var client = await upstream!.AcceptTcpClientAsync(stop.Token);
using var stream = client.GetStream();
// Probe the original client request framing over the same bridge as bulk data.
// Timestamp and checksum vary; compare only the declared size, command and body.
var request = new byte[12];
await stream.ReadExactlyAsync(request, stop.Token);
for (int i=0; i<request.Length; i++) request[i] ^= 0x8c;
if (BinaryPrimitives.ReadInt32LittleEndian(request)!=8 ||
    BinaryPrimitives.ReadUInt16LittleEndian(request.AsSpan(4))!=106 || request[11]!='1')
    throw new InvalidDataException("Play request mismatch");
var replies = Convert.FromHexString("080000006400313A6F6B3A30030000006A0031");
await stream.WriteAsync(replies.AsMemory(0,3), stop.Token);
await Task.Delay(20, stop.Token);
await stream.WriteAsync(replies.AsMemory(3), stop.Token);
var expected = Enumerable.Range(0, 65539).Select(i=>(byte)(i*47)).ToArray();
byte[] buffer = new byte[expected.Length];
await stream.ReadExactlyAsync(buffer, stop.Token);
if(!expected.SequenceEqual(buffer)) throw new InvalidDataException("Request order changed");
await stream.WriteAsync(buffer.AsMemory(0,3), stop.Token);
await stream.WriteAsync(buffer.AsMemory(3), stop.Token);
if(await stream.ReadAsync(buffer, stop.Token)!=0 || upstream.Pending())
    throw new InvalidDataException("Unexpected replay");
await app.StopAsync(stop.Token);
