using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Xml.Linq;

record Point(int X,int Y);
class GMapData {
    public List<KeyValuePair<string,Point>> NpcList=new(),MonsterList=new(),GrowPointList=new(),Zone=new();
    public Dictionary<int,Point> NpcListByID,MonsterListByID,GrowPointListByID;
}
class Region {
    public string NPCList="npcs.xml",MonsterList="monsters.xml",GrowPointList,Zone="zones.xml";
}
class AssetBundle {
    public string folder;
}
static class ResourceLoader {
    public static XElement LoadXMLFromBundle(AssetBundle bundle,string name) =>
        XElement.Load(Path.Combine(bundle.folder,name));
}
namespace FSPlay.KiemVu.Loader {
    static class ResourceLoader {
        public static XElement LoadXMLFromBundle(AssetBundle bundle,string name) =>
            global::ResourceLoader.LoadXMLFromBundle(bundle,name);
    }
}
static partial class Loader {
    public static Dictionary<int,Region> Maps=new();
}
partial class Probe {
    GMapData CurrentMapData=new();
    int MapCode;
    static object[] Render(List<KeyValuePair<string,Point>> points) =>
        points.Select(p=>new object[]{p.Key,p.Value.X,p.Value.Y}).ToArray();
    static void Main() {
        Loader.LoadMonsters(XElement.Load("monster.xml"));
        Loader.LoadNPCs(XElement.Load("npc.xml"));
        foreach(var folder in Directory.GetDirectories("maps")) {
            int id=int.Parse(Path.GetFileName(folder));
            var bundle=new AssetBundle {folder=folder};
            var probe=new Probe{MapCode=id};
            Loader.Maps[id]=new Region {GrowPointList=File.Exists(Path.Combine(folder,"growpoints.xml"))?"growpoints.xml":""};
            probe.LoadMinimapNPCList(bundle);
            probe.LoadMinimapMonsterList(bundle);
            probe.LoadMinimapGrowPointList(bundle);
            probe.LoadMinimapZone(bundle);
            var data=probe.CurrentMapData;
            Console.WriteLine(JsonSerializer.Serialize(new {
                id,zone=Render(data.Zone),npc=Render(data.NpcList),monster=Render(data.MonsterList),gather=Render(data.GrowPointList)
            }));
        }
    }
}
