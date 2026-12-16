using System;
using System.Text.Json;
using Direction16 = FSPlay.KiemVu.Entities.Enum.Direction16;

record struct Vector2(float x, float y) {
    public static Vector2 zero => new(0,0);
    public float length => (float)Math.Sqrt(x*x+y*y);
    public Vector2 normalized => length>1e-5f ? new(x/length,y/length) : zero;
    public static Vector2 operator +(Vector2 a, Vector2 b) => new(a.x+b.x,a.y+b.y);
    public static Vector2 operator *(Vector2 a, float scale) => new(a.x*scale,a.y*scale);
}
static class Mathf {
    public const float Rad2Deg = 180f/MathF.PI;
    public static float Atan2(float y,float x) => (float)Math.Atan2(y,x);
}

partial class Probe {
    static void Main() {
        for (int i=0; i<1440; i++) Emit(i*0.25f);
        foreach (float edge in new[]{123.71f,123.72f,123.73f,123.74f}) Emit(edge);
        // These two segments put one component just below a grid boundary.
        Approach(100,100,279,599);
        Approach(100,100,610,682);
        var random = new Random(579);
        for (int i=0; i<1024; i++) {
            int dx = random.Next(-1000,1001), dy = random.Next(-1000,1001);
            if (dx*dx+dy*dy<=2500) { i--; continue; }
            Approach(random.Next(1000,10000),random.Next(1000,10000),dx,dy);
        }
    }
    static void Approach(int x, int y, int dx, int dy) {
        var offset = new Vector2(dx,dy);
        var dir = GetDirectionByAngle360(GetAngle360WithXAxis(offset));
        var p = FindPointInVectorWithDistance(new(x,y),offset,offset.length-45);
        Console.WriteLine(JsonSerializer.Serialize(new { x,y,dx,dy,dir,a=(int)p.x,b=(int)p.y }));
    }
    static void Emit(float angle) {
        var v = Dir16ToDirVector(GetDirection16ByAngle360(angle));
        Console.WriteLine(JsonSerializer.Serialize(new {angle,v.x,v.y}));
    }
}
