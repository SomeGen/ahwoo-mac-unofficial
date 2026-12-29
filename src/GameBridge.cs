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
        var games = GamesDirectory();
        if (start.FileName == Path.Combine(games, "Torpedia/Torpedia.exe"))
            start.FileName = Path.GetFullPath("../Ahwoo-Mac/Play Torpedia.command", root);
        else if (start.FileName == Path.Combine(games, "Kitten Space Agency/KSA.exe"))
            start.FileName = Path.GetFullPath("../Ahwoo-Mac/Play KSA.command", root);
        return start;
    }
}
