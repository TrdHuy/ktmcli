using System;
using System.Text.Json;
using Server.Tools;
using Server.Data;
using FSPlay.GameEngine.SDK.ProtoModel;

static void Sample<T>(string kind, T message, object[] fields)
{
    var wire = DataHelper.ObjectToBytes(message);
    Console.WriteLine(JsonSerializer.Serialize(new {kind,fields,hex=Convert.ToHexString(wire).ToLowerInvariant()}));
}

foreach (var id in new[]{"","abc","Đông Tháp Lâm","long-"+new string('x',130)})
foreach (var stamp in new long[]{0,1,127,128,16384,2147483648L,long.MaxValue,-1,long.MinValue})
{
    var digest = id.Length==0 ? "" : "test";
    Sample("request",new ClientVerifySIDData{strSID=id,lTime=stamp,strMD5=digest},[id,stamp.ToString(),digest]);
    var flag = stamp==0 ? "1" : "0";
    Sample("reply",new ServerVerifySIDData{strPlatformUserID=id,strAccountName=id,lTime=stamp,strCM=flag,strToken=digest},[id,id,stamp.ToString(),flag,digest]);
}
foreach (var code in new[]{0,1,-1,-100,127,128,int.MinValue,int.MaxValue})
{
    var info = code==0 ? "" : "Lỗi thử";
    var session = code==0 ? "sample" : "";
    var active = code==0 ? 42 : 0;
    Sample("login",new LoginRep{ErrorCode=code,ErorrMsg=info,AccessToken=session,ActiveRoleId=active},[code,info,session,"","",active]);
    Sample("register",new RegisterRep{ErrorCode=code,ErorrMsg=info},[code,info]);
    Sample("change",new ChangePasswordResponse{Code=code,Message=info,Token=session,Expiry=active},[code,info,session,active,null]);
}

foreach (var stamp in new long[]{1, 12345, 2147483648L, 63800000000000L})
{
    var visit = new ClientServerListDataEx {
        Time = stamp, Md5 = MD5Helper.get_md5_string(stamp.ToString()), ServerId = 7, UserId = "AB"
    };
    Sample("history", visit, [stamp.ToString(), 7, "AB"]);
}
