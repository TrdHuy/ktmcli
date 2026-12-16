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
        public record Element(string Name);
        public static Dictionary<Entities.Enum.Elemental,Element> Elements = XElement.Load("element.xml").Elements("Element")
            .Select((row,i)=>(Code:new[]{1,2,5,3,4}[i],Name:row.Attribute("Name").Value))
            .ToDictionary(x=>(Entities.Enum.Elemental)x.Code,x=>new Element(x.Name));
    }
}
