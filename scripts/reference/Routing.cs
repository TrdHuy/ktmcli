using System;
using System.Text.Json;
using Server.Tools;
using Tmsk.Contract;
using FSPlay.GameEngine.Network;
using Switch = KuaFuLoginManager;

foreach (var role in new[] { 1, 128, 70000, int.MaxValue })
foreach (var game in new[] { 1L, 9000000001L, long.MaxValue })
foreach (var mode in new[] { 1, 7 })
foreach (var port in new[] { 8000, 65535 })
{
    Switch.ClearLoginInfo();
    var current = GameInstance.Game.CurrentSession;
    current.roleData.RoleID = role;
    var next = new KuaFuServerLoginData {
        RoleId = role, GameId = game, GameType = mode, ServerId = 3,
        ServerIp = "127.0.0.1", ServerPort = port, FuBenSeqId = 8, EndTicks = 99000
    };
    Switch.ChangeToKuaFuServer(next);
    Sample(next, role);
    Switch.ChangeToOriginalServer();
    Sample(new KuaFuServerLoginData(), role);
}

static void Sample(KuaFuServerLoginData data, int role)
{
    var remote = Switch.LoginKuaFuServer(out string host, out int port);
    var direct = Switch.DirectLogin();
    var selected = GameInstance.Game.CurrentSession.RoleID;
    var suffix = Switch.GetKuaFuLoginString("base");
    var hex = Convert.ToHexString(DataHelper.ObjectToBytes(data));
    Switch.OnChangeServerComplete();
    var retained = Switch.DirectLogin();
    Console.WriteLine(JsonSerializer.Serialize(new {role,hex,remote,host,port,direct,selected,suffix,retained}));
}

// Only the session fields accessed by the original switch controller.
namespace FSPlay.GameEngine.Network
{
    public static class GameInstance { public static Context Game = new(); }
    public class Context { public State CurrentSession = new(); }
    public class State { public Actor roleData = new(); public int RoleID; }
    public class Actor { public int RoleID; }
}
