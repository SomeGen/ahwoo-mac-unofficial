using System;
using System.IO;
using System.Diagnostics;
using System.Reflection;
using Ahwoo.Bootstrapper.Contracts;
using AhwooDesktopClient.Services;

var create = typeof(ProcessLauncher).GetMethod("CreateStartInfo", BindingFlags.NonPublic | BindingFlags.Static);
var root = Path.GetFullPath("..", AppContext.BaseDirectory);
var games = Path.Combine(root, "home/Games/Ahwoo");
var torpedia = Path.Combine(games, "Torpedia/Torpedia.exe");
var ksa = Path.Combine(games, "Kitten Space Agency/KSA.exe");
foreach (var file in new[]{torpedia, ksa, torpedia+".old", ksa+".old", Path.Combine(games,"Kitten Space Agency/KSA"),
                           Path.Combine(root,"other/Torpedia.exe"), Path.Combine(games,"other/KSA.exe")})
{
    var command = file == torpedia ? "Play Torpedia.command" : file == ksa ? "Play KSA.command" : null;
    var expected = command == null ? file : Path.GetFullPath("../Ahwoo-Mac/" + command, root);
    var dir = Path.GetDirectoryName(file);
    var request = new ProcessLaunchRequest(file,dir);
    var start = (ProcessStartInfo)create.Invoke(null,new object[]{request});
    if (start.FileName != expected || start.WorkingDirectory!=dir || start.UseShellExecute)
        throw new Exception("Unexpected launch request");
    if (command != null && !File.Exists(expected)) throw new Exception("Missing " + command);
}
if (args.Length==0 && !File.Exists(torpedia) && !File.Exists(ksa)) throw new Exception("Missing game");
Console.WriteLine("Verified the staged client's Play routing and unchanged handling for other paths.");
var paths = new AppPathsProvider(DirectoryProvider.GetForOS());
// macOS may return /tmp for a directory staged below /private/tmp.
static string Canonical(string path) => path.StartsWith("/private/tmp/",StringComparison.Ordinal) ? path[8..] : path;
if (paths.GamesDir != Path.Combine(root,"home/Games/Ahwoo") ||
    Canonical(paths.ConfigDir) != Canonical(Path.Combine(root,"home/Library/Application Support/Ahwoo/Config")))
    throw new Exception("Unexpected game or settings path");
Console.WriteLine("Verified the isolated Ahwoo config and game paths.");
