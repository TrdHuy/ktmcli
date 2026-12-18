using System;
using System.Linq;
using System.Collections.Generic;
using System.Text.Json;
using FSPlay.KiemVu.Utilities.Algorithms;
using UnityEngine;
namespace UnityEngine {
    public readonly struct Vector2(float x,float y) {
        public float x {get;} = x;
        public float y {get;} = y;
        public override bool Equals(object o)=>o is Vector2 p && x==p.x && y==p.y;
        public override int GetHashCode()=>HashCode.Combine(x,y);
        public static bool operator ==(Vector2 a,Vector2 b) {
            var d=a-b;
            return d.x*d.x+d.y*d.y < .00001f*.00001f;
        }
        public static bool operator !=(Vector2 a,Vector2 b)=>!(a==b);
        public static Vector2 operator +(Vector2 a,Vector2 b) => new(a.x+b.x,a.y+b.y);
        public static Vector2 operator -(Vector2 a,Vector2 b) => new(a.x-b.x,a.y-b.y);
    }
}
class Probe {
    static int[] Point(Vector2 v)=>new[]{(int)v.x,(int)v.y};
    static int[] Boundary(int i) {
        int dx=(i&1)==0?1:-1,dy=(i&2)==0?1:-1;
        float offset=(i/4%32)*.000001f;
        using var path=new AStarWithBFSPathFinder{Width=5,Height=5,
            Direction=new(){new(1,0)},Obstructions=new()};
        var near=path.FindPathBetweenTwoNodes(new(0,0),new(1,offset));
        Vector2 start=new(2,2),step=new(dx+offset,dy);
        path.Direction=new(){step};
        path.Obstructions=new(){new(2+dx,2)};
        var corner=path.FindPathBetweenTwoNodes(start,start+step);
        return new[]{near.Count,corner.Count};
    }
    static object NodeCase(int index) {
        var type=typeof(AStarWithBFSPathFinder).GetNestedType("Node",System.Reflection.BindingFlags.NonPublic);
        var root=Activator.CreateInstance(type);
        var point=Activator.CreateInstance(type);
        var position=type.GetProperty("Position");
        var source=new Vector2(index%17+.75f,index%9+.5f);
        var target=new Vector2(index%8==0 ? 200000000 : index%31, -(index%12+.25f));
        position.SetValue(root,source);
        position.SetValue(point,target);
        type.GetProperty("Parent").SetValue(point,root);
        int distance=(int)type.GetMethod("Distance").Invoke(null,new[]{point,root});
        type.GetProperty("G").SetValue(point,distance);
        type.GetProperty("H").SetValue(point,index*4000000);
        var copy=type.GetMethod("Clone").Invoke(point,null);
        if (ReferenceEquals(point,copy) || !ReferenceEquals(root,type.GetProperty("Parent").GetValue(copy)))
            throw new InvalidOperationException();
        type.GetProperty("G").SetValue(point,-1);
        return new {source,target,distance,h=index*4000000,label=copy.ToString()};
    }
    static string[] MatrixCases() {
        var search=new AStarWithBFSPathFinder{Width=3,Height=3};
        string Attempt() {
            try { return search.FindPathBetweenTwoNodes(new(0,0),new(2,0)).Count.ToString(); }
            catch (NullReferenceException) { return "uninitialized"; }
        }
        var output=new List<string>{Attempt()};
        search.Obstructions=new();
        output.Add(Attempt());
        search.Direction=new(){new(1,0)};
        output.Add(Attempt());
        search.Dispose();
        output.Add(Attempt());
        search.Obstructions=new();
        output.Add(Attempt());
        search.Direction.Add(new(1,0));
        output.Add(Attempt());
        // Disposal can stop between clearing the wall list and invalidating
        // the matrix. Reassigning only directions must reuse that matrix.
        search=new AStarWithBFSPathFinder{Width=3,Height=3,Obstructions=new(){new(1,0)}};
        try { search.Dispose(); output.Add("disposed"); }
        catch (NullReferenceException) { output.Add("uninitialized"); }
        output.Add(search.Obstructions.Count.ToString());
        search.Direction=new(){new(1,0)};
        output.Add(Attempt());
        search.Obstructions=new();
        output.Add(Attempt());
        search.Dispose();
        search.Dispose();
        output.Add(Attempt());
        return output.ToArray();
    }
    static void Main(){
        var rand=new Random(605);
        var q=new DoubleEndedQueue<int>();
        string[] special={"", "1+","(2+3","2/(4-4)","-2*3","2*-3","1.2.3","0/0","(2)5","3a4","1 - (2 + 4)"};
        for(int i=0;i<512;i++){
            var op=rand.Next(11);
            int value=0;
            switch(op){
                case 0: q.Clear(); break;
                case 1: case 2: case 3: q.EnqueueFront(i); break;
                case 4: case 5: case 6: q.EnqueueRear(i); break;
                case 7: case 8: value=q.DequeueFront(); break;
                default: value=q.DequeueRear(); break;
            }
            var expression=i<special.Length?special[i]:$"({i}.25 {"+-*/"[i%4]} 3) / {i%17+1} + 4 * (6 - {i%11})";
            var e=new AlgebraicExpression(expression);
            string answer;
            try { answer=BitConverter.SingleToInt32Bits(e.Result).ToString(); }
            catch(Exception ex) { answer=ex.GetType().Name; }
            var steps=new List<Vector2>{new(-1,-1),new(-1,0),new(-1,1),new(0,1),new(1,1),new(1,0),new(1,-1),new(0,-1)};
            if(i%2==0)steps=steps.Where(s=>s.x*s.y==0).ToList();
            if(i%3==0)steps.Reverse();
            int w=rand.Next(4,13), h=rand.Next(5,11);
            var walls=new List<Vector2>();
            for(int x=0;x<w;x++)for(int y=0;y<h;y++)if(rand.Next(100)<25)walls.Add(new(x,y));
            using var path=new AStarWithBFSPathFinder{Width=w,Height=h,Direction=steps,Obstructions=walls};
            var start=new Vector2(rand.Next(w),rand.Next(h));
            var goal=new Vector2(rand.Next(w),rand.Next(h));
            var route=path.FindPathBetweenTwoNodes(start,goal);
            var outside=i%2==0 ? new Vector2(-2,h-1) : new Vector2(w+1,0);
            // Replace the matrix between runs. Edge cells remain free so the
            // first reachable target is two steps beyond the requested point.
            var replacement=new List<Vector2>{new(1,1),new(-1,0),new(w,h)};
            path.Obstructions=replacement;
            var edge=path.FindPathBetweenTwoNodes(new Vector2(w/2,h/2),outside);

            var originalSteps=steps.Select(Point).ToArray();
            var origin=new Vector2(.25f,.75f);
            var destination=(i%4) switch {
                0=>new Vector2(w-.75f,h-.25f),
                1=>new Vector2(w-.5f,h-.25f),
                2=>new Vector2(1.25f,1.75f),
                _=>new Vector2(-1.75f,h-.25f)
            };
            path.Obstructions=new(){new(1.75f,1.5f),new(-.25f,0)};
            if(i%5==0) steps.Add(new Vector2(1.25f,0));
            var fractional=path.FindPathBetweenTwoNodes(origin,destination);
            Console.WriteLine(JsonSerializer.Serialize(new {
                node=NodeCase(i),matrix=i==0?MatrixCases():null,boundary=Boundary(i),i,op,value,q.Count,head=q.PeakFront(),tail=q.PeakRear(),list=q.ToList(),back=q.ToReverseList(),
                expression,e.Infix,e.Postfix,answer,w,h,walls=walls.Select(Point),steps=originalSteps,origin,destination,fractional,
                start=Point(start),goal=Point(goal),route=route.Select(Point),outside=Point(outside),edge=edge.Select(Point)
            }));
        }
    }
}
