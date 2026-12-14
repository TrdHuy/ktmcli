using System;
using System.Linq;
using System.Collections.Generic;
using System.Text.Json;
using FSPlay.Tools.AStar;
var random = new Random(874);
for(int i=0;i<384;i++) {
    var tiles=new byte[10,9];
    var grid=new int[10][];
    for(int x=0;x<10;x++){
        grid[x]=new int[9];
        for(int y=0;y<9;y++)grid[x][y]=tiles[x,y]=(byte)random.Next(5);
    }
    var start=new Point2D(random.Next(9),random.Next(8));
    var goal=new Point2D(random.Next(10),random.Next(9));
    var planner=new PathFinder(tiles){
        Diagonals=(i&1)>0, HeavyDiagonals=(i&2)>0, PunishChangeDirection=(i&4)>0,
        ReopenCloseNodes=(i&8)>0,TieBreaker=(i&16)>0,Formula=(HeuristicFormula)(i/32%6+1),
        SearchLimit=i%7==0?3:2000,DebugProgress=i%13==0,DebugFoundPath=i%11==0
    };
    var trace=new List<int[]>();
    planner.PathFinderDebug+=(a,b,x,y,type,f,g)=>{
        trace.Add(new[]{a,b,x,y,(int)type,f,g});
        if(i%39==0 && trace.Count==6)planner.FindPathStop();
    };
    IPathFinder contract=planner;
    var result=contract.FindPath(start,goal);
    var p=new FSPlay.Drawing.PointF(start.X,start.Y);
    var q=new FSPlay.Drawing.PointF(goal.X,goal.Y);
    int? Line(int axis) {
        try {
            var fn=MathUtilX.getLineFunc(p,q,axis);
            return fn==null ? null : BitConverter.SingleToInt32Bits(fn(i+0.5f));
        } catch(Exception) { return null; }
    }
    var slope=MathUtilX.getSlope(p,q);
    int? gradient=float.IsNaN(slope)?null:BitConverter.SingleToInt32Bits(slope);
    var triple=new Point3D(start.X,start.Y,i);
    var queue=new PriorityQueueB<int>();
    var input=grid[0].Concat(grid[1]).ToArray();
    var positions=input.Select(value=>queue.Push(value)).ToList();
    queue[i%input.Length]=i%13;
    queue.RemoveLocation(i%4);
    var peek=queue.Peek();
    var output=new List<int>();
    while(queue.Count>0) output.Add(queue.Pop());
    int[] Pack(PathFinderNode r)=>new[]{r.X,r.Y,r.G,r.F,r.PX,r.PY};
    var path=result?.Select(Pack).ToList();
    var smooth=planner.Floyd(result)?.Select(Pack);
    Console.WriteLine(JsonSerializer.Serialize(new{grid,start=new[]{start.X,start.Y},goal=new[]{goal.X,goal.Y},path,smooth,trace,gradient,lines=new[]{Line(0),Line(1),Line(2)},planner.Stopped,xyz=new[]{triple.X,triple.Y,triple.Z},positions,peek,output}));
}
