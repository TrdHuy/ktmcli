using System;
using System.IO;
using System.Collections.Generic;
using System.Xml.Linq;
using System.Text.Json;
using FSPlay.KiemVu.Entities.Config;

var asset = new AssetBundle();
foreach(string file in File.ReadAllLines("files.txt"))
    Probe.Load(asset,file);
foreach(var item in Probe.Items.Values)
    Console.WriteLine(JsonSerializer.Serialize(item));

class AssetBundle {}
namespace FSPlay.KiemVu.Loader {
    static class ResourceLoader {
        public static XElement LoadXMLFromBundle(AssetBundle bundle,string path) => XElement.Load(path);
    }
}
static partial class Probe {
    public static Dictionary<int,ItemData> Items = new();
    public static void Load(AssetBundle bundle,string file) => LoadItemFromPath(bundle,file);
}
