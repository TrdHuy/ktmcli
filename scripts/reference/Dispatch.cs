using System;
using System.Collections.Generic;
using System.Text.Json;
using FSPlay.GameEngine.SilverLight;

var fired = new List<int>();
var clocks = new Dictionary<int, DispatcherTimer>();
void Enter() {
    DispatcherTimerDriver.ClearAll();
    clocks.Clear();
    foreach (var (command,ms) in new[]{(23,10000),(112,800),(613,2000)}) {
        var timer = new DispatcherTimer(command.ToString()) { Interval = TimeSpan.FromMilliseconds(ms) };
        timer.Tick = (_,_) => fired.Add(command);
        timer.Start();
        clocks.Add(command,timer);
    }
}
long now = 0;
var random = new Random(114);
for (int i=0;i<600;i++) {
    int step = i%100;
    if (step<10) now += new[]{0,799,1,0,1199,1,8000,0,75000,0}[step];
    else now += random.Next(0,4001);
    FSPlay.GameEngine.SilverLight.DateTime.Millis = now;
    if (step==0) Enter();
    if (step==30) clocks[112].Stop();
    if (step==40) clocks[112].Start();
    if (step==60) clocks[613].Dispose();
    if (step==90) DispatcherTimerDriver.ClearAll();
    fired.Clear();
    DispatcherTimerDriver.ExecuteTimers();
    Console.WriteLine(JsonSerializer.Serialize(new {now,step,fired}));
}

// Supply only the engine logger and wall clock. The pinned timer and driver run unmodified.
namespace UnityEngine {
    static class KTDebug {
        public static void Log(string text) => throw new Exception(text);
        public static void LogException(Exception error) => throw error;
    }
}
namespace FSPlay.GameEngine.SilverLight {
    static class DateTime {
        public static long Millis;
        public static System.DateTime Now => System.DateTime.UnixEpoch.AddMilliseconds(Millis);
    }
}
