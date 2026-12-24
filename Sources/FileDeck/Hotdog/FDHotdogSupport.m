#import "FDHotdogSupport.h"
#import <dlfcn.h>
static NSMutableArray<NSString *> *FDLogLines(void){ static NSMutableArray *lines; static dispatch_once_t once; dispatch_once(&once,^{lines=[NSMutableArray array];}); return lines; }
void wq_log(NSString *format, ...){
    va_list ap; va_start(ap,format); NSString *msg=[[NSString alloc] initWithFormat:format arguments:ap]; va_end(ap);
    NSString *line=[NSString stringWithFormat:@"%@ %@", [NSDate date], msg ?: @""];
    NSLog(@"[FileDeck hotd0g] %@", msg);
    @synchronized(FDLogLines()){ [FDLogLines() addObject:line]; while(FDLogLines().count>500)[FDLogLines() removeObjectAtIndex:0]; }
}
NSString *wq_log_text(void){ @synchronized(FDLogLines()){ return [FDLogLines() componentsJoinedByString:@"\n"]; } }
NSString *WQLocalized(NSString *key){ return key ?: @""; }
NSString *WQLocalizedFormat(NSString *key, ...){ va_list ap; va_start(ap,key); NSString *s=[[NSString alloc] initWithFormat:key ?: @"" arguments:ap]; va_end(ap); return s ?: @""; }
int fd_sandbox_extension_release(int64_t handle){
    if(handle<0) return -1;
    typedef int (*release_fn)(int64_t); static release_fn fn; static dispatch_once_t once;
    dispatch_once(&once,^{ fn=(release_fn)dlsym(RTLD_DEFAULT,"sandbox_extension_release"); });
    return fn ? fn(handle) : -1;
}
