using System;
using System.Collections.Generic;
using FSPlay.KiemVu;
using FSPlay.KiemVu.Loader;
using static FSPlay.KiemVu.Entities.Enum;
using System.Text.Json;
class Role {
    public int CurrentStamina;
    public int MaxStamina;
}
class Data { public Role RoleData = new(); }
static class Global { public static Data Data = new(); }
partial class Probe {
    static void Main() {
        CompareFactions();
        for (int speed = -1; speed <= 101; speed++) {
            float duration = KTGlobal.AttackSpeedToFrameDuration(speed) * 1000;
            Console.WriteLine(JsonSerializer.Serialize(new {
                speed, readyMs = (int)Math.Ceiling(duration)
            }));
        }
        for (int speed=-5; speed<=35; speed++) {
            foreach (int value in new[]{0,1,4,5,6,59,60,100}) {
                var role = Global.Data.RoleData;
                role.CurrentStamina = value;
                role.MaxStamina = value == 0 ? 0 : value >= 59 ? 1000 : 100;
                Console.WriteLine(JsonSerializer.Serialize(new {
                    speed, value, limit=role.MaxStamina, walk=ShouldWalk(),
                    duration=KTGlobal.MoveSpeedToFrameDuration(speed)
                }));
            }
        }
    }
}

// Stand-ins for the two catalogs and the HTML color API. The probe compiles
// the original lookups and relationship table from the pinned client.
namespace FSPlay.KiemVu.Entities.Config {
    record FactionXML(string Name, Elemental Elemental);
}
namespace FSPlay.KiemVu.Entities.Object {
    record ElementData(string Name);
}
namespace FSPlay.KiemVu.Loader {
    static partial class Loader {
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
