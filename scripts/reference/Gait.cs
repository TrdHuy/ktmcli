using System;
using System.Collections.Generic;
using FSPlay.KiemVu;
using FSPlay.KiemVu.Loader;
using static FSPlay.KiemVu.Entities.Enum;
using System.Text.Json;
class Role {
    public int FactionID, SubID, OfficeRank;
    public int CurrentStamina;
    public int MaxStamina;
}
class Data { public Role RoleData = new(); public GSprite Leader = new(); }
static class Global { public static Data Data = new(); }
partial class Probe {
    static void Main() {
        CompareFactions();
        for (int speed = -1; speed <= 101; speed++) {
            float duration = KTGlobal.AttackSpeedToFrameDuration(speed) * 1000;
            Console.WriteLine(JsonSerializer.Serialize(new {
                speed, readyMs = (int)Math.Ceiling(duration),checks=Windows(speed),marks=speed==0?Effects():null
            }));
        }
        for (int speed=-5; speed<=35; speed++) {
            foreach (int value in new[]{0,1,4,5,6,59,60,100}) {
                var role = Global.Data.RoleData;
                role.CurrentStamina = value;
                role.MaxStamina = value == 0 ? 0 : value >= 59 ? 1000 : 100;
                Console.WriteLine(JsonSerializer.Serialize(new {
                    speed, value,pixels=KTGlobal.MoveSpeedToPixel(speed), limit=role.MaxStamina, walk=ShouldWalk(),
                    duration=KTGlobal.MoveSpeedToFrameDuration(speed)
                }));
            }
        }
    }
}

// Stand-ins for the two catalogs and the HTML color API. The probe compiles
// the original lookups and relationship table from the pinned client.
namespace FSPlay.KiemVu.Entities.Config {
    record FactionXML(string Name, Elemental Elemental) {
        public record Sub(bool IsPhysical);
        public Dictionary<int,Sub> Subs = new();
    }
    record OfficeTitleXML(int ID,int EffectID);
}
namespace FSPlay.KiemVu.Entities.Object {
    record ElementData(string Name);
}
namespace FSPlay.KiemVu.Loader {
    static partial class Loader {
        public static Entities.Config.OfficeTitleXML[] OfficeTitles = {new(1,334),new(2,336)};
        public static Dictionary<int, Entities.Config.FactionXML> Factions = new();
        public static Dictionary<Elemental, Entities.Object.ElementData> Elements = new();
    }
}
record Color(string Hex) {
    public static readonly Color white = new("#ffffff");
}
static class ColorUtility {
    public static bool TryParseHtmlString(string text, out Color color) {
        color = new(text);
        return true;
    }
}
partial class Probe {
    static void CompareFactions() {
        Loader.LoadAccrueSeries();
        for (int i=0; i<=5; ++i) {
            Loader.Factions[i+10] = new("School"+i, (Elemental)i);
            if (i>0) Loader.Elements[(Elemental)i] = new("Type"+i);
        }
        void Emit(int id) {
            var name = Reference.GetFactionName(id, out var tint);
            var element = Reference.GetFactionElement(id);
            var title = Reference.GetFactionElementString(id, out var color);
            var type = Reference.GetElementString(element, out var direct);
            if (title!=type || color!=direct) throw new Exception("Element lookups disagree");
            Console.WriteLine(JsonSerializer.Serialize(new {
                id, name, element, title, school=tint.Hex, series=color.Hex,
                missing=!Loader.Elements.ContainsKey(element)
            }));
        }
        for (int id=9; id<=15; ++id) {
            Emit(id);
            for (int other=9; other<=15; ++other) {
                Console.WriteLine(JsonSerializer.Serialize(new {
                    id, other, beats=Reference.g_IsConquer(id,other)
                }));
            }
        }
        Loader.Elements.Remove(Elemental.FIRE);
        Emit(14);
    }
}

enum EffectType { CastEffect }
class GSprite {
    public int AttackSpeed,CastSpeed;
    public Role RoleData = new();
    public GSprite ComponentCharacter => this;
    public List<int> Effects = new();
    public void RemoveBuff(int id) => Effects.Add(-id);
    public void AddBuff(int id,int span) {
        if (span!=-1) throw new InvalidOperationException();
        Effects.Add(id);
    }
    public void AddEffect(int id,EffectType type) => Effects.Add(id);
}
static class SkillManager { public static bool IsWaitingToUseSkill; }
namespace FSPlay.KiemVu {
    static partial class KTGlobal { public static long GetCurrentTimeMilis() => 10000; }
}

partial class Probe {
    static int[] Effects() {
        var actor=Global.Data.Leader;
        KTGlobal.RefreshOfficeRankEffect(null);
        foreach(var rank in new[]{1,2,99}) {
            actor.RoleData.OfficeRank=rank;
            KTGlobal.RefreshOfficeRankEffect(actor);
        }
        KTGlobal.PlayRoleLevelUpEffect();
        KTGlobal.PlayRoleAchievementUpEffect();
        return actor.Effects.ToArray();
    }

    static IEnumerable<bool> Windows(int speed) {
        Loader.Factions[10].Subs[1] = new(true);
        Loader.Factions[10].Subs[2] = new(false);
        var actor=Global.Data.Leader;
        actor.AttackSpeed=speed;
        actor.CastSpeed=100-speed;
        var role=Global.Data.RoleData;
        foreach (var route in new[]{-1,0,1,2}) {
            role.FactionID=route<0 ? -1 : 10;
            role.SubID=route;
            int edge=(int)Math.Ceiling(KTGlobal.AttackSpeedToFrameDuration(route==2 ? actor.CastSpeed : actor.AttackSpeed)*1000);
            foreach (var age in new[]{edge-1,edge})
            foreach (var quick in new[]{99,100})
            foreach (bool pending in new[]{false,true}) {
                KTGlobal.LastUseSkillTick=10000-age;
                KTGlobal.LastUseSkillNoAffectAtkSpeedTick=10000-quick;
                SkillManager.IsWaitingToUseSkill=pending;
                yield return KTGlobal.FinishedUseSkillAction;
            }
        }
    }
}
