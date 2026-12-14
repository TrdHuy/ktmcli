using System;
using System.Text.Json;
using System.Xml.Linq;
using FSPlay.KiemVu;
using FSPlay.KiemVu.Loader;

Loader.LoadTasks(XElement.Load("systemtasks.xml"));
foreach(var row in Loader.Tasks.Values) {
    foreach(int progress in new[]{-1,0,1,row.TargetNum-1,row.TargetNum,row.TargetNum+1}) {
        var task = new TaskData { DoingTaskID=row.ID, DoingTaskVal1=progress };
        Console.WriteLine(JsonSerializer.Serialize(new {id=row.ID,progress,ready=Probe.IsQuestCompleted(task)}));
    }
}
namespace FSPlay.KiemVu {
    class TaskData { public int DoingTaskID,DoingTaskVal1; }
}
