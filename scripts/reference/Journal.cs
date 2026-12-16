using System;
using System.Text.Json;
using System.Xml.Linq;
using FSPlay.KiemVu;
using FSPlay.KiemVu.Loader;

Loader.LoadTasks(XElement.Load("systemtasks.xml"));
Loader.LoadActivities(XElement.Load("activitylist.xml"));
Console.WriteLine(JsonSerializer.Serialize(Loader.Tasks));
Console.WriteLine(JsonSerializer.Serialize(Loader.Activities));
foreach (var entry in Loader.Activities.Values) {
    for (int minute = 0; minute < 1440; minute++) {
        KTGlobal.Now = new DateTime(2025,1,1).Ticks/10000 + minute*60000;
        Console.WriteLine(JsonSerializer.Serialize(new {id=entry.ID,now=KTGlobal.Now,
            state=entry.GetActivityState(), all=entry.GetActivityTimes(),
            next=entry.GetNearestActivityTimes()}));
    }
}
namespace FSPlay.KiemVu {
    static class KTGlobal {
        public static long Now;
        public static long GetServerTime() => Now;
    }
}
