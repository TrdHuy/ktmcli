using System;
using System.IO;
using System.Text.Json;
using FSPlay.GameEngine.Logic;
using UnityEngine;

namespace UnityEngine {
    public enum RuntimePlatform { Android, IPhonePlayer, WindowsPlayer, LinuxPlayer, WebGLPlayer, Editor }
    public static class Application {
        public static RuntimePlatform platform;
        public static bool isEditor => platform == RuntimePlatform.Editor;
        public static string persistentDataPath => Path.GetFullPath("cache");
        public static string streamingAssetsPath => platform == RuntimePlatform.WebGLPlayer
            ? "https://example.invalid/static///" : platform == RuntimePlatform.Android
            ? "jar:file:///app.apk!/assets" : "/application/stream";
        public static string dataPath => "/game/data";
    }
}

class LegacyPaths {
    static void Main() {
        Directory.CreateDirectory("cache/art");
        File.WriteAllText("cache/art/icon", "ok");
#if UNITY_WEBGL
        var targets = new[]{RuntimePlatform.WebGLPlayer};
#else
        var targets = new[]{RuntimePlatform.WindowsPlayer, RuntimePlatform.Android,
            RuntimePlatform.IPhonePlayer, RuntimePlatform.Editor, RuntimePlatform.LinuxPlayer};
#endif
        foreach (var target in targets) {
            Application.platform = target;
            foreach (var name in new[]{"","art","art/icon","art/missing","/disk/image","file:///foo","jar:file:///foo",
                                      "http://example.invalid","https://example.invalid","ftp://example.invalid","HTTP://UPPER"}) {
                Console.WriteLine(JsonSerializer.Serialize(new object[]{
                    target.ToString(), Application.persistentDataPath, Application.streamingAssetsPath,
                    Application.dataPath, name, PathUtils.GetPersistentPath(name), PathUtils.GetWWWPath(name),
                    PathUtils.StreamingAssetsPath_OnDisk(name), PathUtils.SteamingAssetsPath(name),
                    PathUtils.WebPath(name), PathUtils.WebPath(name,true)}));
            }
        }
    }
}
