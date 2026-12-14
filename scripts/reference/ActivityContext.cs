using System;
using System.Collections.Generic;
namespace GameServer.Logic {}
namespace FSPlay.GameEngine.Logic {
    public static class Global {
        public static class Data { public static class RoleData { public static int Level = 15; } }
        // BIT_ACCESSORS
    }
}
namespace FSPlay.KiemVu.Entities.Config {
    public class ItemData { public int Price=100; }
}
namespace FSPlay.KiemVu.Loader {
    public static class Loader {
        public static Dictionary<int,Entities.Config.ItemData> Items = new();
    }
}
namespace FSPlay.KiemVu {
    public static partial class KTGlobal {
        public static long GetCurrentTimeMilis() => 130000;
        public static Server.Data.GoodsData CreateItemPreview(Entities.Config.ItemData item) => new();
    }
}
namespace UnityEngine {
    public readonly record struct Vector2(float x,float y);
}
namespace FSPlay.GameEngine.Logic {}
namespace FSPlay.KiemVu {
    public static partial class KTGlobal {
        public static long GetServerTime() => 3000;
    }
}
