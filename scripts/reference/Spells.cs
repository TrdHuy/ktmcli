using FSPlay.KiemVu.Entities;
using FSPlay.KiemVu.Entities.Config;
using FSPlay.KiemVu.Loader;
using GameServer.KiemVu.Utilities;
using System;
using System.Linq;
using System.Xml.Linq;
using System.Text.Json;
using System.Collections.Generic;

static object Pack(PropertyDictionary p) => p.GetDictionary().ToDictionary(k=>k.Key,
    v=>new[]{((KMagicAttrib)v.Value).nValue, ((KMagicAttrib)v.Value).nType.Select(x=>(int)x).ToArray()});
static void Send(object row) => Console.WriteLine(JsonSerializer.Serialize(row));
PropertyDefine.Parse(XElement.Load("propertydictionary.xml"));
foreach(var node in XElement.Load("skillpropertieslua.xml").Elements("Skill")) {
    var data=SkillConfigAttribute.Parse(node);
    Loader.SkillAttributeLists[data.PropertyName]=data;
}
foreach(var node in XElement.Load("skilldata.xml").Elements("Skill")) {
    var skill=SkillDataEx.Parse(node);
    var fields=typeof(SkillDataEx).GetProperties().Where(p=>p.Name!="Properties").ToDictionary(p=>p.Name,p=>p.GetValue(skill));
    Send(new {kind="skills", id=skill.ID, fields, levels=skill.Properties.ToDictionary(k=>k.Key,v=>Pack(v.Value))});
}
foreach(var node in XElement.Load("autoskill.xml").Elements("AutoSkill")) {
    var skill=AutoSkill.Parse(node);
    Send(new {kind="auto",id=skill.ID,fields=skill});
}
foreach(var node in XElement.Load("enchantskill.xml").Elements("Skill")) {
    var skill=EnchantSkill.Parse(node);
    Send(new {kind="enchant",id=skill.ID,name=skill.Name,
        related=skill.RelatedSkills.ToDictionary(k=>k.Key,v=>v.Value.Properties.ToDictionary(k=>k.Key,v=>Pack(v.Value)))});
}
namespace FSPlay.KiemVu.Loader {
    static class Loader {
        public static Dictionary<string,SkillConfigAttribute> SkillAttributeLists = new();
    }
}
