#import <UIKit/UIKit.h>
#import "AwemeHeaders.h"

NS_ASSUME_NONNULL_BEGIN

@interface DYYYUtils : NSObject

+ (UIWindow *)getActiveWindow;
+ (UIViewController *)topView;
+ (UIViewController *)firstAvailableViewControllerFromView:(UIView *)view;
+ (void)showToast:(NSString *)text;
+ (BOOL)isDarkMode;

@end

NS_ASSUME_NONNULL_END
