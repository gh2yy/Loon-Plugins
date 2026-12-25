// HPSelfDraw-v1.0.m — 喂数版（feed-only）：底层补丁路线的数据面（v125 戳版 + 主程序 4 字节 NOP 专用）
// 架构前提（RECON3 定案，设计 (c)）：主程序 createTabBar 末尾唯一的装配调用
//   （0x1025b17c4 的 KVC setValue:forKeyPath:@"tabBar"）已被 NOP 掐断——
//   虎扑自建栏照常被造、存入容器属性、被 config/换肤/选中簿记消费，但永远
//   装不上；控制器的 tabBar 自始至终是 UIKit 的原装系统栏。本 dylib 因此
//   不再换装、不再藏栏、不再设保险丝——唯一职责：把「孤儿」自建栏按钮上的
//   数据（标题/两态图/两态标题色）搬进系统栏的 item，并在虎扑重建自建栏
//   （深浅切换等）后按新栏数据重喂。
// 数据触发：钩自建栏 updateButtonWithButton:selected:（v0.1 已验证签名
//   v28@0:8@16B24）——接收者即数据来源栏本身；每次调用原样转调 orig 后，
//   以 0.05s 去抖调度一次填充尝试（一轮 3 个按钮的调用合并为一次填充）。
//   另有开场轮询（0.3s/拍、约 30s）负责找容器并补做首填（防 updateButton
//   轮次早于钩子安装的极端情况）；轮询还兜底捕获数据栏指针（见
//   HSDTryPropertyBar 的守卫式属性直读，仅作指针发现、读到的指针必须过
//   类校验才采用）。
// 填充：3 个按钮须个个有非空标题与普通图才动手（数据未齐只记 FILL SKIP
//   等下一轮）；把 title/image/selectedImage 写进各子 VC 的 tabBarItem
//   （图缩 28x28pt、AlwaysOriginal，沿 v0.9），再把系统栏 items 直接设为
//   VC item 数组、selectedItem 设为 selectedIndex 处的 item。标题色沿
//   v0.9 HSDApplyColors 口径：只写标题文字色的外观 + tintColor，不碰背景。
//   填充幂等：以（栏指针 + 每按钮标题/两态图指针/两态色指针）为签名，
//   签名未变直接跳过，重复轮次不重复写。
// PATCH ABSENT 守卫：填充前先验容器现任 tabBar——若它仍是自建栏类，
//   说明底层补丁不在这个包里，记 PATCH ABSENT 并永久停喂（此后填充尝试
//   一律直接返回，绝不写任何东西）。系统栏类名非 UITabBar 本尊时只记一
//   笔日志、仍照常喂（判据只有「不是自建栏」这一条硬线）。
// 重建重喂：updateButton 的接收者指针变了即视为虎扑重建——记
//   REFILL newBar=<ptr>，换用新栏数据重填 + 按新栏重刷标题色。
// 只读观测（沿 v0.9）：容器 hp_tabbar:* 三件套纯日志钩子（其 VO/VOI 形态
//   的参数即自建栏，顺带作数据栏指针的第二捕获口）、selectedIndex 变化
//   日志（SEL）、应用内导出按钮。
// 硬禁区（审计以 grep 作证）：不写容器 tabBar（无 setValue:forKeyPath:、
//   无 setTabBar:）、不对任何栏调 setHidden:/写 hidden、无保险丝/恢复
//   逻辑、无 HPSceneBridge。
// 纯运行时 swizzle（method_setImplementation，沿 v0.1 的 HSDSwap 风格），
//   无 substrate 依赖。本文件按 MRC 编写。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <mach-o/dyld.h>
#import <string.h>

#pragma mark - 日志核心（沿 v0.1/v0.5）

static NSMutableString *gLog = nil;          // 进程内单例，永不释放（MRC 下刻意）
static NSDate *gStart = nil;
static long gSeq = 0;
static BOOL gWritePending = NO;

static NSString *HSDocPath(void) {
    NSArray *dirs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *base = dirs.count ? dirs[0] : NSTemporaryDirectory();
    return [base stringByAppendingPathComponent:@"HPSelfDraw-v1.0-log.txt"];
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

static double HSDElapsed(void) {
    return gStart ? [[NSDate date] timeIntervalSinceDate:gStart] : 0;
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

static UIWindow *HSDKeyWindow(void) {
    UIWindow *kw = nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) if (w.isKeyWindow) { kw = w; break; }
    if (!kw) kw = [UIApplication sharedApplication].windows.lastObject;
    return kw;
}

#pragma mark - 类（安装时解析）

static Class gSwiftBarCls = nil;   // _TtC4HPUI10HPUITabBar
static Class gSwiftBtnCls = nil;   // _TtC4HPUI16HPUITabBarButton
static Class gContainerCls = nil;  // *HPContainerTabBarViewController*

#pragma mark - 视图收集（沿 v0.1/v0.3）

static void HSDCollectViews(UIView *root, Class cls, NSMutableArray *out) {
    if (!root) return;
    if (cls && [root isKindOfClass:cls]) [out addObject:root];
    for (UIView *v in root.subviews) HSDCollectViews(v, cls, out);
}

// 自建栏内的按钮按水平位置排序（与屏幕从左到右一致）。
static NSArray *HSDSortedButtons(UIView *bar) {
    NSMutableArray *all = [NSMutableArray array];
    if (gSwiftBtnCls) HSDCollectViews(bar, gSwiftBtnCls, all);
    [all sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        CGFloat ax = CGRectGetMidX([bar convertRect:a.bounds fromView:a]);
        CGFloat bx = CGRectGetMidX([bar convertRect:b.bounds fromView:b]);
        return ax < bx ? NSOrderedAscending : (ax > bx ? NSOrderedDescending : NSOrderedSame);
    }];
    return all;
}

#pragma mark - 导出按钮（唯一新增 UI，沿 v0.1/v0.5）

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

#pragma mark - 换 IMP 工具（沿 v0.1/v0.5 HSDSwap）

// 方法不存在记 missing；expectedArgs 非 0 时参数个数不符记 mismatch 跳过；打类型编码；返回原 IMP。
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

// 只在类的自有方法表里找（不含继承）：换 IMP 前用来确认方法归属，避免误改父类方法。
static Method HSDDirectMethod(Class cls, SEL sel) {
    if (!cls) return NULL;
    unsigned count = 0;
    Method *list = class_copyMethodList(cls, &count);
    Method found = NULL;
    for (unsigned i = 0; i < count; i++) {
        if (method_getName(list[i]) == sel) { found = list[i]; break; }
    }
    free(list);
    return found;
}

// 沿继承链（止于 stopCls，不含）找方法的定义类；找不到返回 nil。
static Class HSDFindDefiningClass(Class cls, SEL sel, Class stopCls) {
    for (Class c = cls; c && c != stopCls; c = class_getSuperclass(c)) {
        if (HSDDirectMethod(c, sel)) return c;
    }
    return nil;
}

// 类型分类：0=标量（整型/BOOL，寄存器传递，与 NSInteger 签名的 IMP 兼容）、1=对象、2=其他（浮点/结构体等，不接）
static int HSDClassifyType(const char *t) {
    if (!t || !*t) return 2;
    char c = t[0];
    if (c == '@' || c == '#') return 1;
    if (strchr("cCsSiIlLqQB", c)) return 0;
    return 2;
}

#pragma mark - 喂数状态

static UITabBarController *gContainer = nil; // 找到后 retain（根 VC，进程级寿命；刻意持有以便全程观测）
static UITabBar *gDataBar = nil;             // retained：当前数据来源自建栏（容器属性里那条孤儿栏）；指针一变即虎扑重建
static BOOL gPatchAbsent = NO;               // PATCH ABSENT 锁存：置位后填充一律直接返回、永不写任何东西
static BOOL gStockClassNoted = NO;           // 系统栏类名非 UITabBar 本尊的提示只记一次
static NSString *gLastFillSig = nil;         // retained：上一次完整填充的数据签名（幂等判据）
static NSInteger gLastSel = -1;

static void HSDNoteDataBar(id bar, const char *src); // 前置声明：三件套捕获口共用
static void HSDScheduleFill(void);                   // 前置声明

#pragma mark - 只读观测：容器 hp_tabbar:* 三件套（沿 v0.9，签名运行时定型，通用 IMP 转调）
// 只记日志再原样转调 orig。VO/VOI 形态的参数即自建栏实例（v0.9 真机实录），
// 顺带作数据栏指针的第二捕获口：参数过自建栏类校验才交给 HSDNoteDataBar。

enum {
    TK_V0 = 0, TK_B0,   // 无额外参数
    TK_VI, TK_BI,       // (NSInteger)
    TK_VO, TK_BO,       // (id)
    TK_VOI, TK_BOI,     // (id, NSInteger)
    TK_VII, TK_BII      // (NSInteger, NSInteger)
};

typedef struct {
    SEL sel;
    IMP orig;
    int kind;
} HSDTrioEntry;

#define HSD_TRIO_MAX 10
static HSDTrioEntry gTrio[HSD_TRIO_MAX];
static int gTrioCount = 0;
static BOOL gTrioInstalled = NO;

static HSDTrioEntry *HSDFindTrio(SEL cmd) {
    for (int i = 0; i < gTrioCount; i++) if (gTrio[i].sel == cmd) return &gTrio[i];
    return NULL;
}

static void HSD_Trio_V0(id self, SEL _cmd) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    HSDLog(@"TRIO %@ called", NSStringFromSelector(_cmd));
    if (e && e->orig) ((void (*)(id, SEL))e->orig)(self, _cmd);
}
static BOOL HSD_Trio_B0(id self, SEL _cmd) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    BOOL r = e && e->orig ? ((BOOL (*)(id, SEL))e->orig)(self, _cmd) : YES;
    HSDLog(@"TRIO %@ called -> %d", NSStringFromSelector(_cmd), r ? 1 : 0);
    return r;
}
static void HSD_Trio_VI(id self, SEL _cmd, NSInteger a) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    HSDLog(@"TRIO %@ idx=%ld", NSStringFromSelector(_cmd), (long)a);
    if (e && e->orig) ((void (*)(id, SEL, NSInteger))e->orig)(self, _cmd, a);
}
static BOOL HSD_Trio_BI(id self, SEL _cmd, NSInteger a) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    BOOL r = e && e->orig ? ((BOOL (*)(id, SEL, NSInteger))e->orig)(self, _cmd, a) : YES;
    HSDLog(@"TRIO %@ idx=%ld -> %d", NSStringFromSelector(_cmd), (long)a, r ? 1 : 0);
    return r;
}
static void HSD_Trio_VO(id self, SEL _cmd, id a) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    HSDLog(@"TRIO %@ arg=%p class=%@", NSStringFromSelector(_cmd), (void *)a,
           a ? NSStringFromClass([a class]) : @"(nil)");
    if (a && gSwiftBarCls && [a isKindOfClass:gSwiftBarCls]) HSDNoteDataBar(a, "trio");
    if (e && e->orig) ((void (*)(id, SEL, id))e->orig)(self, _cmd, a);
}
static BOOL HSD_Trio_BO(id self, SEL _cmd, id a) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    BOOL r = e && e->orig ? ((BOOL (*)(id, SEL, id))e->orig)(self, _cmd, a) : YES;
    HSDLog(@"TRIO %@ arg=%p class=%@ -> %d", NSStringFromSelector(_cmd), (void *)a,
           a ? NSStringFromClass([a class]) : @"(nil)", r ? 1 : 0);
    if (a && gSwiftBarCls && [a isKindOfClass:gSwiftBarCls]) HSDNoteDataBar(a, "trio");
    return r;
}
static void HSD_Trio_VOI(id self, SEL _cmd, id a, NSInteger b) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    HSDLog(@"TRIO %@ arg=%p class=%@ idx=%ld", NSStringFromSelector(_cmd), (void *)a,
           a ? NSStringFromClass([a class]) : @"(nil)", (long)b);
    if (a && gSwiftBarCls && [a isKindOfClass:gSwiftBarCls]) HSDNoteDataBar(a, "trio");
    if (e && e->orig) ((void (*)(id, SEL, id, NSInteger))e->orig)(self, _cmd, a, b);
}
static BOOL HSD_Trio_BOI(id self, SEL _cmd, id a, NSInteger b) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    BOOL r = e && e->orig ? ((BOOL (*)(id, SEL, id, NSInteger))e->orig)(self, _cmd, a, b) : YES;
    HSDLog(@"TRIO %@ arg=%p class=%@ idx=%ld -> %d", NSStringFromSelector(_cmd), (void *)a,
           a ? NSStringFromClass([a class]) : @"(nil)", (long)b, r ? 1 : 0);
    if (a && gSwiftBarCls && [a isKindOfClass:gSwiftBarCls]) HSDNoteDataBar(a, "trio");
    return r;
}
static void HSD_Trio_VII(id self, SEL _cmd, NSInteger a, NSInteger b) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    HSDLog(@"TRIO %@ a=%ld b=%ld", NSStringFromSelector(_cmd), (long)a, (long)b);
    if (e && e->orig) ((void (*)(id, SEL, NSInteger, NSInteger))e->orig)(self, _cmd, a, b);
}
static BOOL HSD_Trio_BII(id self, SEL _cmd, NSInteger a, NSInteger b) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    BOOL r = e && e->orig ? ((BOOL (*)(id, SEL, NSInteger, NSInteger))e->orig)(self, _cmd, a, b) : YES;
    HSDLog(@"TRIO %@ a=%ld b=%ld -> %d", NSStringFromSelector(_cmd), (long)a, (long)b, r ? 1 : 0);
    return r;
}

static IMP HSDTrioIMPForKind(int kind) {
    switch (kind) {
        case TK_V0:  return (IMP)HSD_Trio_V0;
        case TK_B0:  return (IMP)HSD_Trio_B0;
        case TK_VI:  return (IMP)HSD_Trio_VI;
        case TK_BI:  return (IMP)HSD_Trio_BI;
        case TK_VO:  return (IMP)HSD_Trio_VO;
        case TK_BO:  return (IMP)HSD_Trio_BO;
        case TK_VOI: return (IMP)HSD_Trio_VOI;
        case TK_BOI: return (IMP)HSD_Trio_BOI;
        case TK_VII: return (IMP)HSD_Trio_VII;
        case TK_BII: return (IMP)HSD_Trio_BII;
    }
    return NULL;
}

static void HSDInstallTrio(void) {
    if (gTrioInstalled) return;
    if (!gContainerCls) return;
    gTrioInstalled = YES;
    // RECON2 解出的原始拼写（注意虎扑的 shoule）+ 常见变体，逐个查自有方法表。
    static const char *candidates[] = {
        "hp_tabbar:willSelectedAt:",
        "hp_tabbar:didSelectedAt:",
        "hp_tabbar:shouleSelectedAt:",
        "hp_tabbar:shouldSelectedAt:",
        "hp_tabbarShouldSelectedAt:",
        "hp_tabbarWillSelectedAt:",
        "hp_tabbarDidSelectedAt:",
        "hp_tabbarShouleSelectedAt:",
    };
    for (unsigned ci = 0; ci < sizeof(candidates) / sizeof(candidates[0]); ci++) {
        const char *name = candidates[ci];
        SEL sel = sel_registerName(name);
        Method m = HSDDirectMethod(gContainerCls, sel);
        if (!m) { HSDLog(@"TRIO absent %s", name); continue; }
        unsigned argc = method_getNumberOfArguments(m);
        char *ret = method_copyReturnType(m);
        int retKind = 2; // 0=void 1=BOOL 2=其他
        if (ret) {
            if (strcmp(ret, "v") == 0) retKind = 0;
            else if (strcmp(ret, "B") == 0 || strcmp(ret, "c") == 0 || strcmp(ret, "C") == 0) retKind = 1;
        }
        int a1 = -1, a2 = -1;
        if (argc >= 3) { char *t = method_copyArgumentType(m, 2); a1 = HSDClassifyType(t); free(t); }
        if (argc >= 4) { char *t = method_copyArgumentType(m, 3); a2 = HSDClassifyType(t); free(t); }
        int kind = -1;
        if (retKind == 0 || retKind == 1) {
            BOOL b = (retKind == 1);
            if (argc == 2) kind = b ? TK_B0 : TK_V0;
            else if (argc == 3 && a1 == 0) kind = b ? TK_BI : TK_VI;
            else if (argc == 3 && a1 == 1) kind = b ? TK_BO : TK_VO;
            else if (argc == 4 && a1 == 1 && a2 == 0) kind = b ? TK_BOI : TK_VOI;
            else if (argc == 4 && a1 == 0 && a2 == 0) kind = b ? TK_BII : TK_VII;
        }
        if (kind < 0 || gTrioCount >= HSD_TRIO_MAX) {
            HSDLog(@"TRIO skip %s: unsupported signature ret=%s argc=%u a1=%d a2=%d (or table full)",
                   name, ret ? ret : "?", argc, a1, a2);
            if (ret) free(ret);
            continue;
        }
        // 先登记条目再换 IMP：万一换 IMP 的瞬间就有调用进来，IMP 查表能找到条目。
        HSDTrioEntry *e = &gTrio[gTrioCount];
        e->sel = sel; e->kind = kind; e->orig = NULL;
        gTrioCount++;
        IMP orig = HSDSwap(gContainerCls, sel, HSDTrioIMPForKind(kind), 0, "trio");
        e->orig = orig;
        if (orig) {
            HSDLog(@"TRIO hooked %s ret=%s argc=%u kind=%d", name, ret ? ret : "?", argc, kind);
        } else {
            gTrioCount--;
            HSDLog(@"TRIO hook FAILED %s", name);
        }
        if (ret) free(ret);
    }
}

#pragma mark - 容器定位（从窗口根 VC 递归找，沿 v0.9）

static UIViewController *HSDFindContainerIn(UIViewController *vc, int depth) {
    if (!vc || depth > 12) return nil;
    if ([vc isKindOfClass:[UITabBarController class]] &&
        [NSStringFromClass([vc class]) containsString:@"HPContainerTabBarViewController"]) return vc;
    for (UIViewController *c in vc.childViewControllers) {
        UIViewController *r = HSDFindContainerIn(c, depth + 1);
        if (r) return r;
    }
    if (vc.presentedViewController) {
        UIViewController *r = HSDFindContainerIn(vc.presentedViewController, depth + 1);
        if (r) return r;
    }
    return nil;
}

static UIViewController *HSDFindContainer(void) {
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        UIViewController *r = HSDFindContainerIn(w.rootViewController, 0);
        if (r) return r;
    }
    return nil;
}

#pragma mark - 数据栏指针捕获（updateButton 接收者为主、三件套参数为辅、属性直读兜底）

// 记下数据来源栏：同一实例重复到达不记账；指针变了 = 虎扑重建了自建栏
//（深浅切换整栏重造，RECON3 Q1），记 REFILL 并换用新栏（填充由调用方/
// 去抖链随后触发；此处只在「已有旧栏」时才算重建，首捕获不算）。
static void HSDNoteDataBar(id bar, const char *src) {
    if (!bar || !gSwiftBarCls || ![bar isKindOfClass:gSwiftBarCls]) return;
    if (gDataBar == (UITabBar *)bar) return;
    BOOL rebuild = (gDataBar != nil);
    UITabBar *old = gDataBar;
    gDataBar = [(UITabBar *)bar retain];
    [old release];
    if (rebuild) {
        HSDLog(@"REFILL newBar=%p (custom bar rebuilt; refilling from new data source, via=%s)", (void *)bar, src);
    } else {
        HSDLog(@"BARSRC dataBar=%p via=%s", (void *)bar, src);
    }
}

// 兜底指针发现（仅开场轮询、且尚未经钩子捕获到数据栏时用）：RECON3 定案
// 容器把自建栏存进自己的属性，其 Swift 字段偏移量存放在主程序全局量
// VA 0x104f489e0。直读链：主程序镜像 slide → 全局量里的偏移（须落在
// 0<off<4096 的合理区间）→ 容器 + 偏移处的指针 → 必须过自建栏类校验才
// 采用。任一环不过即放弃且不再重试（gPropTried 锁存）。这只是「找指针」
// 的只读动作，读到的栏仍只作数据来源——与全线纪律一致。
static BOOL gPropTried = NO;
static void HSDTryPropertyBar(void) {
    if (gPropTried || gDataBar || !gContainer) return;
    gPropTried = YES;
    const char *img = _dyld_get_image_name(0);
    if (!img || !strstr(img, "/hupu")) { HSDLog(@"BARSRC property-read skipped: image0=%s", img ? img : "(null)"); return; }
    intptr_t slide = _dyld_get_image_vmaddr_slide(0);
    uintptr_t globalVA = 0x104f489e0ULL;
    uint64_t off = *(volatile uint64_t *)(globalVA + (uintptr_t)slide);
    if (off == 0 || off >= 4096) { HSDLog(@"BARSRC property-read skipped: implausible ivar offset %llu", (unsigned long long)off); return; }
    id candidate = *(id *)((char *)(id)gContainer + (ptrdiff_t)off);
    if (candidate && gSwiftBarCls && [candidate isKindOfClass:gSwiftBarCls]) {
        HSDLog(@"BARSRC property-read bar=%p verified as custom bar class", (void *)candidate);
        HSDNoteDataBar(candidate, "property");
    } else {
        HSDLog(@"BARSRC property-read: candidate %p not a custom bar (class=%@); not adopted",
               (void *)candidate, candidate ? NSStringFromClass([candidate class]) : @"(nil)");
    }
}

#pragma mark - 标题色（沿 v0.9 HSDApplyColors 口径：只写标题色、不碰背景）
// 数据口：数据栏按钮的 normalTitleColor / highlightTitleColor（v0.1 已验证
// 的访问器），以 idx 0 为准；其余按钮逐个用 isEqual: 核对，不一致只记
// 日志。落点：新建 UITabBarAppearance，只给 stacked / inline /
// compactInline 三套布局外观写 normal/selected 标题文字色——绝不调任何
// configure*Background；standardAppearance 与 scrollEdgeAppearance 共用
// 同一实例，另把系统栏 tintColor 设为 highlight 色。图标不设 iconColor
//（原图 AlwaysOriginal，颜色自带）。任一环缺失整段跳过并记日志，绝不猜色。

static NSString *HSDColorDesc(UIColor *c) {
    if (!c) return @"(nil)";
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if ([c getRed:&r green:&g blue:&b alpha:&a]) {
        return [NSString stringWithFormat:@"rgba(%.3f,%.3f,%.3f,%.3f)", r, g, b, a];
    }
    return [c description];
}

static BOOL HSDSetTitleColor(id stateAppearance, UIColor *color) {
    SEL s = NSSelectorFromString(@"setTitleTextAttributes:");
    if (!stateAppearance || !color || ![stateAppearance respondsToSelector:s]) return NO;
    NSDictionary *attrs = @{ NSForegroundColorAttributeName: color };
    ((void (*)(id, SEL, id))objc_msgSend)(stateAppearance, s, attrs);
    return YES;
}

static BOOL HSDConfigLayoutAppearance(id layoutAppearance, UIColor *normalColor, UIColor *selectedColor) {
    if (!layoutAppearance) return NO;
    id normalState = HPGetObj(layoutAppearance, @"normal");
    id selectedState = HPGetObj(layoutAppearance, @"selected");
    if (!normalState || !selectedState) return NO;
    BOOL a = HSDSetTitleColor(normalState, normalColor);
    BOOL b = HSDSetTitleColor(selectedState, selectedColor);
    return a && b;
}

// 从数据栏按钮读两色并刷到系统栏（stockBar 须是容器现任 tabBar，调用方已验）。
static void HSDApplyColors(UITabBar *stockBar, NSArray *btns) {
    if (!stockBar || btns.count == 0) { HSDLog(@"COLORS skip: no buttons on data bar"); return; }
    UIColor *normalColor = (UIColor *)HPGetObj(btns[0], @"normalTitleColor");
    UIColor *selectedColor = (UIColor *)HPGetObj(btns[0], @"highlightTitleColor");
    if (!normalColor || !selectedColor) {
        HSDLog(@"COLORS skip: nil color normal=%d selected=%d (never guess)",
               normalColor ? 1 : 0, selectedColor ? 1 : 0);
        return;
    }
    for (NSUInteger i = 1; i < btns.count; i++) {
        UIColor *n = (UIColor *)HPGetObj(btns[i], @"normalTitleColor");
        UIColor *h = (UIColor *)HPGetObj(btns[i], @"highlightTitleColor");
        if (![n isEqual:normalColor] || ![h isEqual:selectedColor]) {
            HSDLog(@"COLORS buttons differ at idx=%lu normal=%@ selected=%@ (using idx 0)",
                   (unsigned long)i, HSDColorDesc(n), HSDColorDesc(h));
        }
    }
    Class appCls = NSClassFromString(@"UITabBarAppearance");
    if (!appCls) { HSDLog(@"COLORS skip: UITabBarAppearance class missing"); return; }
    id appearance = [[appCls alloc] init];
    BOOL ok = HSDConfigLayoutAppearance(HPGetObj(appearance, @"stackedLayoutAppearance"), normalColor, selectedColor)
           && HSDConfigLayoutAppearance(HPGetObj(appearance, @"inlineLayoutAppearance"), normalColor, selectedColor)
           && HSDConfigLayoutAppearance(HPGetObj(appearance, @"compactInlineLayoutAppearance"), normalColor, selectedColor);
    if (!ok) {
        HSDLog(@"COLORS skip: layout appearance chain incomplete; nothing assigned");
        [appearance release];
        return;
    }
    stockBar.standardAppearance = appearance;
    stockBar.scrollEdgeAppearance = appearance;
    stockBar.tintColor = selectedColor;
    HSDLog(@"COLORS normal=%@ selected=%@", HSDColorDesc(normalColor), HSDColorDesc(selectedColor));
    [appearance release];
}

#pragma mark - 填充（数据栏按钮 → 系统栏 item；幂等）

// 源图是 144x144px@1x（=144pt），不缩直接塞进 item 会撑爆；统一缩到 28x28pt、
// 按屏幕 scale 出图，渲染模式钉 AlwaysOriginal（沿 v0.9）。
static UIImage *HSDResize28(UIImage *src) {
    if (!src || src.size.width <= 0 || src.size.height <= 0) return nil;
    CGSize sz = CGSizeMake(28, 28);
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.scale = [UIScreen mainScreen].scale;
    fmt.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:sz format:fmt];
    UIImage *out = [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        (void)ctx;
        [src drawInRect:CGRectMake(0, 0, 28, 28)];
    }];
    [renderer release];
    if (!out) return nil;
    return [out imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
}

// 一次填充尝试。顺序：PATCH ABSENT 守卫 → 数据就绪检查 → 签名幂等 →
// 写 VC item → 系统栏 items 直设 + selectedItem → 标题色 → 记 FILL。
// 任何前置不过都只记一行日志返回，绝不半写。
static void HSDAttemptFill(const char *via) {
    if (gPatchAbsent) return; // 锁存：补丁不在，永不写
    if (!gContainer || !gDataBar) return;
    UITabBar *stockBar = gContainer.tabBar;
    if (!stockBar) return;
    // PATCH ABSENT 守卫：现任 tabBar 若仍是自建栏，说明装配没被掐断、
    // 底层补丁不在这个包里——记一笔并永久停喂。
    if (gSwiftBarCls && [stockBar isKindOfClass:gSwiftBarCls]) {
        gPatchAbsent = YES;
        HSDLog(@"PATCH ABSENT: container.tabBar is %@ (custom bar installed) -- binary patch not in effect; feed disabled, nothing will be written", NSStringFromClass([stockBar class]));
        return;
    }
    if (!gStockClassNoted && [stockBar class] != [UITabBar class]) {
        gStockClassNoted = YES;
        HSDLog(@"STOCK class=%@ (UITabBar subclass, not Hupu's custom bar) -- feeding as the stock bar", NSStringFromClass([stockBar class]));
    }
    NSArray *vcs = gContainer.viewControllers;
    NSArray *btns = HSDSortedButtons(gDataBar);
    NSUInteger n = vcs.count;
    if (n == 0 || btns.count < n) {
        HSDLog(@"FILL SKIP via=%s: vcs=%lu btns=%lu (data source incomplete)", via, (unsigned long)n, (unsigned long)btns.count);
        return;
    }
    // 数据就绪 + 签名（栏指针 + 每按钮标题/两态图指针/两态色指针）。
    NSMutableString *sig = [NSMutableString stringWithFormat:@"%p", (void *)gDataBar];
    NSMutableString *mask = [NSMutableString string];
    BOOL allReady = YES;
    for (NSUInteger i = 0; i < n; i++) {
        UIView *btn = btns[i];
        NSString *title = HPGetObj(btn, @"title");
        id imgN = HPGetObj(btn, @"normalImage");
        id imgH = HPGetObj(btn, @"hightlightImage");
        id colN = HPGetObj(btn, @"normalTitleColor");
        id colH = HPGetObj(btn, @"highlightTitleColor");
        int ready = (title.length > 0 && imgN) ? 1 : 0;
        if (!ready) allReady = NO;
        [mask appendFormat:@"%d", ready];
        [sig appendFormat:@"|%@|%p|%p|%p|%p", title ? title : @"", (void *)imgN, (void *)imgH, (void *)colN, (void *)colH];
    }
    if (!allReady) {
        HSDLog(@"FILL SKIP via=%s: button data not ready readyMask=%@", via, mask);
        return;
    }
    if (gLastFillSig && [sig isEqualToString:gLastFillSig]) return; // 幂等：数据未变，不重复写
    // 写各子 VC 的 tabBarItem。
    NSMutableArray *items = [NSMutableArray arrayWithCapacity:n];
    for (NSUInteger i = 0; i < n; i++) {
        UIViewController *vc = vcs[i];
        UITabBarItem *item = vc.tabBarItem;
        UIView *btn = btns[i];
        NSString *title = HPGetObj(btn, @"title");
        UIImage *rN = HSDResize28((UIImage *)HPGetObj(btn, @"normalImage"));
        UIImage *rH = HSDResize28((UIImage *)HPGetObj(btn, @"hightlightImage"));
        if (item) {
            if (title) item.title = title;
            if (rN) item.image = rN;
            if (rH) item.selectedImage = rH;
            [items addObject:item];
        }
    }
    if (items.count != n) {
        HSDLog(@"FILL SKIP via=%s: only %lu of %lu VC items available", via, (unsigned long)items.count, (unsigned long)n);
        return;
    }
    // 系统栏 items 直设（不再依赖控制器把 VC item 同步进栏的时机——那正是
    // v0.9 深浅周期翻车点），selectedItem 对齐容器 selectedIndex。
    stockBar.items = items;
    NSInteger sel = gContainer.selectedIndex;
    if (sel >= 0 && sel < (NSInteger)items.count) stockBar.selectedItem = items[sel];
    HSDLog(@"FILL items=%lu src=%p via=%s", (unsigned long)n, (void *)gDataBar, via);
    HSDApplyColors(stockBar, btns);
    [gLastFillSig release];
    gLastFillSig = [sig copy];
}

// 去抖调度：updateButton 一轮连发多次（每按钮一次），以代际计数合并为
// 最后一发 +0.05s 的一次填充尝试。
static int gFillGen = 0;
static void HSDScheduleFill(void) {
    int gen = ++gFillGen;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (gen == gFillGen) HSDAttemptFill("hook");
    });
}

#pragma mark - 数据触发钩子：自建栏 updateButtonWithButton:selected:
// 签名 v0.1 已验证 v28@0:8@16B24（argc=4：id 按钮 + BOOL）。安装时在自建栏
// 的定义类（沿继承链止于 UITabBar）上实测 argc 与参数分类，全过才换 IMP；
// 钩内先原样转调 orig，再捕获数据栏指针并去抖调度填充——钩子自身不写
// 任何 UI 状态。

static IMP gOrigUpdateButton = NULL;
static BOOL gUpdateHookInstalled = NO;

static void HSD_UpdateButton(id self, SEL _cmd, id btn, BOOL selected) {
    if (gOrigUpdateButton) ((void (*)(id, SEL, id, BOOL))gOrigUpdateButton)(self, _cmd, btn, selected);
    HSDNoteDataBar(self, "update");
    HSDScheduleFill();
}

static void HSDInstallUpdateHook(void) {
    if (gUpdateHookInstalled) return;
    if (!gSwiftBarCls) return;
    gUpdateHookInstalled = YES;
    SEL sel = NSSelectorFromString(@"updateButtonWithButton:selected:");
    Class defCls = HSDFindDefiningClass(gSwiftBarCls, sel, [UITabBar class]);
    if (!defCls) { HSDLog(@"UPDATE hook skipped: updateButtonWithButton:selected: not defined on HPUITabBar below UITabBar"); return; }
    Method m = class_getInstanceMethod(defCls, sel);
    unsigned argc = method_getNumberOfArguments(m);
    const char *enc = method_getTypeEncoding(m);
    char *rt = method_copyReturnType(m);
    int a1 = -1, a2 = -1;
    if (argc >= 3) { char *t = method_copyArgumentType(m, 2); a1 = HSDClassifyType(t); free(t); }
    if (argc >= 4) { char *t = method_copyArgumentType(m, 3); a2 = HSDClassifyType(t); free(t); }
    HSDLog(@"UPDATE method on %@ types=%s argc=%u ret=%s a1=%d a2=%d",
           NSStringFromClass(defCls), enc ? enc : "?", argc, rt ? rt : "?", a1, a2);
    BOOL sigOK = (argc == 4 && a1 == 1 && a2 == 0 && rt && strcmp(rt, "v") == 0);
    if (rt) free(rt);
    if (!sigOK) { HSDLog(@"UPDATE hook skipped: signature mismatch (need v@:@B)"); return; }
    gOrigUpdateButton = HSDSwap(defCls, sel, (IMP)HSD_UpdateButton, 4, "update-button");
    if (gOrigUpdateButton) HSDLog(@"UPDATE hook ready on %@", NSStringFromClass(defCls));
    else HSDLog(@"UPDATE hook FAILED: swap returned nil orig");
}

#pragma mark - 轮询（开场约 30s 找容器 + 补首填；其后只做 SEL 只读观测）

static void HSDPollSel(void) {
    if (!gContainer) return;
    NSInteger idx = gContainer.selectedIndex;
    if (idx != gLastSel) {
        gLastSel = idx;
        HSDLog(@"SEL index=%ld", (long)idx);
    }
}

static int gTickCount = 0;
static void HSDTick(void) {
    @try {
        if (!gContainer) {
            UIViewController *found = HSDFindContainer();
            if (found) {
                gContainer = (UITabBarController *)[found retain];
                HSDLog(@"CONTAINER found ptr=%p class=%@", (void *)found, NSStringFromClass([found class]));
            }
        }
        if (gContainer) {
            HSDPollSel();
            if (gTickCount <= 100) { // 开场窗：0.3s/拍 × 100 ≈ 30s
                if (!gDataBar) HSDTryPropertyBar();
                HSDAttemptFill("poll");
            }
        }
    } @catch (NSException *e) { HSDLog(@"tick exception: %@", e); }
    gTickCount++;
    double delay = (gTickCount <= 100) ? 0.3 : 0.5;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HSDTick(); });
}

static BOOL gTickStarted = NO;
static void HSDStartTick(void) {
    if (gTickStarted) return;
    gTickStarted = YES;
    HSDTick();
}

#pragma mark - 安装

static BOOL gInstalled = NO;

static void HSDInstall(void) {
    if (!gLog) {
        gLog = [[NSMutableString alloc] init];
        gStart = [[NSDate alloc] init];
        HSDLog(@"HPSelfDraw-v1.0 feed-only install start");
    }
    if (!gSwiftBarCls) gSwiftBarCls = HPFindClass(@"_TtC4HPUI10HPUITabBar", @"HPUITabBar", @[@"Button", @"Config"]);
    if (!gSwiftBtnCls) gSwiftBtnCls = HPFindClass(@"_TtC4HPUI16HPUITabBarButton", @"HPUITabBarButton", @[]);
    if (!gContainerCls) gContainerCls = HPFindClass(@"HPContainerTabBarViewController", @"HPContainerTabBarViewController", @[]);
    if (gContainerCls) HSDInstallTrio();
    if (gSwiftBarCls) HSDInstallUpdateHook();

    // 回前台时重挂导出按钮（key window 可能已换）
    static BOOL obsAdded = NO;
    if (!obsAdded) {
        obsAdded = YES;
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
            object:nil queue:[NSOperationQueue mainQueue]
            usingBlock:^(NSNotification *note) { (void)note; HSDEnsureExportButton(); }];
    }

    if (!gInstalled && gSwiftBarCls && gContainerCls) {
        gInstalled = YES;
        HSDLog(@"install done: barCls=%@ containerCls=%@ trioEntries=%d updateOrig=%p",
               NSStringFromClass(gSwiftBarCls), NSStringFromClass(gContainerCls),
               gTrioCount, (void *)gOrigUpdateButton);
    }
}

@interface HPSDLoader : NSObject
@end
@implementation HPSDLoader
+ (void)load {
    HSDInstall();
    dispatch_async(dispatch_get_main_queue(), ^{ HSDInstall(); HSDStartTick(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HSDInstall(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HSDInstall(); HSDEnsureExportButton(); });
}
@end
