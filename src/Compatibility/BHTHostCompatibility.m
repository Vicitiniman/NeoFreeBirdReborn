#import "BHTHostCompatibility.h"
#include <string.h>

NSString* const BHTTargetAppVersion = @"12.55";
NSString* const BHTTargetAppBuild = @"55";

BOOL BHTHostVersionIsSupported(NSString* version, NSString* build) {
    return [version isKindOfClass:NSString.class] &&
           [build isKindOfClass:NSString.class] &&
           [version isEqualToString:BHTTargetAppVersion] &&
           [build isEqualToString:BHTTargetAppBuild];
}

BOOL BHTIsSupportedHost(void) {
    // Bundle metadata is immutable for the lifetime of the host process.
    // This check also runs in scrolling, layout and media hooks.
    static dispatch_once_t once;
    static BOOL supported;
    dispatch_once(&once, ^{
        NSBundle* bundle = NSBundle.mainBundle;
        supported = BHTHostVersionIsSupported(
            [bundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"],
            [bundle objectForInfoDictionaryKey:@"CFBundleVersion"]);
    });
    return supported;
}

BOOL BHTAccountRemovalMethodIsSupported(Method method) {
    if (!method) return NO;
    NSMethodSignature* signature =
        [NSMethodSignature signatureWithObjCTypes:method_getTypeEncoding(method)];
    return signature.numberOfArguments == 5 &&
           strcmp(signature.methodReturnType, "v") == 0 &&
           [signature getArgumentTypeAtIndex:2][0] == '@' &&
           strcmp([signature getArgumentTypeAtIndex:3], "q") == 0 &&
           strcmp([signature getArgumentTypeAtIndex:4], "@?") == 0;
}

BOOL BHTAccountLoginEntryMethodIsSupported(Method method) {
    if (!method || method_getNumberOfArguments(method) != 2) return NO;
    char result[8] = {0};
    method_getReturnType(method, result, sizeof(result));
    return strcmp(result, "v") == 0;
}
