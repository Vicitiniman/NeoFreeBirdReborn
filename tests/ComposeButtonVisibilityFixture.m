void BHTRefreshComposeButtonVisibility(void);
BOOL BHTComposeButtonRequestedHidden(UIView* button, BOOL nativeHidden);
@interface TFNFloatingActionButton : UIView @end
@implementation TFNFloatingActionButton
- (void)setHidden:(BOOL)hidden { [super setHidden:BHTComposeButtonRequestedHidden(self, hidden)]; }
@end
@interface BHTComposeOwnerFixture : NSObject
@property(nonatomic, strong) TFNFloatingActionButton* floatingActionButton;
@end
@implementation BHTComposeOwnerFixture @end

@interface BHTGlassAccessoryFixture : UIView
@property(nonatomic) BOOL floating;
@property(nonatomic) BOOL post;
@property(nonatomic) NSUInteger hiddenWrites;
@end
@implementation BHTGlassAccessoryFixture
- (void)setHidden:(BOOL)hidden {
    self.hiddenWrites++;
    [super setHidden:BHTComposeButtonRequestedHidden(self, hidden)];
}
@end

static BOOL BHTIsGlassFloatingHost(UIView* host) { return ((BHTGlassAccessoryFixture*)host).floating; }
static BOOL BHTHasGlassPostAction(UIView* host) { return ((BHTGlassAccessoryFixture*)host).post; }
