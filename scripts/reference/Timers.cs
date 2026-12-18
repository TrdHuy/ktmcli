using System;
using System.Collections;
using System.Text.Json;
using FSPlay.KiemVu.Utilities.Threading;
using UnityEngine;

static class Probe {
    static IEnumerator Hold() {
        yield return null;
        yield return false;
    }

    static IEnumerator Result(bool fail) {
        yield return 1; // Not a bool.
        if (fail) throw new InvalidOperationException("failed");
        yield return true;
        throw new Exception("must stop after yielding T");
    }

    static void Main() {
        foreach (int fps in new[]{30,60,90,120})
        foreach (float origin in new[]{0f,2048f})
        foreach (float wait in new[]{-1f,0f,.1f,.5f,1f,5f})
        foreach (int release in new[]{1,fps/2,6*fps})
        foreach (string key in new[]{"","owner"}) {
            var host=new KTTimerManager();
            float delta=1f/fps;
            Time.time=origin;
            Time.deltaTime=delta;
            var first=host.StartCoroutine<bool>(Hold(),key);
            var second=host.StartCoroutine<bool>(Result(false),key,wait);
            int frame=0;
            while (second.coroutine.Active && frame<7*fps) {
                frame++;
                Time.time=(float)(origin+(double)frame*delta);
                if (release==frame) first.coroutine.Tick();
                second.coroutine.Tick();
            }
            bool failed=false,value=false;
            try { value=second.Value; }
            catch (Exception) { failed=true; }
            int errors=0;
            var broken=host.StartCoroutine<bool>(Result(true),()=>errors++);
            broken.coroutine.Tick();
            try { _=broken.Value; throw new Exception("missing failure"); }
            catch (InvalidOperationException) {}

            int calls=0;
            host.SetTimeout(wait,()=>calls++);
            var alarm=host.Last;
            var delay=((WaitForSeconds)alarm.Body.Current).Delay;
            if (calls!=0) throw new Exception("early timeout");
            alarm.Tick();
            alarm.Tick();
            host.SetTimeout(wait,null);
            host.Last.Tick();
            Console.WriteLine(JsonSerializer.Serialize(new {fps,origin,wait,release,key,frame,failed,value,errors,delay,calls}));
        }
    }
}

// Only advance enumerators when the probe supplies a frame. WaitForSeconds
// exposes its argument, not a simulated Unity scheduler.
namespace UnityEngine {
    public static class Time { public static float time, deltaTime; }
    public record WaitForSeconds(float Delay);
    public class Coroutine {
        public IEnumerator Body;
        public bool Active=true;
        public void Tick() { if (Active) Active=Body.MoveNext(); }
    }
    public class MonoBehaviour {
        public Coroutine Last;
        public Coroutine StartCoroutine(IEnumerator body) {
            Last=new Coroutine {Body=body};
            Last.Tick();
            return Last;
        }
    }
}

static class KTDebug {
    public static void LogError(string text) {}
    public static void LogException(Exception ex) {}
}
