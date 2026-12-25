// HPSelfDraw-v0.5.m — 原生形态单变量实验：运行时复位底栏外观（v125 戳版专用）
// 目标：虎扑 8.1.9 v125 包（SDK 戳 26.0、v41 基线、无任何玻璃插件）。
// 侦察定案（native-form/RECON.md B5）：HPUITabBar 出生时自装了一份改过的
//   standardAppearance（透明背景配置 + backgroundImage/shadowImage 各塞一张
//   非 nil 的空 UIImage），疑似因此被系统按「开发者自备背景」处理、回贴边全宽，
//   拿不到 iOS 26 的悬浮玻璃形态。戳版已激活系统玻璃选中药丸，差的是栏本体形态。
// 本版只动一个变量：
//   钩 HPUITabBar 的 layoutSubviews（原实现先行），之后对每一根新栏只做一次——
//   把它的 standardAppearance 与 scrollEdgeAppearance 换成全新默认外观对象，
//   并记下复位前的 bg/shadow 图是否为 nil、复位前后 frame；
//   同一根栏后续布局只观察：外观若被虎扑改回（backgroundImage 变回非 nil）
//   只记一行 FORM REVERTED，绝不再复位（单变量＝只观察，不对抗）。
// 其余一律不做：不藏视图、不写 frame、不做手势、不碰按钮、不带场景桥接
//   （v125 基线不需要，本文件与它无关）、不引用任何新系统玻璃类。
// 纯运行时 swizzle（method_setImplementation，同 v0.1 的 HSDSwap 风格），无 substrate 依赖。
// 本文件按 MRC 编写。外观对象一律经 NSClassFromString + objc_msgSend 运行时取得，
// 不留链接期引用；所有外观读写都带 respondsToSelector 守卫。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

#pragma mark - 日志核心（沿 v0.1）

static NSMutableString *gLog = nil;          // 进程内单例，永不释放（MRC 下刻意）
static NSDate *gStart = nil;
static long gSeq = 0;
static BOOL gWritePending = NO;

static NSString *HSDocPath(void) {
    NSArray *dirs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *base = dirs.count ? dirs[0] : NSTemporaryDirectory();
    return [base stringByAppendingPathComponent:@"HPSelfDraw-v0.5-log.txt"];
}

static void HSDWriteFileNow(void) {
    @synchronized (gLog) {
        @try { [gLog writeToFile:HSDocPath() atomically:YES encoding:NSUTF8StringEncoding error:nil]; }
        @catch (NSException *e) { }
    }
}

static void HSDScheduleWrite(void) {
    if (gWritePending) return;
    gWritePending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        gWritePending = NO;
        HSDWriteFileNow();
    });
}

// 所有实验输出走这里：带序号 + 相对启动秒数。
static void HSDLog(NSString *fmt, ...) {
    if (!gLog) return;
    va_list ap; va_start(ap, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    @synchronized (gLog) {
        double t = gStart ? [[NSDate date] timeIntervalSinceDate:gStart] : 0;
        [gLog appendFormat:@"[#%ld +%.2fs] %@\n", ++gSeq, t, msg];
    }
    NSLog(@"[HPSD] %@", msg);
    [msg release];
    HSDScheduleWrite();
}

#pragma mark - 工具（HPFindClass / HPGetObj 与 v0.1 同款）

static Class HPFindClass(NSString *exact, NSString *contains, NSArray<NSString *> *excludes) {
    Class c = NSClassFromString(exact);
    if (c) return c;
    int n = objc_getClassList(NULL, 0);
    if (n <= 0) return nil;
    Class *list = (__unsafe_unretained Class *)malloc(sizeof(Class) * n);
    objc_getClassList(list, n);
    Class found = nil;
    for (int i = 0; i < n; i++) {
        NSString *name = NSStringFromClass(list[i]);
        if (![name containsString:contains]) continue;
        BOOL bad = NO;
        for (NSString *ex in excludes) if ([name containsString:ex]) { bad = YES; break; }
        if (!bad) { found = list[i]; break; }
    }
    free(list);
    return found;
}

static id HPGetObj(id obj, NSString *selName) {
    SEL s = NSSelectorFromString(selName);
    if (!obj || ![obj respondsToSelector:s]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(obj, s);
}

static NSString *HSDFrameDesc(CGRect f) {
    return [NSString stringWithFormat:@"(%.1f,%.1f,%.1f,%.1f)", f.origin.x, f.origin.y, f.size.width, f.size.height];
}

static UIWindow *HSDKeyWindow(void) {
    UIWindow *kw = nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) if (w.isKeyWindow) { kw = w; break; }
    if (!kw) kw = [UIApplication sharedApplication].windows.lastObject;
    return kw;
}

#pragma mark - 导出按钮（唯一新增 UI，沿 v0.1）

@interface HPSDExportHandler : NSObject
@property (nonatomic, assign) UIButton *btn;
- (void)onExport:(UIButton *)sender;
@end

static HPSDExportHandler *gExportHandler = nil;

@implementation HPSDExportHandler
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
    HSDLog(@"export button tapped: log copied to pasteboard (%lu chars)", (unsigned long)len);
}
@end

//  plain UIButton 直接挂 key window：不建覆盖窗口、不加全屏视图，按钮以外区域触摸与它无关。
//  key window 变了就摘旧挂新，同一 window 里绝不重复加。
static void HSDEnsureExportButton(void) {
    UIWindow *kw = HSDKeyWindow();
    if (!kw) return;
    if (!gExportHandler) gExportHandler = [[HPSDExportHandler alloc] init]; // 单例，永不释放
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        NSMutableArray *found = [NSMutableArray array];
        for (UIView *v in w.subviews) if (v.tag == 0x48504558) [found addObject:v];
        for (UIView *v in found) if (w != kw || v != found.firstObject) [v removeFromSuperview];
    }
    UIButton *btn = (UIButton *)[kw viewWithTag:0x48504558];
    if (!btn) {
        btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.tag = 0x48504558;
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
        HSDLog(@"export button attached to window %p", (void *)kw);
    }
    gExportHandler.btn = btn;
    [kw bringSubviewToFront:btn];
}

#pragma mark - 换 IMP 工具（沿 v0.1 HSDSwap）

// 方法不存在记 missing；参数个数不符记 mismatch 跳过；打类型编码；返回原 IMP。
static IMP HSDSwap(Class cls, SEL sel, IMP newImp, unsigned expectedArgs, const char *label) {
    if (!cls) { HSDLog(@"hook %s: class nil, skipped", label); return NULL; }
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) { HSDLog(@"hook %s: missing %@ on %@", label, NSStringFromSelector(sel), NSStringFromClass(cls)); return NULL; }
    unsigned argc = method_getNumberOfArguments(m);
    const char *enc = method_getTypeEncoding(m);
    HSDLog(@"hook %s: %@ %@ types=%s argc=%u", label, NSStringFromClass(cls),
           NSStringFromSelector(sel), enc ? enc : "?", argc);
    if (expectedArgs && argc != expectedArgs) {
        HSDLog(@"hook %s: argcount mismatch (expected %u), SKIPPED", label, expectedArgs);
        return NULL;
    }
    return method_setImplementation(m, newImp);
}

#pragma mark - 外观复位实验（本版唯一变量）

static IMP gOrigFormLayout = NULL;
static void *gResetBarPtr = NULL;      // 最近一根已复位栏的指针（只记地址，不持有对象）
static BOOL gRevertLogged = NO;        // 当前栏的 REVERTED 是否已打过
static void *gFrameAfterPtr = NULL;    // 已排过 FRAME-AFTER 的栏指针

static NSString *HSDNilDesc(id obj) { return obj ? @"non-nil" : @"nil"; }

// 只读外观状态 + 对新栏做一次复位。所有外观访问经运行时消息 + respondsToSelector 守卫。
static void HSDFormInspect(UITabBar *bar) {
    if (!bar) return;
    SEL setStd = @selector(setStandardAppearance:);
    SEL setEdge = @selector(setScrollEdgeAppearance:);
    if (![bar respondsToSelector:@selector(standardAppearance)] ||
        ![bar respondsToSelector:setStd]) {
        HSDLog(@"FORM SKIP bar=%p (standardAppearance get/set not available)", (void *)bar);
        return;
    }
    id stdApp = HPGetObj(bar, @"standardAppearance");
    id bgImg = stdApp ? HPGetObj(stdApp, @"backgroundImage") : nil;
    id shImg = stdApp ? HPGetObj(stdApp, @"shadowImage") : nil;

    if ((void *)bar != gResetBarPtr) {
        // 新栏（或第一根）：先记复位前状态，再复位一次。
        CGRect fBefore = bar.frame;
        HSDLog(@"FORM PRE bar=%p stdApp=%@ bgImg=%@ shadowImg=%@ frame=%@",
               (void *)bar, HSDNilDesc(stdApp), HSDNilDesc(bgImg), HSDNilDesc(shImg),
               HSDFrameDesc(fBefore));
        // 先占位再赋值：赋值本身会触发一轮布局、钩子会重入，
        // 重入时必须走下面的「只观察」分支，不能二次复位。
        gResetBarPtr = (void *)bar;
        gRevertLogged = NO;
        Class appCls = NSClassFromString(@"UITabBarAppearance");
        if (!appCls) {
            HSDLog(@"FORM RESET FAILED bar=%p: appearance class missing", (void *)bar);
            return;
        }
        id freshStd = [[appCls alloc] init];
        ((void (*)(id, SEL, id))objc_msgSend)(bar, setStd, freshStd);
        [freshStd release];
        if ([bar respondsToSelector:setEdge]) {
            id freshEdge = [[appCls alloc] init];
            ((void (*)(id, SEL, id))objc_msgSend)(bar, setEdge, freshEdge);
            [freshEdge release];
        }
        HSDLog(@"FORM RESET done bar=%p oldBgImg=%@ oldShadowImg=%@ frameBefore=%@",
               (void *)bar, HSDNilDesc(bgImg), HSDNilDesc(shImg), HSDFrameDesc(fBefore));
        if (gFrameAfterPtr != (void *)bar) {
            gFrameAfterPtr = (void *)bar;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                           dispatch_get_main_queue(), ^{
                HSDLog(@"FORM FRAME-AFTER bar=%p frame=%@", (void *)bar, HSDFrameDesc(bar.frame));
            });
        }
        return;
    }
    // 已复位的同一根栏：只观察外观有没有被虎扑改回去，绝不再复位。
    if (stdApp && bgImg && !gRevertLogged) {
        gRevertLogged = YES;
        HSDLog(@"FORM REVERTED bar=%p bgImg=non-nil", (void *)bar);
    }
}

static void HSD_FormLayout(id self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigFormLayout)(self, _cmd);
    @try { HSDFormInspect((UITabBar *)self); }
    @catch (NSException *e) { HSDLog(@"FORM inspect exception: %@", e); }
}

#pragma mark - 安装

static BOOL gInstalled = NO;

static void HSDInstall(void) {
    if (gInstalled) return;
    if (!gLog) {
        gLog = [[NSMutableString alloc] init];
        gStart = [[NSDate alloc] init];
        HSDLog(@"HPSelfDraw-v0.5 form-experiment install start");
    }
    Class barCls = HPFindClass(@"_TtC4HPUI10HPUITabBar", @"HPUITabBar", @[@"Button", @"Config"]);
    if (!barCls) {
        HSDLog(@"swift bar class not found yet (will retry); if absent this build stays inert");
        return;
    }
    if (!gOrigFormLayout)
        gOrigFormLayout = HSDSwap(barCls, @selector(layoutSubviews), (IMP)HSD_FormLayout, 2, "swift-layoutSubviews-form");

    // 回前台时重挂导出按钮（key window 可能已换）
    static BOOL obsAdded = NO;
    if (!obsAdded) {
        obsAdded = YES;
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
            object:nil queue:[NSOperationQueue mainQueue]
            usingBlock:^(NSNotification *note) { (void)note; HSDEnsureExportButton(); }];
    }

    gInstalled = (gOrigFormLayout != NULL);
    HSDLog(@"install done: layoutHook=%p", (void *)gOrigFormLayout);
}

@interface HPSDLoader : NSObject
@end
@implementation HPSDLoader
+ (void)load {
    HSDInstall();
    dispatch_async(dispatch_get_main_queue(), ^{ HSDInstall(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HSDInstall(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HSDInstall(); HSDEnsureExportButton(); });
}
@end
