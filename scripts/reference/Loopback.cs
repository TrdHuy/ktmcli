using System.Net;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Text.Json;

using var stop = new CancellationTokenSource(TimeSpan.FromSeconds(15));
using var upstream = new TcpListener(IPAddress.Loopback, 0);
upstream.Start(1);
int port = ((IPEndPoint)upstream.LocalEndpoint).Port;
var builder = WebApplication.CreateBuilder();
builder.Logging.ClearProviders();
await using var app = builder.Build();
app.Urls.Add("http://127.0.0.1:0");
const string origin = "http://127.0.0.1:23881";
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
using var client = await upstream.AcceptTcpClientAsync(stop.Token);
using var stream = client.GetStream();
var expected = Enumerable.Range(0, 65539).Select(i=>(byte)(i*47)).ToArray();
byte[] buffer = new byte[expected.Length];
await stream.ReadExactlyAsync(buffer, stop.Token);
if(!expected.SequenceEqual(buffer)) throw new InvalidDataException("Request order changed");
await stream.WriteAsync(buffer.AsMemory(0,3), stop.Token);
await stream.WriteAsync(buffer.AsMemory(3), stop.Token);
if(await stream.ReadAsync(buffer, stop.Token)!=0 || upstream.Pending())
    throw new InvalidDataException("Unexpected replay");
await app.StopAsync(stop.Token);
