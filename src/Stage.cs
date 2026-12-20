// Extract only managed files from the official version 6 .NET bundles.
using System;
using System.IO;
using System.Linq;
using System.IO.Compression;
using System.Text.Json.Nodes;
using System.Buffers.Binary;

if (args.Length != 3) throw new ArgumentException("Usage: Stage bundle name output");
string name = args[1], output = args[2];
if (name != "ahwoo" && name != "ahwoo_service" && name != "ahwoo_client")
    throw new ArgumentException("Unexpected application");
Directory.CreateDirectory(output);
var framework = Path.GetDirectoryName(typeof(object).Assembly.Location);
byte[] raw = File.ReadAllBytes(args[0]);
int at = raw.AsSpan().IndexOf(Convert.FromHexString("8b1202b96a612038727b930214d7a032"));
if (at < 8) throw new InvalidDataException("No .NET bundle found");
using var stream = new MemoryStream(raw, false);
stream.Position = BinaryPrimitives.ReadInt64LittleEndian(raw.AsSpan(at-8,8));
using var reader = new BinaryReader(stream);
if (reader.ReadUInt32() != 6) throw new InvalidDataException("Unsupported .NET bundle format");
reader.ReadUInt32();
int count = reader.ReadInt32();
if (count <= 0 || count > 10000) throw new InvalidDataException("Unexpected bundle size");
reader.ReadString();
stream.Position += 40;
for (int n = 0; n < count; n++) {
    int offset = checked((int)reader.ReadInt64());
    int length = checked((int)reader.ReadInt64());
    int packed = checked((int)reader.ReadInt64());
    int kind = reader.ReadByte();
    string file = reader.ReadString();
    if (kind != 1 && kind != 3 && kind != 4) continue;
    if (file.Contains('/') || file.Contains('\\') || file.StartsWith(".") ||
        !(file.EndsWith(".dll") || file == name+".deps.json" || file == name+".runtimeconfig.json"))
        throw new InvalidDataException("Unexpected managed path");
    if (file != "System.Diagnostics.DiagnosticSource.dll" && File.Exists(Path.Combine(framework,file))) continue;
    if (length <= 0 || length > 200000000 || packed < 0) throw new InvalidDataException("Invalid entry size");
    byte[] bytes;
    if (packed == 0) bytes = raw.AsSpan(offset,length).ToArray();
    else {
        using var input = new MemoryStream(raw, offset, packed, false);
        using var inflater = new DeflateStream(input,CompressionMode.Decompress);
        bytes = new byte[length];
        inflater.ReadExactly(bytes);
    }
    if (file == name+".dll") {
        int header = checked(BinaryPrimitives.ReadInt32LittleEndian(bytes.AsSpan(60,4)) + 4);
        if (BinaryPrimitives.ReadUInt16LittleEndian(bytes.AsSpan(header)) != 0x8664)
            throw new InvalidDataException("Unexpected main assembly architecture");
        BinaryPrimitives.WriteUInt16LittleEndian(bytes.AsSpan(header),0xaa64);
    }
    if (kind == 3 && name != "ahwoo_client") continue;
    if (kind == 4 || kind == 3) {
        var doc = JsonNode.Parse(bytes).AsObject();
        if (kind == 4) {
            var options = doc["runtimeOptions"].AsObject();
            var fx = options["includedFrameworks"][0].DeepClone();
            if (fx["name"].GetValue<string>() != "Microsoft.NETCore.App" ||
                fx["version"].GetValue<string>() != "10.0.16")
                throw new InvalidDataException("This Ahwoo build needs a different .NET runtime");
            options.Remove("includedFrameworks");
            options["framework"] = fx;
        } else {
            var libraries = doc["libraries"].AsObject();
            foreach (string key in new[]{"Avalonia.Native/12.1.6","SkiaSharp/3.119.4","HarfBuzzSharp/8.3.1.3"})
                if (!libraries.ContainsKey(key)) throw new InvalidDataException("Incompatible Ahwoo graphics libraries");
            Console.WriteLine("Desktop release " + libraries.Single(p=>p.Key.StartsWith("ahwoo_client/")).Key);
            string rid = doc["runtimeTarget"]["name"].GetValue<string>();
            if (!rid.EndsWith("/linux-x64")) throw new InvalidDataException("Unexpected desktop target");
            var targets = doc["targets"].AsObject();
            var target = targets[rid].AsObject();
            targets.Remove(rid);
            foreach (string pack in target.Select(p=>p.Key).Where(k=>k.StartsWith("runtimepack.")).ToArray()) {
                target.Remove(pack);
                libraries.Remove(pack);
            }
            foreach (var entry in target) {
                if (entry.Value["dependencies"] is not JsonObject deps) continue;
                foreach (string key in deps.Select(p=>p.Key).Where(k=>k.StartsWith("runtimepack.")).ToArray()) deps.Remove(key);
            }
            string mac = rid.Replace("linux-x64","osx-arm64");
            doc["runtimeTarget"]["name"] = mac;
            targets[mac] = target;
            target["GameBridge/1.0.0"] = JsonNode.Parse("""{"runtime":{"GameBridge.dll":{}}}""");
            libraries["GameBridge/1.0.0"] = JsonNode.Parse("""{"type":"project","serviceable":false,"sha512":""}""");
        }
        bytes = System.Text.Encoding.UTF8.GetBytes(doc.ToJsonString());
    }
    using var dest = new FileStream(Path.Combine(output,file),FileMode.CreateNew,FileAccess.Write);
    dest.Write(bytes);
}
if (!File.Exists(Path.Combine(output,name+".dll")) || !File.Exists(Path.Combine(output,name+".runtimeconfig.json")))
    throw new InvalidDataException("Missing main files");
