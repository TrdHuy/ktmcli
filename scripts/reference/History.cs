using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using FSPlay.GameEngine.Data;
using FSPlay.GameEngine.Logic;
using FSPlay.GameEngine.Network;
using FSPlay.KiemVu.Loader;
using Server.Data;

// Supply data, not runtime state or files, to the pinned session and quest types.
Global.Data=new GData();
var state=Global.Data;
for (int n=0;n<96;n++) {
    GameInstance.Game=new TCPGame();
    UnityEngine.PlayerPrefs.Selected=n%4==0 ? 0 : n+1;
    var current=GameInstance.Game.CurrentSession;
    var fresh=new GData();
    var blank = fresh.Leader==null && !fresh.WaitingForMapChange && fresh.CurrentDownloadingMapName==""
        && fresh.CurrentDownloadingMapProgress==0 && fresh.Teammates.Count==0 && fresh.OtherRoles.Count==0
        && fresh.OtherRolesByName.Count==0 && fresh.Bots.Count==0 && fresh.SystemMonsters.Count==0
        && fresh.TargetNpcID==-1 && !fresh.LockJoyStickMove && !fresh.ShowUIMiniEventBroadboard
        && !fresh.ShowReserveEquip && fresh.PortableGoodsDataList==null && fresh.MailDataList==null
        && fresh.FriendDataList==null && fresh.AskToBeFriendList.Count==0 && fresh.ExchangeID==-1
        && fresh.ExchangeDataItem==null && fresh.StallDataItem==null && fresh.OtherStallDataItem==null;
    var empty=state.UserID=="" && !state.PlayGame && state.RoleData==null && current.RoleName=="";
    current.UserID="fixture";
    current.RoleName="Leader";
    current.roleData=new RoleData();
    current.PlayGame=true;
    Loader.Tasks.Clear();
    for(int i=1;i<=12;i++)
        Loader.Tasks[i]=new(i%3,i-3);
    for(int j=0;j<=n%5;j++) {
        int id=(n+5*j)%16+1;
        current.roleData.QuestInfo.Add(new(id%3,id));
    }
    state.BuildCompletedTasks();
    var history=current.roleData.QuestInfo.Select(x=>new[]{x.TaskClass,x.CurTaskIndex});
    var data=state.CompletedTasks.Values.SelectMany(x=>x).OrderBy(x=>x);
    var first=current.roleData.QuestInfo.GroupBy(x=>x.TaskClass).Select(group=>group.First().CurTaskIndex);
    Console.WriteLine(JsonSerializer.Serialize(new{empty,blank,history,data,first,selected=UnityEngine.PlayerPrefs.Selected,server=state.GameServerID}));
}

namespace Server.Data {
    public record QuestInfo(int TaskClass,int CurTaskIndex);
    public class RoleData { public List<QuestInfo> QuestInfo=new(); }
    public class RoleDataMini {}
    public class MonsterData {}
    public class GoodsData {}
    public class MailData {}
    public class FriendData {}
    public class ExchangeData {}
    public class StallData {}
    public class XuanFuServerData {}
}
namespace FSPlay.GameEngine.Network { public class TCPGame { public Session CurrentSession=new(); } }
namespace FSPlay.GameEngine.Logic { public static class Global { public static GData Data; } }
namespace FSPlay.GameEngine.Scene { public class GScene { public Sprite.GSprite GetLeader()=>null; } }
namespace FSPlay.GameEngine.Sprite { public class GSprite {} }
namespace FSPlay.Drawing {}
namespace FSPlay.GameFramework.Logic {}
namespace FSPlay.KiemVu.Entities.Config { public record TaskDataXML(int TaskClass,int PrevTask); }
namespace FSPlay.KiemVu.Loader { public static class Loader { public static Dictionary<int,Entities.Config.TaskDataXML> Tasks=new(); } }
namespace UnityEngine {
    public static class PlayerPrefs {
        public static int Selected;
        public static int GetInt(string name)=>name=="NewLastServerInfoID" ? Selected : throw new ArgumentException(name);
    }
}
