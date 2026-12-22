#import "DYYYUtils.h"
#import <UIKit/UIKit.h>
#import <os/log.h>
#import <stdarg.h>
#import <unistd.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import "AwemeHeaders.h"

static NSString *DYYYRuntimeLogFilePath(void) {
    static NSString *logPath = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
      NSString *logsDirectory = [NSTemporaryDirectory() stringByAppendingPathComponent:@"DYYYLogs"];
      [[NSFileManager defaultManager] createDirectoryAtPath:logsDirectory
                                withIntermediateDirectories:YES
                                                 attributes:nil
                                                      error:nil];
      logPath = [logsDirectory stringByAppendingPathComponent:@"runtime.log"];
    });
    return logPath;
}

void DYYYNSLog(NSString *format, ...) {
    if (format.length == 0) {
        return;
    }

    va_list args;
    va_start(args, format);
    NSString *message = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);

    if (message.length == 0) {
        return;
    }

    static os_log_t dyyyLogger = nil;
    static dispatch_once_t loggerOnceToken;
    dispatch_once(&loggerOnceToken, ^{
      dyyyLogger = os_log_create("com.dyyy.tweak", "runtime");
    });
    os_log_with_type(dyyyLogger, OS_LOG_TYPE_DEFAULT, "%{public}@", message);

    const char *stderrMessage = message.UTF8String;
    if (stderrMessage) {
        fprintf(stderr, "%s\n", stderrMessage);
        fflush(stderr);
    }

    static dispatch_queue_t logQueue = nil;
    static dispatch_once_t queueOnceToken;
    dispatch_once(&queueOnceToken, ^{
      logQueue = dispatch_queue_create("com.dyyy.runtime-log.queue", DISPATCH_QUEUE_SERIAL);
    });

    dispatch_async(logQueue, ^{
      @autoreleasepool {
          NSString *line = [NSString stringWithFormat:@"[%@][pid:%d] %@\n", [NSDate date], getpid(), message];
          NSData *lineData = [line dataUsingEncoding:NSUTF8StringEncoding];
          if (lineData.length == 0) {
              return;
          }

          NSString *logPath = DYYYRuntimeLogFilePath();
          NSFileManager *fileManager = [NSFileManager defaultManager];
          if (![fileManager fileExistsAtPath:logPath]) {
              [fileManager createFileAtPath:logPath contents:nil attributes:nil];
          }

          NSFileHandle *fileHandle = [NSFileHandle fileHandleForWritingAtPath:logPath];
          if (!fileHandle) {
              return;
          }
          @try {
              [fileHandle seekToEndOfFile];
              [fileHandle writeData:lineData];
          } @catch (NSException *exception) {
          }
          [fileHandle closeFile];
      }
    });
}

@implementation DYYYUtils

+ (UIWindow *)getActiveWindow {
    UIWindow *fallbackWindow = [UIApplication sharedApplication].keyWindow ?: [UIApplication sharedApplication].delegate.window ?: [UIApplication sharedApplication].windows.firstObject;

    if (@available(iOS 13.0, *)) {
        UIWindowScene *activeScene = nil, *inactiveScene = nil;
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]]) {
                UISceneActivationState state = scene.activationState;
                if (state == UISceneActivationStateForegroundActive) {
                    activeScene = (UIWindowScene *)scene;
                    break;
                } else if (state == UISceneActivationStateForegroundInactive) {
                    if (inactiveScene == nil) {
                        inactiveScene = (UIWindowScene *)scene;
                    }
                }
            }
        }

        UIWindowScene *targetScene = activeScene ?: inactiveScene;
        if (targetScene) {
            if (@available(iOS 15.0, *)) {
                return targetScene.keyWindow ?: targetScene.windows.firstObject ?: fallbackWindow;
            } else {
                UIWindow *firstVisibleWindow = nil;

                for (UIWindow *window in targetScene.windows) {
                    if (window.isKeyWindow) {
                        return window;
                    } else if (firstVisibleWindow == nil && !window.isHidden && window.rootViewController) {
                        firstVisibleWindow = window;
                    }
                }

                return firstVisibleWindow ?: targetScene.windows.firstObject ?: fallbackWindow;
            }
        }
    }

    return fallbackWindow;
}

+ (UIViewController *)topView {
    UIWindow *window = [self getActiveWindow];
    if (!window)
        return nil;

    UIViewController *topViewController = window.rootViewController;
    while (topViewController.presentedViewController) {
        topViewController = topViewController.presentedViewController;
    }
    return topViewController;
}

+ (UIViewController *)firstAvailableViewControllerFromView:(UIView *)view {
    UIResponder *responder = view;
    while ((responder = [responder nextResponder])) {
        if ([responder isKindOfClass:[UIViewController class]]) {
            return (UIViewController *)responder;
        }
    }
    return nil;
}

+ (void)showToast:(NSString *)text {
    Class toastClass = NSClassFromString(@"DUXToast");
    if (toastClass && [toastClass respondsToSelector:@selector(showText:)]) {
        [toastClass performSelector:@selector(showText:) withObject:text];
    }
}

+ (BOOL)isDarkMode {
    Class themeManagerClass = NSClassFromString(@"AWEUIThemeManager");
    if (!themeManagerClass) {
        return NO;
    }

    SEL isLightThemeSEL = NSSelectorFromString(@"isLightTheme");
    if ([themeManagerClass respondsToSelector:isLightThemeSEL]) {
        BOOL isLightTheme = ((BOOL (*)(id, SEL))objc_msgSend)(themeManagerClass, isLightThemeSEL);
        return !isLightTheme;
    }

    id themeManager = nil;
    SEL sharedManagerSEL = NSSelectorFromString(@"sharedManager");
    SEL sharedInstanceSEL = NSSelectorFromString(@"sharedInstance");
    if ([themeManagerClass respondsToSelector:sharedManagerSEL]) {
        themeManager = [themeManagerClass performSelector:sharedManagerSEL];
    } else if ([themeManagerClass respondsToSelector:sharedInstanceSEL]) {
        themeManager = [themeManagerClass performSelector:sharedInstanceSEL];
    }

    if (themeManager) {
        if ([themeManager respondsToSelector:isLightThemeSEL]) {
            BOOL isLightTheme = ((BOOL (*)(id, SEL))objc_msgSend)(themeManager, isLightThemeSEL);
            return !isLightTheme;
        }

        @try {
            id lightThemeValue = [themeManager valueForKey:@"isLightTheme"];
            if ([lightThemeValue respondsToSelector:@selector(boolValue)]) {
                return ![lightThemeValue boolValue];
            }
        } @catch (NSException *exception) {
        }
    }

    return NO;
}

@end
