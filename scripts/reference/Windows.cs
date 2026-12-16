using System;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.Json;
using FSPlay.KiemVu.Utilities;

// Read only the original synthetic Windows samples. Never regenerate them.
if(KTCrypto.Encrypt(null).Length!=0 || KTCrypto.Encrypt("").Length!=0 ||
   KTCrypto.Decrypt(Array.Empty<byte>())!="") throw new InvalidDataException("Empty envelope");
File.WriteAllBytes("hash.bin", Encoding.ASCII.GetBytes("abc"));
if(KTResourceCrypto.CalculateMD5("hash.bin")!="900150983cd24fb0d6963f7d28e17f72")
    throw new InvalidDataException("File checksum mismatch");
int strings=0;
KTResourceCrypto.SetKey(string.Concat(Enumerable.Repeat("0123456789abcdef",16)));
foreach (var line in File.ReadLines("samples.tsv")) {
    var cells=line.Split('\t');
    var plain=Convert.FromBase64String(cells[1]);
    var cipher=Convert.FromBase64String(cells[2]);
    if(cells[0]=="credential") {
        if(KTCrypto.Decrypt(cipher)!=Encoding.UTF8.GetString(plain))
            throw new InvalidDataException("Windows text sample mismatch");
        strings++;
        continue;
    }
    if(cells[0]!="resource" || !KTResourceCrypto.Encrypt(plain.ToArray()).SequenceEqual(cipher) ||
       !KTResourceCrypto.Decrypt(cipher.ToArray()).SequenceEqual(plain))
        throw new InvalidDataException("Windows resource mismatch");
    Console.WriteLine(JsonSerializer.Serialize(new {plain,cipher}));
}
if(strings!=4) throw new InvalidDataException("Unexpected sample count");
