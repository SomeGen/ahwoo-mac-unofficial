using System;
using System.IO;
using System.Text.Json;
using System.Threading;
using System.Diagnostics;
using Ahwoo.Bootstrapper.Contracts;

var dirs = DirectoryProvider.GetForOS();
Console.WriteLine($"Client: {dirs.DataDir}\nState: {dirs.StateDir}\nConfig: {dirs.ConfigDir}");
if(args.Length==0) return 0;
var root=Path.TrimEndingDirectorySeparator(AppContext.BaseDirectory);
var start=new ProcessStartInfo {UseShellExecute=false,ArgumentList={"--install-root",root,"--serve-once"}};
start.FileName=Environment.ProcessPath;
start.ArgumentList.Insert(0,Path.Combine(root,"Service","ahwoo_service.dll"));
start.RedirectStandardOutput=start.RedirectStandardError=false;
using var service=Process.Start(start);
try {
    using var deadline=new CancellationTokenSource(TimeSpan.FromMinutes(8));
    using var pipe=UpdateServicePipe.CreateClient(PipeConstants.PipeName);
    await pipe.ConnectAsync(15000,deadline.Token);

    using var reader=new StreamReader(pipe);
    var request=JsonSerializer.Serialize(new UpdateRequestMessage{InstallBaseDirectory=dirs.DataDir});
    await pipe.WriteAsync(System.Text.Encoding.UTF8.GetBytes(request+"\n"),deadline.Token);
    while(await reader.ReadLineAsync(deadline.Token) is string line) {
        var message=UpdateServicePipe.TryParseMessage(line);
        if(message?.Type==PipeMessageType.Complete){Console.WriteLine("Installed: "+message.ResolvedExecutablePath);return 0;}
        if(message?.Type==PipeMessageType.Error){Console.Error.WriteLine(message.ErrorMessage);return 1;}
        if(message?.Type==PipeMessageType.Ack) Console.WriteLine("Checking the official Linux desktop package");
    }
    return 1;
} finally {
    if(!service.WaitForExit(5000))service.Kill();
}
