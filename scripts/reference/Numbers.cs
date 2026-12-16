using System;
using System.Globalization;
using System.Linq;
using System.Text.Json;
using System.Reflection;
using System.IO;
using FSPlay.GameEngine.Common;
using UnityEngine;

namespace UnityEngine {
    public record struct Vector3(float x,float y,float z);
}
class Probe {
    static void Main(){
        CultureInfo.CurrentCulture=CultureInfo.InvariantCulture;
        var enums=Assembly.GetExecutingAssembly().GetTypes().Where(t=>t.IsEnum)
            .ToDictionary(t=>t.Name,t=>Enum.GetNames(t).ToDictionary(n=>n,n=>Convert.ToInt32(Enum.Parse(t,n))));
        File.WriteAllText("codes.json",JsonSerializer.Serialize(enums));
        var results=typeof(GameServer.Logic.StdErrorCode).GetFields(BindingFlags.Static|BindingFlags.Public)
            .OrderBy(field=>field.MetadataToken).Select(field=>(int)field.GetRawConstantValue());
        File.WriteAllText("error_codes.json",JsonSerializer.Serialize(results));
        string[] special={"","  ","+12","-5","1.25","01","2147483648","-2147483649","-9223372036854775808","9223372036854775808","3e2","1,200","?","256","255","-0",
            "\u00a0+15\u3000","\u001b28","\u2009-12\u2029",",1","+,1","1.2,3","1e,2","1,,2","1,.0","1,","1e+2,",
            "000000000000000000000030","999999999999999999999999"};
        string[] dates={"2000-02-29","1900-02-29","2023-04-31","0001-01-02","0000-02-01",
            "2020-13-01","2021-01-01 24:01","2021-11-7 4:05","2021-11-07T14:09:07.1029999",
            "2020/2/29","02/29/2020","2/28/2022 1:43:10 PM","2/28/2022 12:03 AM","2024-9-5 12:03 PM",
            "9999-12-31 23:59:59.999","2010-10-10 01:02:60","2004-4-3 01:02:03.99999999"};
        for(int i=0;i<384;i++){
            string text=i<special.Length?special[i]:(i*73-185).ToString();
            string csv=i%9==0?"":$"{i}| |foo||-1|4|\u00a0|\u3000+13\u202f";
            string pair=i%7==0?"":$"{i}:1,2:3,4_,0_,6_7,a:8,9:";
            string date=i<dates.Length?dates[i]:i%5==0?"bad":new DateTime(1990+i%35,i%12+1,i%28+1,12,20,3,i).ToString("yyyy-MM-dd HH:mm:ss.fff");
            var source=new Vector3(i,-i,0.25f);
            var scaled=i%2==0?ConvertExt.MeterToCentimeter(source):ConvertExt.CentimeterMeter(source);
            var fields=csv.Split('|');
            var ints=ConvertExt.String2IntArray(csv,'|');
            Console.WriteLine(JsonSerializer.Serialize(new {
                text,csv,pair,date,number=ConvertExt.SafeConvertToInt32(text),wide=ConvertExt.SafeConvertToInt64(text).ToString(),
                untrimmed=ConvertExt.SafeToInt64(text).ToString(),fields=ConvertExt.StringArray2IntArray(fields),
                decimals=ConvertExt.StringArray2DoubleArray(fields),words=ConvertExt.StringArray2String(fields),generic=ConvertExt.Array2String(ints),
                tiny=ConvertExt.ToByte(text),real=ConvertExt.SafeConvertToDouble(text),single=BitConverter.SingleToInt32Bits(ConvertExt.SafeConvertToFloat(text,-3)),
                ints,compact=ConvertExt.String2IntList(csv,'|'),joined=ConvertExt.IntArray2String(ints),
                floats=ConvertExt.String2DoubleArray(csv,'|'),ms=ConvertExt.SafeConvertToTicks(date),
                a=ConvertExt.StrToPointArray(pair)?.Select(p=>new[]{p.X,p.Y}),
                b=ConvertExt.StrToPointArray2(pair)?.Select(p=>new[]{p.X,p.Y}),
                scaled=new[]{scaled.x,scaled.y,scaled.z}
            }));
        }
    }
}
