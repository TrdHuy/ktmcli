using System;
using System.Text.Json;
using Rules = FSPlay.KiemVu.KTFormValidation;

class Probe {
    static void Sample(string text) {
        bool[] valid = new bool[16];
        for (int bits=0; bits<16; ++bits)
            valid[bits] = Rules.IsValidString(text,(bits&1)>0,(bits&2)>0,(bits&4)>0,(bits&8)>0);
        Console.WriteLine(JsonSerializer.Serialize(new {
            text,valid,number=Rules.IsValidNumber(text), email=Rules.IsValidEmail(text),
            normalized=Utils.BasicNormalizeString(text), word=Utils.CheckValidString(text),
            plain=Utils.RemoveAllHTMLTags("<i>"+text+"</i>"), volume=Utils.ParseNumber(text,100),
            forms=new[]{Rules.StandardizeString(text,false,false),Rules.StandardizeString(text,false),
                        Rules.StandardizeString(text,true,false),Rules.StandardizeString(text,true)}
        }));
    }
    static void Main() {
        for (int i=1;i<256;i++) Sample(((char)i).ToString());
        for (int i=0x1ea0;i<=0x1ef9;i++) Sample(((char)i).ToString());
        foreach(var value in new[]{"","ĐườngMôn","Nhân  vật","a    b","a     b","a@b","xx@yy","@gmail.com",
            "00","2147483647","2147483648","-2147483648","-2147483649","00000000000000000000000000001",
            "\u2003  x \t"," +42 ","-0","🦋","ĐẶNG123","\u00a0aa\u3000"}) Sample(value);
    }
}
