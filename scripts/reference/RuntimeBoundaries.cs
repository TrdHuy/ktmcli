using System;
using System.Collections;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text.Json;
using FSPlay.KiemVu.Loader;
using FSPlay.KiemVu.Utilities;
using UnityEngine;

// Stop exactly at the engine decoder. No archive or encryption logic is mocked.
namespace UnityEngine {
    public enum TouchPhase { Began, Moved }
    public enum RuntimePlatform { WindowsPlayer, WebGLPlayer, Android }
    public record struct Vector3(int x, int y) { public static Vector3 zero => default; }
    public record struct Touch(TouchPhase phase, Vector3 position);
    public static class Input {
        public static int touchCount;
        public static Touch current;
        public static Touch GetTouch(int index) => index==0 ? current : throw new InvalidOperationException();
        public static Vector3 mousePosition => new(42,18);
        public static bool GetMouseButtonDown(int index) => index==0;
    }
    public static class Application {
        public static bool isEditor;
        public static RuntimePlatform platform;
        public static string persistentDataPath => Environment.CurrentDirectory;
    }
    public static class Time { public static float realtimeSinceStartup => 3.25f; }
    public class MonoBehaviour {
        public int frames;
        public void StartCoroutine(IEnumerator task) {
            while (task.MoveNext()) if (task.Current==null) frames++;
        }
    }
    public class AssetBundle {
        public byte[] bytes;
        public AssetBundle assetBundle => this;
        public static AssetBundle LoadFromMemoryAsync(byte[] bytes) => new(){bytes=bytes};
        public static AssetBundle LoadFromFileAsync(string path) => LoadFromMemoryAsync(File.ReadAllBytes(path));
    }
}

partial class Reference {
    static void Main() {
        var pointer = new UnityClientPointer();
        foreach (var platform in Enum.GetValues<RuntimePlatform>()) {
            Application.platform = platform;
            Input.touchCount=0;
            if (pointer.TryReadPress(out _) != (platform!=RuntimePlatform.Android)) throw new InvalidDataException();
            Input.touchCount=2;
            Input.current=new(TouchPhase.Moved, new(12,24));
            if (pointer.TryReadPress(out _)) throw new InvalidDataException();
            Input.current=new(TouchPhase.Began, new(12,24));
            if (!pointer.TryReadPress(out var pos) || pos!=Input.current.position) throw new InvalidDataException();
        }
        if(new UnityClientClock().RealtimeSeconds!=3.25f) throw new InvalidDataException();
        KTResourceCrypto.SetKey(string.Concat(Enumerable.Repeat("0123456789abcdef",16)));
        foreach (int n in new[]{136,137,262144,262145,524424,524425}) {
            var plain=Enumerable.Range(0,n).Select(i=>(byte)(31*i)).ToArray();
            var path=Path.GetFullPath(n+".bin");
            File.WriteAllBytes(path,KTResourceCrypto.Encrypt(plain.ToArray()));
            var host=new MonoBehaviour();
            AssetBundle received=null;
            new UnityClientScheduler(host).Schedule(LoadCachedBundleForBrowser(path,true,
                data=>received=data, message=>throw new InvalidDataException(message)));
            if (!received.bytes.SequenceEqual(plain)) throw new InvalidDataException();
            Console.WriteLine(JsonSerializer.Serialize(new {n,host.frames,
                sha=Convert.ToHexString(SHA256.HashData(plain)).ToLowerInvariant()}));
        }
    }
}
