#import <UIKit/UIKit.h>
FOUNDATION_EXPORT void BHTTrackComposeButtonOwner(id owner);
FOUNDATION_EXPORT void BHTTrackGlassComposeHost(UIView* host);
FOUNDATION_EXPORT BOOL BHTComposeButtonRequestedHidden(UIView* button, BOOL nativeHidden);
FOUNDATION_EXPORT void BHTRefreshComposeButtonVisibility(void);
FOUNDATION_EXPORT void BHTRefreshComposeButtonLayout(void);
FOUNDATION_EXPORT NSDictionary* BHTComposeButtonVisibilityDiagnostics(void);
