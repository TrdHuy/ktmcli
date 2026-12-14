using System;
using System.Text.Json;
using FSPlay.KiemVu;

namespace UnityEngine {
    public static class Mathf {
        public static int RoundToInt(float v) => (int)Math.Round(v,MidpointRounding.ToEven);
    }
    public class AudioClip {
        public int channels, samples;
        public float[] buffer;
        public void GetData(float[] dst,int start) => buffer.CopyTo(dst,start);
        public void SetData(float[] src,int start) => buffer = src;
    }
}
namespace FSPlay.KiemVu.Utilities.UnityComponent {
    public class USpeakAudioManager {
        public static UnityEngine.AudioClip GetOrCreateAudioClip(int frames,int channels,int frequency,bool spatial) =>
            new UnityEngine.AudioClip { samples=frames,channels=channels };
    }
}

class Probe {
    static void Main() {
        for(int i=0;i<1024;i++){
            var sample=(i-512)/256f;
            var gain=(i%8)*0.25f;
            var clip=new UnityEngine.AudioClip { buffer=new[]{sample},channels=1,samples=1 };
            byte encoded=KTGlobal.AudioClipToBytes(clip)[0];
            byte input=(byte)i;
            float output=KTGlobal.BytesToAudioClip(new[]{input},1,44100,false,gain).buffer[0];
            Console.WriteLine(JsonSerializer.Serialize(new {sample,encoded,input,gain,output}));
        }
    }
}
