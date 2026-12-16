using FSPlay.KiemVu.Entities;
using FSPlay.KiemVu.Loader;
using GameServer.KiemVu.Utilities;
using System;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Xml.Linq;

PropertyDefine.Parse(XElement.Load("symbols.xml"));
Loader.LoadBuff(XElement.Load("buff.xml"));
var options = new JsonSerializerOptions();
options.Converters.Add(new Props());
Console.WriteLine(JsonSerializer.Serialize(Loader.Buffs,options));

class Props : JsonConverter<PropertyDictionary> {
    public override PropertyDictionary Read(ref Utf8JsonReader r, Type t, JsonSerializerOptions o) => throw new NotSupportedException();
    public override void Write(Utf8JsonWriter w, PropertyDictionary p, JsonSerializerOptions o) =>
        JsonSerializer.Serialize(w,p.GetDictionary().ToDictionary(x=>x.Key,x=>((KMagicAttrib)x.Value).nValue));
}
