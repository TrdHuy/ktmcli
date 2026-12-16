using FSPlay.KiemVu.Entities;
using FSPlay.KiemVu.Entities.Config;
using FSPlay.KiemVu.Loader;
using GameServer.KiemVu.Utilities;
using System;
using System.Linq;
using System.IO;
using FSPlay.KiemVu.Factory.AnimationManager;
using System.Xml.Linq;
using System.Text.Json;
using System.Collections.Generic;

static object Pack(PropertyDictionary p) => p.GetDictionary().ToDictionary(k=>k.Key,
    v=>new[]{((KMagicAttrib)v.Value).nValue, ((KMagicAttrib)v.Value).nType.Select(x=>(int)x).ToArray()});
static void Send(object row) => Console.WriteLine(JsonSerializer.Serialize(row));
Loader.LoadPropertyDictionary(XElement.Load("propertydictionary.xml"));
Loader.LoadSkillAttribute(XElement.Load("skillpropertieslua.xml"));
Loader.LoadSkillData(XElement.Load("skilldata.xml"));
Loader.LoadAutoSkill(XElement.Load("autoskill.xml"));
Loader.LoadEnchantSkill(XElement.Load("enchantskill.xml"));
Loader.LoadBulletActionSetXML(XElement.Load("bulletactionset.xml"));
Loader.LoadBulletConfig(XElement.Load("bulletconfig.xml"));
Loader.LoadBulletActionSetSound(File.ReadAllBytes("bullet.bin"));

var curves = Loader.SkillAttributeLists.ToDictionary(a=>a.Key, a=>
    a.Value.Symbols.ToDictionary(s=>s.Key, s=>
        s.Value.Values.ToDictionary(v=>v.Key, v=>
            v.Value.OrderBy(x=>x.Key).Select(x=>new object[]{x.Key,x.Value.Value}))));
var effects = XElement.Load("stateeffect.xml").Elements("StateEffect")
    .Select(StateEffectXML.Parse).ToDictionary(e=>e.ID,e=>e.Clone());
File.WriteAllText("loaded.json", JsonSerializer.Serialize(new {
    curves, effects, cast=Loader.SkillCastSoundBundleDir,
    clips=Loader.BulletConfigs, actions=Loader.BulletActionSetXML,
    sounds=BulletAnimationManager.Instance.Sounds
}));

foreach(var skill in Loader.Skills.Values) {
    var fields=typeof(SkillDataEx).GetProperties().Where(p=>p.Name!="Properties").ToDictionary(p=>p.Name,p=>p.GetValue(skill));
    Send(new {kind="skills", id=skill.ID, fields, levels=skill.Properties.ToDictionary(k=>k.Key,v=>Pack(v.Value))});
}
foreach(var skill in Loader.AutoSkills.Values) {
    Send(new {kind="auto",id=skill.ID,fields=skill});
}
foreach(var skill in Loader.EnchantSkills.Values) {
    Send(new {kind="enchant",id=skill.ID,name=skill.Name,
        related=skill.RelatedSkills.ToDictionary(k=>k.Key,v=>v.Value.Properties.ToDictionary(k=>k.Key,v=>Pack(v.Value)))});
}

// Compare before the user learns support skills.
using(var text = new StreamWriter("labels.jsonl")) {
    foreach(var skill in Loader.Skills.Values) {
        foreach(var level in new byte[]{1,5,10,(byte)Math.Clamp(skill.MaxSkillLevel,1,255)}.Distinct().Where(k=>skill.Properties.ContainsKey(k))) {
            try {
                var label = FSPlay.KiemVu.KTGlobal.AnalysisPropertyInfo(skill,skill.Properties[level],level);
                text.WriteLine(JsonSerializer.Serialize(new {id=skill.ID,level,label}));
            } catch(FormatException ex) when (skill.ID==1407) {
                text.WriteLine(JsonSerializer.Serialize(new {id=skill.ID,level,error=ex.GetType().Name}));
            }
        }
    }
    foreach(int id in Loader.Factions.Values.SelectMany(x=>x.Subs.Values).SelectMany(x=>x.SkillIDs).Distinct()) {
        if(!Loader.Skills.TryGetValue(id,out var card)) continue;
        foreach(var (faction,route,level,bonus) in new[]{
            (0,0,0,0), (card.FactionID,0,1,0), (card.FactionID,card.SubID,1,1),
            (card.FactionID,card.SubID,card.MaxSkillLevel,0)}) {
            FSPlay.KiemVu.Global.Data.RoleData.FactionID = faction;
            FSPlay.KiemVu.Global.Data.RoleData.SubID = route;
            FSPlay.KiemVu.KTGlobal.ShowSkillItemInfo(card,level,level+bonus);
            var view = FSPlay.KiemVu.PlayZone.GlobalPlayZone.UISuperToolTip.MainToolTip;
            text.WriteLine(JsonSerializer.Serialize(new {id,faction,route,level,bonus,view}));
        }
    }
    // Isolate one learned skill at a time. Repeated mixed enchantment stacks
    // have their own regression because the reference shares mutable entries.
    foreach(var source in Loader.Skills.Values) {
        if(!source.Properties.TryGetValue(1,out var props)) continue;
        var linked = new HashSet<int>();
        foreach(var (key,value) in props.GetDictionary()) {
            var values = ((KMagicAttrib)value).nValue;
            if(key==221 && Loader.EnchantSkills.TryGetValue(values[0],out var effect))
                linked.UnionWith(effect.RelatedSkills.Keys);
            if(key>=1793 && key<=1798) linked.Add(values[0]);
        }
        if(linked.Count==0) continue;
        foreach(var rank in new[]{1,Math.Clamp(source.MaxSkillLevel,1,255)}.Distinct()) {
            if(!source.Properties.ContainsKey((byte)rank)) continue;
            FSPlay.KiemVu.Global.Data.RoleData.SkillDataList = new(){new(){SkillID=source.ID,Level=(byte)rank}};
            foreach(int faction in new[]{source.FactionID,0}.Distinct())
            foreach(int route in new[]{source.SubID,0}.Distinct()) {
                FSPlay.KiemVu.Global.Data.RoleData.FactionID = faction;
                FSPlay.KiemVu.Global.Data.RoleData.SubID = route;
                foreach(int id in linked) {
                    if(!Loader.Skills.TryGetValue(id,out var skill)||!skill.Properties.TryGetValue(1,out var attributes)) continue;
                    string label = FSPlay.KiemVu.KTGlobal.AnalysisPropertyInfo(skill,attributes,1);
                    text.WriteLine(JsonSerializer.Serialize(new {id,level=1,label,source=source.ID,rank,faction,route}));
                }
            }
        }
    }
    // A learned skill renders both current and next levels per open.
    // Keep this last: the source mutates a shared enchantment property.
    FSPlay.KiemVu.Global.Data.RoleData.FactionID = 3;
    FSPlay.KiemVu.Global.Data.RoleData.SubID = 1;
    FSPlay.KiemVu.Global.Data.RoleData.SkillDataList = new[]{64,828,1203}.Select(id=>new Server.Data.SkillData{SkillID=id,Level=1}).ToList();
    var probeSkill = Loader.Skills[64];
    for(int opens=0;opens<3;opens++)
        foreach(byte tier in new byte[]{1,2}) {
            var label = FSPlay.KiemVu.KTGlobal.AnalysisPropertyInfo(probeSkill,probeSkill.Properties[tier],tier);
            text.WriteLine(JsonSerializer.Serialize(new {id=64,level=tier,opens,label}));
        }
}

namespace FSPlay.KiemVu.Factory.AnimationManager {
    public class BulletAnimationManager {
        public static BulletAnimationManager Instance = new();
        public class SoundInfo : Entities.ActionSet.Bullet.BulletActionSetSound {}
        public Dictionary<int,SoundInfo> Sounds = new();
    }
}
namespace Server.Data {
    public class BufferData { public string CustomProperty; public int BufferID; }
    public class SkillData { public int SkillID; public byte Level; }
}
namespace FSPlay.KiemVu {
    static class Global {
        public static class Data {
            internal static class RoleData {
                public static int FactionID, SubID;
                public static List<Server.Data.SkillData> SkillDataList = new();
            }
        }
    }
}
namespace FSPlay.KiemVu.Loader {
    public static partial class Loader {
        public static Dictionary<int,FactionXML> Factions = XElement.Load("faction.xml").Elements("Faction")
            .Select(FactionXML.Parse).ToDictionary(x=>x.ID);
        public static Dictionary<Entities.Enum.Elemental,Entities.Object.ElementData> Elements = XElement.Load("element.xml").Elements("Element")
            .Select((row,i)=>(Code:new[]{1,2,5,3,4}[i],Name:row.Attribute("Name").Value))
            .ToDictionary(x=>(Entities.Enum.Elemental)x.Code,x=>new Entities.Object.ElementData(x.Name));
    }
}
namespace FSPlay.KiemVu.Entities.Object {
    public record ElementData(string Name);
}
namespace FSPlay.KiemVu {
    public record Color(string Hex) {
        public static Color white = new("#ffffff");
    }
    static class ColorUtility {
        public static string ToHtmlStringRGB(Color color) => color.Hex.TrimStart('#');
        public static bool TryParseHtmlString(string value,out Color color) {
            color = new(value);
            return true;
        }
    }
    class UISuperToolTip_Component {
        public string Title {get;set;}
        public string ShortDesc {get;set;}
        public string Content {get;set;}
        public string IconSpriteName {get;set;}
        public string IconBundleDir,IconAtlasName,AuthorName,PriceText;
        public bool ShowItemBoxBackground,ShowFunctionButtons,ShowBottomDesc;
        public int TotalStar;
    }
    class PlayZone {
        public static PlayZone GlobalPlayZone = new();
        public class Tip {
            public bool ShowSubToolTip;
            public void Build() {}
            public UISuperToolTip_Component MainToolTip = new();
        }
        public Tip UISuperToolTip;
        public void OpenUISuperToolTip() => UISuperToolTip = new();
    }
}
