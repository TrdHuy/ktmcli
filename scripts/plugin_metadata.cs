// Read metadata only. Do not load or execute the audited assemblies.
using System;
using System.IO;
using System.Reflection.Metadata;
using System.Reflection.PortableExecutable;

using var report = new StreamWriter("references.tsv");
foreach (string path in Directory.GetFiles(".", "*.dll"))
{
    using var file = File.OpenRead(path);
    using var pe = new PEReader(file);
    string key = Path.GetFileNameWithoutExtension(path);
    if (!pe.HasMetadata)
    {
        report.WriteLine($"{key}\tnative\t-");
        continue;
    }
    var metadata = pe.GetMetadataReader();
    foreach (var handle in metadata.AssemblyReferences)
    {
        var name = metadata.GetString(metadata.GetAssemblyReference(handle).Name);
        report.WriteLine($"{key}\tassembly-ref\t{name}");
    }
    foreach (var handle in metadata.TypeReferences)
    {
        var type = metadata.GetTypeReference(handle);
        var fullName = metadata.GetString(type.Namespace) + "." + metadata.GetString(type.Name);
        report.WriteLine($"{key}\ttype-ref\t{fullName}");
    }
}
