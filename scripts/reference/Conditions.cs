using System;
using System.Collections.Generic;
using System.Text.Json;
using static FSPlay.KiemVu.Entities.Enum;

// Probe a live character with no stall and an idle action. Sprite state
// storage, expiry, tint selection and permission checks come from the pin.
partial class Probe {
    static void Main() {
        for (int first=0;first<26;first++) {
            for (int second=0;second<26;second++) {
                var body=new Probe();
                body.AddSeriesState((KE_STATE)first,0.5f);
                body.AddSeriesState((KE_STATE)second,0.25f);
                body.Emit(first,second,0);
                body.Emit(first,second,1);
                body.RemoveSeriesState((KE_STATE)first);
                body.AddSeriesState((KE_STATE)first,0.25f);
                body.Emit(first,second,2);
                body.Emit(first,second,3);
                body.Emit(first,second,4);
                body.AddSeriesState((KE_STATE)first,0.5f);
                body.AddSeriesState((KE_STATE)second,0.25f);
                body.Emit(first,second,5);
            }
        }
        foreach (string mode in new[] {"dead","hp0","stall","idle","attack","run","walk"}) {
            Global.Data.StallDataItem=mode=="stall" ? new object() : null;
            for (int key=0;key<26;key++) {
                var actor=new Probe { IsDeath=mode=="dead",HP=mode=="hp0" ? 0 : 1 };
                actor.AddSeriesState((KE_STATE)key,1f);
                actor.doingAction=mode switch {
                    "run"=>new Job(KE_NPC_DOING.do_run),
                    "walk"=>new Job(KE_NPC_DOING.do_walk),
                    "attack"=>new Job(KE_NPC_DOING.do_attack),
                    _=>null
                };
                Console.WriteLine(JsonSerializer.Serialize(new {
                    mode,key,ready=actor.IsReadyToMove,
                    timing=mode=="idle" && key==6 ? States() : null
                }));
            }
        }
    }

    static IEnumerable<object> States() {
        foreach (int key in new[]{2,6,21})
        foreach (int fps in new[]{10,30,60,90,120,144})
        foreach (float duration in new[]{0.1f,0.2f,0.5f,1f,2.5f}) {
            var body=new Probe();
            body.AddSeriesState((KE_STATE)key,duration);
            Time.deltaTime=1f/fps;
            int frame=0;
            while(body.seriesStates.Count>0 && frame<fps*4) {
                frame++;
                body.RefreshSeriesStateDisplay();
            }
            yield return new {key,fps,duration,frame,hurt=body.wound};
        }
    }

    void Emit(int a,int b,int step) {
        Time.deltaTime=step==0 || step==2 ? 0 : 0.125f;
        RefreshSeriesStateDisplay();
        Console.WriteLine(JsonSerializer.Serialize(new {
            a,b,step,move=CanMove,logic=CanDoLogic,steer=CanPositiveMove,
            ready=IsReadyToMove,tint=ComponentCharacter.value.hex,stopped
        }));
        stopped=false;
    }

    int RoleID=>7;
    bool IsDeath;
    int HP=1;
    bool stopped;
    Body ComponentCharacter=new();
    Body ComponentMonster=>null;
    KE_NPC_DOING CurrentAction=>default;
    Job doingAction;
    bool IsCurrentActionCompleted()=>doingAction==null;
    void StopMove()=>stopped=true;
    float wound;
    void DoHurt(float duration) {wound=duration;}
    void PauseCurrentAction() {}
    void ResumeCurrentAction() {}
}
record Color(string hex) { public static Color white=>new("ffffff"); }
static class ColorUtility {
    public static bool TryParseHtmlString(string text,out Color value) {
        value=new(text.TrimStart('#'));return true;
    }
}
class Body {
    public Color value;
    public void MixColor(Color color)=>value=color;
}
record Job(KE_NPC_DOING Action);
class RoleData { public int RoleID=>7; public string StallName=>""; }
static class Global {
    public static class Data {
        public static RoleData RoleData=new();
        public static Dictionary<int,RoleData> OtherRoles=new();
        public static object StallDataItem;
        public static Probe Leader=>null;
    }
}
static class Time { public static float deltaTime; }
static class KTLeaderMovingManager {
    public static void StopMoveImmediately(bool active,bool send)=>throw new InvalidOperationException();
}
