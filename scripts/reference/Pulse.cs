using System;
using System.Text.Json;

class PlayState { public bool PlayGame; }
static class Global { public static PlayState Data = new(); }
static class KTGlobal {
    public static long Now;
    public static long GetCurrentTimeMilis() => Now;
}
class GameInstance {
    public static GameInstance Game = new();
    public int Count;
    public void SpriteHeart() => Count++;
}
partial class Probe {
    static void Main() {
        var sample = new Probe();
        foreach (var elapsed in new long[]{0, 1, 59999, 60000, 60001, 119999, 120000, 120001, 200000}) {
            foreach (bool playing in new[]{false,true}) {
                Global.Data.PlayGame = playing;
                KTGlobal.Now = 63850000000000 + elapsed;
                int last = GameInstance.Game.Count;
                sample.SendClientHeart();
                Console.WriteLine(JsonSerializer.Serialize(new {now=KTGlobal.Now, playing, sent=last!=GameInstance.Game.Count}));
            }
        }
    }
}
