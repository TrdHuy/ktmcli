using System;
using System.Numerics;
using System.Collections.Generic;
using System.Xml.Linq;
using System.Linq;
using System.Text.Json;
using FSPlay.KiemVu.Utilities.Algorithms;
using FSPlay.KiemVu.Loader;
using FSPlay.KiemVu.Logic;

foreach(var map in XElement.Load("MapConfig.xml").Elements("Map"))
    Loader.Maps[(int)map.Attribute("ID")] = true;
Loader.LoadAutoPaths(XElement.Load("AutoPath.xml"));
var manager=new AutoPathManager();
manager.PrepareData();
var random=new Random(305);
var maps=Loader.AutoPaths.Teleports.SelectMany(t=>new[]{t.FromMapCode,t.ToMapCode}).Distinct().ToArray();
foreach(int item in Loader.AutoPaths.TeleportItems.Keys.Concat(new[]{-1,999999})) {
    for(int i=0;i<24;i++) {
        var start=maps[random.Next(maps.Length)];
        var ends=Enumerable.Range(0,i%3+1).Select(_=>maps[random.Next(maps.Length)]).ToList();
        if(i==0) ends[0]=start;
        var path=ends.Count==1?manager.FindPathWithTeleportItem(item,start,ends[0]):
            manager.FindPathWithTeleportItem(item,start,ends);
        var edge = path?.Count>1 ? manager.Probe(start) : null;
        Console.WriteLine(JsonSerializer.Serialize(new{kind="world",item,start,ends,path,selected=manager.Selected,edge}));
    }
}
for(int i=0;i<80;i++){
    var edges=new List<Dijkstra.Edge>();
    for(int j=0;j<12;j++) edges.Add(new(){FromNode=j,ToNode=j,Weight=1});
    for(int j=0;j<i%40;j++) edges.Add(new(){FromNode=random.Next(12),ToNode=random.Next(12),Weight=random.Next(1,4)});
    var graph=new Dijkstra(edges);
    var start=random.Next(12);
    var ends=new List<int>{random.Next(12),random.Next(12)};
    Console.WriteLine(JsonSerializer.Serialize(new{kind="shortest",start,ends,
        edges=edges.Select(e=>new[]{e.FromNode,e.ToNode,e.Weight}),
        one=graph.FindPath(start,ends[0]),many=graph.FindPath(start,ends),
        slowOne=graph.FindPathUsingOriginDijkstra(start,ends[0]),slowMany=graph.FindPathUsingOriginDijkstra(start,ends)}));
}
foreach(bool reverse in new[]{true,false}) {
    for(int count=0;count<32;count++) {
        var input=Enumerable.Range(0,count).Select(i=>new BinaryTree<int>.Node{Data=i,Weight=random.Next(5)}).ToList();
        var heap=new BinaryTree<int>(input,reverse?BinaryTree<int>.SortModeIndexes.Descending:BinaryTree<int>.SortModeIndexes.Ascending);
        var weights=input.Select(n=>n.Weight).ToArray();
        if(count>1){input[1].Weight=reverse?10:-1;heap.Update(input[1]);}
        var result=new List<int>();
        while(!heap.IsEmpty())result.Add(heap.Pop().Data);
        Console.WriteLine(JsonSerializer.Serialize(new{kind="heap",reverse,weights,result}));
    }
}
namespace FSPlay.KiemVu.Loader {
    public static partial class Loader {public static Dictionary<int,bool> Maps=new();}
}
namespace FSPlay.KiemVu.Logic {
    public class TTMonoBehaviour {protected void StartCoroutine(object unused)=>throw new NotSupportedException();}
    public partial class AutoPathManager {
        private List<int> currentPaths;
        public int[] Probe(int map) {
            var edge=GetNextEdge(map,0,new Vector2(3500,2750));
            return new[]{edge.PosX, edge.PosY, edge.Weight,
                         (int)GetEdgeAction(edge,new Vector2(edge.PosX+10,edge.PosY)),
                         (int)GetEdgeAction(edge,new Vector2(edge.PosX+11,edge.PosY)),
                         (int)GetEdgeAction(edge,new Vector2(edge.PosX+40,edge.PosY)),
                         (int)GetEdgeAction(edge,new Vector2(edge.PosX+41,edge.PosY)),
                         (int)GetPortalWaitAction(5,6,false), (int)GetPortalWaitAction(6,6,false),
                         (int)GetPortalWaitAction(7,6,true)};
        }
        public int Selected=>teleportItemUsing;
        private object DoLogic()=>throw new NotSupportedException();
    }
}
