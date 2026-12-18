using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using System.Xml.Linq;

record Vector2(float x,float y);
record Vector2Int(int x,int y);
record Definition(int HorizontalCount,int VerticalCount,int PartWidth,int PartHeight);
record Sprite(int id);
enum SpriteDrawMode { Sliced }
class Renderer {
    public Vector2 size,localPosition;
    public Renderer transform => this;
    public Sprite sprite;
    public SpriteDrawMode drawMode;
}
namespace FSPlay.KiemVu.Loader {
    static class Loader {
        internal static Dictionary<int,Definition> Maps = new();
    }
}
static class KTDebug { public static void LogError(string text) {} }
partial class Probe {
    int MapCode,LastLeaderLayerID;
    Vector2 LeaderPosition;
    Renderer[] ListRenderers = Enumerable.Range(0,60).Select(_=>new Renderer()).ToArray();
    Dictionary<int,Sprite> ListMapSprites = new();
    Action<int,string> ReportProgress;
    Action LoadMapSpriteAsync(int id,int index,Action<int,Sprite> done) => () => {
        var sprite = new Sprite(id);
        ListMapSprites[id]=sprite;
        done(index,sprite);
    };
    void StartCoroutine(Action job) => job();
    int[] Slots() => ListRenderers.Select(r=>r.sprite?.id ?? -1).ToArray();

    static void Main() {
        foreach (var map in XElement.Load("maps.xml").Elements("Map")) {
            int Field(string key) => (int)map.Attribute(key);
            int id=Field("ID"),w=Field("Width"),h=Field("Height");
            var definition=new Definition(Field("HorizontalCount"),Field("VerticalCount"),Field("PartWidth"),Field("PartHeight"));
            FSPlay.KiemVu.Loader.Loader.Maps[id]=definition;
            foreach (var start in new Vector2[]{new(0,0),new(w-1,h-1),new(w/2f,h/2f),new(-1.75f,1.5f),new(w+2048,h+2048)}) {
                var progress=new List<int>();
                var p=new Probe{MapCode=id,LeaderPosition=start,ReportProgress=(n,_)=>progress.Add(n)};
                p.Initialize();
                var initial=p.Slots();
                var end=new Vector2(w*0.25f,h*0.75f);
                p.DoFollowLeaderLogic(end,null);
                Console.WriteLine(JsonSerializer.Serialize(new {id,definition,start,initial,progress,end,after=p.Slots()}));
            }
        }
    }
}
