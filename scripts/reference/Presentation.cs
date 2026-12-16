using System;
using System.Collections;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using System.Text.Json;
using Trace = LoadPerformance;
using Capture = UnityEngine.Debug;

// Exercise the pinned trace logic with an explicit opt-in and a manual frame boundary.
typeof(Trace).GetProperty("Enabled", BindingFlags.NonPublic|BindingFlags.Static).SetValue(null,true);
foreach (var phase in new[]{"enter","portal","other"})
foreach (int code in new[]{-1,2})
foreach (uint attempt in new uint[]{0,7})
foreach (var interrupted in new[]{false,true})
{
    Capture.Rows.Clear();
    var owner=new UnityEngine.MonoBehaviour();
    if (phase=="enter") {
        Trace.EnsureEnterGame();
        Trace.EnsureEnterGame();
    } else if (phase=="portal") {
        Trace.Portal(28,9,7);
        Trace.Mark("portal_request","from=6 teleport=9 attempt=7");
        Trace.Send("map_change");
        Trace.PortalResponse(28,9,attempt,code);
    } else {
        Trace.Begin("login");
    }
    if (phase!="portal" || code==-1) {
        Trace.MapLoading(28);
        Trace.Mark("presentation_begin");
        Trace.BlockedBy("initial_window");
        Trace.BlockedBy("initial_window");
        Trace.BlockedBy("leader_sprite");
        Trace.Revealed(owner);
        if (interrupted) Trace.Begin("enter_game");
        owner.Frame.MoveNext();
        if (Trace.WaitingForMove) Trace.Moved();
        Trace.Finish("done");
    }
    Console.WriteLine(JsonSerializer.Serialize(new {phase,code,attempt,interrupted,events=Capture.Rows}));
}
namespace UnityEngine {
    static class Application { public static string absoluteURL=>""; }
    class WaitForEndOfFrame {}
    class MonoBehaviour {
        public IEnumerator Frame;
        public void StartCoroutine(IEnumerator frame) { Frame=frame; frame.MoveNext(); }
    }
    static class Debug {
        public static List<string> Rows = new();
        public static void Log(string line) {
            Rows.Add(string.Join(" ",line.Split(' ').Where(field=>new[]{"flow=","stage=","reason=","result=","from=","teleport=","to=","attempt=","code="}.Any(field.StartsWith))));
        }
    }
}
