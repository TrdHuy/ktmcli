using System;
using System.Linq;
using System.Text.Json;
using Server.Data;

static void Check(string name, dynamic input, dynamic output, int[] values) {
    byte[] bytes = input.toBytes();
    var padded = new byte[bytes.Length+6];
    Array.Copy(bytes,0,padded,3,bytes.Length);
    int end = output.fromBytes(padded,3,bytes.Length);
    byte[] echoed = output.toBytes();
    if (end!=bytes.Length+3 || !bytes.SequenceEqual(echoed)) throw new Exception(name);
    Console.WriteLine(JsonSerializer.Serialize(new {name,values,hex=Convert.ToHexString(bytes).ToLowerInvariant(),end}));
}

int[] boundary = [0,1,127,128,255,16383,16384,2097151,2097152,268435455,268435456,int.MaxValue,-1,-128,int.MinValue];
foreach (var a in boundary)
foreach (var b in boundary) {
    Check("use_item",new SC_SprUseGoods(a,b,a),new SC_SprUseGoods(),[a,b,a]);
    Check("allocate",new CSPropAddPoint{RoleID=a,Strength=b,Intelligence=a,Dexterity=b,Constitution=b},new CSPropAddPoint(),[a,b,a,b,b]);
    Check("item_delta",new SCModGoods{State=a,ModType=b,ID=a,IsUsing=b,Site=a,Count=b,BagIndex=b,NewHint=a},new SCModGoods(),[a,b,a,b,a,b,b,a]);
}

foreach(int field in new[]{1,15,16,127,2045})
foreach(long value in new long[]{0,-1,1,127,128,16383,16384,2147483648L,long.MinValue,long.MaxValue}) {
    double number = value/8.0;
    string text = value==0 ? null : value==1 ? "" : "Mẫu" + new string('x',value<0 ? 130 : 3);
    int size = ProtoUtil.GetLongSize(value,true,field) +
        ProtoUtil.GetDoubleSize(number,true,field+1) + ProtoUtil.GetStringSize(text,true,field+2);
    var data = new byte[size];
    int pos=0;
    ProtoUtil.LongMemberToBytes(data,field,ref pos,value);
    ProtoUtil.DoubleMemberToBytes(data,field+1,ref pos,number);
    ProtoUtil.StringMemberToBytes(data,field+2,ref pos,text);
    int cursor=0,count=0,tag=0,wire=0;
    while(count<size) {
        ProtoUtil.GetTag(data,ref cursor,ref tag,ref wire,ref count);
        if (tag==field) {
            if (ProtoUtil.LongMemberFromBytes(data,wire,ref cursor,ref count)!=value) throw new Exception("long");
        } else if (tag==field+1) {
            if (ProtoUtil.DoubleMemberFromBytes(data,wire,ref cursor,ref count)!=number) throw new Exception("double");
        } else if (tag==field+2) {
            if (ProtoUtil.StringMemberFromBytes(data,wire,ref cursor,ref count)!=text) throw new Exception("string");
        } else throw new Exception("tag");
    }
    Console.WriteLine(JsonSerializer.Serialize(new {name="fields",field,integer=value.ToString(),text,
        hex=Convert.ToHexString(data).ToLowerInvariant(),size,header=ProtoUtil.GetDictionaryMemberHeader(field)}));
}

// Optional members can have nonzero defaults. Include both sides of the tag boundary.
foreach (int tag in new[]{15,16,2047,2048})
foreach (int number in new[]{0,1,-1,127,128,int.MinValue,int.MaxValue})
foreach (int fallback in new[]{0,1,-1})
foreach (bool omit in new[]{true,false}) {
    var data = new byte[64];
    int pos = 0;
    ProtoUtil.IntMemberToBytes(data,tag,ref pos,number,omit,fallback);
    ProtoUtil.LongMemberToBytes(data,tag+1,ref pos,number,omit,fallback);
    ProtoUtil.DoubleMemberToBytes(data,tag+2,ref pos,number,omit,fallback);
    int Size(bool include) => ProtoUtil.GetIntSize(number,include,tag,omit,fallback)
        + ProtoUtil.GetLongSize(number,include,tag+1,omit,fallback)
        + ProtoUtil.GetDoubleSize(number,include,tag+2,omit,fallback);
    Console.WriteLine(JsonSerializer.Serialize(new {name="defaults",tag,number,fallback,omit,
        hex=Convert.ToHexString(data,0,pos).ToLowerInvariant(),size=Size(true),payload=Size(false)}));
}
