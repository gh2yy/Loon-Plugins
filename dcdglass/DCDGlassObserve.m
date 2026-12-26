// DCDGlassObserve-v0.1.m — 懂车帝玻璃底栏新线 · 纯观察版（零强制改动）
// 目标：懂车帝 8.8.9 定版 v36 改包（基底已含 DCDCrashGuard.dylib，本 dylib 独立另加，互不相干）。
//
// 只观察，不改任何行为：
//   - 全部钩子 log-only：先记 ENTER、原样调原实现、再记 EXIT；带返回值的方法原样透传返回值；
//   - 不改返回值、不改参数、不藏视图、不建玻璃层、不动布局；
//   - 唯一新增 UI：窗口右缘一个 44x44 半透明「导出」按钮，点它把全量日志复制到剪贴板
//     （与虎扑 HPSelfDraw-v0.1 / 懂车帝 v30 探针同款回收方式）。
//
// 日志导出（两路，任选其一）：
//   1) 剪贴板：点窗口右缘「导出」按钮 → 全量日志进系统剪贴板 → 回聊天粘贴即可；
//   2) 文件：日志实时写 App 沙盒 Documents/DCDGlassObserve.txt
//      （完整路径 = <App沙盒>/Documents/DCDGlassObserve.txt；
//        若该 App 开了文件共享可用 Finder/文件 App 导出，没开就用剪贴板那路）。
//
// 纯运行时 swizzle（method_setImplementation），无 substrate 依赖。本文件按 MRC 编写
// （与既有 crashguard/hpselfdraw 构建命令一致：clang 默认 MRC、无 -fobjc-arc）。
// 审计要点（详见 RECON.md 末尾）：
//   - 每个钩子安装前先验 method 存在 + 参数个数（method_getNumberOfArguments）+ 打类型编码，
//     不符记 mismatch 跳过；
//   - 同一 (类,SEL) 只钩一次（每钩子独立 orig 判空 + gInstalled 总闸）；
//   - 继承自父类的方法不钩（DCDIsOwnMethod 比对父类 IMP），防把 UIView/UIViewController
//     的全局实现换掉；UITabBar/UITabBarController 的目标方法已核为其自有方法才钩；
//   - AMBadge 是全局 UI 基础组件（v20 通杀曾致「我的」页 Masonry 闪退）——本版绝不钩
//     AMBadge 任何方法，只在 dump 里只读记录其在 item 子树中的出现；
//   - block 签名一律不带 SEL；钩子函数签名与目标方法类型编码逐一对齐（见各钩子注释）；
//   - 安装与 dump 全部在主队列执行；钩子内只做日志与调度，不做 UI 操作。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

#pragma mark - 日志核心

static NSMutableString *gLog = nil;          // 进程内单例，永不释放（MRC 下刻意）
static NSDate *gStart = nil;
static long gSeq = 0;
static BOOL gWritePending = NO;

static NSString *DCDGDocPath(void) {
    NSArray *dirs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *base = dirs.count ? dirs[0] : NSTemporaryDirectory();
    return [base stringByAppendingPathComponent:@"DCDGlassObserve.txt"];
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
    NSLog(@"[DCDG] %@", msg);
    [msg release];
    DCDGScheduleWrite();
}

#pragma mark - 只读工具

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
    return [NSString stringWithFormat:@"%.0fx%.0f@%.0fx", im.size.width, im.size.height, im.scale];
}

static Class gCtlCls = nil;    // AMThinTabBarController
static Class gBarCls = nil;    // AMThinTabBar
static Class gItemCls = nil;   // AMThinTabBarItem

#pragma mark - Dump：视图树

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
    [out appendFormat:@"%@%@%@ f=%@ hidden=%d a=%.2f bg=%@ gestures=%lu uiEnabled=%d%@\n", ind, mark, cls,
        DCDGFrameDesc(f), v.hidden, v.alpha, DCDGColorDesc(v.backgroundColor),
        (unsigned long)v.gestureRecognizers.count, v.userInteractionEnabled, extra];
    // 手势：类名 + target/action（KVC 私有结构，@try 包住，挖不到记原始）
    for (UIGestureRecognizer *gr in v.gestureRecognizers) {
        NSMutableString *gd = [NSMutableString stringWithFormat:@"%@  gesture %@ enabled=%d", ind, NSStringFromClass([gr class]), gr.enabled];
        @try {
            id targets = [gr valueForKey:@"targets"];
            for (id t in targets) {
                @try {
                    [gd appendFormat:@" [target=%@ action=%@]", [t valueForKey:@"target"], [t valueForKey:@"action"]];
                } @catch (NSException *e) { [gd appendString:@" [target introspect failed]"]; }
            }
            if (!targets) [gd appendString:@" [targets=nil]"];
        } @catch (NSException *e) { [gd appendString:@" [targets KVC failed]"]; }
        [out appendFormat:@"%@\n", gd];
        (*lines)++;
    }
    // UIControl target/action（item 本体是 UIView，若其内含 UIButton 这里会露出）
    if ([v isKindOfClass:[UIControl class]]) {
        UIControl *c = (UIControl *)v;
        for (id tgt in [c allTargets]) {
            NSArray *acts = [c actionsForTarget:tgt forControlEvent:UIControlEventTouchUpInside];
            [out appendFormat:@"%@  ctrl target=%@ actionsUpInside=%@\n", ind, tgt, acts];
            (*lines)++;
        }
    }
    for (UIView *s in v.subviews) DCDGDumpView(s, root, depth + 1, out, lines);
}

#pragma mark - Dump：item 数据接口

static void DCDGDumpThinItem(id item, NSInteger pos) {
    if (!item) { DCDGLog(@"  thinItem[%ld] = nil", (long)pos); return; }
    UILabel *label = (UILabel *)DCDGGetObj(item, @"textLabel");
    DCDGLog(@"  thinItem[%ld] ptr=%p index=%ld itemType=%ld selected=%d title=%@ labelText=%@",
        (long)pos, (void *)item,
        (long)DCDGGetInt(item, @"index", -999),
        (long)DCDGGetInt(item, @"itemType", -999),
        DCDGGetBool(item, @"selected", NO),
        DCDGGetObj(item, @"title"),
        label ? label.text : nil);
    DCDGLog(@"    iconUnselected=%@ iconSelected=%@ selectColor=%@ unselectColor=%@",
        DCDGImgDesc((UIImage *)DCDGGetObj(item, @"iconUnselected")),
        DCDGImgDesc((UIImage *)DCDGGetObj(item, @"iconSelected")),
        DCDGColorDesc((UIColor *)DCDGGetObj(item, @"selectColor")),
        DCDGColorDesc((UIColor *)DCDGGetObj(item, @"unselectColor")));
    DCDGLog(@"    selectLottieName=%@ fullImageUrl=%@ activity_id=%@ customWidth=%.1f showBadge=%d badgeView=%@",
        DCDGGetObj(item, @"selectLottieName"),
        DCDGGetObj(item, @"fullImageUrl"),
        DCDGGetObj(item, @"activity_id"),
        [item respondsToSelector:@selector(customWidth)] ? ((double (*)(id, SEL))objc_msgSend)(item, @selector(customWidth)) : -1,
        DCDGGetBool(item, @"showBadge", NO),
        NSStringFromClass([DCDGGetObj(item, @"buttonBadgeView") class]));
    DCDGLog(@"    subViews: tabImageSelected=%@ tabImageUnselected=%@ container=%@",
        NSStringFromClass([DCDGGetObj(item, @"tabImageSelected") class]),
        NSStringFromClass([DCDGGetObj(item, @"tabImageUnselected") class]),
        NSStringFromClass([DCDGGetObj(item, @"container") class]));
}

#pragma mark - Dump：全量

static UIWindow *DCDGKeyWindow(void) {
    UIWindow *kw = nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) if (w.isKeyWindow) { kw = w; break; }
    if (!kw) kw = [UIApplication sharedApplication].windows.lastObject;
    return kw;
}

static void DCDGEnsureExportButton(void); // 前置声明

static void DCDGDumpVC(UIViewController *vc, int depth, NSMutableString *out, int *lines) {
    if (!vc || *lines > 250 || depth > 12) return;
    (*lines)++;
    NSMutableString *ind = [NSMutableString string];
    for (int i = 0; i < depth; i++) [ind appendString:@"  "];
    NSString *mark = (gCtlCls && [vc isKindOfClass:gCtlCls]) ? @">>> " : @"";
    [out appendFormat:@"%@%@%@ hidesBottomBarWhenPushed=%d\n", ind, mark,
        NSStringFromClass([vc class]), vc.hidesBottomBarWhenPushed];
    if ([vc isKindOfClass:[UITabBarController class]]) {
        UITabBarController *tbc = (UITabBarController *)vc;
        [out appendFormat:@"%@  TBC selectedIndex=%ld VCs=%lu tabBar=%p(%@) tabBar.super=%p delegate=%@\n", ind,
            (long)tbc.selectedIndex, (unsigned long)tbc.viewControllers.count,
            (void *)tbc.tabBar, NSStringFromClass([tbc.tabBar class]),
            (void *)tbc.tabBar.superview, NSStringFromClass([tbc.delegate class])];
    }
    if ([vc isKindOfClass:[UINavigationController class]]) {
        UINavigationController *nav = (UINavigationController *)vc;
        [out appendFormat:@"%@  NAV stack=%lu top=%@\n", ind,
            (unsigned long)nav.viewControllers.count, NSStringFromClass([nav.topViewController class])];
    }
    for (UIViewController *ch in vc.childViewControllers) DCDGDumpVC(ch, depth + 1, out, lines);
    if (vc.presentedViewController) DCDGDumpVC(vc.presentedViewController, depth + 1, out, lines);
}

static void DCDGDumpAll(NSString *reason) {
    DCDGLog(@"==== DUMP reason=%@ ====", reason);
    UIApplication *app = [UIApplication sharedApplication];
    DCDGLog(@"windows=%lu style=%ld keyWindow=%p",
        (unsigned long)app.windows.count,
        (long)[UIScreen mainScreen].traitCollection.userInterfaceStyle,
        (void *)DCDGKeyWindow());
    UIWindow *kw = DCDGKeyWindow();
    if (!kw) { DCDGLog(@"no key window yet"); return; }

    NSMutableString *vcs = [NSMutableString string];
    int vl = 0;
    DCDGDumpVC(kw.rootViewController, 0, vcs, &vl);
    DCDGLog(@"VC tree:\n%@", vcs);

    // 找控制器实例（VC 树里找 AMThinTabBarController）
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
        DCDGLog(@"CTL ptr=%p selectedIndex=%ld itemIndex=%ld lastSelectedIndex=%ld thinBarHidden=%d currentStyle=%ld",
            (void *)vc, (long)tbc.selectedIndex,
            (long)DCDGGetInt(vc, @"itemIndex", -999),
            (long)DCDGGetInt(vc, @"lastSelectedIndex", -999),
            DCDGGetBool(vc, @"thinBarHidden", NO),
            (long)DCDGGetInt(vc, @"currentStyle", -999));
        id thin = DCDGGetObj(vc, @"thinTabBar");
        DCDGLog(@"CTL thinTabBar=%p(%@) controller.tabBar=%p(%@) SAME=%d",
            (void *)thin, NSStringFromClass([thin class]),
            (void *)tbc.tabBar, NSStringFromClass([tbc.tabBar class]),
            thin == (id)tbc.tabBar);
        DCDGLog(@"CTL tabBar.delegate=%@ selectedItem=%p items=%lu",
            NSStringFromClass([tbc.tabBar.delegate class]), (void *)tbc.tabBar.selectedItem,
            (unsigned long)tbc.tabBar.items.count);
        NSUInteger ii = 0;
        for (UITabBarItem *it in tbc.tabBar.items) {
            DCDGLog(@"  sysItem[%lu] ptr=%p title=%@ image=%@ selectedImage=%@ badge=%@%@",
                (unsigned long)ii, (void *)it, it.title,
                DCDGImgDesc(it.image), DCDGImgDesc(it.selectedImage), it.badgeValue ?: @"nil",
                it == tbc.tabBar.selectedItem ? @" <== selected" : @"");
            ii++;
        }
        // 角标持有者（只读 getter，不钩 AMBadge 本体）
        for (NSString *bn in @[@"feedBadge", @"mineBadge", @"shCarBadge", @"chooseCarBadge",
                              @"serverBadge", @"brandBadge", @"interesDotBadge", @"tabDriverBadge",
                              @"buyerDotBadge", @"buyerTagBadge", @"mineBgImageDotBadge"]) {
            id b = DCDGGetObj(vc, bn);
            if (b) DCDGLog(@"  badge %@ = %p(%@) superview=%@", bn, (void *)b,
                           NSStringFromClass([b class]), NSStringFromClass([(UIView *)b superview].class));
        }
        DCDGLog(@"CTL currentTabName=%@ currentTabTxt=%@", DCDGGetObj(vc, @"currentTabName"), DCDGGetObj(vc, @"currentTabTxt"));
    }

    // 找底栏视图（AMThinTabBar 类实例）
    NSMutableArray *bars = [NSMutableArray array];
    if (gBarCls) DCDGCollectViews(kw, gBarCls, bars);
    DCDGLog(@"AMThinTabBar views found=%lu", (unsigned long)bars.count);
    for (UIView *bar in bars) {
        DCDGLog(@"BAR ptr=%p f=%@ hidden=%d a=%.2f superview=%@ superchain=%@",
            (void *)bar, DCDGFrameDesc(bar.frame), bar.hidden, bar.alpha,
            NSStringFromClass([bar.superview class]),
            bar.superview ? NSStringFromClass([bar.superview.superview class]) : @"nil");
        NSArray *tis = (NSArray *)DCDGGetObj(bar, @"tabItems");
        DCDGLog(@"BAR tabItems count=%lu tabBarController=%@", (unsigned long)tis.count,
            NSStringFromClass([DCDGGetObj(bar, @"tabBarController") class]));
        NSUInteger ti = 0;
        for (id item in tis) { DCDGDumpThinItem(item, (NSInteger)ti); ti++; }
        if ([bar isKindOfClass:[UITabBar class]]) {
            UITabBar *tb = (UITabBar *)bar;
            DCDGLog(@"BAR as UITabBar: items=%lu selectedItem=%p barStyle=%ld translucent=%d bgImg=%@ shadowImg=%@",
                (unsigned long)tb.items.count, (void *)tb.selectedItem, (long)tb.barStyle,
                tb.translucent, DCDGImgDesc(tb.backgroundImage), DCDGImgDesc(tb.shadowImage));
        }
        NSMutableArray *platters = [NSMutableArray array];
        DCDGCollectViews(bar, NSClassFromString(@"_UITabBarItemPlatterView"), platters);
        NSMutableArray *sysBtns = [NSMutableArray array];
        DCDGCollectViews(bar, NSClassFromString(@"UITabBarButton"), sysBtns);
        DCDGLog(@"BAR _UITabBarItemPlatterView=%lu UITabBarButton=%lu",
            (unsigned long)platters.count, (unsigned long)sysBtns.count);
        // 命中测试（只读查询）：每个 thin item 中心点最终命中谁——决定点击漏斗走系统按钮还是 item 本体
        if (tis) {
            NSUInteger hi = 0;
            for (id item in tis) {
                UIView *iv = (UIView *)item;
                if ([iv isKindOfClass:[UIView class]] && iv.superview) {
                    CGPoint c = [bar convertPoint:CGPointMake(CGRectGetMidX(iv.bounds), CGRectGetMidY(iv.bounds)) fromView:iv];
                    UIView *hit = nil;
                    @try { hit = [bar hitTest:c withEvent:nil]; } @catch (NSException *e) { }
                    DCDGLog(@"  hitTest thinItem[%lu] center=(%.0f,%.0f) -> %@%s", (unsigned long)hi, c.x, c.y,
                            NSStringFromClass([hit class]), hit == iv ? " (item itself)" : "");
                }
                hi++;
            }
        }
        NSMutableString *tree = [NSMutableString string];
        int lines = 0;
        DCDGDumpView(bar, bar, 0, tree, &lines);
        DCDGLog(@"bar tree (%d lines):\n%@", lines, tree);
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

#pragma mark - 导出按钮（唯一新增 UI，与虎扑观察版同款）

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

#pragma mark - 钩子安装通用件

// 方法不存在记 missing；参数个数不符记 mismatch 跳过；安装前打类型编码。返回原 IMP（失败为 NULL）。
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

static IMP DCDGSwapClassMethod(Class cls, SEL sel, IMP newImp, unsigned expectedArgs, const char *label) {
    if (!cls) { DCDGLog(@"hook %s: class nil, skipped", label); return NULL; }
    Method m = class_getClassMethod(cls, sel);
    if (!m) { DCDGLog(@"hook %s: missing +%@ on %@", label, NSStringFromSelector(sel), NSStringFromClass(cls)); return NULL; }
    unsigned argc = method_getNumberOfArguments(m);
    const char *enc = method_getTypeEncoding(m);
    DCDGLog(@"hook %s: +%@ %@ types=%s argc=%u", label, NSStringFromClass(cls),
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

#pragma mark - 钩子（全部 log-only）

// --- 工厂：+setupTabBarController:（类方法；属主类静态未定，运行时扫描定位） ---
// 静态证据：函数体 0x11004f070 起，内含 alloc AMThinTabBarController/AMThinTabBar、
// KVC setValue:forKeyPath:@"tabBar" 装栏、setTabItems:、setViewControllers:animated:。
// 签名按函数体推断为 +(id)setupTabBarController:(NSArray *)vcs；安装前以运行时类型编码为准，
// argc!=3 即跳过。属主类若有多个候选则只记不钩（防误钩类别/同名方法）。
static IMP gOrigSetupFactory = NULL;
static id DCDG_SetupFactory(id self, SEL _cmd, id arg) {
    DCDGLog(@"EVENT +setupTabBarController: ENTER owner=%@ arg=%@(%lu)",
            NSStringFromClass(self), NSStringFromClass([arg class]),
            [arg isKindOfClass:[NSArray class]] ? (unsigned long)[(NSArray *)arg count] : 0UL);
    id r = ((id (*)(id, SEL, id))gOrigSetupFactory)(self, _cmd, arg);
    DCDGLog(@"EVENT +setupTabBarController: EXIT -> %@ ptr=%p", NSStringFromClass([r class]), (void *)r);
    DCDGScheduleDump(@"after +setupTabBarController:", 1.0);
    return r;
}

// --- 控制器：viewDidLoad (v16@0:8, argc=2) ---
static IMP gOrigCtlViewDidLoad = NULL;
static void DCDG_CtlViewDidLoad(id self, SEL _cmd) {
    DCDGLog(@"EVENT ctl viewDidLoad ENTER ptr=%p", (void *)self);
    ((void (*)(id, SEL))gOrigCtlViewDidLoad)(self, _cmd);
    DCDGLog(@"EVENT ctl viewDidLoad EXIT");
    DCDGScheduleDump(@"after ctl viewDidLoad", 0.8);
}

// --- 控制器：setSelectedIndex: (v24@0:8Q16, argc=3) — 覆写版切页点 ---
static IMP gOrigCtlSetSelIdx = NULL;
static void DCDG_CtlSetSelIdx(id self, SEL _cmd, NSUInteger idx) {
    DCDGLog(@"EVENT ctl setSelectedIndex: %lu (was itemIndex=%ld last=%ld)",
            (unsigned long)idx, (long)DCDGGetInt(self, @"itemIndex", -999),
            (long)DCDGGetInt(self, @"lastSelectedIndex", -999));
    ((void (*)(id, SEL, NSUInteger))gOrigCtlSetSelIdx)(self, _cmd, idx);
    DCDGLog(@"EVENT ctl setSelectedIndex: EXIT selectedIndex=%ld",
            (long)[(UITabBarController *)self selectedIndex]);
    DCDGScheduleDump(@"after ctl setSelectedIndex", 0.8);
}

// --- 控制器：tabBar:didSelectItem: (v32@0:8@16@24, argc=4) — UITabBarDelegate 漏斗候选 ---
static IMP gOrigCtlTabBarDidSelect = NULL;
static void DCDG_CtlTabBarDidSelect(id self, SEL _cmd, id bar, id item) {
    DCDGLog(@"EVENT ctl tabBar:didSelectItem: bar=%p(%@) item=%p title=%@ barItems=%lu",
            (void *)bar, NSStringFromClass([bar class]), (void *)item,
            DCDGGetObj(item, @"title"),
            [bar isKindOfClass:[UITabBar class]] ? (unsigned long)[(UITabBar *)bar items].count : 0UL);
    ((void (*)(id, SEL, id, id))gOrigCtlTabBarDidSelect)(self, _cmd, bar, item);
    DCDGLog(@"EVENT ctl tabBar:didSelectItem: EXIT selectedIndex=%ld itemIndex=%ld",
            (long)[(UITabBarController *)self selectedIndex], (long)DCDGGetInt(self, @"itemIndex", -999));
    DCDGScheduleDump(@"after tabBar:didSelectItem", 0.8);
}

// --- 控制器：tabBarController:shouldSelectViewController: (B32, argc=4) ---
static IMP gOrigCtlShouldSelect = NULL;
static BOOL DCDG_CtlShouldSelect(id self, SEL _cmd, id tbc, id vc) {
    BOOL r = ((BOOL (*)(id, SEL, id, id))gOrigCtlShouldSelect)(self, _cmd, tbc, vc);
    DCDGLog(@"EVENT ctl tabBarController:shouldSelectViewController: vc=%@ -> %d",
            NSStringFromClass([vc class]), r);
    return r;
}

// --- 控制器：tabBarController:didSelectViewController: (v32, argc=4) ---
static IMP gOrigCtlDidSelectVC = NULL;
static void DCDG_CtlDidSelectVC(id self, SEL _cmd, id tbc, id vc) {
    DCDGLog(@"EVENT ctl tabBarController:didSelectViewController: vc=%@", NSStringFromClass([vc class]));
    ((void (*)(id, SEL, id, id))gOrigCtlDidSelectVC)(self, _cmd, tbc, vc);
}

// --- 控制器：hideThinTabBar: / showThinTabBar: / setThinBarHidden: (v20@0:8B16, argc=3) ---
static IMP gOrigHideThin = NULL;
static void DCDG_HideThin(id self, SEL _cmd, BOOL animated) {
    DCDGLog(@"EVENT ctl hideThinTabBar: animated=%d (thinBarHidden was %d)", animated, DCDGGetBool(self, @"thinBarHidden", NO));
    ((void (*)(id, SEL, BOOL))gOrigHideThin)(self, _cmd, animated);
    DCDGScheduleDump(@"after hideThinTabBar", 0.5);
}
static IMP gOrigShowThin = NULL;
static void DCDG_ShowThin(id self, SEL _cmd, BOOL animated) {
    DCDGLog(@"EVENT ctl showThinTabBar: animated=%d (thinBarHidden was %d)", animated, DCDGGetBool(self, @"thinBarHidden", NO));
    ((void (*)(id, SEL, BOOL))gOrigShowThin)(self, _cmd, animated);
    DCDGScheduleDump(@"after showThinTabBar", 0.5);
}
static IMP gOrigSetThinHidden = NULL;
static void DCDG_SetThinHidden(id self, SEL _cmd, BOOL hidden) {
    DCDGLog(@"EVENT ctl setThinBarHidden: %d", hidden);
    ((void (*)(id, SEL, BOOL))gOrigSetThinHidden)(self, _cmd, hidden);
}

// --- 控制器：changeToServerTab (v16, argc=2) / handleTabChange… (B72, argc=9) ---
static IMP gOrigChangeServer = NULL;
static void DCDG_ChangeServer(id self, SEL _cmd) {
    DCDGLog(@"EVENT ctl changeToServerTab ENTER");
    ((void (*)(id, SEL))gOrigChangeServer)(self, _cmd);
    DCDGLog(@"EVENT ctl changeToServerTab EXIT");
    DCDGScheduleDump(@"after changeToServerTab", 1.0);
}
static IMP gOrigHandleTabChange = NULL;
static BOOL DCDG_HandleTabChange(id self, SEL _cmd, unsigned long long a, unsigned long long b,
                                 unsigned long long c, unsigned long long d, id e, id f, id g) {
    BOOL r = ((BOOL (*)(id, SEL, unsigned long long, unsigned long long, unsigned long long,
                        unsigned long long, id, id, id))gOrigHandleTabChange)(self, _cmd, a, b, c, d, e, f, g);
    DCDGLog(@"EVENT ctl handleTabChangeForTabIndex:... tabIndex=%llu -> %d", a, r);
    return r;
}

// --- 控制器：角标应用层（只记计数；AMBadge 本体不钩） ---
static long gBadgeLogCount = 0;
static void DCDGBadgeLog(const char *name, id self, id arg) {
    if (++gBadgeLogCount <= 60)
        DCDGLog(@"EVENT ctl badge %s self=%p arg=%@", name, (void *)self, arg);
}
static IMP gOrigUpdMsgBadge = NULL;
static void DCDG_UpdMsgBadge(id self, SEL _cmd) {
    DCDGBadgeLog("updateMessageBadge", self, nil);
    ((void (*)(id, SEL))gOrigUpdMsgBadge)(self, _cmd);
}
static IMP gOrigUpdMineBadge = NULL;
static void DCDG_UpdMineBadge(id self, SEL _cmd, id item) {
    DCDGBadgeLog("updateMineBadgeWithItem:", self, item);
    ((void (*)(id, SEL, id))gOrigUpdMineBadge)(self, _cmd, item);
}
static IMP gOrigUpdInterest = NULL;
static void DCDG_UpdInterest(id self, SEL _cmd) {
    DCDGBadgeLog("updateInterestBadge", self, nil);
    ((void (*)(id, SEL))gOrigUpdInterest)(self, _cmd);
}
static IMP gOrigShowCarBadge = NULL;
static void DCDG_ShowCarBadge(id self, SEL _cmd, id arg) {
    DCDGBadgeLog("showCarBadge:", self, arg);
    ((void (*)(id, SEL, id))gOrigShowCarBadge)(self, _cmd, arg);
}
static IMP gOrigUpdScore = NULL;
static void DCDG_UpdScore(id self, SEL _cmd, id arg) {
    DCDGBadgeLog("updateScoreBadge:", self, arg);
    ((void (*)(id, SEL, id))gOrigUpdScore)(self, _cmd, arg);
}

// --- 控制器：traitCollectionDidChange: (v24, argc=3) — 深浅色/重建探测 ---
static IMP gOrigCtlTrait = NULL;
static void DCDG_CtlTrait(id self, SEL _cmd, id prev) {
    UITraitCollection *p = (UITraitCollection *)prev;
    DCDGLog(@"EVENT ctl traitCollectionDidChange: prevStyle=%ld nowStyle=%ld",
            (long)(p ? p.userInterfaceStyle : -1),
            (long)[(UIViewController *)self traitCollection].userInterfaceStyle);
    ((void (*)(id, SEL, id))gOrigCtlTrait)(self, _cmd, prev);
    DCDGScheduleDump(@"after ctl traitCollectionDidChange", 0.8);
}

// --- 控制器：setViewControllers:animated: (v28@0:8@16B24, argc=4) ---
static IMP gOrigCtlSetVCs = NULL;
static void DCDG_CtlSetVCs(id self, SEL _cmd, id vcs, BOOL animated) {
    DCDGLog(@"EVENT ctl setViewControllers:animated: count=%lu animated=%d",
            [vcs isKindOfClass:[NSArray class]] ? (unsigned long)[(NSArray *)vcs count] : 0UL, animated);
    ((void (*)(id, SEL, id, BOOL))gOrigCtlSetVCs)(self, _cmd, vcs, animated);
    DCDGScheduleDump(@"after ctl setViewControllers", 0.8);
}

// --- 栏：setTabItems: (v24, argc=3) — items 数据入栏点 ---
static IMP gOrigBarSetTabItems = NULL;
static void DCDG_BarSetTabItems(id self, SEL _cmd, id items) {
    DCDGLog(@"EVENT bar setTabItems: count=%lu bar=%p",
            [items isKindOfClass:[NSArray class]] ? (unsigned long)[(NSArray *)items count] : 0UL, (void *)self);
    if ([items isKindOfClass:[NSArray class]]) {
        NSUInteger i = 0;
        for (id it in (NSArray *)items) { DCDGDumpThinItem(it, (NSInteger)i); i++; }
    }
    ((void (*)(id, SEL, id))gOrigBarSetTabItems)(self, _cmd, items);
    DCDGScheduleDump(@"after bar setTabItems", 0.8);
}

// --- 栏：setCurrentIndex: (v24@0:8q16, argc=3) — 栏侧选中同步点 ---
static IMP gOrigBarSetCurIdx = NULL;
static void DCDG_BarSetCurIdx(id self, SEL _cmd, NSInteger idx) {
    DCDGLog(@"EVENT bar setCurrentIndex: %ld", (long)idx);
    ((void (*)(id, SEL, NSInteger))gOrigBarSetCurIdx)(self, _cmd, idx);
    DCDGScheduleDump(@"after bar setCurrentIndex", 0.5);
}

// --- 栏：setupTabBarItems (v16, argc=2) — 栏内布局装配 ---
static IMP gOrigBarSetupItems = NULL;
static void DCDG_BarSetupItems(id self, SEL _cmd) {
    DCDGLog(@"EVENT bar setupTabBarItems bar=%p subviews=%lu", (void *)self,
            (unsigned long)[(UIView *)self subviews].count);
    ((void (*)(id, SEL))gOrigBarSetupItems)(self, _cmd);
}

// --- 栏：show: (v20@0:8B16, argc=3) — 栏显隐翻转候选 ---
static IMP gOrigBarShow = NULL;
static void DCDG_BarShow(id self, SEL _cmd, BOOL show) {
    DCDGLog(@"EVENT bar show: %d (hidden was %d)", show, [(UIView *)self isHidden]);
    ((void (*)(id, SEL, BOOL))gOrigBarShow)(self, _cmd, show);
    DCDGScheduleDump(@"after bar show:", 0.5);
}

// --- 栏：layoutSubviews (v16, argc=2) — 状态变化探测（hidden/frame/items 数） ---
static IMP gOrigBarLayout = NULL;
static char kBarStateKey;
static void DCDG_BarLayout(id self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigBarLayout)(self, _cmd);
    UIView *bar = (UIView *)self;
    NSArray *tis = (NSArray *)DCDGGetObj(bar, @"tabItems");
    NSString *state = [NSString stringWithFormat:@"hidden=%d f=%@ subviews=%lu tabItems=%lu",
        bar.hidden, DCDGFrameDesc(bar.frame), (unsigned long)bar.subviews.count, (unsigned long)tis.count];
    NSString *last = objc_getAssociatedObject(bar, &kBarStateKey);
    if (last && ![last isEqualToString:state]) {
        DCDGLog(@"EVENT bar state changed: %@ -> %@", last, state);
        DCDGScheduleDump(@"bar state changed", 0.3);
    }
    if (![last isEqualToString:state])
        objc_setAssociatedObject(bar, &kBarStateKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// --- Item：setItemSelected: (v20@0:8B16, argc=3) — item 选中态同步点 ---
static IMP gOrigItemSetSel = NULL;
static void DCDG_ItemSetSel(id self, SEL _cmd, BOOL selected) {
    DCDGLog(@"EVENT item setItemSelected: %d item=%p index=%ld title=%@", selected, (void *)self,
            (long)DCDGGetInt(self, @"index", -999), DCDGGetObj(self, @"title"));
    ((void (*)(id, SEL, BOOL))gOrigItemSetSel)(self, _cmd, selected);
}

// --- Item：setSelected: (v20, argc=3) ---
static IMP gOrigItemSetSelected = NULL;
static void DCDG_ItemSetSelected(id self, SEL _cmd, BOOL selected) {
    DCDGLog(@"EVENT item setSelected: %d item=%p index=%ld", selected, (void *)self,
            (long)DCDGGetInt(self, @"index", -999));
    ((void (*)(id, SEL, BOOL))gOrigItemSetSelected)(self, _cmd, selected);
}

// --- Item：initWithTitleAndIcon:iconUnselected:iconSelected:selectLottieName:fullImageUrl:type: ---
// 类型编码 @64@0:8@16@24@32@40@48q56 → 6 个实参（5×@ + 1×q），argc=8。
// 参数序按选择器名：titleAndIcon / iconUnselected / iconSelected / selectLottieName / fullImageUrl / type。
static IMP gOrigItemInit = NULL;
static id DCDG_ItemInit(id self, SEL _cmd, id title, id iconUnsel, id iconSel, id lottie, id fullUrl, NSInteger type) {
    id r = ((id (*)(id, SEL, id, id, id, id, id, NSInteger))gOrigItemInit)(self, _cmd, title, iconUnsel, iconSel, lottie, fullUrl, type);
    DCDGLog(@"EVENT item init titleAndIcon=%@ iconUnselected=%@ iconSelected=%@ lottie=%@ fullUrl=%@ type=%ld -> ptr=%p",
            title, DCDGImgDesc((UIImage *)iconUnsel),
            DCDGImgDesc((UIImage *)iconSel), lottie, fullUrl, (long)type, (void *)r);
    return r;
}

// --- Item：traitCollectionDidChange: (v24, argc=3) ---
static IMP gOrigItemTrait = NULL;
static void DCDG_ItemTrait(id self, SEL _cmd, id prev) {
    DCDGLog(@"EVENT item traitCollectionDidChange: item=%p index=%ld", (void *)self,
            (long)DCDGGetInt(self, @"index", -999));
    ((void (*)(id, SEL, id))gOrigItemTrait)(self, _cmd, prev);
    DCDGScheduleDump(@"after item trait change", 0.8);
}

// --- Item：showBadgeText:backColor: (v32, argc=4) — item 级角标挂载 ---
static IMP gOrigItemBadge = NULL;
static void DCDG_ItemBadge(id self, SEL _cmd, id text, id color) {
    DCDGLog(@"EVENT item showBadgeText: %@ item=%p index=%ld", text, (void *)self,
            (long)DCDGGetInt(self, @"index", -999));
    ((void (*)(id, SEL, id, id))gOrigItemBadge)(self, _cmd, text, color);
}

// --- 系统：UITabBarController setSelectedIndex: (v@0:8q16 系统签名, argc=3) ---
// 注意：AMThinTabBarController 自己覆写了此方法（IMP 不同），钩系统类只覆盖
// super 调用与其他原生 TBC 实例，日志里带 self 类名区分。
static IMP gOrigTBCSetSel = NULL;
static void DCDG_TBCSetSel(id self, SEL _cmd, NSInteger idx) {
    DCDGLog(@"EVENT UITabBarController setSelectedIndex: %ld self=%@", (long)idx, NSStringFromClass([self class]));
    ((void (*)(id, SEL, NSInteger))gOrigTBCSetSel)(self, _cmd, idx);
}

// --- 系统：UITabBar setSelectedItem: (argc=3)；须为 UITabBar 自有方法才钩 ---
static IMP gOrigBarSetSelItem = NULL;
static void DCDG_BarSetSelItem(id self, SEL _cmd, id item) {
    DCDGLog(@"EVENT UITabBar setSelectedItem: item=%p title=%@ bar=%@",
            (void *)item, DCDGGetObj(item, @"title"), NSStringFromClass([self class]));
    ((void (*)(id, SEL, id))gOrigBarSetSelItem)(self, _cmd, item);
}

// --- UIViewController viewWillAppear: (argc=3) — 二级页/hidesBottomBar 观察 ---
static IMP gOrigViewWillAppear = NULL;
static void DCDG_ViewWillAppear(id self, SEL _cmd, BOOL animated) {
    ((void (*)(id, SEL, BOOL))gOrigViewWillAppear)(self, _cmd, animated);
    UIViewController *vc = (UIViewController *)self;
    if ([vc isKindOfClass:[UITabBarController class]]) return;
    UITabBarController *tbc = vc.tabBarController;
    if (!tbc) return;
    DCDGLog(@"EVENT viewWillAppear: %@ hidesBottomBar=%d navStack=%lu tabBarHidden=%d tabBarFrame=%@",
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
        DCDGLog(@"DCDGlassObserve-v0.1 observe install start (pure observe, zero behavior change)");
        DCDGLog(@"log file: %@", DCDGDocPath());
    }
    gCtlCls = NSClassFromString(@"AMThinTabBarController");
    gBarCls = NSClassFromString(@"AMThinTabBar");
    gItemCls = NSClassFromString(@"AMThinTabBarItem");
    DCDGLog(@"classes: ctl=%@ bar=%@ item=%@", gCtlCls, gBarCls, gItemCls);
    if (gCtlCls) {
        DCDGLog(@"ctl superclass chain: %@ -> %@ -> %@",
            NSStringFromClass(class_getSuperclass(gCtlCls)),
            NSStringFromClass(class_getSuperclass(class_getSuperclass(gCtlCls))),
            NSStringFromClass(class_getSuperclass(class_getSuperclass(class_getSuperclass(gCtlCls)))));
    }
    if (gBarCls) DCDGLog(@"bar superclass: %@", NSStringFromClass(class_getSuperclass(gBarCls)));
    if (gItemCls) DCDGLog(@"item superclass: %@", NSStringFromClass(class_getSuperclass(gItemCls)));
    if (!gCtlCls && !gBarCls) { DCDGLog(@"target classes not loaded yet, will retry"); return; }

    // 工厂类方法：全类扫描定位属主（实例/类方法两侧都查，类方法优先）
    if (!gOrigSetupFactory) {
        SEL fsel = NSSelectorFromString(@"setupTabBarController:");
        NSMutableArray *owners = [NSMutableArray array];
        int n = objc_getClassList(NULL, 0);
        if (n > 0) {
            Class *list = (__unsafe_unretained Class *)malloc(sizeof(Class) * n);
            objc_getClassList(list, n);
            for (int i = 0; i < n; i++) {
                if (class_getClassMethod(list[i], fsel)) [owners addObject:list[i]];
            }
            free(list);
        }
        DCDGLog(@"+setupTabBarController: owner candidates=%@", owners);
        if (owners.count == 1) {
            gOrigSetupFactory = DCDGSwapClassMethod((Class)owners[0], fsel, (IMP)DCDG_SetupFactory, 3, "factory-setupTabBarController");
        } else {
            DCDGLog(@"factory hook skipped: owners=%lu (need exactly 1)", (unsigned long)owners.count);
        }
    }

    if (gCtlCls) {
        if (!gOrigCtlViewDidLoad) gOrigCtlViewDidLoad = DCDGSwap(gCtlCls, @selector(viewDidLoad), (IMP)DCDG_CtlViewDidLoad, 2, "ctl-viewDidLoad");
        if (!gOrigCtlSetSelIdx) gOrigCtlSetSelIdx = DCDGSwap(gCtlCls, @selector(setSelectedIndex:), (IMP)DCDG_CtlSetSelIdx, 3, "ctl-setSelectedIndex");
        if (!gOrigCtlTabBarDidSelect) gOrigCtlTabBarDidSelect = DCDGSwap(gCtlCls, @selector(tabBar:didSelectItem:), (IMP)DCDG_CtlTabBarDidSelect, 4, "ctl-tabBarDidSelectItem");
        if (!gOrigCtlShouldSelect) gOrigCtlShouldSelect = DCDGSwap(gCtlCls, @selector(tabBarController:shouldSelectViewController:), (IMP)DCDG_CtlShouldSelect, 4, "ctl-shouldSelectVC");
        if (!gOrigCtlDidSelectVC) gOrigCtlDidSelectVC = DCDGSwap(gCtlCls, @selector(tabBarController:didSelectViewController:), (IMP)DCDG_CtlDidSelectVC, 4, "ctl-didSelectVC");
        if (!gOrigHideThin) gOrigHideThin = DCDGSwap(gCtlCls, @selector(hideThinTabBar:), (IMP)DCDG_HideThin, 3, "ctl-hideThinTabBar");
        if (!gOrigShowThin) gOrigShowThin = DCDGSwap(gCtlCls, @selector(showThinTabBar:), (IMP)DCDG_ShowThin, 3, "ctl-showThinTabBar");
        if (!gOrigSetThinHidden) gOrigSetThinHidden = DCDGSwap(gCtlCls, @selector(setThinBarHidden:), (IMP)DCDG_SetThinHidden, 3, "ctl-setThinBarHidden");
        if (!gOrigChangeServer) gOrigChangeServer = DCDGSwap(gCtlCls, @selector(changeToServerTab), (IMP)DCDG_ChangeServer, 2, "ctl-changeToServerTab");
        if (!gOrigHandleTabChange) gOrigHandleTabChange = DCDGSwap(gCtlCls,
            NSSelectorFromString(@"handleTabChangeForTabIndex:versionSwitchKey:oldVersion:newVersion:viewControllers:tempViewControllers:timeoutConfigKey:"),
            (IMP)DCDG_HandleTabChange, 9, "ctl-handleTabChange");
        if (!gOrigUpdMsgBadge) gOrigUpdMsgBadge = DCDGSwap(gCtlCls, @selector(updateMessageBadge), (IMP)DCDG_UpdMsgBadge, 2, "ctl-updateMessageBadge");
        if (!gOrigUpdMineBadge) gOrigUpdMineBadge = DCDGSwap(gCtlCls, @selector(updateMineBadgeWithItem:), (IMP)DCDG_UpdMineBadge, 3, "ctl-updateMineBadgeWithItem");
        if (!gOrigUpdInterest) gOrigUpdInterest = DCDGSwap(gCtlCls, @selector(updateInterestBadge), (IMP)DCDG_UpdInterest, 2, "ctl-updateInterestBadge");
        if (!gOrigShowCarBadge) gOrigShowCarBadge = DCDGSwap(gCtlCls, @selector(showCarBadge:), (IMP)DCDG_ShowCarBadge, 3, "ctl-showCarBadge");
        if (!gOrigUpdScore) gOrigUpdScore = DCDGSwap(gCtlCls, @selector(updateScoreBadge:), (IMP)DCDG_UpdScore, 3, "ctl-updateScoreBadge");
        if (!gOrigCtlTrait) gOrigCtlTrait = DCDGSwap(gCtlCls, @selector(traitCollectionDidChange:), (IMP)DCDG_CtlTrait, 3, "ctl-traitCollectionDidChange");
        if (!gOrigCtlSetVCs) gOrigCtlSetVCs = DCDGSwap(gCtlCls, @selector(setViewControllers:animated:), (IMP)DCDG_CtlSetVCs, 4, "ctl-setViewControllersAnimated");
    }
    if (gBarCls) {
        if (!gOrigBarSetTabItems) gOrigBarSetTabItems = DCDGSwap(gBarCls, @selector(setTabItems:), (IMP)DCDG_BarSetTabItems, 3, "bar-setTabItems");
        if (!gOrigBarSetCurIdx) gOrigBarSetCurIdx = DCDGSwap(gBarCls, @selector(setCurrentIndex:), (IMP)DCDG_BarSetCurIdx, 3, "bar-setCurrentIndex");
        if (!gOrigBarSetupItems) gOrigBarSetupItems = DCDGSwap(gBarCls, @selector(setupTabBarItems), (IMP)DCDG_BarSetupItems, 2, "bar-setupTabBarItems");
        if (!gOrigBarShow) gOrigBarShow = DCDGSwap(gBarCls, @selector(show:), (IMP)DCDG_BarShow, 3, "bar-show");
        if (!gOrigBarLayout) gOrigBarLayout = DCDGSwap(gBarCls, @selector(layoutSubviews), (IMP)DCDG_BarLayout, 2, "bar-layoutSubviews");
    }
    if (gItemCls) {
        if (!gOrigItemSetSel) gOrigItemSetSel = DCDGSwap(gItemCls, @selector(setItemSelected:), (IMP)DCDG_ItemSetSel, 3, "item-setItemSelected");
        if (!gOrigItemSetSelected) gOrigItemSetSelected = DCDGSwap(gItemCls, @selector(setSelected:), (IMP)DCDG_ItemSetSelected, 3, "item-setSelected");
        if (!gOrigItemInit) gOrigItemInit = DCDGSwap(gItemCls,
            NSSelectorFromString(@"initWithTitleAndIcon:iconUnselected:iconSelected:selectLottieName:fullImageUrl:type:"),
            (IMP)DCDG_ItemInit, 8, "item-initWithTitleAndIcon");
        if (!gOrigItemTrait) gOrigItemTrait = DCDGSwap(gItemCls, @selector(traitCollectionDidChange:), (IMP)DCDG_ItemTrait, 3, "item-traitCollectionDidChange");
        if (!gOrigItemBadge) gOrigItemBadge = DCDGSwap(gItemCls, @selector(showBadgeText:backColor:), (IMP)DCDG_ItemBadge, 4, "item-showBadgeText");
    }
    // 系统类：只钩其自有方法
    if (!gOrigTBCSetSel)
        gOrigTBCSetSel = DCDGSwap([UITabBarController class], @selector(setSelectedIndex:), (IMP)DCDG_TBCSetSel, 3, "tbc-setSelectedIndex");
    if (!gOrigBarSetSelItem) {
        if (DCDGIsOwnMethod([UITabBar class], @selector(setSelectedItem:)))
            gOrigBarSetSelItem = DCDGSwap([UITabBar class], @selector(setSelectedItem:), (IMP)DCDG_BarSetSelItem, 3, "uitabbar-setSelectedItem");
        else
            DCDGLog(@"hook uitabbar-setSelectedItem: not own method on UITabBar, SKIPPED");
    }
    DCDGLog(@"note: UIView setHidden:/setFrame: are inherited — NOT hooked; bar visibility tracked via show:/hideThinTabBar:/layoutSubviews state detection");
    DCDGLog(@"note: AMBadge methods are NOT hooked (global UI component; v20 lesson)");
    if (!gOrigViewWillAppear)
        gOrigViewWillAppear = DCDGSwap([UIViewController class], @selector(viewWillAppear:), (IMP)DCDG_ViewWillAppear, 3, "vc-viewWillAppear");

    static BOOL obsAdded = NO;
    if (!obsAdded) {
        obsAdded = YES;
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
            object:nil queue:[NSOperationQueue mainQueue]
            usingBlock:^(NSNotification *note) { (void)note; DCDGEnsureExportButton(); DCDGScheduleDump(@"didBecomeActive", 0.5); }];
    }

    gInstalled = YES;
    DCDGLog(@"install done");
    if (!gDumpScheduled) {
        gDumpScheduled = YES;
        DCDGScheduleDump(@"install+1s", 1.0);
        DCDGScheduleDump(@"install+3s", 3.0);
    }
}

@interface DCDGLoader : NSObject
@end
@implementation DCDGLoader
+ (void)load {
    DCDGInstall();
    dispatch_async(dispatch_get_main_queue(), ^{ DCDGInstall(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ DCDGInstall(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ DCDGInstall(); DCDGEnsureExportButton(); });
}
@end
