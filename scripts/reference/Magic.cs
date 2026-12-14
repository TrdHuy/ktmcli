using System;
using System.Text.Json;
using FSPlay.KiemVu.Entities;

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
    var divide = Array.IndexOf(b.nValue,0)<0 ? a/b : null;
    Console.WriteLine(JsonSerializer.Serialize(new {
        a,b,n,copy,label=a.ToString(),equal=a==b,different=a!=b,
        values=new[]{a+b,a-b,a*b,divide,a*n,a/n}
    }));
}
