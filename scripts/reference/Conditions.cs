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
    bool IsDeath=>false;
    int HP=>1;
    bool stopped;
    Body ComponentCharacter=new();
    Body ComponentMonster=>null;
    KE_NPC_DOING CurrentAction=>default;
    Job doingAction=>null;
    bool IsCurrentActionCompleted()=>true;
    void StopMove()=>stopped=true;
    void DoHurt(float duration) {}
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
class Job { public KE_NPC_DOING Action=>default; }
class RoleData { public int RoleID=>7; public string StallName=>""; }
static class Global {
    public static class Data {
        public static RoleData RoleData=new();
        public static Dictionary<int,RoleData> OtherRoles=new();
        public static object StallDataItem=>null;
        public static Probe Leader=>null;
    }
}
static class Time { public static float deltaTime; }
static class KTLeaderMovingManager {
    public static void StopMoveImmediately(bool active,bool send)=>throw new InvalidOperationException();
}
