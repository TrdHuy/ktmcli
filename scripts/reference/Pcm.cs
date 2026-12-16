using System;
using System.IO;
using System.Text;
using System.Text.Json;
using FSPlay.KiemVu.Loader;

namespace UnityEngine {
    public class Object { public static void Destroy(Object o) {} }
    public class TextAsset : Object { public byte[] bytes; public string name; }
    public class AudioClip : Object {
        public static AudioClip Create(string n,int frames,int channels,int rate,bool stream) => throw new NotSupportedException();
        public bool SetData(float[] samples,int pos) => throw new NotSupportedException();
    }
}

class Probe {
    static byte[] Chunk(string tag, byte[] content) {
        using var bytes = new MemoryStream();
        using var writer = new BinaryWriter(bytes);
        writer.Write(Encoding.ASCII.GetBytes(tag));
        writer.Write(content.Length);
        writer.Write(content);
        if (content.Length%2!=0) writer.Write((byte)0);
        return bytes.ToArray();
    }

    static void Main() {
        var rng = new Random(68);
        foreach(int rate in new[]{8000,44100,192000})
        foreach(int channels in new[]{1,2})
        foreach(int bits in new[]{8,16,24,32})
        for(int mode=0; mode<16; mode++) {
            int block = bits/8*channels;
            using var fmt = new MemoryStream();
            using var f = new BinaryWriter(fmt);
            f.Write((short)(mode==4?3:1));
            f.Write((short)(mode==5?3:channels));
            f.Write(mode==6?7999:rate);
            f.Write(rate*block+(mode==7?1:0));
            f.Write((short)(block+(mode==8?1:0)));
            f.Write((short)(mode==9?12:bits));
            var samples = new byte[mode==10?0:17*block];
            rng.NextBytes(samples);
            var format = Chunk("fmt ",fmt.ToArray());
            var data = Chunk("data",samples);
            using var body = new MemoryStream();
            body.Write(Encoding.ASCII.GetBytes("WAVE"));
            if(mode==1 || mode==15) body.Write(Chunk("JUNK",new byte[]{1}));
            if(mode==2) body.Write(data);
            if(mode!=11) body.Write(format);
            if(mode==12) body.Write(format);
            if(mode!=2) body.Write(data);
            if(mode==13) body.Write(data);
            if(mode==15) body.Write(Chunk("note",new byte[]{2,3,4}));
            var raw = Chunk(mode==14?"RIFF".ToLowerInvariant():"RIFF",body.ToArray());
            if(mode==3) Array.Resize(ref raw,raw.Length-1);
            int ch=0,hz=0;
            float[] values = null;
            try { values = BrowserPcmAudio.Decode(raw,out ch,out hz); }
            catch(InvalidDataException) {}
            Console.WriteLine(JsonSerializer.Serialize(new {raw,ch,hz,values}));
        }
    }
}
