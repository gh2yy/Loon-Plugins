// WCBubble.m — 独立小插件 v1.2 (2026-11-30)：把 iPhone 微信深色模式下的
// 聊天气泡颜色换成 Mac 微信深色模式的配色（夏超 2026-11-30 截图实测）：
//   自己气泡 #37D18C（iPhone 深色原本约 #27B561）
//   对方气泡 #2F2F30（iPhone 深色原本 #2C2C2C，接近、按 Mac 值统一）
// 机制定案（静态反汇编 BubbleInfo/BubbleManager）：气泡是生成图——
// BubbleManager 按 token 色名建 BubbleInfo，getBubbleImage:isDarkMode:
// useCache: 是所有取图入口的唯一汇合点，内部 resolvedBubbleImage: 走
// 自己的取色服务（getColorByName:/chatBubbleGreen 等），不经 WCColorMgr
// 按名发色，所以 v1.0/v1.1 钩 WCColorMgr 两版全无变化。
// v1.2 改钩汇合点本身：原图照常生成，返回前按 bubbleName 把图的填充色
// 换成目标色（用原图 alpha 做遮罩，形状/圆角/小尾巴原样保留），仅深色、
// 仅文字/语音/新版普通气泡，红包/AA/礼物/遮罩类不动。与 WCBlack 无关。
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <os/log.h>

@interface WCBubbleAnchor : NSObject
@end
@implementation WCBubbleAnchor
@end

static os_log_t WBLog(void) {
    static os_log_t l;
    static dispatch_once_t o;
    dispatch_once(&o, ^{ l = os_log_create("com.nova.wcbubble", "v1.2"); });
    return l;
}

static UIColor *gSelfColor = nil;   // #37D18C，故意不释放（进程级单例）
static UIColor *gOtherColor = nil;  // #2F2F30
static NSSet *gSelfNames = nil, *gOtherNames = nil;
static NSMutableDictionary *gImgCache = nil;

static UIImage *WBRecolor(UIImage *img, UIColor *color) {
    CGSize size = img.size;
    if (size.width < 1 || size.height < 1) return img;
    UIGraphicsBeginImageContextWithOptions(size, NO, img.scale);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGRect rect = CGRectMake(0, 0, size.width, size.height);
    [color setFill];
    UIRectFill(rect);
    CGContextSetBlendMode(ctx, kCGBlendModeDestinationIn);
    [img drawInRect:rect];
    UIImage *out = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (!out) return img;
    return [out resizableImageWithCapInsets:img.capInsets resizingMode:img.resizingMode];
}

static IMP gOrigGetBubble = NULL;

static id WB_BubbleInfo_getBubbleImage(id self, SEL _cmd, id image, BOOL dark, BOOL useCache) {
    id orig = ((id (*)(id, SEL, id, BOOL, BOOL))gOrigGetBubble)(self, _cmd, image, dark, useCache);
    if (!orig || !dark) return orig;
    NSString *name = ((id (*)(id, SEL))objc_msgSend)(self, @selector(bubbleName));
    UIColor *target = nil;
    if (name) {
        if ([gSelfNames containsObject:name]) target = gSelfColor;
        else if ([gOtherNames containsObject:name]) target = gOtherColor;
        else return orig;
    } else {
        if (image) return orig;
        BOOL sender = ((BOOL (*)(id, SEL))objc_msgSend)(self, @selector(isSender));
        target = sender ? gSelfColor : gOtherColor;
    }
    NSUInteger position = ((NSUInteger (*)(id, SEL))objc_msgSend)(self, @selector(position));
    NSString *key = [NSString stringWithFormat:@"%@|%lu|%@", name ?: @"?", (unsigned long)position, NSStringFromCGSize([orig size])];
    @synchronized ([WCBubbleAnchor class]) {
        UIImage *hit = gImgCache[key];
        if (hit) return hit;
        UIImage *out = WBRecolor(orig, target);
        if (out) gImgCache[key] = out;
        return out ?: orig;
    }
}

static IMP WBSwap(Class cls, SEL sel, IMP ni) {
    if (!cls) return NULL;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return NULL;
    return method_setImplementation(m, ni);
}

static int gRetries = 0;
static void WBInstall(void) {
    Class info = NSClassFromString(@"BubbleInfo");
    if (!info) {
        if (++gRetries <= 30)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ WBInstall(); });
        return;
    }
    if (!gSelfColor) {
        gSelfColor = [[UIColor colorWithRed:0x37 / 255.0 green:0xD1 / 255.0 blue:0x8C / 255.0 alpha:1.0] retain];
        gOtherColor = [[UIColor colorWithRed:0x2F / 255.0 green:0x2F / 255.0 blue:0x30 / 255.0 alpha:1.0] retain];
        gSelfNames = [[NSSet alloc] initWithObjects:
            @"ChatRoom_Bubble_Text_Sender_Green", @"ChatRoom_Bubble_Text_Sender_Green_HL",
            @"ChatRoom_Bubble_Common_New_Sender", @"ChatRoom_Bubble_Voice_Sender", nil];
        gOtherNames = [[NSSet alloc] initWithObjects:
            @"ChatRoom_Bubble_Text_Receiver_White", @"ChatRoom_Bubble_Text_Receiver_White_HL",
            @"ChatRoom_Bubble_Common_New_Receiver", @"ChatRoom_Bubble_Voice_Receiver", nil];
        gImgCache = [[NSMutableDictionary alloc] init];
    }
    if (!gOrigGetBubble) gOrigGetBubble = WBSwap(info, @selector(getBubbleImage:isDarkMode:useCache:), (IMP)WB_BubbleInfo_getBubbleImage);
    if (gOrigGetBubble)
        os_log(WBLog(), "[WCBubble] v1.2 installed (recolor at BubbleInfo getBubbleImage chokepoint)");
}

__attribute__((constructor)) static void WBInit(void) {
    dispatch_async(dispatch_get_main_queue(), ^{ WBInstall(); });
}
