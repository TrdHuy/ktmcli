using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;

// The upstream parser populates both an ordered list and four selection controls.
partial class Probe {
    class Slot { public RoleSelectorData RoleData; }
    readonly Slot UIToggle_RoleInfo1 = new(), UIToggle_RoleInfo2 = new(),
        UIToggle_RoleInfo3 = new(), UIToggle_RoleInfo4 = new();
    readonly List<RoleSelectorData> ListRole = new();
    private int selection = -1;
    void SelectRole(int id) { selection = id; }
    void ClearRoleList() => ListRole.Clear();

    static void Main() {
        for (int count=1;count<=4;count++)
            for (int style=0;style<8;style++) {
                var model = new Probe();
                string data = string.Join("|",Enumerable.Range(1,count).Select(i =>
                    $"{9000+i}${i%2}${style}$Nhân vật {i}${i*20}${(style%2)*637900001112223334L}$"+
                    (style%3==0?"1_2_3_4_5":style%3==1?"":"1_2")));
                if (style>=4) data += "|bad|";
                model.AddRoleList(data);
                var rows = model.ListRole.Select(p=>new {
                    id=p.ID,sex=p.Sex,faction=p.FactionID,name=p.Name,level=p.Level,
                    deletion=p.DeleteTimeTick.ToString(),
                    gear=new[]{p.ArmorID,p.HelmID,p.WeaponID,p.WeaponEnhanceLevel,p.MantleID}
                });
                Console.WriteLine(JsonSerializer.Serialize(new {data,rows,model.selection}));
            }
    }
}
