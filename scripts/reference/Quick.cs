using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using FSPlay.KiemVu;
using FSPlay.KiemVu.Loader;

for (int i=1;i<=9;i++) Loader.Skills.Add(i,new SkillDataEx {ID=i,WeaponLimit=i<=6?10+i:14+i});
var control = new Bar();
for (int i=0; i<360; i++) {
    var category = new[]{-1,11,12,13,14,15,16,21,22,23,99,-2}[i%12];
    var role=Global.Data.RoleData=new RoleData {FactionID=i%5, SubID=i%3,
        MainQuickBarKeys=i%2==0 ? "-1|bad|9|6|2|11|-1|3|4|55" : "1|6|9|3|4|8|7|101|-1|102"};
    Loader.Items.Clear();
    if(category!=-1) {
        role.GoodsDataList.Add(new GoodsData {Using=3,GoodsID=700});
        if(category>0) Loader.Items[700]=new ItemData {Category=category};
    }
    var skill=new SkillDataEx { ID=i%14+1, WeaponLimit=i%14+10, Type=i%7, FactionID=i%4, SubID=i%2 };
    control.RefreshSkillIcon();
    Console.WriteLine(JsonSerializer.Serialize(new {
        category,role.FactionID,role.SubID,keys=role.MainQuickBarKeys,skill,
        slots=control.skills, allowed=KTGlobal.IsCanUseSkill(skill)
    }));
}
public class GoodsData { public int Using,GoodsID; }
public class ItemData { public int Category; }
public class RoleData {
    public List<GoodsData> GoodsDataList = new();
    public int FactionID, SubID;
    public string MainQuickBarKeys;
}
public class SkillDataEx {
    public int ID {get;set;}
    public int WeaponLimit {get;set;}
    public int Type {get;set;}
    public int FactionID {get;set;}
    public int SubID {get;set;}
}
public static class Global {
    public static class Data { public static RoleData RoleData; }
}
namespace FSPlay.KiemVu.Loader {
    public static class Loader {
        public static Dictionary<int,ItemData> Items=new();
        public static Dictionary<int,SkillDataEx> Skills=new();
    }
}
