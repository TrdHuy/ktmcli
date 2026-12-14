using System;
using System.IO;
using System.Xml.Linq;
using System.Text.Json;
using FSPlay.KiemVu.Loader;
using FSPlay.KiemVu.Entities.Config;
using UnityEngine;

Loader.LoadItems(new AssetBundle());
foreach (var item in Loader.Items.Values)
    Console.WriteLine(JsonSerializer.Serialize(item));
Loader.LoadSignetExp(XElement.Load("extra0.xml"));
Loader.LoadEquipRefine(XElement.Load("extra1.xml"));
Loader.LoadItemValue(XElement.Load("extra2.xml"));
File.WriteAllText("upgrades.json",JsonSerializer.Serialize(new {
    levels = Loader.SignetExps, recipes = Loader.EquipRefineRecipes, values = Loader.ItemValues,
    modifiers = Loader.MagicAttribLevels, sets = Loader.SuiteActiveProps
}));
using var output = new StreamWriter("equipment.jsonl");
for (int a = -1; a <= 6; a++)
    for (int b = -1; b <= 6; b++)
        output.WriteLine(JsonSerializer.Serialize(new {
            a,b, feeds = Loader.g_IsAccrue(a,b), defeats = Loader.g_IsConquer(a,b),
            fedBy = Loader.g_InternalIsAccrueConquer(Loader.g_nAccruedSeries,a,b),
            defeatedBy = Loader.g_InternalIsAccrueConquer(Loader.g_nConqueredSeries,a,b)
        }));
output.WriteLine(JsonSerializer.Serialize(new {
    slots = Loader.g_anEquipPos, pairs = Loader.g_anEquipActive,
    label = Loader.Items[100].ToString()
}));

namespace UnityEngine { public class AssetBundle {} }
namespace FSPlay.KiemVu.Loader {
    static class ResourceLoader {
        public static XElement LoadXMLFromBundle(AssetBundle bundle,string path) => XElement.Load(path);
    }
}
