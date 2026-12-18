using System;
using System.IO;
using System.Collections.Generic;
using System.Text.Json;
using System.Xml.Linq;
using System.Linq;
using FSPlay.KiemVu.Loader;
using FSPlay.KiemVu.Entities.Config;

Loader.LoadRoleAvarta(XElement.Load("roleavarta.xml"));
Loader.LoadFaction(XElement.Load("faction.xml"));
Loader.LoadEffects(XElement.Load("stateeffect.xml"));
Loader.LoadElement(XElement.Load("element.xml"));
Loader.LoadCharacterActionSetSound(File.ReadAllBytes("character.bin"));
Loader.LoadMonsterActionSetSound(File.ReadAllBytes("monster.bin"));
Loader.LoadBulletActionSetSound(File.ReadAllBytes("bullet.bin"));
Loader.LoadWeaponEnhanceEffectConfig(XElement.Load("glow.xml"));
Loader.LoadPlayerPray(XElement.Load("playerpray.xml"));
Loader.LoadSeashellCircle(XElement.Load("ktseashellcircle.xml"));
var cues=new {
    voice=Loader.CharacterActionSetSoundBundleDir, creature=Loader.MonsterActionSetSoundBundleDir,
    male=CharacterAnimationManager.Instance.MaleSounds, female=CharacterAnimationManager.Instance.FemaleSounds,
    actors=MonsterAnimationManager.Instance.Sounds, effects=BulletAnimationManager.Instance.Sounds
};
foreach(var record in new object[]{
    Loader.RoleAvartas,Loader.Factions,Loader.ListEffects,Loader.ElementXML,
    Loader.PlayerPrays.Values, Loader.SeashellCircleInfo,
    MonsterActionSetXML.Parse(XElement.Load("monsteractionset.xml")),
    XElement.Load("bulletconfig.xml").Elements("Bullet").Select(BulletConfig.Parse),
    BulletActionSetXML.Parse(XElement.Load("bulletactionset.xml")),
    cues,Loader.WeaponEnhanceConfigXMLs.ToDictionary(pair=>pair.Key,pair=>new {
        pair.Value.Category, EffectsBySeries=pair.Value.EffectsBySeries.ToDictionary(x=>(int)x.Key,x=>x.Value)
    })
}) Console.WriteLine(JsonSerializer.Serialize(record));

namespace FSPlay.KiemVu {
    // Only needed to compile the schedule type. Journal.cs exercises its clock.
    static class KTGlobal {
        public static long GetServerTime() => throw new NotSupportedException();
    }
}
namespace FSPlay.KiemVu.Entities.ActionSet {}
namespace FSPlay.KiemVu.Factory.Animation {}
namespace UnityEngine {public class Sprite {}}

namespace UnityEngine {
    [System.Text.Json.Serialization.JsonConverter(typeof(Shade))]
    public record struct Color(string Html);
    public class Shade : System.Text.Json.Serialization.JsonConverter<Color> {
        public override Color Read(ref Utf8JsonReader r, Type t, JsonSerializerOptions o) => throw new NotSupportedException();
        public override void Write(Utf8JsonWriter w,Color c,JsonSerializerOptions o) => w.WriteStringValue(c.Html);
    }
    public class ColorUtility {
        public static bool TryParseHtmlString(string value,out Color color) {
            if(!System.Text.RegularExpressions.Regex.IsMatch(value,"^#[a-fA-F0-9]{6}$")) throw new FormatException(value);
            color = new(value);
            return true;
        }
    }
}
namespace FSPlay.KiemVu.Loader {
    public static partial class Loader {
        public static string CharacterActionSetSoundBundleDir, MonsterActionSetSoundBundleDir;
    }
    public class CharacterAnimationManager {
        public static CharacterAnimationManager Instance = new();
        public class SoundByAction {
            public string ActionName {get;set;}
            public string SoundName {get;set;}
        }
        public Dictionary<string,SoundByAction> MaleSounds=new(), FemaleSounds=new();
    }
    public class MonsterAnimationManager {
        public static MonsterAnimationManager Instance=new();
        public class SoundByRes : Entities.ActionSet.Monster.MonsterActionSetSound {}
        public Dictionary<string,SoundByRes> Sounds=new();
    }
    public class BulletAnimationManager {
        public static BulletAnimationManager Instance=new();
        public class SoundInfo : Entities.ActionSet.Bullet.BulletActionSetSound {}
        public Dictionary<int,SoundInfo> Sounds=new();
    }
}
