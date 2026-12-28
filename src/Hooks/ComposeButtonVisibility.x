#import "HookHelpers.h"
#import "Navigation/BHTComposeButtonVisibility.h"
#import "Navigation/BHTLiquidGlassDesign.h"
@interface TFNFloatingActionButton : UIView @end
@interface _TtC11XNavigation23TabBarAccessoryHostView : UIView @end
@interface _TtC11XNavigation25TabBarAccessoryButtonView : UIView @end

%hook T1TabbedAppNavigationViewController
- (CGRect)_t1_floatingActionButtonFrame {
    CGRect native = %orig;
    UIViewController* owner = (UIViewController*)self;
    return owner.isViewLoaded ? BHTGlassDockAvoidedComposeFrame(native, BHTGlassDockAvoidanceFrame(owner.view)) : native;
}
- (void)_t1_setUpFloatingActionButton {
    %orig;
    BHTTrackComposeButtonOwner(self);
}
- (void)_t1_configureActionButtonForContext:(id)context animated:(BOOL)animated {
    %orig;
    BHTTrackComposeButtonOwner(self);
}
%end

%hook TFNFloatingActionButton
- (void)setHidden:(BOOL)hidden {
    %orig(BHTComposeButtonRequestedHidden((UIView*)self, hidden));
}
%end

// The glass controller owns its own floating action. Its host also supplies
// the expanded hit area, so hide that surface together with its contents.
%hook _TtC11XNavigation23TabBarAccessoryHostView
- (void)didMoveToWindow {
    %orig;
    BHTTrackGlassComposeHost((UIView*)self);
}
- (void)setHidden:(BOOL)hidden {
    %orig(BHTComposeButtonRequestedHidden((UIView*)self, hidden));
}
%end

%hook _TtC11XNavigation25TabBarAccessoryButtonView
- (void)layoutSubviews {
    %orig;
    // A tab switch can reuse the host and change its action in place.
    UIView* view = (UIView*)self;
    if (!view.window) return;
    Class host = %c(_TtC11XNavigation23TabBarAccessoryHostView);
    UIView* parent = view.superview;
    for (NSUInteger depth = 0; parent && depth < 5; ++depth, parent = parent.superview) {
        if ([parent isKindOfClass:host]) {
            BHTTrackGlassComposeHost(parent);
            break;
        }
    }
}
%end
