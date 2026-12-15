using System;
using System.Text.Json;
class Role {
    public int CurrentStamina;
    public int MaxStamina;
}
class Data { public Role RoleData = new(); }
static class Global { public static Data Data = new(); }
partial class Probe {
    static void Main() {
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
