using System;
using System.Globalization;
using System.Text.Json;
using FSPlay.KiemVu;
using static FSPlay.KiemVu.Entities.Enum;
using UnityEngine;

class Probe {
    static void Emit(object row)=>Console.WriteLine(JsonSerializer.Serialize(row));
    static void Main() {
        CultureInfo.CurrentCulture=CultureInfo.InvariantCulture;
        for (int d=-4;d<24;d++)
            Emit(new {d,eight=(int)KTGlobal.Dir16ToDir8((Direction16)d),sixteen=(int)KTGlobal.Dir8ToDir16((Direction)d)});
        var rng=new Random(904);
        var epoch=TimeZone.CurrentTimeZone.ToLocalTime(new DateTime(1970,1,1));
        for (int i=0;i<64;i++) {
            int[] edges={-86401,-59,0,1,59,60,3599,3600,86399,86400,86403,90000,90061,176400};
            float time=i<edges.Length?edges[i]:rng.Next(-200000,9000000);
            var local=epoch.AddSeconds(time).AddTicks(i%2==0?9999999:-1);
            Emit(new {time,days=KTGlobal.DisplayDateOnly(time),full=KTGlobal.DisplayFullDateAndTime(time),
                brief=KTGlobal.DisplayFullDateAndTime(time,false),shortClock=KTGlobal.DisplayTimeHourMinuteSecondOnly(time,false),
                ticks=local.Ticks.ToString(),offset=(epoch.Ticks-DateTime.UnixEpoch.Ticks)/TimeSpan.TicksPerMinute,
                stamp=KTGlobal.ConvertDateTimeInt(local)});
        }
        for (int i=0;i<256;i++) {
            var v=new Vector2(rng.Next(-500,45000)*0.5f,rng.Next(-260,60000)*0.5f);
            Emit(new {v,grid=KTGlobal.WorldPositionToGridPosition(v),tile=KTGlobal.GridPositionToWorldPosition(v),
                nav=KTGlobal.WorldPositionToWorldNavigationMapPosition(v),world=KTGlobal.WorldNavigationMapPositionToWorldPosition(v)});
        }
        for (int i=0;i<65;i++) {
            int n=i-32;
            float value=n*31.01f;
            Emit(new {n,value,grouped=KTGlobal.GetDisplayNumber((float?)value),
                integer=n.AttributeToString(),small=((short)n).AttributeToString(),octet=((byte)n).AttributeToString(),
                large=((long)n*123456789).AttributeToString(),fraction=value.AttributeToString(),
                precise=(n*0.125).AttributeToString()});
        }
        for(int i=0;i<256;i++) {
            float numeric=(float)((rng.NextDouble()-0.5)*Math.Pow(10,i%10));
            Emit(new {numeric,grouped=KTGlobal.GetDisplayNumber((float?)numeric)});
        }
        Emit(new {empty=KTGlobal.GetDisplayNumber((float?)null)});
    }
}
namespace UnityEngine {
    public record struct Vector2(float x,float y) {
        public static Vector2 operator *(Vector2 a,Vector2 b)=>new(a.x*b.x,a.y*b.y);
        public static Vector2 operator /(Vector2 a,Vector2 b)=>new(a.x/b.x,a.y/b.y);
    }
}
namespace FSPlay.GameEngine.Logic {
    static class Global {
        public static class CurrentMapData {
            public const int GridSizeX=20,GridSizeY=20;
            public static Vector2 RealMapSize=>new(10500,9212);
        }
        public static class CurrentMap {
            public static class LocalMapSprite {
                public static class rect { public static Vector2 size=>new(789,961); }
            }
        }
    }
}
namespace HSGameEngine.GameEngine.Network.Tools {
    static class TimeManager {public static long GetTimeStamp()=>throw new NotSupportedException();}
}
