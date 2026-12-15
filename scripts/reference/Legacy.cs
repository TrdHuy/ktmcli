using System;
using System.Linq;
using System.Text.Json;
using Server.Tools.AStarEx;

// Only exercise calls that terminate in the reference implementation.
var random=new Random(241);
var grid=new NodeGrid(100,170);
var search=new AStar();
for(int i=0;i<420;i++){
    var walls=new System.Collections.Generic.List<int[]>();
    for(int x=0;x<100;x++) for(int y=0;y<170;y++) {
        var blocked=x<76 || y<150 || x>=96 || y>=168;
        if(!blocked && (x!=88 || y!=159) && random.Next(100)<i%45){
            blocked=true;
            walls.Add(new[]{x,y});
        }
        grid.setWalkable(x,y,!blocked);
    }
    grid.setStartNode(88,159);
    // The search uses the requested X for the heuristic but a fixed
    // terminal cell. Keep the start on the terminating reference path.
    int target=i%4==0 ? 81 : 77+i%17;
    grid.setEndNode(target,160);
    var path=search.find(grid)?.Select(p=>new[]{p.x,p.y}).ToArray();
    var previous=search.path?.Select(p=>new[]{p.x,p.y}).ToArray();
    grid.setWalkable(0,0,false);
    grid.setSize(20,10);
    var resized=new[]{grid.numCols,grid.numRows,grid.Obstructions.GetLength(0),grid.Obstructions.GetLength(1),grid.isWalkable(0,0)?1:0};
    grid.setSize(100,170);
    grid.Clear();
    var heap=new BinaryStack{_nodeGrid=grid};
    var weights=Enumerable.Range(0,3+i%10).Select(k=>1+(3*k+i)%7).ToArray();
    for(int x=0;x<weights.Length;x++) {
        grid.Nodes[x,0].f=weights[x];
        heap.push(ANode.GetGUID(x,0));
    }
    var repr=heap.toString();
    int last=weights.Length-1;
    int key=ANode.GetGUID(last,0);
    int at=heap.indexOf(key);
    grid.Nodes[last,0].f=0;
    heap.updateNode(at,key);
    var popped=Enumerable.Range(0,heap.getLength()).Select(_=>ANode.GetGUID_X(heap.shift())).ToArray();
    heap.push(key);
    heap.ClearAll();
    Console.WriteLine(JsonSerializer.Serialize(new{walls,path,previous,target,resized,weights,repr,at,popped,cleared=heap.indexOf(key)}));
}
namespace UnityEngine {}
static class KTDebug {
    public static void Log(string text) {}
    public static void LogException(Exception exception) => throw exception;
}
