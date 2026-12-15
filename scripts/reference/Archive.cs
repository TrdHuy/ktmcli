using System;
using System.IO;
using System.Text.Json;
using System.Security.Cryptography;
using ICSharpCode.SharpZipLib.Zip;

class Probe {
    static void Main() {
        ZipStrings.CodePage=System.Text.Encoding.UTF8.CodePage;
        var rng=new Random(66);
        for(int i=0;i<24;i++){
            string path=Path.GetFullPath("input"+i+".zip");
            using(var zip=new ZipOutputStream(File.Create(path))){
                zip.SetLevel(i%2==0?9:0);
                zip.PutNextEntry(new ZipEntry("Data/"));
                for(int k=0;k<4;k++){
                    var data=new byte[]{};
                    if(k>0){
                        data=new byte[k==3?570003:k*4097];
                        if(i%3!=0)rng.NextBytes(data);
                    }
                    string name="Data/"+(i%2==0?"nested/":"nested\\")+"sample"+k+".unity3d";
                    if(i%4>=2)name=name.Replace("nested","Cảnh đêm 雪").Replace("sample","vật phẩm ");
                    zip.PutNextEntry(new ZipEntry(name){IsUnicodeText=true});
                    zip.Write(data,0,data.Length);
                }
                zip.Finish();
            }
            using(var archive=new ZipInputStream(File.OpenRead(path))){
                ZipEntry file;
                while((file=archive.GetNextEntry())!=null){
                    if(!file.IsFile)continue;
                    var output=new MemoryStream();
                    archive.CopyTo(output);
                    var data=output.ToArray();
                    Console.WriteLine(JsonSerializer.Serialize(new{path,name=file.Name.Replace('\\','/'),size=data.Length,
                        digest=Convert.ToHexString(SHA256.HashData(data)).ToLowerInvariant()}));
                }
            }
        }
    }
}
