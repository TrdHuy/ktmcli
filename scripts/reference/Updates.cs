using System;
using System.Collections.Generic;
using System.Text.Json;

// Minimal state accessed by the unmodified receive methods. UI calls are observed
// independently from the final values so overwriting a notification fails too.
class LifeSkillPram { public int LifeSkillLevel, LifeSkillExp; }
class RoleData {
    public int RoleID=7, RolePic, GatherPoint=8, MakePoint=4;
    public Dictionary<int, LifeSkillPram> LifeSkills = new() { [5]=new() };
}
class State {
    public RoleData RoleData = new();
    public Dictionary<int,RoleData> OtherRoles = new() { [9]=new(){RoleID=9} };
}
static class Global { public static State Data = new(); }
class UIRoleAvartaManager {
    public static UIRoleAvartaManager Instance = new();
    public void UpdateAvarta(int id,int pic) {}
}
enum BottomTextDecorationType { Gather, Make }
static class KTGlobal {
    public static List<string> Messages = new();
    public static void ShowTextForExpMoneyOrGatherMakePoint(BottomTextDecorationType key,string message) {
        Messages.Add(message);
    }
}
class PlayZone {
    public static PlayZone GlobalPlayZone = new();
    public dynamic UIRoleInfo => null;
    public dynamic UICrafting => null;
}
partial class Probe {
    static void Main() {
        var player=Global.Data.RoleData;
        foreach (int cmd in new[]{50055,50056,50057})
            foreach (string body in new[]{"","1","7:4","9:2","5:12:99","5:1:-1","5:1:1","5:1:1","5:77",
                "5:bad:5"," 7 : 55 : 44 ","99:87:78","5:0:0","7:2147483648:1","5:-2147483649:1","5:700:800:900"}) {
                KTGlobal.Messages.Clear();
                var fields = body.Split(':');
                switch(cmd) {
                    case 50055: ReceiveRoleAvartaChanged(fields); break;
                    case 50056: ReceiveUpdateGatherMakePoint(fields); break;
                    case 50057: ReceiveUpdateLifeSkillLevel(fields); break;
                }
                var skill=player.LifeSkills[5];
                Console.WriteLine(JsonSerializer.Serialize(new {
                    cmd,body,pic=player.RolePic, other=Global.Data.OtherRoles[9].RolePic,
                    gather=player.GatherPoint,make=player.MakePoint,
                    level=skill.LifeSkillLevel,exp=skill.LifeSkillExp,messages=KTGlobal.Messages
                }));
            }
    }
}
