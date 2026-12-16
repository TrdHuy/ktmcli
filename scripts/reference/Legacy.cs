using System;
using System.Linq;
using System.Text.Json;
using Server.Tools.AStarEx;

static object[] Limits() {
    KTDebug.Capture = true;
    var runner = new AStar();
    var samples = new System.Collections.Generic.List<object>();
    void Probe(int w, int h, int x, int y, int target=81) {
        var map = new NodeGrid(w,h);
        map.setStartNode(x,y);
        map.setEndNode(target,160);
        string status;
        KTDebug.IndexFault = false;
        try { status=runner.findPath(map) ? "success" : "blocked"; }
        catch (IndexOutOfRangeException) { status="invalid_origin"; }
        var trail=runner.path?.Select(n=>new[]{n.x,n.y}).ToArray();
        var closed=map.Nodes.Cast<NodeFast>().Count(n=>n.ClosedStatus!=0);
        int? bits=status=="invalid_origin" ? null : BitConverter.SingleToInt32Bits(map.Nodes[x,y].h);
        samples.Add(new{w,h,x,y,target,bits,status,logged=KTDebug.IndexFault,trail,closed});
    }
    // The shared scratch matrix has grown to 101 x 170. Walls are local.
    Probe(5,5,0,0);
    Probe(100,170,88,159);
    foreach (int w in new[]{0,87,88,89,90,100})
        foreach (int h in new[]{0,158,159,160,161,170})
            Probe(w,h,88,159);
    foreach (var (x,y) in new[]{(-1,159),(88,-1),(101,159),(88,170)})
        Probe(100,170,x,y);
    // Use a small wall array to stop after scoring the origin, even for
    // endpoints outside the grid. Include the float precision boundary.
    foreach (int dx in new[]{16777215,16777216,16777217,16777219,16777221,int.MaxValue,int.MinValue,int.MinValue+1})
        Probe(5,5,88,159,unchecked(88-dx));
    KTDebug.Capture = false;
    return samples.ToArray();
}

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
    // Rebuild the same search with a different reconstruction boundary.
    // A start outside the parent chain does not terminate in the original.
    var start=i==0 ? new[]{88,159} : i%8==0 ? new[]{0,0} : path==null ? new[]{88,159} : path[i%path.Length];
    grid.setStartNode(start[0],start[1]);
    var success=search.findPath(grid);
    var retraced=search.path?.Select(p=>new[]{p.x,p.y}).ToArray();
    var closed=grid.Nodes.Cast<NodeFast>().Count(n=>n.ClosedStatus>0);
    var repeated=(i==0 || !success) && search.search();
    var again=search.path?.Select(p=>new[]{p.x,p.y}).ToArray();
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
    var popped=new System.Collections.Generic.List<int>();
    var indices=new System.Collections.Generic.List<int>();
    while(heap.getLength()>0) {
        popped.Add(ANode.GetGUID_X(heap.shift()));
        indices.Add(heap.indexOf(key));
        if(heap.getLength()==1) {
            int remaining=Enumerable.Range(0,weights.Length).Select(x=>ANode.GetGUID(x,0)).Single(k=>heap.indexOf(k)>=0);
            indices.Add(heap.indexOf(remaining));
        }
    }
    // Separate wall maps share the scratch buffer until either dimension grows.
    grid.Nodes[0,0].f=123;
    grid.setWalkable(0,0,false);
    var other=new NodeGrid(5,5);
    var shared=new[]{other.Nodes[0,0].f,other.isWalkable(0,0)?1:0,grid.isWalkable(0,0)?1:0};
    if(i==419) other.setSize(101,2);
    else other.Clear();
    var reset=new[]{grid.Nodes[0,0].f,grid.numCols,grid.numRows};
    heap.push(key);
    heap.push(key);
    var duplicates=new[]{heap.getLength(),heap.indexOf(key),ANode.GetGUID_X(heap.shift()),heap.indexOf(key)};
    heap.ClearAll();
    heap.push(key);
    heap.ClearAll();
    Console.WriteLine(JsonSerializer.Serialize(new{limits=i==419?Limits():null,walls,path,previous,start,success,retraced,closed,repeated,again,indices,shared,reset,duplicates,target,resized,weights,repr,at,popped,cleared=heap.indexOf(key)}));
}
namespace UnityEngine {}
static class KTDebug {
    public static void Log(string text) {}
    public static bool IndexFault, Capture;
    public static void LogException(Exception exception) {
        if (!Capture || exception is not IndexOutOfRangeException) throw exception;
        IndexFault=true;
    }
}
