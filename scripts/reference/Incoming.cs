using System;
using System.Text;
using System.Text.Json;
using FSPlay.GameEngine.Network;
using HSGameEngine.GameEngine.Network;

// Public protocol IDs handled directly by the driver or requested during login.
int[] commands={
    1,20,23,26,100,101,102,104,105,106,107,110,
    111,112,119,120,123,125,127,128,129,130,131,137,
    139,141,142,143,144,145,146,151,152,153,154,156,
    159,161,162,163,166,172,173,175,176,177,206,211,
    237,244,365,366,367,368,413,428,516,541,542,543,
    544,553,554,613,616,634,635,637,638,762,764,831,
    850,851,40000,45000,45009,45010,45011,45012,45013,45014,45015,45016,
    45017,45018,45019,45020,45021,45022,45023,45024,45025,50001,50002,50003,
    50005,50007,50010,50012,50013,50016,50017,50026,50030,50032,50033,50034,
    50036,50037,50042,50043,50044,50045,50046,50053,50054,50058,50059,50060,
    50065,50066,50067,50068,50069,50070,50071,50072,50073,50074,50076,50078,
    50079,50082,50084,50085,50087,50089,50090,50092,50095,50099,50100,50101,
    50102,50103,50104,50105,50106,50107,50108,50109,50110,50111,50113,50114,
    50115,50116,50118,50120,50122,50123,50130,50131,50133,50134,50135,50139,
    50140,50150,50153,50154,50200
};
var peer=new TCPClient();
foreach(int command in commands) {
    if (Enum.GetName(typeof(TCPGameServerCmds),command)?.Contains("_GM")==true)
        throw new InvalidOperationException("Unexpected privileged command in fixture");
    foreach(string text in new[]{"","sample","a::b:","Tổ đội:7"}) {
        TCPPing.Last=-1;
        peer.Event=null;
        var raw=Encoding.UTF8.GetBytes(text+"padding");
        int count=raw.Length-7;
        var result=TCPCmdHandler.ProcessServerCmd(peer,command,raw,count);
        if (!result) throw new InvalidOperationException("Frame rejected");
        var e=peer.Event;
        if(e!=null && e.CmdID!=command) throw new InvalidOperationException("Wrong dispatch");
        Console.WriteLine(JsonSerializer.Serialize(new {command,text,ping=TCPPing.Last,
            fields=e?.fields,stream=e?.bytesData is byte[] b ? Convert.ToHexString(b).ToLowerInvariant() : null}));
    }
}
namespace Server.Tools {
    static class DataHelper {
        public static void CopyBytes(byte[] dest,int start,byte[] src,int offset,int count)=>Array.Copy(src,offset,dest,start,count);
    }
}
namespace HSGameEngine.GameEngine.Network {
    public class SocketConnectEventArgs {
        public object RemoteEndPoint;
        public string Error;
        public int NetSocketType,CmdID;
        public string[] fields;
        public byte[] bytesData;
    }
    public class TCPClient {
        public SocketConnectEventArgs Event;
        public object GetRemoteEndPoint()=>null;
        public void NotifyRecvData(SocketConnectEventArgs e)=>Event=e;
    }
    enum NetSocketTypes { SOCKT_CMD }
    static class TCPPing { public static int Last; public static void RecordRecCmd(int id)=>Last=id; }
}
static class KTDebug { public static void LogError(string message) {} }
