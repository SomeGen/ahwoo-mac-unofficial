using System;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Security.Cryptography;

try
{
    Prepare(args);
}
catch (Exception error)
{
    Console.Error.WriteLine(error.Message);
    Environment.ExitCode = 1;
}

static void Prepare(string[] args)
{
    // Run with Ahwoo's Mac .NET runtime. Never load assemblies from the game here.
    var root = Path.GetFullPath("..", AppContext.BaseDirectory);
    var game = Path.Combine(root, "home/Games/Ahwoo/Kitten Space Agency");
    var manifests = Path.Combine(root, "home/Library/Application Support/Ahwoo/Manifests");
    var file = Path.Combine(manifests, "019f01fc-623a-773f-8d70-f0177b16a20c.adf");
    using var metadata = JsonDocument.Parse(File.ReadAllBytes(file));
    var install = metadata.RootElement;
    if (install.GetProperty("Target").GetString() != "Windows_x64" ||
        install.GetProperty("SyncInProgress").GetBoolean() || !File.Exists(Path.Combine(game, "KSA.exe")))
        throw new InvalidDataException("Wait for Ahwoo to finish installing Windows x64 KSA.");
    var build = install.GetProperty("Builds").EnumerateArray().Single(b =>
        b.GetProperty("InstallDirectory").GetString() == "Kitten Space Agency" &&
        b.GetProperty("ExecutablePath").GetString() == "KSA.exe");
    var version = build.GetProperty("UserDefinedVersion").GetString();
    if (version != args[0])
        throw new InvalidDataException($"KSA {version} needs a matching Mac port. This installer supports {args[0]}.");

    if (args.Length == 1)
    {
        using var stream = File.OpenRead(Path.Combine(game, "KSA.dll"));
        Console.WriteLine(build.GetProperty("Id").GetGuid() + "-" + Convert.ToHexString(SHA256.HashData(stream)));
        return;
    }

    // Stage only the game's managed assemblies. The port provides its own native
    // libraries and runtime. Passing Ahwoo's directory to port.sh would move it.
    using var deps = JsonDocument.Parse(File.ReadAllBytes(Path.Combine(game, "KSA.deps.json")));
    var target = deps.RootElement.GetProperty("runtimeTarget").GetProperty("name").GetString();
    if (target != ".NETCoreApp,Version=v10.0/win-x64") throw new InvalidDataException("Unexpected KSA runtime.");
    foreach (var package in deps.RootElement.GetProperty("targets").GetProperty(target).EnumerateObject())
    {
        if (package.Name.StartsWith("runtimepack.", StringComparison.Ordinal) ||
            !package.Value.TryGetProperty("runtime", out var assets)) continue;
        foreach (var asset in assets.EnumerateObject())
        {
            var name = Path.GetFileName(asset.Name);
            var source = Path.Combine(game, name);
            if (!name.EndsWith(".dll", StringComparison.OrdinalIgnoreCase) || File.ResolveLinkTarget(source, false) != null)
                throw new InvalidDataException("Unexpected KSA assembly " + name);
            File.Copy(source, Path.Combine(args[1], name));
        }
    }
}
