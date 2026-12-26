// DCDGlass-v1.m — 懂车帝玻璃底栏 · 路线 A 第一版真功能（带全量诊断）
// 目标：懂车帝 8.8.9 定版 v36 改包（基底已含 DCDCrashGuard.dylib，本 dylib 独立另加）。
//
// 路线 A 核心一刀（观察版 v0.1 日志已定案，见 RECON.md）：
//   AMThinTabBarController 本就是 UITabBarController 子类，装栏只靠工厂
//   +setupTabBarController: 里一处 KVC [controller setValue:bar forKeyPath:@"tabBar"]。
//   本版 hook 该控制器类的 setValue:forKeyPath:，仅当 keyPath == @"tabBar" 时吞掉不调
//   原实现 → 控制器保留系统自建 UITabBar（iOS 26 默认玻璃外观），其余 keyPath 原样放行。
//   钩子只装在 AMThinTabBarController 一个类上，不碰 NSObject/其他类的 KVC。
//
// 喂 items（系统 UITabBarItem 原为空壳，观察日志已定案）：
//   - 在 AMThinTabBar setTabItems: 钩子里捕获 thin item 的 title / iconUnselected / index；
//   - 在控制器 setViewControllers:animated: 原实现之后（及 viewDidLoad 后、trait 变化后）
//     把数据按序写进 controller.tabBar.items：title=thin 标题、image=iconUnselected
//     （原样保留 renderingMode，不擅自改模板图）、selectedImage=同一张图（thin 无静态
//     选中图，选中区分靠 tint/标题色）；
//   - tint：浅色选中 rgba(0.12,0.13,0.16) / 深色选中近白（动态色两套都兜），
//     未选 unselectedItemTintColor = rgba(0.38,0.39,0.44)（深色下用其浅色对应值）。
//
// _thinTabBar ivar 仍指向未上屏的 AMThin bar：其 setCurrentIndex:/setItemSelected:
// 同步链照常在离屏 bar 上跑，本版不拦；日志会验证它 window 是否始终为 nil。
//
// 玻璃形态：v1 只用系统栏 iOS 26 默认外观，不浮起、不改 frame（浮起胶囊放 v2）。
// 二级页隐藏归 UITabBarController 系统机制，本版不额外处理，只继续记 tabBar
// hidden/frame 变化供下轮定案。
//
// 诊断（本版预期组成部分，定案后再出去掉诊断的干净版）：
//   日志落盘 App 沙盒 Documents/DCDGlass.txt + 窗口右缘「导出」按钮（点按复制全量
//   日志到剪贴板），与观察版同款回收方式。
//
// 纯运行时 swizzle（method_setImplementation），无 substrate 依赖。MRC 编写
// （clang 默认无 -fobjc-arc，与既有构建命令一致）。
// 审计要点见 V1_NOTES.md：钩子安装前验 method 存在 + argc + 类型编码；同一 (类,SEL)
// 只钩一次；继承方法不钩；block 签名不带 SEL；安装与喂 items 全在主线程。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

#pragma mark - 日志核心（沿用观察版）

static NSMutableString *gLog = nil;          // 进程内单例，永不释放（MRC 下刻意）
static NSDate *gStart = nil;
static long gSeq = 0;
static BOOL gWritePending = NO;

static NSString *DCDGDocPath(void) {
    NSArray *dirs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *base = dirs.count ? dirs[0] : NSTemporaryDirectory();
    return [base stringByAppendingPathComponent:@"DCDGlass.txt"];
}

static void DCDGWriteFileNow(void) {
    @synchronized (gLog) {
        @try { [gLog writeToFile:DCDGDocPath() atomically:YES encoding:NSUTF8StringEncoding error:nil]; }
        @catch (NSException *e) { }
    }
}

static void DCDGScheduleWrite(void) {
    if (gWritePending) return;
    gWritePending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        gWritePending = NO;
        DCDGWriteFileNow();
    });
}

static void DCDGLog(NSString *fmt, ...) {
    if (!gLog) return;
    va_list ap; va_start(ap, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    @synchronized (gLog) {
        double t = gStart ? [[NSDate date] timeIntervalSinceDate:gStart] : 0;
        [gLog appendFormat:@"[#%ld +%.2fs] %@\n", ++gSeq, t, msg];
    }
    NSLog(@"[DCDG1] %@", msg);
    [msg release];
    DCDGScheduleWrite();
}

#pragma mark - 只读工具（沿用观察版）

static id DCDGGetObj(id obj, NSString *selName) {
    SEL s = NSSelectorFromString(selName);
    if (!obj || ![obj respondsToSelector:s]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(obj, s);
}

static NSInteger DCDGGetInt(id obj, NSString *selName, NSInteger dflt) {
    SEL s = NSSelectorFromString(selName);
    if (!obj || ![obj respondsToSelector:s]) return dflt;
    return ((NSInteger (*)(id, SEL))objc_msgSend)(obj, s);
}

static BOOL DCDGGetBool(id obj, NSString *selName, BOOL dflt) {
    SEL s = NSSelectorFromString(selName);
    if (!obj || ![obj respondsToSelector:s]) return dflt;
    return ((BOOL (*)(id, SEL))objc_msgSend)(obj, s);
}

static NSString *DCDGFrameDesc(CGRect f) {
    return [NSString stringWithFormat:@"(%.1f,%.1f,%.1f,%.1f)", f.origin.x, f.origin.y, f.size.width, f.size.height];
}

static NSString *DCDGColorDesc(UIColor *c) {
    if (!c) return @"nil";
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if ([c getRed:&r green:&g blue:&b alpha:&a])
        return [NSString stringWithFormat:@"rgba(%.2f,%.2f,%.2f,%.2f)", r, g, b, a];
    return [c description];
}

static NSString *DCDGImgDesc(UIImage *im) {
    if (!im) return @"nil";
    return [NSString stringWithFormat:@"%.0fx%.0f@%.0fx rm=%ld", im.size.width, im.size.height, im.scale, (long)im.renderingMode];
}

static Class gCtlCls = nil;    // AMThinTabBarController
static Class gBarCls = nil;    // AMThinTabBar
static Class gItemCls = nil;   // AMThinTabBarItem

#pragma mark - v1 状态

static NSArray *gThinData = nil;        // 捕获的 thin 数据：[{title, image, index}]，retain
static id gCtlRef = nil;                // AMThinTabBarController 实例（assign，根控制器常驻）
static id gThinBarRef = nil;            // AMThinTabBar 实例（assign）
static long gKVCSwallowCount = 0;       // KVC 吞栏命中次数
static long gFeedCount = 0;             // 喂 items 执行次数
static BOOL gThinWindowLogged = NO;     // thin bar window 状态首次记录闸

#pragma mark - 颜色口径

// 选中色：浅色用观察实测的近黑 rgba(0.12,0.13,0.16)；深色反转为近白（知乎/虎扑两边都兜的口径）。
// 用 traitCollection 动态色一张图两套，系统按当前 trait 自动取色。
static UIColor *DCDGSelectedColor(void) {
    if (@available(iOS 13.0, *)) {
        return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
            if (tc.userInterfaceStyle == UIUserInterfaceStyleDark)
                return [UIColor colorWithRed:0.93 green:0.94 blue:0.96 alpha:1.0];
            return [UIColor colorWithRed:0.12 green:0.13 blue:0.16 alpha:1.0];
        }];
    }
    return [UIColor colorWithRed:0.12 green:0.13 blue:0.16 alpha:1.0];
}

// 未选色：浅色用观察实测 rgba(0.38,0.39,0.44)；深色下同值会过暗，用其浅色对应值。
static UIColor *DCDGUnselectedColor(void) {
    if (@available(iOS 13.0, *)) {
        return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
            if (tc.userInterfaceStyle == UIUserInterfaceStyleDark)
                return [UIColor colorWithRed:0.62 green:0.63 blue:0.68 alpha:1.0];
            return [UIColor colorWithRed:0.38 green:0.39 blue:0.44 alpha:1.0];
        }];
    }
    return [UIColor colorWithRed:0.38 green:0.39 blue:0.44 alpha:1.0];
}

// 按控制器当前 trait 解析后的实际颜色（日志用）
static NSString *DCDGResolvedColorDesc(UIColor *c, UIView *inView) {
    if (!c) return @"nil";
    if (@available(iOS 13.0, *)) {
        UIColor *r = inView ? [c resolvedColorWithTraitCollection:inView.traitCollection] : c;
        return DCDGColorDesc(r);
    }
    return DCDGColorDesc(c);
}

#pragma mark - 喂 items + 外观

static void DCDGApplyAppearance(id ctl, NSString *why) {
    if (!ctl || ![ctl isKindOfClass:[UITabBarController class]]) return;
    UITabBar *bar = [(UITabBarController *)ctl tabBar];
    if (!bar) return;
    UIColor *sel = DCDGSelectedColor();
    UIColor *unsel = DCDGUnselectedColor();
    bar.tintColor = sel;
    if (@available(iOS 10.0, *)) bar.unselectedItemTintColor = unsel;
    // 标题色走 appearance（normal / selected 两态），与 tint 双保险
    NSDictionary *nAttrs = @{ NSForegroundColorAttributeName : unsel };
    NSDictionary *sAttrs = @{ NSForegroundColorAttributeName : sel };
    for (UITabBarItem *it in bar.items) {
        [it setTitleTextAttributes:nAttrs forState:UIControlStateNormal];
        [it setTitleTextAttributes:sAttrs forState:UIControlStateSelected];
    }
    UITraitCollection *tc = [(UIViewController *)ctl traitCollection];
    DCDGLog(@"APPEARANCE (%@) style=%ld tint(resolved)=%@ unselected(resolved)=%@ items=%lu",
            why, (long)tc.userInterfaceStyle,
            DCDGResolvedColorDesc(sel, bar), DCDGResolvedColorDesc(unsel, bar),
            (unsigned long)bar.items.count);
}

// 把捕获的 thin 数据按序写进系统 items。必须主线程调用（钩子调度保证）。
static void DCDGFeedItems(id ctl, NSString *why) {
    if (![NSThread isMainThread]) {
        DCDGLog(@"FEED skipped (%@): not main thread", why);
        return;
    }
    if (!ctl || ![ctl isKindOfClass:[UITabBarController class]]) {
        DCDGLog(@"FEED skipped (%@): ctl nil/not TBC", why);
        return;
    }
    if (!gThinData || !gThinData.count) {
        DCDGLog(@"FEED skipped (%@): no thin data captured yet", why);
        return;
    }
    UITabBar *bar = [(UITabBarController *)ctl tabBar];
    NSArray *items = bar.items;
    if (!items.count) {
        DCDGLog(@"FEED skipped (%@): system items empty (VCs not set yet?)", why);
        return;
    }
    gFeedCount++;
    DCDGLog(@"FEED #%ld (%@) sysItems=%lu thinData=%lu barClass=%@",
            gFeedCount, why, (unsigned long)items.count, (unsigned long)gThinData.count,
            NSStringFromClass([bar class]));
    NSUInteger n = MIN(items.count, gThinData.count);
    for (NSUInteger i = 0; i < n; i++) {
        NSDictionary *d = gThinData[i];
        NSString *title = d[@"title"];
        UIImage *img = d[@"image"];
        UITabBarItem *it = items[i];
        @try {
            if (title) it.title = title;
            if (img) {
                it.image = img;            // 原样：保留原图 renderingMode，不改模板
                it.selectedImage = img;    // 无静态选中图，只能同一张；区分靠 tint/标题色
            }
            DCDGLog(@"  fed[%lu] title=%@ image=%@ selectedImage=%@",
                    (unsigned long)i, it.title, DCDGImgDesc(it.image), DCDGImgDesc(it.selectedImage));
        } @catch (NSException *e) {
            DCDGLog(@"  fed[%lu] EXCEPTION %@", (unsigned long)i, e);
        }
    }
    if (items.count != gThinData.count)
        DCDGLog(@"  FEED count mismatch: sysItems=%lu vs thinData=%lu (fed first %lu)",
                (unsigned long)items.count, (unsigned long)gThinData.count, (unsigned long)n);
    DCDGApplyAppearance(ctl, why);
}

// 捕获 thin items 数据（setTabItems: 钩子里调用，原实现之前/之后均可，这里在之前读入参数）
static void DCDGCaptureThinItems(id items, id bar) {
    if (![items isKindOfClass:[NSArray class]]) return;
    NSMutableArray *arr = [NSMutableArray array];
    NSUInteger i = 0;
    for (id item in (NSArray *)items) {
        NSString *title = (NSString *)DCDGGetObj(item, @"title");
        UIImage *img = (UIImage *)DCDGGetObj(item, @"iconUnselected");
        NSInteger idx = DCDGGetInt(item, @"index", (NSInteger)i);
        DCDGLog(@"  capture thin[%lu] index=%ld title=%@ iconUnselected=%@ iconSelected=%@ lottie=%@",
                (unsigned long)i, (long)idx, title, DCDGImgDesc(img),
                DCDGImgDesc((UIImage *)DCDGGetObj(item, @"iconSelected")),
                DCDGGetObj(item, @"selectLottieName"));
        NSDictionary *d = @{ @"title" : title ? title : @"",
                             @"image" : img ? (id)img : (id)[NSNull null],
                             @"index" : @(idx) };
        // image 为 NSNull 时喂入阶段跳过图片（字典里换成无 image 标记）
        if (!img) d = @{ @"title" : title ? title : @"", @"index" : @(idx) };
        [arr addObject:d];
        i++;
    }
    NSArray *old = gThinData;
    gThinData = [arr copy];
    [old release];
    if (bar) gThinBarRef = bar;
    id ctl = DCDGGetObj(bar, @"tabBarController");
    if (ctl) gCtlRef = ctl;
    DCDGLog(@"CAPTURE thin items=%lu ctl=%p", (unsigned long)gThinData.count, (void *)gCtlRef);
}

#pragma mark - Dump：视图树（沿用观察版，另加系统栏专项）

static void DCDGCollectViews(UIView *root, Class cls, NSMutableArray *out) {
    if (!root) return;
    if (cls && [root isKindOfClass:cls]) [out addObject:root];
    for (UIView *v in root.subviews) DCDGCollectViews(v, cls, out);
}

static void DCDGDumpView(UIView *v, UIView *root, int depth, NSMutableString *out, int *lines) {
    if (*lines > 800 || depth > 16) return;
    (*lines)++;
    NSMutableString *ind = [NSMutableString string];
    for (int i = 0; i < depth; i++) [ind appendString:@"  "];
    NSString *cls = NSStringFromClass([v class]);
    NSString *mark = ([cls containsString:@"Platter"] || [cls containsString:@"Lens"] ||
                      [cls containsString:@"Glass"] || [cls containsString:@"Badge"] ||
                      [cls containsString:@"TabBar"] || [cls containsString:@"Button"] ||
                      [cls containsString:@"Lottie"] || [cls containsString:@"AMThin"]) ? @">>> " : @"";
    CGRect f = (v == root) ? v.frame : [v convertRect:v.bounds toView:root];
    NSMutableString *extra = [NSMutableString string];
    if ([v isKindOfClass:[UILabel class]]) {
        NSString *t = [(UILabel *)v text];
        [extra appendFormat:@" text=%@", t ? [NSString stringWithFormat:@"\"%@\"", t] : @"nil"];
        [extra appendFormat:@" textColor=%@", DCDGColorDesc([(UILabel *)v textColor])];
    }
    if ([v isKindOfClass:[UIImageView class]]) {
        [extra appendFormat:@" img=%@", DCDGImgDesc([(UIImageView *)v image])];
    }
    if ([v isKindOfClass:[UIControl class]])
        [extra appendFormat:@" ctrl(en=%d,sel=%d)", [(UIControl *)v isEnabled], [(UIControl *)v isSelected]];
    if (gItemCls && [v isKindOfClass:gItemCls]) {
        [extra appendFormat:@" <AMThinItem index=%ld selected=%d title=%@>",
            (long)DCDGGetInt(v, @"index", -1), DCDGGetBool(v, @"selected", NO), DCDGGetObj(v, @"title")];
    }
    [out appendFormat:@"%@%@%@ f=%@ hidden=%d a=%.2f bg=%@ uiEnabled=%d%@\n", ind, mark, cls,
        DCDGFrameDesc(f), v.hidden, v.alpha, DCDGColorDesc(v.backgroundColor),
        v.userInteractionEnabled, extra];
    for (UIView *s in v.subviews) DCDGDumpView(s, root, depth + 1, out, lines);
}

static UIWindow *DCDGKeyWindow(void) {
    UIWindow *kw = nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) if (w.isKeyWindow) { kw = w; break; }
    if (!kw) kw = [UIApplication sharedApplication].windows.lastObject;
    return kw;
}

static void DCDGEnsureExportButton(void); // 前置声明

static void DCDGDumpAll(NSString *reason) {
    DCDGLog(@"==== DUMP reason=%@ ====", reason);
    UIApplication *app = [UIApplication sharedApplication];
    DCDGLog(@"windows=%lu style=%ld KVC-swallow=%ld feeds=%ld",
        (unsigned long)app.windows.count,
        (long)[UIScreen mainScreen].traitCollection.userInterfaceStyle,
        gKVCSwallowCount, gFeedCount);
    UIWindow *kw = DCDGKeyWindow();
    if (!kw) { DCDGLog(@"no key window yet"); return; }

    // 找控制器实例
    NSMutableArray *ctls = [NSMutableArray array];
    NSMutableArray *stack = [NSMutableArray arrayWithObject:kw.rootViewController];
    while (stack.count) {
        UIViewController *vc = stack.lastObject; [stack removeLastObject];
        if (!vc) continue;
        if (gCtlCls && [vc isKindOfClass:gCtlCls]) [ctls addObject:vc];
        for (UIViewController *ch in vc.childViewControllers) [stack addObject:ch];
        if (vc.presentedViewController) [stack addObject:vc.presentedViewController];
    }
    DCDGLog(@"AMThinTabBarController instances=%lu", (unsigned long)ctls.count);
    for (UIViewController *vc in ctls) {
        UITabBarController *tbc = (UITabBarController *)vc;
        UITabBar *sysBar = tbc.tabBar;
        id thin = DCDGGetObj(vc, @"thinTabBar");
        DCDGLog(@"CTL ptr=%p selectedIndex=%ld itemIndex=%ld lastSelectedIndex=%ld thinBarHidden=%d currentStyle=%ld",
            (void *)vc, (long)tbc.selectedIndex,
            (long)DCDGGetInt(vc, @"itemIndex", -999),
            (long)DCDGGetInt(vc, @"lastSelectedIndex", -999),
            DCDGGetBool(vc, @"thinBarHidden", NO),
            (long)DCDGGetInt(vc, @"currentStyle", -999));
        DCDGLog(@"CTL thinTabBar=%p(%@) controller.tabBar=%p(%@) SAME=%d thin.window=%@ thin.superview=%@",
            (void *)thin, NSStringFromClass([thin class]),
            (void *)sysBar, NSStringFromClass([sysBar class]),
            thin == (id)sysBar,
            thin ? NSStringFromClass([[(UIView *)thin window] class]) : @"n/a",
            thin ? NSStringFromClass([[(UIView *)thin superview] class]) : @"n/a");
        DCDGLog(@"SYSBAR frame=%@ hidden=%d delegate=%@ selectedItem=%p items=%lu tint=%@ unselectedTint=%@",
            DCDGFrameDesc(sysBar.frame), sysBar.hidden,
            NSStringFromClass([sysBar.delegate class]), (void *)sysBar.selectedItem,
            (unsigned long)sysBar.items.count,
            DCDGResolvedColorDesc(sysBar.tintColor, sysBar),
            DCDGResolvedColorDesc(sysBar.unselectedItemTintColor, sysBar));
        NSUInteger ii = 0;
        for (UITabBarItem *it in sysBar.items) {
            DCDGLog(@"  sysItem[%lu] ptr=%p title=%@ image=%@ selectedImage=%@ badge=%@%@",
                (unsigned long)ii, (void *)it, it.title,
                DCDGImgDesc(it.image), DCDGImgDesc(it.selectedImage), it.badgeValue ?: @"nil",
                it == sysBar.selectedItem ? @" <== selected" : @"");
            ii++;
        }
        // 系统栏专项：Platter / Button 计数 + 全树
        NSMutableArray *platters = [NSMutableArray array];
        DCDGCollectViews(sysBar, NSClassFromString(@"_UITabBarItemPlatterView"), platters);
        NSMutableArray *sysBtns = [NSMutableArray array];
        DCDGCollectViews(sysBar, NSClassFromString(@"UITabBarButton"), sysBtns);
        DCDGLog(@"SYSBAR _UITabBarItemPlatterView=%lu UITabBarButton=%lu",
            (unsigned long)platters.count, (unsigned long)sysBtns.count);
        NSMutableString *tree = [NSMutableString string];
        int lines = 0;
        DCDGDumpView(sysBar, sysBar, 0, tree, &lines);
        DCDGLog(@"sysbar tree (%d lines):\n%@", lines, tree);
    }
    DCDGLog(@"==== DUMP END (%@) ====", reason);
    DCDGEnsureExportButton();
    DCDGWriteFileNow();
}

static void DCDGScheduleDump(NSString *reason, double delay) {
    NSString *r = [reason copy];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ DCDGDumpAll(r); [r release]; });
}

#pragma mark - 导出按钮（唯一新增 UI，与观察版同款）

@interface DCDGExportHandler : NSObject
@property (nonatomic, assign) UIButton *btn;
- (void)onExport:(UIButton *)sender;
@end

static DCDGExportHandler *gExportHandler = nil;

@implementation DCDGExportHandler
- (void)onExport:(UIButton *)sender {
    NSString *full = nil;
    @synchronized (gLog) { full = [gLog copy]; }
    NSUInteger len = full.length;
    if (len) [UIPasteboard generalPasteboard].string = full;
    [full release];
    [sender setTitle:@"已复制" forState:UIControlStateNormal];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [sender setTitle:@"导出" forState:UIControlStateNormal];
    });
    DCDGLog(@"export button tapped: log copied to pasteboard (%lu chars)", (unsigned long)len);
}
@end

static void DCDGEnsureExportButton(void) {
    UIWindow *kw = DCDGKeyWindow();
    if (!kw) return;
    if (!gExportHandler) gExportHandler = [[DCDGExportHandler alloc] init];
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        NSMutableArray *found = [NSMutableArray array];
        for (UIView *v in w.subviews) if (v.tag == 0x44434747) [found addObject:v];
        for (UIView *v in found) if (w != kw || v != found.firstObject) [v removeFromSuperview];
    }
    UIButton *btn = (UIButton *)[kw viewWithTag:0x44434747];
    if (!btn) {
        btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.tag = 0x44434747;
        btn.frame = CGRectMake(kw.bounds.size.width - 50, kw.bounds.size.height * 0.45, 44, 44);
        btn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin |
                               UIViewAutoresizingFlexibleTopMargin |
                               UIViewAutoresizingFlexibleBottomMargin;
        btn.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
        btn.layer.cornerRadius = 22;
        btn.titleLabel.font = [UIFont systemFontOfSize:11];
        [btn setTitle:@"导出" forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [btn addTarget:gExportHandler action:@selector(onExport:) forControlEvents:UIControlEventTouchUpInside];
        [kw addSubview:btn];
        DCDGLog(@"export button attached to window %p", (void *)kw);
    }
    gExportHandler.btn = btn;
    [kw bringSubviewToFront:btn];
}

#pragma mark - 钩子安装通用件（沿用观察版）

static IMP DCDGSwap(Class cls, SEL sel, IMP newImp, unsigned expectedArgs, const char *label) {
    if (!cls) { DCDGLog(@"hook %s: class nil, skipped", label); return NULL; }
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) { DCDGLog(@"hook %s: missing %@ on %@", label, NSStringFromSelector(sel), NSStringFromClass(cls)); return NULL; }
    unsigned argc = method_getNumberOfArguments(m);
    const char *enc = method_getTypeEncoding(m);
    DCDGLog(@"hook %s: %@ %@ types=%s argc=%u", label, NSStringFromClass(cls),
            NSStringFromSelector(sel), enc ? enc : "?", argc);
    if (expectedArgs && argc != expectedArgs) {
        DCDGLog(@"hook %s: argcount mismatch (expected %u), SKIPPED", label, expectedArgs);
        return NULL;
    }
    return method_setImplementation(m, newImp);
}

// cls 自己定义的方法才钩（与父类 IMP 不同）；继承来的不钩，防改父类全局实现。
static BOOL DCDGIsOwnMethod(Class cls, SEL sel) {
    Class sup = class_getSuperclass(cls);
    if (!sup) return YES;
    Method mSub = class_getInstanceMethod(cls, sel);
    Method mSup = class_getInstanceMethod(sup, sel);
    if (!mSub) return NO;
    if (!mSup) return YES;
    return method_getImplementation(mSub) != method_getImplementation(mSup);
}

#pragma mark - 钩子

// --- 核心一刀：控制器 setValue:forKeyPath: (v32@0:8@16@24, argc=4) ---
// NSObject 的 KVC 入口，签名 (id value, NSString *keyPath) 两个对象参 + _cmd/self。
// 只装在 AMThinTabBarController 类上：仅吞 keyPath==@"tabBar" 且 value 为 AMThinTabBar
// 的那一发；同类其他 keyPath、以及 value 类型不符时一律原样放行并记日志。
// 防护：若该类未自有此方法（IMP 与 NSObject 相同），钩它等于改 NSObject 全局实现——
// 安装时比对 NSObject IMP，相同则改为只对本类 class_addMethod 覆写（见安装段）。
static IMP gOrigCtlSetValueKVC = NULL;
static void DCDG_CtlSetValueKVC(id self, SEL _cmd, id value, id keyPath) {
    BOOL isTabBarKey = [keyPath isKindOfClass:[NSString class]] && [(NSString *)keyPath isEqualToString:@"tabBar"];
    BOOL isThinBar = gBarCls && [value isKindOfClass:gBarCls];
    if (isTabBarKey && isThinBar) {
        gKVCSwallowCount++;
        DCDGLog(@"KVC-SWALLOW #%ld: setValue:%p(AMThinTabBar) forKeyPath:@\"tabBar\" on ctl %p — NOT calling orig; controller.tabBar stays %@ %p",
                gKVCSwallowCount, (void *)value, (void *)self,
                NSStringFromClass([[(UITabBarController *)self tabBar] class]),
                (void *)[(UITabBarController *)self tabBar]);
        return;
    }
    DCDGLog(@"KVC-pass: setValue:%@ forKeyPath:%@ on ctl %p (tabBarKey=%d thinBar=%d) -> orig",
            NSStringFromClass([value class]), keyPath, (void *)self, isTabBarKey, isThinBar);
    ((void (*)(id, SEL, id, id))gOrigCtlSetValueKVC)(self, _cmd, value, keyPath);
}

// --- 控制器：setThinTabBar: (v24@0:8@16, argc=3) — 只记：ivar 仍存离屏 bar ---
static IMP gOrigCtlSetThinBar = NULL;
static void DCDG_CtlSetThinBar(id self, SEL _cmd, id bar) {
    DCDGLog(@"EVENT ctl setThinTabBar: %p(%@) ctl=%p", (void *)bar, NSStringFromClass([bar class]), (void *)self);
    ((void (*)(id, SEL, id))gOrigCtlSetThinBar)(self, _cmd, bar);
    if (bar) gThinBarRef = bar;
    gCtlRef = self;
}

// --- 控制器：viewDidLoad (v16, argc=2) ---
static IMP gOrigCtlViewDidLoad = NULL;
static void DCDG_CtlViewDidLoad(id self, SEL _cmd) {
    DCDGLog(@"EVENT ctl viewDidLoad ENTER ptr=%p", (void *)self);
    ((void (*)(id, SEL))gOrigCtlViewDidLoad)(self, _cmd);
    gCtlRef = self;
    DCDGLog(@"EVENT ctl viewDidLoad EXIT tabBar=%p(%@)",
            (void *)[(UITabBarController *)self tabBar],
            NSStringFromClass([[(UITabBarController *)self tabBar] class]));
    DCDGFeedItems(self, @"viewDidLoad");
    DCDGScheduleDump(@"after ctl viewDidLoad", 0.8);
}

// --- 控制器：setViewControllers:animated: (v28@0:8@16B24, argc=4) — 系统 items 生成点 ---
static IMP gOrigCtlSetVCs = NULL;
static void DCDG_CtlSetVCs(id self, SEL _cmd, id vcs, BOOL animated) {
    DCDGLog(@"EVENT ctl setViewControllers:animated: count=%lu animated=%d",
            [vcs isKindOfClass:[NSArray class]] ? (unsigned long)[(NSArray *)vcs count] : 0UL, animated);
    ((void (*)(id, SEL, id, BOOL))gOrigCtlSetVCs)(self, _cmd, vcs, animated);
    gCtlRef = self;
    DCDGLog(@"EVENT ctl setViewControllers EXIT sysItems=%lu",
            (unsigned long)[(UITabBarController *)self tabBar].items.count);
    // orig 之后立即喂一次；系统 items 若稍后才落定，再补两次幂等重试
    DCDGFeedItems(self, @"setViewControllers");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ DCDGFeedItems(self, @"setViewControllers+0.3s"); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ DCDGFeedItems(self, @"setViewControllers+1.0s"); });
    DCDGScheduleDump(@"after ctl setViewControllers", 1.2);
}

// --- 控制器：tabBar:didSelectItem: (v32, argc=4) — 单漏斗，只记 selectedIndex ---
static IMP gOrigCtlTabBarDidSelect = NULL;
static void DCDG_CtlTabBarDidSelect(id self, SEL _cmd, id bar, id item) {
    NSUInteger idx = NSNotFound;
    if ([bar isKindOfClass:[UITabBar class]] && item)
        idx = [[(UITabBar *)bar items] indexOfObject:item];
    DCDGLog(@"EVENT ctl tabBar:didSelectItem: bar=%p(%@) item=%p title=%@ index=%lu",
            (void *)bar, NSStringFromClass([bar class]), (void *)item,
            DCDGGetObj(item, @"title"), (unsigned long)idx);
    ((void (*)(id, SEL, id, id))gOrigCtlTabBarDidSelect)(self, _cmd, bar, item);
    DCDGLog(@"EVENT ctl tabBar:didSelectItem: EXIT selectedIndex=%ld itemIndex=%ld",
            (long)[(UITabBarController *)self selectedIndex], (long)DCDGGetInt(self, @"itemIndex", -999));
    DCDGScheduleDump(@"after tabBar:didSelectItem", 0.8);
}

// --- 控制器：shouldSelect / didSelectViewController（log-only 透传） ---
static IMP gOrigCtlShouldSelect = NULL;
static BOOL DCDG_CtlShouldSelect(id self, SEL _cmd, id tbc, id vc) {
    BOOL r = ((BOOL (*)(id, SEL, id, id))gOrigCtlShouldSelect)(self, _cmd, tbc, vc);
    DCDGLog(@"EVENT ctl shouldSelectViewController: %@ -> %d", NSStringFromClass([vc class]), r);
    return r;
}
static IMP gOrigCtlDidSelectVC = NULL;
static void DCDG_CtlDidSelectVC(id self, SEL _cmd, id tbc, id vc) {
    DCDGLog(@"EVENT ctl didSelectViewController: %@ selectedIndex=%ld",
            NSStringFromClass([vc class]), (long)[(UITabBarController *)self selectedIndex]);
    ((void (*)(id, SEL, id, id))gOrigCtlDidSelectVC)(self, _cmd, tbc, vc);
}

// --- 控制器：setSelectedIndex: (v24@0:8Q16, argc=3, log-only) ---
static IMP gOrigCtlSetSelIdx = NULL;
static void DCDG_CtlSetSelIdx(id self, SEL _cmd, NSUInteger idx) {
    DCDGLog(@"EVENT ctl setSelectedIndex: %lu", (unsigned long)idx);
    ((void (*)(id, SEL, NSUInteger))gOrigCtlSetSelIdx)(self, _cmd, idx);
    DCDGLog(@"EVENT ctl setSelectedIndex: EXIT selectedIndex=%ld", (long)[(UITabBarController *)self selectedIndex]);
}

// --- 控制器：traitCollectionDidChange: (v24, argc=3) — 深浅色后重套 tint ---
static IMP gOrigCtlTrait = NULL;
static void DCDG_CtlTrait(id self, SEL _cmd, id prev) {
    UITraitCollection *p = (UITraitCollection *)prev;
    DCDGLog(@"EVENT ctl traitCollectionDidChange: prevStyle=%ld nowStyle=%ld",
            (long)(p ? p.userInterfaceStyle : -1),
            (long)[(UIViewController *)self traitCollection].userInterfaceStyle);
    ((void (*)(id, SEL, id))gOrigCtlTrait)(self, _cmd, prev);
    // 动态色本身会随 trait 自动切换，这里再套一次并记日志，确认两套都兜住
    DCDGApplyAppearance(self, @"traitCollectionDidChange");
    DCDGScheduleDump(@"after ctl traitCollectionDidChange", 0.8);
}

// --- 控制器：hideThinTabBar:/showThinTabBar:（log-only；隐藏归系统机制，不额外处理） ---
static IMP gOrigHideThin = NULL;
static void DCDG_HideThin(id self, SEL _cmd, BOOL animated) {
    DCDGLog(@"EVENT ctl hideThinTabBar: animated=%d sysBarHidden=%d sysBarFrame=%@", animated,
            [(UITabBarController *)self tabBar].hidden,
            DCDGFrameDesc([(UITabBarController *)self tabBar].frame));
    ((void (*)(id, SEL, BOOL))gOrigHideThin)(self, _cmd, animated);
    DCDGScheduleDump(@"after hideThinTabBar", 0.5);
}
static IMP gOrigShowThin = NULL;
static void DCDG_ShowThin(id self, SEL _cmd, BOOL animated) {
    DCDGLog(@"EVENT ctl showThinTabBar: animated=%d sysBarHidden=%d sysBarFrame=%@", animated,
            [(UITabBarController *)self tabBar].hidden,
            DCDGFrameDesc([(UITabBarController *)self tabBar].frame));
    ((void (*)(id, SEL, BOOL))gOrigShowThin)(self, _cmd, animated);
    DCDGScheduleDump(@"after showThinTabBar", 0.5);
}

// --- 控制器：changeToServerTab (v16, argc=2, log-only；换套后靠 setTabItems: 重捕获再喂) ---
static IMP gOrigChangeServer = NULL;
static void DCDG_ChangeServer(id self, SEL _cmd) {
    DCDGLog(@"EVENT ctl changeToServerTab ENTER (v1: log only; re-feed happens via setTabItems: capture)");
    ((void (*)(id, SEL))gOrigChangeServer)(self, _cmd);
    DCDGLog(@"EVENT ctl changeToServerTab EXIT");
    DCDGScheduleDump(@"after changeToServerTab", 1.0);
}

// --- 栏：setTabItems: (v24, argc=3) — 数据捕获点 + 捕获后尝试喂 ---
static IMP gOrigBarSetTabItems = NULL;
static void DCDG_BarSetTabItems(id self, SEL _cmd, id items) {
    DCDGLog(@"EVENT bar setTabItems: count=%lu bar=%p window=%@",
            [items isKindOfClass:[NSArray class]] ? (unsigned long)[(NSArray *)items count] : 0UL,
            (void *)self, NSStringFromClass([[(UIView *)self window] class]));
    DCDGCaptureThinItems(items, self);
    ((void (*)(id, SEL, id))gOrigBarSetTabItems)(self, _cmd, items);
    if (gCtlRef) DCDGFeedItems(gCtlRef, @"setTabItems-capture");
    DCDGScheduleDump(@"after bar setTabItems", 0.8);
}

// --- 栏：setCurrentIndex: (v24@0:8q16, argc=3, log-only；离屏同步链照常跑） ---
static IMP gOrigBarSetCurIdx = NULL;
static void DCDG_BarSetCurIdx(id self, SEL _cmd, NSInteger idx) {
    DCDGLog(@"EVENT thinBar setCurrentIndex: %ld bar=%p window=%@", (long)idx, (void *)self,
            NSStringFromClass([[(UIView *)self window] class]));
    ((void (*)(id, SEL, NSInteger))gOrigBarSetCurIdx)(self, _cmd, idx);
}

// --- 栏：layoutSubviews (v16, argc=2) — 状态变化探测（含 window 是否始终 nil） ---
static IMP gOrigBarLayout = NULL;
static char kBarStateKey;
static void DCDG_BarLayout(id self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigBarLayout)(self, _cmd);
    UIView *bar = (UIView *)self;
    NSString *state = [NSString stringWithFormat:@"hidden=%d f=%@ subviews=%lu window=%@",
        bar.hidden, DCDGFrameDesc(bar.frame), (unsigned long)bar.subviews.count,
        NSStringFromClass([bar.window class])];
    if (!gThinWindowLogged) {
        gThinWindowLogged = YES;
        DCDGLog(@"THINBAR first layout: %@ (window nil expected = off-screen)", state);
    }
    NSString *last = objc_getAssociatedObject(bar, &kBarStateKey);
    if (last && ![last isEqualToString:state]) {
        DCDGLog(@"EVENT thinBar state changed: %@ -> %@", last, state);
        DCDGScheduleDump(@"thinBar state changed", 0.3);
    }
    if (![last isEqualToString:state])
        objc_setAssociatedObject(bar, &kBarStateKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// --- Item：setItemSelected: (v20, argc=3, log-only 抽样，避免刷屏） ---
static IMP gOrigItemSetSel = NULL;
static long gItemSelLogCount = 0;
static void DCDG_ItemSetSel(id self, SEL _cmd, BOOL selected) {
    if (++gItemSelLogCount <= 80)
        DCDGLog(@"EVENT thinItem setItemSelected: %d index=%ld title=%@", selected,
                (long)DCDGGetInt(self, @"index", -999), DCDGGetObj(self, @"title"));
    ((void (*)(id, SEL, BOOL))gOrigItemSetSel)(self, _cmd, selected);
}

// --- 系统：UITabBar setSelectedItem: (argc=3)；须为 UITabBar 自有方法才钩 ---
static IMP gOrigBarSetSelItem = NULL;
static void DCDG_BarSetSelItem(id self, SEL _cmd, id item) {
    DCDGLog(@"EVENT UITabBar setSelectedItem: item=%p title=%@ bar=%@",
            (void *)item, DCDGGetObj(item, @"title"), NSStringFromClass([self class]));
    ((void (*)(id, SEL, id))gOrigBarSetSelItem)(self, _cmd, item);
}

// --- UIViewController viewWillAppear: (argc=3) — 二级页系统隐藏观察 ---
static IMP gOrigViewWillAppear = NULL;
static void DCDG_ViewWillAppear(id self, SEL _cmd, BOOL animated) {
    ((void (*)(id, SEL, BOOL))gOrigViewWillAppear)(self, _cmd, animated);
    UIViewController *vc = (UIViewController *)self;
    if ([vc isKindOfClass:[UITabBarController class]]) return;
    UITabBarController *tbc = vc.tabBarController;
    if (!tbc) return;
    DCDGLog(@"EVENT viewWillAppear: %@ hidesBottomBar=%d navStack=%lu sysTabBarHidden=%d sysTabBarFrame=%@",
            NSStringFromClass([vc class]), vc.hidesBottomBarWhenPushed,
            (unsigned long)vc.navigationController.viewControllers.count,
            tbc.tabBar.hidden, DCDGFrameDesc(tbc.tabBar.frame));
}

#pragma mark - 安装

static BOOL gInstalled = NO;
static BOOL gDumpScheduled = NO;

static void DCDGInstall(void) {
    if (!gLog) {
        gLog = [[NSMutableString alloc] init];
        gStart = [[NSDate alloc] init];
        DCDGLog(@"DCDGlass-v1 install start (route A: swallow KVC tabBar install + feed system items; diagnostics ON)");
        DCDGLog(@"log file: %@", DCDGDocPath());
    }
    gCtlCls = NSClassFromString(@"AMThinTabBarController");
    gBarCls = NSClassFromString(@"AMThinTabBar");
    gItemCls = NSClassFromString(@"AMThinTabBarItem");
    DCDGLog(@"classes: ctl=%@ bar=%@ item=%@", gCtlCls, gBarCls, gItemCls);
    if (!gCtlCls && !gBarCls) { DCDGLog(@"target classes not loaded yet, will retry"); return; }

    if (gCtlCls) {
        // 核心钩子：setValue:forKeyPath:
        // AMThinTabBarController 若未自有此方法，class_getInstanceMethod 会拿到 NSObject 的
        // Method——直接 method_setImplementation 会污染全局。先比对 IMP：
        //   - 与 NSObject 不同 → 本类自有/中间父类覆写，仍需确认不是 UITabBarController/
        //     UIViewController 共享的 IMP（与这几个父类逐一比对，全不同才可安全换在子类
        //     Method 上——注意：换的 Method 对象必须属于 gCtlCls 自己的方法表，
        //     class_getInstanceMethod 返回的可能是父类的 Method。用 class_addMethod 在
        //     本类上以相同签名新增覆写更稳妥：本类没有自有条目时 add 成功、IMP 只作用于
        //     本类及子类；本类已有自有条目时 add 失败，再走 method_setImplementation。）
        if (!gOrigCtlSetValueKVC) {
            SEL kvcSel = @selector(setValue:forKeyPath:);
            Method mOwn = class_getInstanceMethod(gCtlCls, kvcSel);
            IMP impCtl = mOwn ? method_getImplementation(mOwn) : NULL;
            IMP impNSObject = method_getImplementation(class_getInstanceMethod([NSObject class], kvcSel));
            IMP impTBC = method_getImplementation(class_getInstanceMethod([UITabBarController class], kvcSel));
            IMP impVC = method_getImplementation(class_getInstanceMethod([UIViewController class], kvcSel));
            DCDGLog(@"KVC scope check: impCtl=%p impNSObject=%p impTBC=%p impVC=%p",
                    (void *)impCtl, (void *)impNSObject, (void *)impTBC, (void *)impVC);
            const char *kvcEnc = mOwn ? method_getTypeEncoding(mOwn) : "v32@0:8@16@24";
            unsigned kvcArgc = mOwn ? method_getNumberOfArguments(mOwn) : 4;
            DCDGLog(@"KVC types=%s argc=%u", kvcEnc ? kvcEnc : "?", kvcArgc);
            if (kvcArgc != 4) {
                DCDGLog(@"KVC hook SKIPPED: argc != 4");
            } else if (impCtl && impCtl != impNSObject && impCtl != impTBC && impCtl != impVC) {
                // 本类（或 AMThin 专属中间层）自有实现，换之只影响该 Method 所属类；
                // 再验该 Method 的属主：遍历本类自有方法表确认
                BOOL inOwnTable = NO;
                unsigned mc = 0;
                Method *list = class_copyMethodList(gCtlCls, &mc);
                for (unsigned i = 0; i < mc; i++) if (list[i] == mOwn) { inOwnTable = YES; break; }
                if (list) free(list);
                if (inOwnTable) {
                    gOrigCtlSetValueKVC = method_setImplementation(mOwn, (IMP)DCDG_CtlSetValueKVC);
                    DCDGLog(@"KVC hook installed via method_setImplementation (own method on AMThinTabBarController)");
                } else {
                    DCDGLog(@"KVC hook SKIPPED: method not in own table though IMP differs (owner is an intermediate class) — needs manual review");
                }
            } else {
                // 本类未覆写：用 class_addMethod 在本类新增覆写，orig 指向继承来的 IMP。
                BOOL added = class_addMethod(gCtlCls, kvcSel, (IMP)DCDG_CtlSetValueKVC, kvcEnc);
                if (added) {
                    gOrigCtlSetValueKVC = impCtl; // 继承来的原 IMP（NSObject 实现）
                    DCDGLog(@"KVC hook installed via class_addMethod on AMThinTabBarController (orig = inherited IMP %p)", (void *)impCtl);
                } else {
                    DCDGLog(@"KVC hook SKIPPED: class_addMethod failed");
                }
            }
        }
        if (!gOrigCtlSetThinBar) gOrigCtlSetThinBar = DCDGSwap(gCtlCls, @selector(setThinTabBar:), (IMP)DCDG_CtlSetThinBar, 3, "ctl-setThinTabBar");
        if (!gOrigCtlViewDidLoad) gOrigCtlViewDidLoad = DCDGSwap(gCtlCls, @selector(viewDidLoad), (IMP)DCDG_CtlViewDidLoad, 2, "ctl-viewDidLoad");
        if (!gOrigCtlSetVCs) gOrigCtlSetVCs = DCDGSwap(gCtlCls, @selector(setViewControllers:animated:), (IMP)DCDG_CtlSetVCs, 4, "ctl-setViewControllersAnimated");
        if (!gOrigCtlTabBarDidSelect) gOrigCtlTabBarDidSelect = DCDGSwap(gCtlCls, @selector(tabBar:didSelectItem:), (IMP)DCDG_CtlTabBarDidSelect, 4, "ctl-tabBarDidSelectItem");
        if (!gOrigCtlShouldSelect) gOrigCtlShouldSelect = DCDGSwap(gCtlCls, @selector(tabBarController:shouldSelectViewController:), (IMP)DCDG_CtlShouldSelect, 4, "ctl-shouldSelectVC");
        if (!gOrigCtlDidSelectVC) gOrigCtlDidSelectVC = DCDGSwap(gCtlCls, @selector(tabBarController:didSelectViewController:), (IMP)DCDG_CtlDidSelectVC, 4, "ctl-didSelectVC");
        if (!gOrigCtlSetSelIdx) gOrigCtlSetSelIdx = DCDGSwap(gCtlCls, @selector(setSelectedIndex:), (IMP)DCDG_CtlSetSelIdx, 3, "ctl-setSelectedIndex");
        if (!gOrigCtlTrait) gOrigCtlTrait = DCDGSwap(gCtlCls, @selector(traitCollectionDidChange:), (IMP)DCDG_CtlTrait, 3, "ctl-traitCollectionDidChange");
        if (!gOrigHideThin) gOrigHideThin = DCDGSwap(gCtlCls, @selector(hideThinTabBar:), (IMP)DCDG_HideThin, 3, "ctl-hideThinTabBar");
        if (!gOrigShowThin) gOrigShowThin = DCDGSwap(gCtlCls, @selector(showThinTabBar:), (IMP)DCDG_ShowThin, 3, "ctl-showThinTabBar");
        if (!gOrigChangeServer) gOrigChangeServer = DCDGSwap(gCtlCls, @selector(changeToServerTab), (IMP)DCDG_ChangeServer, 2, "ctl-changeToServerTab");
    }
    if (gBarCls) {
        if (!gOrigBarSetTabItems) gOrigBarSetTabItems = DCDGSwap(gBarCls, @selector(setTabItems:), (IMP)DCDG_BarSetTabItems, 3, "bar-setTabItems");
        if (!gOrigBarSetCurIdx) gOrigBarSetCurIdx = DCDGSwap(gBarCls, @selector(setCurrentIndex:), (IMP)DCDG_BarSetCurIdx, 3, "bar-setCurrentIndex");
        if (!gOrigBarLayout) gOrigBarLayout = DCDGSwap(gBarCls, @selector(layoutSubviews), (IMP)DCDG_BarLayout, 2, "bar-layoutSubviews");
    }
    if (gItemCls) {
        if (!gOrigItemSetSel) gOrigItemSetSel = DCDGSwap(gItemCls, @selector(setItemSelected:), (IMP)DCDG_ItemSetSel, 3, "item-setItemSelected");
    }
    if (!gOrigBarSetSelItem) {
        if (DCDGIsOwnMethod([UITabBar class], @selector(setSelectedItem:)))
            gOrigBarSetSelItem = DCDGSwap([UITabBar class], @selector(setSelectedItem:), (IMP)DCDG_BarSetSelItem, 3, "uitabbar-setSelectedItem");
        else
            DCDGLog(@"hook uitabbar-setSelectedItem: not own method on UITabBar, SKIPPED");
    }
    if (!gOrigViewWillAppear)
        gOrigViewWillAppear = DCDGSwap([UIViewController class], @selector(viewWillAppear:), (IMP)DCDG_ViewWillAppear, 3, "vc-viewWillAppear");

    static BOOL obsAdded = NO;
    if (!obsAdded) {
        obsAdded = YES;
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
            object:nil queue:[NSOperationQueue mainQueue]
            usingBlock:^(NSNotification *note) {
                (void)note;
                DCDGEnsureExportButton();
                if (gCtlRef) { DCDGFeedItems(gCtlRef, @"didBecomeActive"); }
                DCDGScheduleDump(@"didBecomeActive", 0.5);
            }];
    }

    gInstalled = YES;
    DCDGLog(@"install done");
    if (!gDumpScheduled) {
        gDumpScheduled = YES;
        DCDGScheduleDump(@"install+1s", 1.0);
        DCDGScheduleDump(@"install+3s", 3.0);
    }
}

@interface DCDG1Loader : NSObject
@end
@implementation DCDG1Loader
+ (void)load {
    DCDGInstall();
    dispatch_async(dispatch_get_main_queue(), ^{ DCDGInstall(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ DCDGInstall(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ DCDGInstall(); DCDGEnsureExportButton(); });
}
@end
