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
    grid.setEndNode(81,160);
    var path=search.find(grid)?.Select(p=>new[]{p.x,p.y});
    Console.WriteLine(JsonSerializer.Serialize(new{walls,path}));
}
namespace UnityEngine {}
static class KTDebug {
    public static void Log(string text) {}
    public static void LogException(Exception exception) => throw exception;
}
