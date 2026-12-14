using System;
using System.Text.Json;
using Direction16 = FSPlay.KiemVu.Entities.Enum.Direction16;

record struct Vector2(float x, float y) {
    public static Vector2 zero => new(0,0);
}

partial class Probe {
    static void Main() {
        for (int i=0; i<1440; i++) Emit(i*0.25f);
        foreach (float edge in new[]{123.71f,123.72f,123.73f,123.74f}) Emit(edge);
    }
    static void Emit(float angle) {
        var v = Dir16ToDirVector(GetDirection16ByAngle360(angle));
        Console.WriteLine(JsonSerializer.Serialize(new {angle,v.x,v.y}));
    }
}
