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
