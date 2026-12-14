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

var levels = new Dictionary<short,SingNetExp>();
var recipes = new List<EquipRefineXML>();
foreach (var node in XElement.Load("extra0.xml").Elements("SingNetExp")) {
    var entry = SingNetExp.Parse(node);
    levels[entry.Level] = entry;
}
foreach (var node in XElement.Load("extra1.xml").Elements("Refine"))
    recipes.Add(EquipRefineXML.Parse(node));
var values = ItemValueCaculation.Parse(XElement.Load("extra2.xml"));
File.WriteAllText("upgrades.json",JsonSerializer.Serialize(new { levels, recipes, values }));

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
