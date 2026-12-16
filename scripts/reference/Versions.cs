using System;
using System.IO;
using System.Linq;
using FSPlay.KiemVu.Loader;
using System.Text.Json;
using System.Xml.Linq;
using FSPlay.KiemVu.Entities;

partial class Probe {
    static GameInfo Info(int app, int resources, string image, bool optional) {
        var value = new GameInfo {
            URL="test&sample", CdnUrl="cdn", Name="Đồng cỏ", Version=app.ToString(),
            ResourceName="Tài nguyên", ResourceVersion=resources.ToString(),
            LoadingScreenFileName="cover", LoadingScreenMD5Checksum=image,
            GameIoSURL="i", GameAndroidURL="a", NewVersionHint="Test <> \"1\"",
            PushVoiceUrl="push", GetVoiceUrl="get", ChangePasswordSDK=optional ? "change" : null,
            ServerListURL="list", ServerListBackUpURL="backup", VerifyAccountSDK="verify",
            LoginAccountSDK="login", RegisterAccountSDK="create", FileUpdateURL="updates"
        };
        return GameInfo.Parse(value.ToXML());
    }
    static void Main() {
        for (int i=0; i<216; ++i) {
            var a=Info(2,2,"Aa",i%2==0);
            var b=Info(1+i%3,1+i/3%3,i/9%2==0?"aA":"BB",i%2==1);
            var root=new XElement("UpdateList");
            for(int k=0;k<i%4;k++)
                root.Add(new UpdateFile { ID=k,FileName="a&b",FileSize=1000000000,IsEncryption=i%2==0,MD5="abc" }.Clone().ToXML());
            for(int k=0;k<i%7;k++)
                root.Add(new UpdateZipFile { ID=k,FileName="a <b>",FileSize=1234567890,Flag=i,IsMap=i%3==0,IsFirstDownload=k%2==0,MD5="xyz" }.Clone().ToXML());
            string home=Path.GetFullPath("case-"+i);
            Directory.CreateDirectory(Path.Combine(home,"Data"));
            string file="Data/test.unity3d";
            string checksum=Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(new byte[]{1,2})).ToLowerInvariant();
            if(i%3!=0) File.WriteAllBytes(Path.Combine(home,file),new byte[]{1,(byte)(i%3+1)});
            var pack=new UpdateZipFile { ID=99,FileName="base.zip",FileSize=85,IsFirstDownload=true,MD5="test" };
            root.Add(pack.ToXML());
            var list=UpdateFiles.Parse(root);
            root.Add(new XElement("NativeBundles",new XAttribute("Schema","1"),new XAttribute("Platform","Android"),
                new XAttribute("Version","2"), new XElement("Group",new XAttribute("Name","base.zip"),new XAttribute("Sha256",checksum),
                    new XElement("Bundle",new XAttribute("Name",file),new XAttribute("Size",2),new XAttribute("Sha256",checksum)))));
            var local=new XElement("UpdateList");
            if(i%5!=0) {
                pack.MD5=i%5==1?"PENDING":"old";
                local.Add(pack.ToXML());
            }
            var plan=NativeBundleInventory.Read(root,list,"Android","2").CreatePlan(home,UpdateFiles.Parse(local));
            Console.WriteLine(JsonSerializer.Serialize(new {
                local=a.ToXML().ToString(), remote=b.ToXML().ToString(), action=(int)GetUpdateResult(a,b),
                manifest=root.ToString(), previous=local.ToString(),home, picked=plan.Files.Select(x=>x.FileName),
                archive=plan.Archives["base.zip"], text=a.ToString(), count=list.Count, size=list.TotalBytes
            }));
        }
    }
}
