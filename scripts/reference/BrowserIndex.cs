using System;
using System.IO;
using System.Text.Json;
using System.Reflection;
using FSPlay.KiemVu.Loader;

namespace UnityEngine {
    static class Application {
        public static string persistentDataPath => Directory.GetCurrentDirectory();
    }
    static class JsonUtility {
        public static T FromJson<T>(string json) =>
            JsonSerializer.Deserialize<T>(json, new JsonSerializerOptions { IncludeFields = true });
    }
}

static class BrowserIndex {
    static void Main() {
        Directory.CreateDirectory("Data");
        const string file = "Data/WebGLBundles.json";
        foreach (int size in new[] {-1,0,1,67108864,67108865,134217728,134217729}) {
            foreach (bool indexed in new[] {true,false}) {
                var entry = new {path="data/demo", bytes=size};
                File.WriteAllText(file, JsonSerializer.Serialize(new {
                    bundles=new[]{entry}, maps=new[]{indexed ? "region" : "other"}
                }));
                // Simulate a fresh player for every catalog, preserving lazy caching within one case.
                foreach (var field in typeof(BrowserBundleLoader).GetFields(BindingFlags.NonPublic|BindingFlags.Static))
                    field.SetValue(null,null);
                bool found = BrowserBundleLoader.HasMap("Region");
                File.Delete(file);
                bool bundle = BrowserBundleLoader.HasBundle("Demo");
                if (BrowserBundleLoader.HasBundle("Unknown")) throw new InvalidDataException();
                Console.WriteLine(JsonSerializer.Serialize(new {size,indexed,found,bundle}));
            }
        }
    }
}
