using System;
using FSPlay.KiemVu;
using System.IO;
using System.Text.Json;
using System.Linq;
using FSPlay.Drawing;
using FSPlay.GameEngine.Logic;
using FSPlay.GameEngine.Scene;
using FSPlay.GameEngine.Sprite;
using UnityEngine;

// Only data and vector operations referenced by the two original scene files.
var level = Global.CurrentMapData;
Buffer.BlockCopy(File.ReadAllBytes("land.bin"),0,level.Obstructions,0,1024*1024);
Buffer.BlockCopy(File.ReadAllBytes("zones.bin"),0,level.BlurPositions,0,1024*1024);
var scene = new GScene();
var rng = new Random(1031);
for (int i=0; i<220; ++i) {
    var source = i<90 ? new Vector2(7800+i%20,3400+i%19) :
        new Vector2(rng.Next(6000,9200),rng.Next(2600,4100));
    var dest = i<10 ? new Vector2(7801+i,3413) :
        new Vector2(rng.Next(6000,9200),rng.Next(2600,4100));
    if (i>=180) {
        // Controlled obstacle on a straight line within one region.
        source = new Vector2(7800,3400);
        int step = i-179;
        dest = new Vector2(7800+step*20,3400);
        level.BlurPositions[390+step,170]=level.BlurPositions[390,170];
        level.Obstructions[390+step,170]=0;
        level.Obstructions[390+step-1,170]=1;
    }
    var a = source;
    var b = dest;
    var actor = new GSprite { Coordinate = new Point((int)a.x,(int)a.y) };
    var valid = scene.CanMoveByWorldPos(actor.Coordinate);
    var route = scene.FindPath(actor,ref a,ref b);
    int[] XY(Vector2 p) => [(int)p.x,(int)p.y];
    Console.WriteLine(JsonSerializer.Serialize(new {
        start=XY(source),end=XY(dest),valid,origin=XY(a),target=XY(b),path=route?.Select(XY),
        connected=KTGlobal.HasPath(source,dest),linear=XY(KTGlobal.FindLinearNoObsPoint(source,dest))
    }));
}
namespace UnityEngine {
    public readonly record struct Vector2(float x,float y) {
        public static float Distance(Vector2 a, Vector2 b) {
            float dx=a.x-b.x, dy=a.y-b.y;
            return (float)Math.Sqrt(dx*dx+dy*dy);
        }
    }
}
namespace FSPlay.GameEngine.Logic {
    public class GMapData {
        public int GridSizeX=20, GridSizeY=20, GridSizeXNum=1024, GridSizeYNum=1024;
        public int OriginGridSizeXNum=744, OriginGridSizeYNum=334, MapWidth=14900, MapHeight=14900;
        public byte[,] Obstructions = new byte[1024,1024], BlurPositions = new byte[1024,1024];
    }
    public static class Global {public static GMapData CurrentMapData = new();}
}
namespace FSPlay.GameEngine.Network {}
namespace FSPlay.GameEngine.Sprite {public class GSprite {public Point Coordinate;}}
namespace FSPlay.GameEngine.Scene {
    public partial class GScene {public GMapData CurrentMapData => Global.CurrentMapData;}
}
