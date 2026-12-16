// Encode synthetic QA messages with the pinned client serializer and typed contracts.
using System;
using System.Linq;
using System.Text.Json;
using FSPlay.GameEngine.SDK.ProtoModel;
using Server.Data;
using Server.Tools;

static void Emit<T>(string model, T value, params object[] fields) where T : class, new()
{
    var wire = DataHelper.ObjectToBytes(value);
    if (DataHelper.BytesToObject<T>(wire, 0, wire.Length) == null)
        throw new InvalidOperationException("Fixture could not be decoded");
    // Keep 64-bit timestamps out of JavaScript's floating-point number path.
    for (int i=0; i<fields.Length; i++)
        if (fields[i] is long n)
            fields[i] = n.ToString(System.Globalization.CultureInfo.InvariantCulture);
    Console.WriteLine(JsonSerializer.Serialize(new { model, fields, wire }));
}

static void Login(LoginRep value) =>
    Emit("login_rep", value, value.ErrorCode, value.ErorrMsg, value.AccessToken,
         value.LastLoginTime, value.LastLoginIP, value.ActiveRoleId);
static void Registration(RegisterRep value) =>
    Emit("register_rep", value, value.ErrorCode, value.ErorrMsg);
static void Verify(ClientVerifySIDData value) =>
    Emit("client_verify_siddata", value, value.strSID, value.lTime, value.strMD5);
static void Reply(ServerVerifySIDData value) =>
    Emit("server_verify_siddata", value, value.strPlatformUserID, value.strAccountName,
         value.lTime, value.strCM, value.strToken);

Login(new LoginRep { ErrorCode=1, ErorrMsg="bad", AccessToken="t", LastLoginTime="x", LastLoginIP="y" });
Registration(new RegisterRep { ErrorCode=1, ErorrMsg="bad" });
Verify(new ClientVerifySIDData { strSID="t", lTime=2147483648L, strMD5="m" });
Reply(new ServerVerifySIDData { strPlatformUserID="u", strAccountName="a", lTime=1, strToken="t" });
Login(new LoginRep { ActiveRoleId=123456, ErorrMsg="Thử nghiệm" });
Registration(new RegisterRep { ErrorCode=-1, ErorrMsg="Đã ngắt" });
Verify(new ClientVerifySIDData { strSID="demo", lTime=long.MaxValue, strMD5="demo" });
Reply(new ServerVerifySIDData { strPlatformUserID="-2", strAccountName="demo", lTime=4294967296L, strCM="0" });
Registration(new RegisterRep { ErrorCode=3, ErorrMsg=string.Concat(Enumerable.Repeat("Tải dữ liệu — đã ngắt. ", 300)) });
