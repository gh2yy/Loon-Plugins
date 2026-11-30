// WCBubble.m — 独立小插件 v1.0 (2026-11-30)：把 iPhone 微信深色模式下的
// 聊天气泡颜色换成 Mac 微信深色模式的配色（夏超 2026-11-30 截图实测）：
//   自己气泡 #37D18C（iPhone 深色原本约 #27B561）
//   对方气泡 #2F2F30（iPhone 深色原本 #2C2C2C，接近、按 Mac 值统一）
// 做法：钩 WCColorMgr 的 getColor: / getColorValueForName:，仅当系统为
// 深色外观时，把下列气泡 token 的返回值换成目标色，其余全部透传。
// 与 WCBlack 无关：不注册设置页、不动背景、不碰分割线。浅色模式不生效。
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <os/log.h>

static os_log_t WBLog(void) {
    static os_log_t l;
    static dispatch_once_t o;
    dispatch_once(&o, ^{ l = os_log_create("com.nova.wcbubble", "v1.0"); });
    return l;
}

static UIColor *gSelfColor = nil;   // #37D18C，故意不释放（进程级单例）
static UIColor *gOtherColor = nil;  // #2F2F30
static NSDictionary *gNameMap = nil;

static BOOL WBDark(void) {
    return [UITraitCollection currentTraitCollection].userInterfaceStyle == UIUserInterfaceStyleDark;
}

static IMP gOrigGetColor = NULL, gOrigGetColorValue = NULL;

static UIColor *WB_WCColorMgr_getColor(id self, SEL _cmd, id name) {
    UIColor *orig = ((UIColor *(*)(id, SEL, id))gOrigGetColor)(self, _cmd, name);
    if (!name || !WBDark()) return orig;
    UIColor *c = gNameMap[name];
    return c ?: orig;
}

static id WB_WCColorMgr_getColorValue(id self, SEL _cmd, id name) {
    id orig = ((id (*)(id, SEL, id))gOrigGetColorValue)(self, _cmd, name);
    if (!name || !WBDark()) return orig;
    UIColor *c = gNameMap[name];
    if (!c) return orig;
    // 值路的返回是 "#浅色,#深色" 配对串：两格都写目标色，深色下取哪格都对。
    return (c == gSelfColor) ? @"#37D18C,#37D18C" : @"#2F2F30,#2F2F30";
}

static IMP WBSwap(Class cls, SEL sel, IMP ni) {
    if (!cls) return NULL;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return NULL;
    return method_setImplementation(m, ni);
}

static int gRetries = 0;
static void WBInstall(void) {
    Class mgr = NSClassFromString(@"WCColorMgr");
    if (!mgr) {
        if (++gRetries <= 30)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ WBInstall(); });
        return;
    }
    if (!gSelfColor) {
        gSelfColor = [[UIColor colorWithRed:0x37 / 255.0 green:0xD1 / 255.0 blue:0x8C / 255.0 alpha:1.0] retain];
        gOtherColor = [[UIColor colorWithRed:0x2F / 255.0 green:0x2F / 255.0 blue:0x30 / 255.0 alpha:1.0] retain];
        gNameMap = [[NSDictionary alloc] initWithObjectsAndKeys:
            gSelfColor, @"ChatRoom_Bubble_Text_Sender_Green",
            gSelfColor, @"ChatRoom_Bubble_Text_Sender_Green_HL",
            gSelfColor, @"ChatRoom_Bubble_Common_New_Sender",
            gSelfColor, @"ChatRoom_Bubble_Voice_Sender",
            gOtherColor, @"ChatRoom_Bubble_Text_Receiver_White",
            gOtherColor, @"ChatRoom_Bubble_Text_Receiver_White_HL",
            gOtherColor, @"ChatRoom_Bubble_Common_New_Receiver",
            gOtherColor, @"ChatRoom_Bubble_Voice_Receiver",
            nil];
    }
    if (!gOrigGetColor) gOrigGetColor = WBSwap(mgr, @selector(getColor:), (IMP)WB_WCColorMgr_getColor);
    if (!gOrigGetColorValue) gOrigGetColorValue = WBSwap(mgr, @selector(getColorValueForName:), (IMP)WB_WCColorMgr_getColorValue);
    if (gOrigGetColor && gOrigGetColorValue)
        os_log(WBLog(), "[WCBubble] v1.0 installed (Mac bubble colors in dark mode)");
}

__attribute__((constructor)) static void WBInit(void) {
    dispatch_async(dispatch_get_main_queue(), ^{ WBInstall(); });
}
