@class UIViewController;
@interface UINavigationController : NSObject
@property(nonatomic, copy) NSArray<UIViewController*>* viewControllers;
@end
@implementation UINavigationController @end
@interface UIViewController : NSObject
@property(nonatomic, strong) UINavigationController* navigationController;
@property(nonatomic, weak) UIViewController* parentViewController;
@end
@implementation UIViewController @end
