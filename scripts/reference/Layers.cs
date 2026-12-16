using System.Linq;
using System;
using System.Text.Json;
using System.Xml.Linq;
using FSPlay.KiemVu.Entities.Config;
using FSPlay.KiemVu.Entities.ActionSet.Character;

var parts = CharacterActionSetXML.Parse(XElement.Load("parts.xml"));
Console.WriteLine(JsonSerializer.Serialize(parts));
var data = CharacterActionSetLayerSort.Parse(XElement.Load("sort.xml"));
for(int sex=0;sex<2;sex++){
    var actions=sex==0?data.MaleActions:data.FemaleActions;
    foreach(var name in actions.Keys.Append("Missing")) {
        for(int frame=0;frame<256;frame++){
            int dir=frame%8;
            var result=new int[14];
            for(byte part=0;part<result.Length;part++)
                result[part]=data.GetLayer(sex,frame,dir,name,part);
            Console.WriteLine(JsonSerializer.Serialize(new{sex,name,frame,dir,result}));
        }
    }
}
