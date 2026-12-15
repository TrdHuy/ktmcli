using System;
using System.Linq;
using System.Text;
using System.Text.Json;

// In-memory substitutes. No caller supplies paths, accounts or keys.
public class TTMonoBehaviour {}
static class Application { public static string persistentDataPath => "memory"; }
static class Global { public static string WebPath(string _) => "memory"; }
static class FileSlot {
    public static byte[] Data;
    public static int Deletes;
    public static bool Exists(string _) => Data != null;
    public static void Delete(string _) { Deletes++; Data = null; }
}
static class Utils {
    public static void SaveBytesToFile(string _, byte[] data) => FileSlot.Data = data;
}
class ResourceReadRequest {
    public ResourceReadRequest(string _) {}
    public string error => Data == null ? "unavailable" : "";
    public byte[] Data => FileSlot.Data;
    public object SendWebRequest() => null;
    public void Dispose() {}
}

class Probe {
    static void Main() {
        KTResourceCrypto.SetKey(new string('A', 256));
        var reader = new LoadSavedAccountInfo();
        foreach (int count in new[] {0, 2, 48, 64, 68, 140, 300, -1, -2, -3, -4}) {
            var id = new string('u', Math.Max(0, count));
            var secret = count == 2 ? "ảo<&\"'" : new string('x', 4);
            FileSlot.Deletes = 0;
            if (count >= 0 || count == -4)
                reader.SaveData(id, secret);
            if (count == -4)
                FileSlot.Data = Encoding.UTF8.GetPreamble().Concat(FileSlot.Data).ToArray();
            if (count == -3)
                FileSlot.Data = Encoding.UTF8.GetBytes("fixture--><AccountInfo Account=\"u\" />");
            if (count == -2)
                FileSlot.Data = Encoding.UTF8.GetBytes("malformed");
            if (count == -1)
                FileSlot.Data = null;
            var bytes = FileSlot.Data?.ToArray() ?? Array.Empty<byte>();
            var plain = KTResourceCrypto.Decrypt(bytes.ToArray());
            if (!bytes.Take(136).SequenceEqual(plain.Take(136)))
                throw new Exception("Unexpected header transformation");
            if (bytes.Length > 136 && bytes.SequenceEqual(plain))
                throw new Exception("Missing body transformation");
            int done = 0, failed = 0;
            reader.Done = (account, password) => {
                if (FileSlot.Data != null || account != id || password != secret)
                    throw new Exception("Read order or values changed");
                done++;
            };
            reader.Faild = _ => failed++;
            var operation = reader.ReadData();
            while (operation.MoveNext()) {}
            if (done + failed != 1 || done != (count >= 0 || count == -4 ? 1 : 0)
                || FileSlot.Deletes != (count == -1 ? 0 : 1))
                throw new Exception("Unexpected callback or deletion count");
            Console.WriteLine(JsonSerializer.Serialize(new { count, done, bytes }));
        }
    }
}
