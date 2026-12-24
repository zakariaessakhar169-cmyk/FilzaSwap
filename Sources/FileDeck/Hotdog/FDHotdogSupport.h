#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
void wq_log(NSString *format, ...) NS_FORMAT_FUNCTION(1,2);
NSString *wq_log_text(void);
NSString *WQLocalized(NSString *key);
NSString *WQLocalizedFormat(NSString *key, ...) NS_FORMAT_FUNCTION(1,2);
static inline NSString *_Nullable WQSiriClientBundleID(NSString *_Nullable applicationIdentifier, NSString *_Nullable signingIdentifier) {
    if (applicationIdentifier.length) {
        NSRange dot=[applicationIdentifier rangeOfString:@"."];
        if (dot.location==NSNotFound) return applicationIdentifier;
        NSString *bundle=[applicationIdentifier substringFromIndex:NSMaxRange(dot)];
        return bundle.length ? bundle : nil;
    }
    return signingIdentifier.length ? signingIdentifier : nil;
}
static inline BOOL WQSiriIDLooksLikeSignulous(NSString *_Nullable bundleID) {
    if (!bundleID.length) return NO;
    NSRegularExpression *re=[NSRegularExpression regularExpressionWithPattern:@"^app\\.[a-z]+[0-9]+\\.[a-z]+[0-9]+$" options:0 error:nil];
    return [re firstMatchInString:bundleID options:0 range:NSMakeRange(0,bundleID.length)] != nil;
}
int fd_sandbox_extension_release(int64_t handle);
NS_ASSUME_NONNULL_END
