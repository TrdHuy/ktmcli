using System;
using System.Globalization;
using System.Text.Json;
using System.Text.Json.Serialization;
using UnityEngine;
using static FSPlay.KiemVu.KTMath;
using static FSPlay.KiemVu.Entities.Enum;

// Recreate only the vector arithmetic supplied by the engine. Compile the
// input project's entire geometry file without editing its implementation.
namespace UnityEngine {
    public record struct Vector2(float x,float y) {
        public static Vector2 zero=>new(0,0);
        public static Vector2 up=>new(0,1);
        public static Vector2 right=>new(1,0);
        public static Vector2 operator +(Vector2 a,Vector2 b)=>new(a.x+b.x,a.y+b.y);
        public static Vector2 operator -(Vector2 a,Vector2 b)=>new(a.x-b.x,a.y-b.y);
        public static Vector2 operator *(Vector2 p,float x)=>new(p.x*x,p.y*x);
        public static float Distance(Vector2 a,Vector2 b)=>(a-b).Length();
        float Square()=>x*x+y*y;
        float Length()=>Mathf.Sqrt(Square());
        [JsonIgnore] public Vector2 normalized=>Length()>1e-5f?new(x/Length(),y/Length()):zero;
        public static float Angle(Vector2 a,Vector2 b) {
            var m=Mathf.Sqrt(a.Square()*b.Square());
            return m<1e-15f?0:(float)Math.Acos(Math.Clamp((a.x*b.x+a.y*b.y)/m,-1,1))*Mathf.Rad2Deg;
        }
    }
    public record struct Vector3(float z) {
        public static Vector3 Cross(Vector2 a,Vector2 b)=>new(a.x*b.y-b.x*a.y);
    }
    public static class Mathf {
        public const float Deg2Rad=MathF.PI/180f,Rad2Deg=180f/MathF.PI;
        public static float Atan2(float y,float x)=>(float)Math.Atan2(y,x);
        public static float Sin(float x)=>(float)Math.Sin(x);
        public static float Cos(float x)=>(float)Math.Cos(x);
        public static float Abs(float x)=>Math.Abs(x);
        public static float Sign(float x)=>x>=0?1:-1;
        public static float Min(float x,float y)=>Math.Min(x,y);
        public static float Max(float x,float y)=>Math.Max(x,y);
        public static float Sqrt(float x)=>(float)Math.Sqrt(x);
    }
}
class Probe {
    static void Emit(object row)=>Console.WriteLine(JsonSerializer.Serialize(row,new JsonSerializerOptions {NumberHandling=JsonNumberHandling.AllowNamedFloatingPointLiterals}));
    static void Main() {
        CultureInfo.CurrentCulture=CultureInfo.InvariantCulture;
        for (int from=-1;from<=8;from++) for(int to=-1;to<=8;to++)
            Emit(new {from,to,turns=GetDiffDirections((Direction)from,(Direction)to)});
        for (int i=-4;i<72;i++) {
            float degree=i<68 ? i*5.625f : new[]{123.71f,123.72f,123.73f,123.74f}[i-68];
            int dir=i%18-1;
            var ray=new Vector2(Mathf.Cos(degree*Mathf.Deg2Rad),Mathf.Sin(degree*Mathf.Deg2Rad));
            Emit(new {degree,dir,ray,facing=GetDirectionByAngle360(GetAngle360WithXAxis(ray)),octant=GetDirectionByAngle360(degree),sector=GetDirection16ByAngle360(degree),
                eight=DirectionToDirVector((Direction)dir),sixteen=Dir16ToDirVector((Direction16)dir),
                moved=MoveTowardByDirection(new(7,-9),(Direction)dir,173)});
        }
        var rng=new Random(492);
        for(int i=0;i<128;i++) {
            Vector2 a=new(rng.Next(-40,41),rng.Next(-40,41));
            Vector2 b=a+new Vector2(i%6==0?0:rng.Next(2,52),i%6==1?0:rng.Next(1,56));
            Vector2 d=b-a;
            Vector2 p=i%9==0?a:new(rng.Next(-84,85),rng.Next(-84,85));
            Vector2 c=new(b.x+7,b.y+2);
            int n=1+i%9;
            int radius=i%8==0?0:i%32;
            int top=125;
            var line=GetLineFromDirectionalVector(a,d);
            var normal=GetLineFromNormalVector(a,d);
            var q=new Point2D((int)a.x,(int)a.y);
            var r=Point2D.FromVector2(b);
            var v=new Vector2Short((short)q.X,(short)q.Y);
            var minimum=GetParabolFromVertexAndPoint(new(a.x+8,30),a);
            Emit(new {i,a,b,c,p,n,radius,top,
                point=q.ToString(),size=new Size(q.X,q.Y).ToString(),shortPoint=v.ToVector2(),
                sum=(q+r).ToVector2(),diff=(q-r).ToVector2(),scaled=(q*5).ToVector2(),split=(q/3).ToVector2(),
                matches=q.Equals(r),same=q==r,distinct=q!=r,hashStable=q.GetHashCode()==new Point2D(q.X,q.Y).GetHashCode(),
                line,normal,formula=line.ToString(),minimum,polynomial=minimum.ToString(),
                middle=GetParabolFromTwoPointsAndVertexY(a,b,top,true),
                outside=GetParabolFromTwoPointsAndVertexY(a,b,top,false),
                flight=GetPointsBetweenTwoPointsOnParabol(top,a,b,n),
                angle=GetAngleBetweenVector(a,p),polar=GetAngle360WithXAxis(p),
                around=GetAngle360BetweenVectors(a,p),relative=GetAngle360BetweenVectors(a,p,b),
                sides=FindPointInLineWithDistance(a,line,radius),
                along=FindPointInVectorWithDistance(a,d,radius),between=FindPointBetweenTwoPoints(a,b,radius),
                rotated=RotateVector(d,radius),inside=IsPointInsideCircle(p,a,radius),
                half=IsPointInsideSemiCircle(p,a,d,radius),tri=IsPointInsideTriagle(p,a,b,c),
                rect=IsPointInsideRectangle(p,a,b,c,a+c-b),
                side=GetSideOfPointInParagraph(p,a,b),on=IsPointInLine(p,line),segment=IsPointInParagraph(p,a,b),
                projection=GetPerpendicularProjectionOfPointInLine(p,line),distance=GetDistanceOfPointToLine(p,line),
                arc=GetArcPointsFromVector(a,d,radius,109,n),
                circle=GetCirclePoints(a,radius,n),directed=GetCirclePoints(a,d,radius,n),
                strip=GetPointsInParagraphWithDistance(line,a,radius,n),
                triangle=GetPointsInEdgesOfIsoTriangleFromVectorWithLength(a,b,radius,n),
                pattern=DrawCirclesAroundPositionByRectangle(a,n,1+i%6,radius)});
        }
    }
}
