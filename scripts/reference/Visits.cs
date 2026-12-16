using System;
using System.Collections.Generic;
using System.Text.Json;
using FSPlay.KiemVu;
using Server.Data;
using UnityEngine;
using UnityEngine.Networking;

foreach (var legacy in new[] {0, 7})
foreach (var sent in new[] {0, 1})
foreach (var account in new[] {"", "-1", "A:B"})
{
    PlayerPrefs.Data.Clear();
    PlayerPrefs.SetInt("LastServerInfoID",legacy);
    PlayerPrefs.SetInt("IsSendedToServer",sent);
    int step = 0;
    foreach (var id in new[]{7,7,4,3,2,1,5,4,4,7,7,7})
    {
        Super.User = step==9 ? "other" : account;
        TimeManager.Stamp = 9000000001L+step;
        UnityWebRequest.Body = null;
        PlatformUserLogin.RecordLoginServerIDs(new BuffServerInfo { nServerID=id });
        var key = Super.User=="A:B" ? "AB" : Super.User=="other" ? "other" : "LastServerInfoID";
        Console.WriteLine(JsonSerializer.Serialize(new {
            step,legacy,sent,id,user=Super.User,key,stamp=TimeManager.Stamp,
            hex=Convert.ToHexString(UnityWebRequest.Body??Array.Empty<byte>()),
            recent=PlayerPrefs.GetString(key),last=PlayerPrefs.GetInt("NewLastServerInfoID"),
            fallback=PlayerPrefs.GetString("LastServerInfoID")
        }));
        step++;
    }
}

namespace FSPlay.GameEngine.Logic {}
namespace HSGameEngine.GameEngine.Network.Tools {}
namespace FSPlay.GameFramework.Logic {}
namespace FSPlay.KiemVu {
    static class Super {
        public static string User;
        public static string GetXapParamByName(string name,string value) => User;
    }
    static class Global { public static string StringReplaceAll(string text,string old,string value) => text.Replace(old,value); }
    static class TimeManager { public static long Stamp; public static long GetCorrectLocalTime()=>Stamp; }
    static class KTDebug { public static void LogError(string msg) {} }
    static class MainGame { public static class GameInfo { public const string ServerListURL="fixture/"; } }
}
namespace UnityEngine {
    static class PlayerPrefs {
        public static Dictionary<string,object> Data = new();
        public static int GetInt(string key)=>Data.GetValueOrDefault(key) is int i ? i : 0;
        public static string GetString(string key)=>Data.GetValueOrDefault(key) as string ?? "";
        public static void SetInt(string key,int value)=>Data[key]=value;
        public static void SetString(string key,string value)=>Data[key]=value;
    }
}
namespace UnityEngine.Networking {
    class UploadHandlerRaw(byte[] payload) {
        public string contentType;
        public byte[] Payload = payload;
    }
    class UnityWebRequest(string url,string verb) {
        public const string kHttpVerbPOST = "POST";
        public static byte[] Body;
        public UploadHandlerRaw uploadHandler;
        public void SendWebRequest() {
            if (url!="fixture/WriteUserLogInServerId.aspx" || verb!="POST" ||
                uploadHandler.contentType!="application/x-www-form-urlencoded" || Body!=null)
                throw new InvalidOperationException();
            Body=uploadHandler.Payload;
        }
    }
}
