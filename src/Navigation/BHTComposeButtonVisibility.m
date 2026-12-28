#import "BHTComposeButtonVisibility.h"
#import "Core/BHTSettings.h"
#import "Compatibility/BHTHostCompatibility.h"
#import <objc/runtime.h>
#import <objc/message.h>

@interface BHTGlassNavigationRuntime : NSObject
+ (BOOL)isFloatingAccessory:(id)host;
+ (BOOL)hasPostAction:(id)host;
@end

static BOOL BHTIsGlassFloatingHost(UIView* host) {
    return BHTIsSupportedHost() && [BHTGlassNavigationRuntime isFloatingAccessory:host];
}

static BOOL BHTHasGlassPostAction(UIView* host) {
    return [BHTGlassNavigationRuntime hasPostAction:host];
}

@interface BHTComposeVisibilityState : NSObject
@property(nonatomic, weak) id owner;
@property(nonatomic) BOOL nativeHidden;
@property(nonatomic) BOOL nativeInteraction;
@property(nonatomic) BOOL nativeAccessibilityHidden;
@property(nonatomic) BOOL applying;
@property(nonatomic) BOOL forcedHidden;
@property(nonatomic) BOOL glassHost;
@end
@implementation BHTComposeVisibilityState @end
static char BHTComposeVisibilityKey;
static NSHashTable* BHTComposeButtonOwners;
static NSHashTable<UIView*>* BHTGlassFloatingHosts;
static char BHTUnrelatedAccessoryKey;
static NSUInteger BHTGlassComposeMatches;

static void BHTStartComposeTracking(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        BHTComposeButtonOwners = [NSHashTable weakObjectsHashTable];
        BHTGlassFloatingHosts = [NSHashTable weakObjectsHashTable];
        [NSNotificationCenter.defaultCenter addObserverForName:BHTSettingsProfileDidApplyNotification object:nil
            queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification* note) { BHTRefreshComposeButtonVisibility(); }];
    });
}

static UIView* BHTComposeButtonForOwner(id owner) {
    SEL selector = NSSelectorFromString(@"floatingActionButton");
    Method method = class_getInstanceMethod([owner class], selector);
    char type[16] = {0};
    if (!method || method_getNumberOfArguments(method) != 2) return nil;
    method_getReturnType(method, type, sizeof(type));
    if (type[0] != '@') return nil;
    id button = ((id (*)(id, SEL))objc_msgSend)(owner, selector);
    Class native = NSClassFromString(@"TFNFloatingActionButton");
    return native && [button isKindOfClass:native] ? button : nil;
}

BOOL BHTComposeButtonRequestedHidden(UIView* button, BOOL nativeHidden) {
    BHTComposeVisibilityState* state = objc_getAssociatedObject(button, &BHTComposeVisibilityKey);
    if (!state || state.applying || !state.forcedHidden) return nativeHidden;
    if (!state.glassHost && (!state.owner || BHTComposeButtonForOwner(state.owner) != button)) return nativeHidden;
    // Remember native changes while suppressed, including a deliberate hide
    // when leaving a timeline. Disabling the switch respects the latest one.
    state.nativeHidden = nativeHidden;
    return YES;
}

static void BHTApplyComposeVisibility(UIView* button, BHTComposeVisibilityState* state, BOOL hide) {
    if (state.applying || (!hide && !state.forcedHidden)) return;
    if (hide && !state.forcedHidden) {
        state.nativeHidden = button.hidden;
        state.nativeInteraction = button.userInteractionEnabled;
        state.nativeAccessibilityHidden = button.accessibilityElementsHidden;
        if (state.glassHost) BHTGlassComposeMatches++;
    }
    state.forcedHidden = hide;
    state.applying = YES;
    @try {
        BOOL hidden = hide || state.nativeHidden;
        BOOL interactive = !hide && state.nativeInteraction;
        BOOL inaccessible = hide || state.nativeAccessibilityHidden;
        if (button.hidden != hidden) button.hidden = hidden;
        if (button.userInteractionEnabled != interactive) button.userInteractionEnabled = interactive;
        if (button.accessibilityElementsHidden != inaccessible) button.accessibilityElementsHidden = inaccessible;
    } @finally { state.applying = NO; }
}

void BHTTrackComposeButtonOwner(id owner) {
    if (!NSThread.isMainThread || !owner) return;
    BHTStartComposeTracking();
    [BHTComposeButtonOwners addObject:owner];
    UIView* button = BHTComposeButtonForOwner(owner);
    if (!button) return;
    BHTComposeVisibilityState* state = objc_getAssociatedObject(button, &BHTComposeVisibilityKey);
    if (!state) {
        state = [BHTComposeVisibilityState new];
        objc_setAssociatedObject(button, &BHTComposeVisibilityKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    state.owner = owner;
    BHTApplyComposeVisibility(button, state, [BHTSettings boolForKey:@"hide_compose_button"]);
}

void BHTTrackGlassComposeHost(UIView* host) {
    if (!NSThread.isMainThread || !host || objc_getAssociatedObject(host, &BHTUnrelatedAccessoryKey)) return;
    BHTComposeVisibilityState* state = objc_getAssociatedObject(host, &BHTComposeVisibilityKey);
    if (state.applying) return;
    if (!host.window) {
        if (state.glassHost) {
            BHTApplyComposeVisibility(host, state, NO);
            [BHTGlassFloatingHosts removeObject:host];
            objc_setAssociatedObject(host, &BHTComposeVisibilityKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return;
    }
    if (!state) {
        // The accessory ID is fixed for the host's lifetime. The action can
        // change when switching tabs, so only cache the ID classification.
        if (!BHTIsGlassFloatingHost(host)) {
            objc_setAssociatedObject(host, &BHTUnrelatedAccessoryKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            return;
        }
        BHTStartComposeTracking();
        state = [BHTComposeVisibilityState new];
        state.glassHost = YES;
        objc_setAssociatedObject(host, &BHTComposeVisibilityKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [BHTGlassFloatingHosts addObject:host];
    }
    BOOL hide = [BHTSettings boolForKey:@"hide_compose_button"] && BHTHasGlassPostAction(host);
    BHTApplyComposeVisibility(host, state, hide);
}

void BHTRefreshComposeButtonLayout(void) {
    if (!NSThread.isMainThread) { dispatch_async(dispatch_get_main_queue(), ^{ BHTRefreshComposeButtonLayout(); }); return; }
    SEL selector = NSSelectorFromString(@"_t1_layoutFloatingActionButton");
    for (id owner in BHTComposeButtonOwners.allObjects) {
        Method method = class_getInstanceMethod([owner class], selector);
        char result[16] = {0};
        if (!method || method_getNumberOfArguments(method) != 2) continue;
        method_getReturnType(method, result, sizeof(result));
        if (result[0] == 'B' || result[0] == 'c') ((BOOL (*)(id, SEL))objc_msgSend)(owner, selector);
    }
}

void BHTRefreshComposeButtonVisibility(void) {
    if (!NSThread.isMainThread) { dispatch_async(dispatch_get_main_queue(), ^{ BHTRefreshComposeButtonVisibility(); }); return; }
    for (id owner in BHTComposeButtonOwners.allObjects) BHTTrackComposeButtonOwner(owner);
    for (UIView* host in BHTGlassFloatingHosts.allObjects) BHTTrackGlassComposeHost(host);
    BHTRefreshComposeButtonLayout();
}

NSDictionary* BHTComposeButtonVisibilityDiagnostics(void) {
    if (!NSThread.isMainThread) {
        __block NSDictionary* result;
        dispatch_sync(dispatch_get_main_queue(), ^{ result = BHTComposeButtonVisibilityDiagnostics(); });
        return result;
    }
    NSUInteger hidden = 0;
    for (UIView* host in BHTGlassFloatingHosts.allObjects) {
        BHTComposeVisibilityState* state = objc_getAssociatedObject(host, &BHTComposeVisibilityKey);
        if (state.forcedHidden && host.hidden) hidden++;
    }
    return @{@"glassFloatingHosts": @(BHTGlassFloatingHosts.allObjects.count),
        @"glassSuppressedHosts": @(hidden), @"glassSuppressionCount": @(BHTGlassComposeMatches),
        @"hiddenByPreference": @([BHTSettings boolForKey:@"hide_compose_button"]),
        @"scopedToMainComposeOwner": @YES, @"registeredOwners": @(BHTComposeButtonOwners.allObjects.count)};
}
