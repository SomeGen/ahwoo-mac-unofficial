using System;
using System.IO;
using System.Linq;
using Mono.Cecil;
using Mono.Cecil.Cil;

// Use Avalonia's managed frame clock on Macs without active display links.
using var resolver=new DefaultAssemblyResolver();
var output = args.Length == 1 ? args[0] : "client";
resolver.AddSearchDirectory(output);
resolver.AddSearchDirectory(Path.GetDirectoryName(typeof(object).Assembly.Location));
var options=new ReaderParameters{AssemblyResolver=resolver,InMemory=true};
using var av=ModuleDefinition.ReadModule("managed/ahwoo_client/Avalonia.Native.dll",options);
using var common=ModuleDefinition.ReadModule(Path.Combine(output,"Avalonia.Base.dll"),options);
var ctor=common.GetType("Avalonia.Rendering.DefaultRenderTimer").Methods.Single(x=>x.IsConstructor && x.Parameters.Count==1);
var init=av.Types.Single(t=>t.Name=="AvaloniaNativePlatform").Methods.Single(m=>m.Name=="DoInitialize");
var timer=init.Body.Instructions.Single(i=>i.OpCode==OpCodes.Newobj && ((MethodReference)i.Operand).DeclaringType.Name=="AvaloniaNativeRenderTimer");
var il=init.Body.GetILProcessor();
il.InsertBefore(timer,il.Create(OpCodes.Pop));
il.InsertBefore(timer,il.Create(OpCodes.Ldc_I4,60));
timer.Operand=av.ImportReference(ctor);
av.Write(Path.Combine(output,"Avalonia.Native.dll"));
Console.WriteLine("Staged Avalonia with the managed render timer.");

using var desktop=ModuleDefinition.ReadModule("managed/ahwoo_client/AhwooDesktopClient.dll",options);
using var bridge=ModuleDefinition.ReadModule(Path.Combine(output,"GameBridge.dll"),options);
var configure=bridge.GetType("GameBridge").Methods.Single(m=>m.Name=="Configure");
var create=desktop.GetType("AhwooDesktopClient.Services.ProcessLauncher").Methods.Single(m=>m.Name=="CreateStartInfo");
var end=create.Body.Instructions.Single(i=>i.OpCode==OpCodes.Ret);
var body=create.Body.GetILProcessor();
body.InsertBefore(end,body.Create(OpCodes.Call,desktop.ImportReference(configure)));
// Keep the game directory private even when HOME points at the login profile.
var paths = desktop.GetType("AhwooDesktopClient.Services.AppPathsProvider");
var pathsInit = paths.Methods.Single(m=>m.IsConstructor && !m.IsStatic);
var games = pathsInit.Body.Instructions.Single(i=>i.Operand is MethodReference r && r.Name=="get_GamesDir");
var getDir = bridge.GetType("GameBridge").Methods.Single(m=>m.Name=="GamesDirectory");
pathsInit.Body.GetILProcessor().InsertBefore(games,Instruction.Create(OpCodes.Pop));
games.OpCode = OpCodes.Call;
games.Operand = desktop.ImportReference(getDir);
desktop.Write(Path.Combine(output,"AhwooDesktopClient.dll"));
Console.WriteLine("Connected Torpedia to Wine and Windows KSA to its Mac launcher.");
