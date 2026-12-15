using System;
using System.Reflection;
using System.Text.Json;
using UnityEngine;
using UnityEngine.EventSystems;

// Canvas adapter for the production prefab at unit scale, origin at bottom left.
// The two upstream components supply all pointer and clamping logic.
namespace UnityEngine {
    public class SerializeField : Attribute {}
    public class MonoBehaviour {
        public T GetComponent<T>() where T:new() => new T();
        public T GetComponentInParent<T>() where T:new() => new T();
    }
    public class Canvas {
        public RenderMode renderMode;
        public Camera worldCamera;
        public float scaleFactor = 1;
    }
    public enum RenderMode { Overlay, ScreenSpaceCamera }
    public class Camera {}
    public static class Debug { public static void LogError(string msg) => throw new Exception(msg); }
    public static class Mathf { public static float Abs(float n) => MathF.Abs(n); }
    public class RectTransform {
        public Vector2 pivot, anchorMax, anchorMin, anchoredPosition, sizeDelta;
        public Vector2 position => anchoredPosition;
    }
    public static class RectTransformUtility {
        public static Vector2 WorldToScreenPoint(Camera c, Vector2 p) => p;
        public static bool ScreenPointToLocalPointInRectangle(RectTransform r, Vector2 p, Camera c, out Vector2 result) {
            result = p;
            return true;
        }
    }
    public record struct Vector2(float x, float y) {
        public static Vector2 zero => new(0,0);
        public static Vector2 up => new(0,1);
        public float magnitude => MathF.Sqrt(x*x + y*y);
        public Vector2 normalized => magnitude > 1e-5f ? this/magnitude : zero;
        public static float Angle(Vector2 a, Vector2 b) {
            float length = a.magnitude * b.magnitude;
            if (length < 1e-15f) return 0;
            return MathF.Acos(Math.Clamp((a.x*b.x+a.y*b.y)/length, -1f, 1f))*(180f/MathF.PI);
        }
        public static Vector2 operator +(Vector2 a, Vector2 b) => new(a.x+b.x,a.y+b.y);
        public static Vector2 operator -(Vector2 a, Vector2 b) => new(a.x-b.x,a.y-b.y);
        public static Vector2 operator *(Vector2 a, Vector2 b) => new(a.x*b.x,a.y*b.y);
        public static Vector2 operator *(Vector2 a, float b) => new(a.x*b,a.y*b);
        public static Vector2 operator /(Vector2 a, float b) => new(a.x/b,a.y/b);
        public static Vector2 operator /(Vector2 a, Vector2 b) => new(a.x/b.x,a.y/b.y);
    }
}
namespace UnityEngine.EventSystems {
    public interface IPointerDownHandler {}
    public interface IPointerUpHandler {}
    public interface IDragHandler {}
    public class PointerEventData { public Vector2 position; }
}

class Probe : FloatingJoystick {
    readonly RectTransform knob = new();
    int snaps;
    void Emit(string phase, Vector2 p) {
        var data = new PointerEventData { position = p };
        if (phase == "down") OnPointerDown(data);
        else if (phase == "drag") OnDrag(data);
        else OnPointerUp(data);
        var center = background.anchoredPosition;
        var offset = knob.anchoredPosition;
        Console.WriteLine(JsonSerializer.Serialize(new {
            phase, axis=(int)AxisOptions, snaps, zone=DeadZone, range=HandleRange, p.x, p.y, dx=Horizontal, dy=Vertical,
            cx=center.x, cy=center.y, kx=offset.x, ky=offset.y
        }));
    }
    void Run() {
        background = new() { anchoredPosition = new(300,300), sizeDelta = new(350,350) };
        typeof(Joystick).GetField("handle", BindingFlags.NonPublic|BindingFlags.Instance).SetValue(this, knob);
        Start();
        foreach (var start in new Vector2[]{new(38,48),new(295,258),new(598,499)}) {
            Emit("down",start);
            foreach (float r in new float[]{1,25,174,175,176,520,0})
                for (int j=0;j<8;j++)
                    Emit("drag",start+new Vector2(MathF.Cos(j*MathF.PI/4),MathF.Sin(j*MathF.PI/4))*r);
            Emit("up",start);
        }
        // Exercise the base component independently of the floating prefab defaults.
        foreach (AxisOptions mode in Enum.GetValues<AxisOptions>()) {
            AxisOptions = mode;
            for (snaps=0; snaps<4; snaps++) {
                const BindingFlags flags = BindingFlags.NonPublic|BindingFlags.Instance;
                typeof(Joystick).GetField("snapX",flags).SetValue(this,(snaps&1)!=0);
                typeof(Joystick).GetField("snapY",flags).SetValue(this,(snaps&2)!=0);
                HandleRange = -0.75f;
                DeadZone = -0.2f;
                var start = new Vector2(220,260);
                Emit("down",start);
                foreach (float radius in new float[]{35,36,175,350})
                    foreach (int degrees in new int[]{0,21,24,66,69,90,111,114,156,159,180,204,249,270,294,336}) {
                        var angle = degrees*MathF.PI/180;
                        var delta = new Vector2(MathF.Cos(angle),MathF.Sin(angle))*radius;
                        Emit("drag",start+new Vector2(MathF.Round(delta.x),MathF.Round(delta.y)));
                    }
                Emit("up",start);
            }
        }
    }
    static void Main() => new Probe().Run();
}
