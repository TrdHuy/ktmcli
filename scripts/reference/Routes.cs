using System;
using System.Linq;
using System.IO;
using System.Text.Json;
using FSPlay.Tools.AStar;
using FSPlay.Drawing;

using FSPlay.KiemVu.Utilities.Algorithms;
using UnityEngine;
using Server.Tools.AStarEx;

var random = new Random(6705);
foreach (int size in new[]{4,8,16,32,1024}) {
    for(int seed=0;seed<(size==1024 ? 1 : 16);seed++) {
        var grid=new byte[size,size];
        var flat=new byte[size*size];
        if (size==1024) {
            flat = File.ReadAllBytes("land.bin");
            Buffer.BlockCopy(flat,0,grid,0,flat.Length);
        } else
        for(int y=0;y<size;y++)
        for(int x=0;x<size;x++)
            flat[x*size+y]=grid[x,y]=(byte)(random.Next(100)<seed*3 ? 0 : seed%3==0 ? random.Next(1,5) : 1);
        var plain=new PathFinderFast(grid);
        var finder=new PathFinderFast(grid){
            Formula=HeuristicFormula.Manhattan, Diagonals=true, HeuristicEstimate=2,
            ReopenCloseNodes=true, SearchLimit=int.MaxValue, Punish=null, MaxNum=size, EnablePunish=false
        };
        for(int i=0;i<12;i++) {
            var a=new Point(random.Next(size),random.Next(size));
            var b=i==0?a:new Point(random.Next(size),random.Next(size));
            if (size==1024) {
                a=new Point(390,170);
                b=new[]{new Point(320,140),new Point(320,220),new Point(340,140),new Point(340,180),
                    new Point(360,120),new Point(360,160),new Point(380,180),new Point(380,220),
                    new Point(400,140),new Point(400,220),new Point(420,160),new Point(420,180)}[i];
            }
            foreach(int mode in size==1024 || seed<8 ? new[]{-1} : new[]{-1,(seed-8)*12+i}) {
                var events=new System.Collections.Generic.List<int[]>();
                var active=finder;
                if(mode>=0) {
                    var costs=new int[size,size];
                    for(int x=0;x<size;x++) for(int y=0;y<size;y++) costs[x,y]=(x+3*y)%7;
                    active=new PathFinderFast(grid) {
                        Diagonals=(mode&1)!=0,HeavyDiagonals=(mode&2)!=0,
                        Formula=(HeuristicFormula)(mode/16+1),HeuristicEstimate=1+mode%4,
                        ReopenCloseNodes=(mode&4)!=0, PunishChangeDirection=(mode&8)!=0,
                        MaxNum=5, Punish=costs,EnablePunish=mode%3==0,TieBreaker=mode%2==1,
                        SearchLimit=mode%7==0?5:2000,DebugProgress=mode%11==0,DebugFoundPath=true
                    };
                    active.PathFinderDebug+=(x,y,u,v,kind,total,cost)=>{
                        events.Add(new[]{x,y,u,v,(int)kind,total,cost});
                        if(mode%22==0 && events.Count==7)active.FindPathStop();
                    };
                }
                var route=active.FindPath(a,b);
                var path=route?.Select(p=>new[]{p.X,p.Y}).ToArray() ?? Array.Empty<int[]>();
                var blocked=PathFinderFast.hasBarrier(ref grid,a.X,a.Y,b.X,b.Y);
                var points=path.Select(p=>new Vector2(p[0],p[1])).ToList();
                var smooth=LineSmoother.SmoothPath(points,grid).Select(p=>new[]{(int)p.x,(int)p.y});
                var guid=ANode.GetGUID(a.X,b.Y);
                var xy=new[]{ANode.GetGUID_X(guid),ANode.GetGUID_Y(guid)};
                float px=(i-5)/2f, py=(seed-3)/2f;
                var contacts=PathFinderFast.getNodesUnderPoint(px,py).Select(n=>new[]{n.x,n.y});
                int[][] ordinary=null;
                if(seed==0) {
                    var result=plain.FindPath(new Point2D(a.X,a.Y),new Point2D(b.X,b.Y));
                    ordinary=result?.Select(n=>new[]{n.X,n.Y}).ToArray() ?? Array.Empty<int[]>();
                }
                var defaults=new[]{(int)plain.Formula,plain.SearchLimit,plain.MaxNum};
                Console.WriteLine(JsonSerializer.Serialize(new{size,mode,events,px,py,contacts,ordinary,defaults,map=size==1024 ? "" : Convert.ToHexString(flat),start=new[]{a.X,a.Y},end=new[]{b.X,b.Y},blocked,path,smooth,guid,xy}));
            }
        }
    }
}

// Only the two data fields read and written by the original line smoother.
namespace UnityEngine {
    public readonly struct Vector2(float horizontal, float vertical) {
        public readonly float x=horizontal, y=vertical;
    }
}
