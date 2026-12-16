using GameServer.KiemVu.Utilities;
using System;
using System.Text.Json;
using FSPlay.KiemVu.Entities;
// Keep wire-format numbers stable across CI and developer locales, including Infinity.
System.Globalization.CultureInfo.CurrentCulture = System.Globalization.CultureInfo.InvariantCulture;

GameServer.KiemVu.Utilities.PropertyDefine.Parse(System.Xml.Linq.XElement.Load("symbols.xml"));
System.IO.File.WriteAllText("symbols.json",JsonSerializer.Serialize(new {
    names = GameServer.KiemVu.Utilities.PropertyDefine.PropertiesBySymbolName,
    ids = GameServer.KiemVu.Utilities.PropertyDefine.PropertiesByID
}));
// Freeze the behavior of utility methods without a live client caller.
// These checks execute only in the reference runner.
static void CheckPropertyOperations() {
    static void Require(bool ok) {
        if (!ok) throw new InvalidOperationException("Property operation changed");
    }
    var map = new PropertyDictionary();
    var patch = new PropertyDictionary();
    var first = new KMagicAttrib { nValue = new[]{2,3,4} };
    var next = new KMagicAttrib { nValue = new[]{9,-2,0} };
    var extra = new KMagicAttrib { nValue = new[]{1,0,0} };
    map.Set(1315,first);
    patch.Set(1315,next);
    patch.Set(178,extra);
    Require(ReferenceEquals(map.Get(1315,extra),first) && map.Get(1315,42)==42 && map.Get(178,42)==42);
    map.MergeProperties(patch,true);
    Require(map.Count==1 && ReferenceEquals(map.Get<KMagicAttrib>(1315),first));
    map.MergeProperties(patch,false);
    Require(map.Count==1 && ReferenceEquals(map.Get<KMagicAttrib>(1315),next));
    map.Set(1315,first);
    map.SetProperties(patch);
    Require(map.Count==2 && ReferenceEquals(map.Get<KMagicAttrib>(178),extra));
    Require(map.ToPortableDBString()=="1315_8_9_-2_0|178_8_1_0_0");
    map.Remove(178);
    map.Remove(178);
    Require(map.Count==1 && !map.ContainsKey(178));
    var symbol=PropertyDefine.PropertiesByID[1315].SymbolName;
    Require(map.ToString()=="["+symbol+" (1315) - KMagicAttrib] = {9, -2, 0}, ");
    Require(PropertyDictionary.FromPortableDBString(map.ToPortableDBString()).ToString()==map.ToString());

    // The pinned catalog uses modifier triples only. Temporary definitions
    // let us test all scalar wire types without altering the exported data.
    object[] samples = {(byte)255, (short)-7, 1234, 3000000000L, 1.5f, -2.75, "sample"};
    for (short i=0; i<samples.Length; ++i) {
        short id=(short)(-30000+i);
        var type=(PropertyDefine.PropertyType)(i+1);
        PropertyDefine.PropertiesByID.Add(id,new(){ID=id,SymbolName="test",Type=type});
        try {
            var values=new PropertyDictionary();
            values.Set(id,samples[i]);
            string wire=values.ToPortableDBString();
            Require(wire==$"{id}_{i+1}_{samples[i]}_0_0");
            Require(samples[i].Equals(PropertyDictionary.FromPortableDBString(wire).Get<object>(id)));
            if (type==PropertyDefine.PropertyType.String) {
                // Only the debug formatter casts this value to double.
                try {
                    values.ToString();
                    throw new InvalidOperationException("Expected string display cast failure");
                } catch (InvalidCastException) {}
            } else Require(values.ToString().EndsWith($" = {samples[i]}, "));
        } finally {
            PropertyDefine.PropertiesByID.Remove(id);
        }
    }
}
CheckPropertyOperations();

var random = new Random(413);
for (int i = 0; i < 500; ++i) {
    var a = new KMagicAttrib { nAttribType=(MAGIC_ATTRIB)(i%9), nType=new short[]{1,2,3},
        nValue=new[]{random.Next(),-random.Next(),i-250} };
    var b = new KMagicAttrib { nAttribType=(MAGIC_ATTRIB)(i%9+(i%4==1 ? 1 : 0)),
        nValue=new[]{-3,2,i+1} };
    if (i%7==0) b=a.Clone();
    int n = i%2==0 ? -5 : 17;
    var copy = a.Clone();
    var initial = new GameServer.KiemVu.Utilities.PropertyDictionary();
    initial.Set((short)a.nAttribType,a);
    var extra = new GameServer.KiemVu.Utilities.PropertyDictionary();
    extra.Set((short)b.nAttribType,b);
    var combined = initial.Clone();
    combined.AddProperties(extra);
    var divide = Array.IndexOf(b.nValue,0)<0 ? a/b : null;
    Console.WriteLine(JsonSerializer.Serialize(new {
        a,b,n,copy,label=a.ToString(),equal=a==b,different=a!=b,
        combined=combined.GetDictionary(),
        values=new[]{a+b,a-b,a*b,divide,a*n,a/n}
    }));
}

var groups = new System.Collections.Generic.List<object>();
// A valid scalar replaces the earlier modifier. An invalid one is skipped.
foreach (var suffix in new[]{
    "4_9223372036854775807_0_0", "4_9223372036854775808_0_0", "4_-9223372036854775809_0_0",
    "4_-9223372036854775808_0_0", "5_1,000.5_0_0", "5_1e-3_0_0", "5_NaN_0_0",
    "6_-Infinity_0_0", "6_2.0x_0_0", "6_-1,000.5e+2_0_0", "6_1_0_0", "8_2147483648_2_3",
    "8_-2147483649_2_3", "8_-2147483648_2_3", "8_2147483647_0_0", "8_0_1_1",
    "3_1.5_1_1", "3_-0_0_0", "3_1,000_0_0", "1_256_0_0", "1_255_0_0", "2_+32768_0_0", "2_32767_0_0",
    "5_1,000.00e2_0_0", "5_1.5,0_0_0", "5_1e2,0_0_0", "5_+,111_0_0", "5_+NaN_0_0",
    "5_1.e+2_0_0", "5_-.5_0_0", "5_2,_0_0", "6_9e+999_0_0", "6_3e-1.2_0_0",
    "2_12345678901234567890123456_0_0", "8_18446744073709551616_1_2", "7_text_0_0",
    "8_68_1_1|1813_8_5_0_0", "8_+024_0_0", "8_-052_0_0"
}) {
    var wire = $"1315_8_9_0_0|1315_{suffix}";
    var effect = new Server.Data.BufferData { CustomProperty=wire };
    groups.Add(new {wire,text=FSPlay.KiemVu.KTGlobal.GetBuffAttributeDescription(effect)});
}
foreach (var key in GameServer.KiemVu.Utilities.PropertyDefine.PropertiesByID.Keys) {
    foreach (var n in new[]{-37,0,1,2,3,4,6,9,11,17,19,35,100}) {
        var wire = $"bad|{key}_8_1_2_3|{key}_8_{n}_{n*23}_{n%3}|{key}_8_X_1_2";
        var effect = new Server.Data.BufferData { CustomProperty=wire };
        try { groups.Add(new {wire, text=FSPlay.KiemVu.KTGlobal.GetBuffAttributeDescription(effect)}); }
        catch (FormatException) when (key==161 || key==223) { groups.Add(new {wire,text=(string)null}); }
    }
}
// Exercise signed zero, float conversion before division and a combined
// status panel with multiple formatted properties in insertion order.
foreach (int n in new[]{-1,-2,-9,-10,-17,-18,-19,0,1,9,10,17,18,19,16777217,16777219,2147483647,int.MinValue}) {
    var wire=$"195_8_{n}_0_0|1812_8_1_{n}_18|1033_8_1_{n}_2";
    var effect=new Server.Data.BufferData { CustomProperty=wire };
    groups.Add(new {wire,text=FSPlay.KiemVu.KTGlobal.GetBuffAttributeDescription(effect)});
}
foreach (var state in System.Enum.GetValues<FSPlay.KiemVu.Entities.Enum.KE_STATE>()) {
    var wire=$"1812_8_{(int)state}_100_18";
    var effect=new Server.Data.BufferData { CustomProperty=wire };
    groups.Add(new {wire,text=FSPlay.KiemVu.KTGlobal.GetBuffAttributeDescription(effect)});
}
for (int i=0;i<64;i++) {
    int n=random.Next();
    var wire=$"195_8_{n}_0_0|1812_8_1_{-n}_18|4403_8_1_{n}_2048";
    var effect=new Server.Data.BufferData { CustomProperty=wire };
    groups.Add(new {wire,text=FSPlay.KiemVu.KTGlobal.GetBuffAttributeDescription(effect)});
}
System.IO.File.WriteAllText("descriptions.json",JsonSerializer.Serialize(groups));

namespace Server.Data {
    public class BufferData { public string CustomProperty; public int BufferID; }
}
namespace FSPlay.KiemVu.Entities.Config {
    public class SkillDataEx { public string ShortDesc="fallback"; }
}
namespace FSPlay.KiemVu.Loader {
    public class Loader {
        public static System.Collections.Generic.Dictionary<int,Entities.Config.SkillDataEx> Skills = new() { [0]=new() };
    }
}
