using System;
using System.Text.Json;
using System.Collections.Generic;
using FSPlay.KiemVu.Factory;
using FSPlay.KiemVu.Loader;

class Probe {
    static void Main(){
        var state=new BundleRequestLifetime();
        int running=0;
        var rng=new Random(61);
        for(int i=0;i<480;i++){
            if(i%12==0){ state=new BundleRequestLifetime(); running=0; }
            var action=rng.Next(7);
            int taken=0;
            if(action==1 && running==0) action=0;
            switch(action){
                case 0: running++; state.BeginRequest(); break;
                case 1: running--; state.EndRequest(); break;
                case 2: case 3: case 4: state.RequestUnload((BundleUnload)(action-2)); break;
                default: taken=(int)state.TakeUnload(); break;
            }
            var dir="Resources/MonsterActionSet/"+(i%5==0?"other":"passerby129");
            var clip=new[]{"NormalStand1","FightStand","Run","NormalStand1_0","fightstand","NORMALSTAND1"}[(i/4)%6];
            var files=new HashSet<string>();
            if(i%2==1)files.Add(dir+"/"+clip+".unity3d");
            if((i&2)!=0)files.Add(dir+"/"+clip+"_0.unity3d");
            string path=dir+"/"+clip+(i%7==0?".bad":".unity3d");
            var selected=WebGLMonsterBundleNames.ResolveAction(dir,clip,files.Contains);
            var optional=WebGLMonsterBundleNames.IsOptionalStandBundle(path);
            Console.WriteLine(JsonSerializer.Serialize(new{action,taken,state.Retired,state.HasPendingRequests,dir,clip,files,path,selected,optional}));
        }
    }
}
