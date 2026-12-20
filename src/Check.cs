using System;
using System.IO;
using System.Diagnostics;
using System.Reflection;
using Ahwoo.Bootstrapper.Contracts;
using AhwooDesktopClient.Services;

var create = typeof(ProcessLauncher).GetMethod("CreateStartInfo", BindingFlags.NonPublic | BindingFlags.Static);
var root = Path.GetFullPath("..", AppContext.BaseDirectory);
var game = Path.Combine(root, "home/Games/Ahwoo/Torpedia/Torpedia.exe");
var command = Path.GetFullPath("../Ahwoo-Mac/Play Torpedia.command",root);
foreach (var file in new[]{game,game+".old",Path.Combine(root,"other/Torpedia.exe")})
{
    var dir = Path.GetDirectoryName(file);
    var request = new ProcessLaunchRequest(file,dir);
    var start = (ProcessStartInfo)create.Invoke(null,new object[]{request});
    if (start.FileName != (file==game ? command : file) || start.WorkingDirectory!=dir || start.UseShellExecute)
        throw new Exception("Unexpected launch request");
}
if (!File.Exists(command) || (args.Length==0 && !File.Exists(game))) throw new Exception("Missing game or script");
Console.WriteLine("Verified the staged client's Play routing and unchanged handling for other paths.");
var paths = new AppPathsProvider(DirectoryProvider.GetForOS());
// macOS may return /tmp for a directory staged below /private/tmp.
static string Canonical(string path) => path.StartsWith("/private/tmp/",StringComparison.Ordinal) ? path[8..] : path;
if (paths.GamesDir != Path.Combine(root,"home/Games/Ahwoo") ||
    Canonical(paths.ConfigDir) != Canonical(Path.Combine(root,"home/Library/Application Support/Ahwoo/Config")))
    throw new Exception("Unexpected game or settings path");
Console.WriteLine("Verified the isolated Ahwoo config and game paths.");
