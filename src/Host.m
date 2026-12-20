#import <Cocoa/Cocoa.h>
#import <dlfcn.h>
#import <sys/stat.h>

struct init_args {size_t size; const char *host_path; const char *dotnet_root;};
typedef int (*initialize_fn)(int,const char **,const struct init_args *,void **);
typedef int (*run_fn)(void *);
static int problem(NSString *msg) {
    fprintf(stderr,"%s\n",msg.UTF8String);
    NSAlert *a=[[NSAlert alloc] init];
    a.messageText=@"Ahwoo could not start";
    a.informativeText=msg;
    [a runModal];
    return 1;
}
static void env(const char *name,NSString *value) {setenv(name,value.fileSystemRepresentation,1);}
int main(int argc, const char **argv) {
 @autoreleasepool {
    umask(0077);
    NSString *exe=NSBundle.mainBundle.executablePath;
    NSString *base=[NSBundle.mainBundle.bundlePath.stringByDeletingLastPathComponent stringByAppendingPathComponent:@".ahwoo-mac"];
    NSString *dotnet=[base stringByAppendingPathComponent:@"dotnet"];
    NSString *home=[base stringByAppendingPathComponent:@"home"];
    NSString *cwd=[base stringByAppendingPathComponent:@"client"];
    NSString *mainDLL=[cwd stringByAppendingPathComponent:@"ahwoo_client.dll"];
    if(chdir(cwd.fileSystemRepresentation)!=0 || ![NSFileManager.defaultManager fileExistsAtPath:mainDLL])
        return problem(@"Keep Ahwoo.app beside its .ahwoo-mac folder.");
    // Keep the user's HOME for macOS Keychain, isolate Ahwoo's Library folder.
    env("CFFIXED_USER_HOME",home);
    env("XDG_CONFIG_HOME",[home stringByAppendingPathComponent:@"config"]);
    env("XDG_STATE_HOME",[home stringByAppendingPathComponent:@"state"]);
    env("XDG_RUNTIME_DIR",[home stringByAppendingPathComponent:@"run"]);
    env("XDG_DATA_HOME",[home stringByAppendingPathComponent:@"data"]);
    env("TMPDIR",[base stringByAppendingString:@"/tmp/"]);
    env("AHWOO_BOOTSTRAPPER_PATH",exe);
    env("AHWOO_LAUNCHED_VIA_BOOTSTRAPPER",@"1");
    env("AHWOO_CM_CREDENTIAL_STORE",@"keychain");
    env("DOTNET_ROOT",dotnet);
    env("DOTNET_CLI_TELEMETRY_OPTOUT",@"1");
    NSString *fx=[dotnet stringByAppendingPathComponent:@"host/fxr/10.0.16/libhostfxr.dylib"];
    void *lib=dlopen(fx.fileSystemRepresentation,RTLD_NOW|RTLD_LOCAL);
    if(!lib)return problem(@"The local .NET runtime could not be loaded.");
    initialize_fn init=(initialize_fn)dlsym(lib,"hostfxr_initialize_for_dotnet_command_line");
    run_fn run=(run_fn)dlsym(lib,"hostfxr_run_app");
    if(!init||!run)return problem(@"The .NET host interface is unavailable.");
    struct init_args cfg={sizeof(cfg),exe.fileSystemRepresentation,dotnet.fileSystemRepresentation};
    void *context=NULL;
    const char *args[]={mainDLL.fileSystemRepresentation};
    int rc=init(1,args,&cfg,&context);
    if(rc!=0||!context)return problem([NSString stringWithFormat:@"Runtime initialisation failed (%x).",rc]);
    if(argc==2 && !strcmp(argv[1],"--check")) {puts("Ahwoo: local ARM64 runtime initialized");return 0;}
    int result=run(context);
    return result;
 }
}
