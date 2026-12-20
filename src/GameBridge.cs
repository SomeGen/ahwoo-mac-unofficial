using System;
using System.Diagnostics;
using System.IO;

public static class GameBridge
{
    public static string GamesDirectory() => Path.GetFullPath("../home/Games/Ahwoo", AppContext.BaseDirectory);

    // Run after the client's install-root and file checks. Leave other titles alone.
    public static ProcessStartInfo Configure(ProcessStartInfo start)
    {
        var root = Path.GetFullPath("..", AppContext.BaseDirectory);
        var game = Path.Combine(GamesDirectory(), "Torpedia/Torpedia.exe");
        if (start.FileName == game)
            start.FileName = Path.GetFullPath("../Ahwoo-Mac/Play Torpedia.command", root);
        return start;
    }
}
