// HPSelfDraw-v0.7.m — 换栏实验 v0.7：保险丝去形态判据 + 启动提前藏原栏（v125 戳版专用）
// 目标：虎扑 8.1.9 v125 包（SDK 戳 26.0、v41 基线、无任何玻璃插件）。
// 本版 = v0.6 全量逻辑 + 以下四处增量（真机录屏 + v0.6 日志双实证驱动，其余一字不动）：
//   A) 保险丝删除「形态」判据：v0.6 真机证明 stock 栏 frame 恒为全宽贴边、
//      胶囊却照样悬浮——frame 不是形态判据，v0.6 的保险丝据此误杀了成功的
//      换装。v0.7 保险丝只看数据：所填 item 缺标题/图、或 stock 栏 items 为
//      空，才装回自建栏；frame/经典形态只记进 FUSE check 行（formInfo=），
//      绝不参与判定。
//   B) 启动提前藏原栏：自建栏第一次 layoutSubviews 时（换装完成前）即置
//      hidden=YES，用户不再看到「先原栏、后胶囊」的启动变形；容器轮询侧
//      再兜底一次。所有放弃/回滚路径（SWAP ABORTED / FUSE RESTORED /
//      KVC 失败 / 容器未找到）都把自建栏 hidden 写回 NO 并记日志。
//      hidden 只写自建栏，绝不写 stock 栏。
//   C) STOCK TREE 几何实录：换装后 20s 内每 0.5s 采一次 stock 栏 frame 与
//      直接子视图（类名+frame）+ 是否存在药丸状子视图，变化才记日志；
//      同一轮询发现现任 tabBar 已不是我们的 stock 栏 → 记
//      REVERTED-BY-OTHER 并全停（只观测、绝不抢回）。
//   D) 观测全程化：三件套 / setTabbrHidden: 钩子与 SEL 轮询全会话运行；
//      保险丝回滚后转入只读观测相（只轮询 SEL），不再整链停机——「停机」
//      只停一切写操作（不再换装/回滚），读观测按 D 条全程保留。
// v0.6 的侦察定案（native-form/RECON2-SWAP.md，候选 A，用户已批准）：
//   虎扑在 createTabBar 里以 KVC（setValue:forKeyPath:@"tabBar"）把自建栏
//   HPUI.HPUITabBar 装成容器 HPContainerTabBarViewController 的正式 tabBar；
//   items 是 UIKit 按 viewControllers 自动生成的空壳、虎扑从不写 tabBarItem；
//   选中真相源是容器 selectedIndex，容器无 setSelectedIndex:/didSelectItem 覆盖。
//   戳版已激活系统玻璃选中药丸，但自建栏的子类出身+自绘按钮使栏本体拿不到
//   iOS 26 悬浮形态。v0.5 已证伪「复位栏外观即可悬浮」；v0.6 已真机证明
//   换装 stock 栏可得真悬浮胶囊 + 真液态透镜（可拖、带形变）。
// 本版做的事（且只做这些）：
//   1) 轮询定位容器实例；待其 tabBar 已是自建栏、且按钮数据（标题/两态图）
//      全部到位后，用同一条 KVC 通道把一条新建的 stock UITabBar 换装为
//      控制器的 tabBar。自建栏 retain 保活（仍是虎扑内部的数据源与回滚件）。
//   2) 按自建按钮的顺序把 title / normalImage / hightlightImage 填进各子 VC 的
//      tabBarItem（图统一缩到 28x28pt、钉 AlwaysOriginal，颜色由图本身携带）。
//   3) 保险丝：换装 +2s 时检查——所填 item 必须个个有标题有图、stock 栏的
//      items 必须非空；任一不满足即以 KVC 把自建栏装回，实验失败不留残骸。
//      （v0.7 起不再查 frame 形态，理由见上 A 条。）
//   4) 只读观测（只记日志、绝不干预）：容器 hp_tabbar:* 三件套的真实签名与
//      调用、二楼动画对自建栏的 setTabbrHidden: 调用、容器 selectedIndex 变化、
//      深浅样式翻转后按按钮数据重填 item（记图片指针是否变化）、STOCK TREE。
// 其余一律不做：不复位栏外观（v0.5 的变量已出局）、不写 stock 栏的
//   frame/hidden、不带场景桥接（v125 基线不需要）、不镜像二楼隐藏信号。
// 纯运行时 swizzle（method_setImplementation，沿 v0.1 的 HSDSwap 风格），
//   无 substrate 依赖。本文件按 MRC 编写。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <string.h>

#pragma mark - 日志核心（沿 v0.1/v0.5）

static NSMutableString *gLog = nil;          // 进程内单例，永不释放（MRC 下刻意）
static NSDate *gStart = nil;
static long gSeq = 0;
static BOOL gWritePending = NO;

static NSString *HSDocPath(void) {
    NSArray *dirs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *base = dirs.count ? dirs[0] : NSTemporaryDirectory();
    return [base stringByAppendingPathComponent:@"HPSelfDraw-v0.7-log.txt"];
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

static NSString *HSDFrameDesc(CGRect f) {
    return [NSString stringWithFormat:@"(%.1f,%.1f,%.1f,%.1f)", f.origin.x, f.origin.y, f.size.width, f.size.height];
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

#pragma mark - 只读观测 1：容器 hp_tabbar:* 三件套（签名运行时定型，通用 IMP 转调）
// RECON2 定案：三件套在容器自有方法表内，但触发方式静态不可见（可能经 Swift
// witness），签名亦未解出。故此处不预设签名：安装时逐个候选选择子查自有方法表，
// 用 method_copyReturnType / method_copyArgumentType 把返回与每个参数分类，
// 只对「返回 void/BOOL、参数全为标量/对象」的组合装对应的通用 IMP；
// 其余组合记 TRIO skip 并写明原因，绝不硬钩。IMP 只记日志再原样转调 orig。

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
    if (e && e->orig) ((void (*)(id, SEL, id))e->orig)(self, _cmd, a);
}
static BOOL HSD_Trio_BO(id self, SEL _cmd, id a) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    BOOL r = e && e->orig ? ((BOOL (*)(id, SEL, id))e->orig)(self, _cmd, a) : YES;
    HSDLog(@"TRIO %@ arg=%p class=%@ -> %d", NSStringFromSelector(_cmd), (void *)a,
           a ? NSStringFromClass([a class]) : @"(nil)", r ? 1 : 0);
    return r;
}
static void HSD_Trio_VOI(id self, SEL _cmd, id a, NSInteger b) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    HSDLog(@"TRIO %@ arg=%p class=%@ idx=%ld", NSStringFromSelector(_cmd), (void *)a,
           a ? NSStringFromClass([a class]) : @"(nil)", (long)b);
    if (e && e->orig) ((void (*)(id, SEL, id, NSInteger))e->orig)(self, _cmd, a, b);
}
static BOOL HSD_Trio_BOI(id self, SEL _cmd, id a, NSInteger b) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    BOOL r = e && e->orig ? ((BOOL (*)(id, SEL, id, NSInteger))e->orig)(self, _cmd, a, b) : YES;
    HSDLog(@"TRIO %@ arg=%p class=%@ idx=%ld -> %d", NSStringFromSelector(_cmd), (void *)a,
           a ? NSStringFromClass([a class]) : @"(nil)", (long)b, r ? 1 : 0);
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

#pragma mark - 实验状态

static UITabBarController *gContainer = nil; // 找到后 retain（根 VC，进程级寿命；刻意持有以便全程观测）
static UITabBar *gCustomBar = nil;           // 换装时 retain 保活：虎扑内部的数据源 + 保险丝回滚件（刻意持有）
static UITabBar *gStockBar = nil;            // assign：装上后所有权归控制器；只在它仍是现任 tabBar 时才解引用
static int gPhase = 0;                       // 0 找容器 / 1 待换装 / 2 已换装观测 / 3 全停（仅 REVERTED-BY-OTHER 与容器未找到） / 4 只读观测（回滚或换装失败后：只轮询 SEL，绝不再写） / 5 放弃换装仅观测
static BOOL gStopped = NO;                   // tick 链全停标志（仅 REVERTED-BY-OTHER、容器未找到两条路径置位）
static BOOL gTickStarted = NO;
static NSInteger gLastSel = -1;
static double gSwapElapsed = -1;             // 换装时刻（相对启动秒）
static BOOL gFuseDone = NO;
static NSInteger gFillTotal = 0;             // 最近一次填充尝试的 item 数
static NSInteger gFilledCount = 0;           // 其中标题+图都填上的数
static NSInteger gLastStyle = -1;            // 最近一次见到的 UIUserInterfaceStyle（-1 未知）
static double gLastTraitCheck = 0;
static CGRect gLastStockFrame;
static BOOL gStockFrameInit = NO;
static int gWaitLogCounter = 0;
// v0.7 新增状态
static BOOL gSwapCompleted = NO;             // 换装成功后置位：提前藏栏钩子据此收手
static BOOL gHideAttempted = NO;             // 自建栏首次 layoutSubviews 已处理过（钩子一次性）
static UITabBar *gHiddenBar = nil;           // assign：被我们置 hidden=YES 的自建栏（回滚/放弃时据此写回 NO）
static BOOL gRevertedLogged = NO;            // REVERTED-BY-OTHER 只记一次
static double gLastTreeCheck = 0;            // STOCK TREE 上次采样时刻
static NSString *gLastTreeDesc = nil;        // STOCK TREE 上次快照（变化才记日志）；进程级持有，刻意不释放

#pragma mark - 只读观测 2：二楼动画对自建栏的 setTabbrHidden:
// RECON2 定案：二楼转场动画器经 msgSend 对自建栏调此方法藏栏（二级页之外的
// 第二条藏栏路径）。本版只记日志（含调用时 stock 栏的 hidden 状态），
// 绝不把信号镜像到 stock 栏。签名在安装时从 Method 实测：argc 须为 3，
// 参数为标量（BOOL）或对象才装对应 IMP，其余跳过并记原因。

static IMP gOrigTabbr = NULL;
static BOOL gTabbrInstalled = NO;

static void HSD_TabbrHiddenB(id self, SEL _cmd, BOOL hidden) {
    if (gOrigTabbr) ((void (*)(id, SEL, BOOL))gOrigTabbr)(self, _cmd, hidden);
    int stockState = -1;
    if (gStockBar && gContainer && gContainer.tabBar == gStockBar) stockState = gStockBar.hidden ? 1 : 0;
    HSDLog(@"TABBR setTabbrHidden: %d customBar=%p stockHidden=%d", hidden ? 1 : 0, (void *)self, stockState);
}

static void HSD_TabbrHiddenO(id self, SEL _cmd, id arg) {
    if (gOrigTabbr) ((void (*)(id, SEL, id))gOrigTabbr)(self, _cmd, arg);
    int stockState = -1;
    if (gStockBar && gContainer && gContainer.tabBar == gStockBar) stockState = gStockBar.hidden ? 1 : 0;
    HSDLog(@"TABBR setTabbrHidden: arg=%p class=%@ customBar=%p stockHidden=%d",
           (void *)arg, arg ? NSStringFromClass([arg class]) : @"(nil)", (void *)self, stockState);
}

static void HSDInstallTabbr(void) {
    if (gTabbrInstalled) return;
    if (!gSwiftBarCls) return;
    gTabbrInstalled = YES;
    SEL sel = NSSelectorFromString(@"setTabbrHidden:");
    Class defCls = HSDFindDefiningClass(gSwiftBarCls, sel, [UITabBar class]);
    if (!defCls) { HSDLog(@"TABBR absent setTabbrHidden: (not defined on HPUITabBar below UITabBar)"); return; }
    Method m = class_getInstanceMethod(defCls, sel);
    unsigned argc = method_getNumberOfArguments(m);
    const char *enc = method_getTypeEncoding(m);
    char *at = (argc >= 3) ? method_copyArgumentType(m, 2) : NULL;
    int acls = at ? HSDClassifyType(at) : 2;
    HSDLog(@"TABBR method on %@ types=%s argc=%u argClass=%d",
           NSStringFromClass(defCls), enc ? enc : "?", argc, acls);
    if (argc == 3 && acls == 0) {
        gOrigTabbr = HSDSwap(defCls, sel, (IMP)HSD_TabbrHiddenB, 3, "tabbr-hidden");
    } else if (argc == 3 && acls == 1) {
        gOrigTabbr = HSDSwap(defCls, sel, (IMP)HSD_TabbrHiddenO, 3, "tabbr-hidden-obj");
    } else {
        HSDLog(@"TABBR skip: unsupported signature (argc=%u argClass=%d)", argc, acls);
    }
    if (at) free(at);
}

#pragma mark - v0.7 提前藏原栏（自建栏首次 layoutSubviews 即藏；回滚/放弃一律写回）
// 动机（v0.6 真机录屏实证）：换装要等按钮数据到位（约 +0.9s），这之前自建栏
// 已经上屏，用户先看到原栏、再眼看着它变成胶囊。本版在自建栏第一次
// layoutSubviews 时（必然早于换装）先把它 hidden=YES 藏掉，换装落地前
// 底栏位置是空的——没有原栏闪现，就没有「变形」观感。
// 纪律：hidden 只写自建栏这一个对象，绝不写 stock 栏；所有放弃/回滚路径
// 都经 HSDUnhideCustomBar 写回 NO 并记日志，绝不让用户落得个没底栏。

static IMP gOrigBarLayout = NULL;
static BOOL gBarLayoutInstalled = NO;

static void HSD_BarLayoutSubviews(id self, SEL _cmd) {
    if (gOrigBarLayout) ((void (*)(id, SEL))gOrigBarLayout)(self, _cmd);
    if (!gHideAttempted) {
        gHideAttempted = YES; // 一次性：只处理第一次布局
        if (!gSwapCompleted && [self isKindOfClass:[UITabBar class]]) {
            ((UITabBar *)self).hidden = YES;
            gHiddenBar = (UITabBar *)self;
            HSDLog(@"HIDE customBar early bar=%p (first layoutSubviews, swap not yet done)", (void *)self);
        }
    }
}

static void HSDInstallBarLayoutHide(void) {
    if (gBarLayoutInstalled) return;
    if (!gSwiftBarCls) return;
    gBarLayoutInstalled = YES;
    SEL sel = @selector(layoutSubviews);
    // 只钩自建栏自有方法表里的 layoutSubviews（v0.1/v0.5 已验证其确在自有表内，
    // 签名 v16@0:8、argc=2）；不在自有表就跳过，绝不误动 UIView 的实现。
    if (!HSDDirectMethod(gSwiftBarCls, sel)) {
        HSDLog(@"HIDE hook skipped: layoutSubviews not in HPUITabBar's own method list");
        return;
    }
    gOrigBarLayout = HSDSwap(gSwiftBarCls, sel, (IMP)HSD_BarLayoutSubviews, 2, "bar-layout-hide");
}

// 把被我们藏起来的自建栏写回可见。bar 优先用调用方给的确切对象；
// 传 nil 时回退到 gHiddenBar（容器未找到等没有容器引用的路径）。
static void HSDUnhideCustomBar(UITabBar *bar, const char *why) {
    UITabBar *target = bar ? bar : gHiddenBar;
    if (!target) return;
    BOOL was = target.hidden;
    target.hidden = NO;
    HSDLog(@"UNHIDE customBar bar=%p was=%d why=%s", (void *)target, was ? 1 : 0, why);
    if (target == gHiddenBar) gHiddenBar = nil;
}

#pragma mark - v0.7 STOCK TREE（stock 栏几何实录：frame + 直接子视图 + 药丸探测）
// v0.6 只记了 stock 栏自身的 frame——而 frame 恒全宽，胶囊的几何真相在
// 子视图里。本版换装后 20s 内每 0.5s 采一次快照（frame + 每个直接子视图的
// 类名与 frame + 是否存在药丸状子视图），快照变化才记一行 STOCK TREE。

static NSString *HSDTreeSnapshot(void) {
    NSMutableString *s = [NSMutableString string];
    [s appendFormat:@"frame=%@", HSDFrameDesc(gStockBar.frame)];
    BOOL platter = NO;
    for (UIView *sub in gStockBar.subviews) {
        NSString *cls = NSStringFromClass([sub class]);
        [s appendFormat:@" | %@ %@", cls, HSDFrameDesc(sub.frame)];
        if ([cls containsString:@"Platter"]) platter = YES;
        // 药丸状：宽度明显内缩（比栏窄 40pt 以上）、高度不超过栏高、且不贴顶——
        // 即一条横向居中/内缩的胶囊形子视图（类名不含 Platter 时的兜底判据）。
        if (!platter && sub.frame.size.width > 0 &&
            sub.frame.size.width <= gStockBar.frame.size.width - 40.0 &&
            sub.frame.size.height <= gStockBar.frame.size.height &&
            sub.frame.origin.y > gStockBar.bounds.origin.y + 1.0) platter = YES;
    }
    [s appendFormat:@" | platter=%d", platter ? 1 : 0];
    return s;
}

static void HSDPollTree(double now) {
    if (!gStockBar || !gContainer) return;
    if ((now - gSwapElapsed) > 20.0) return;          // 只采换装后 20s
    if ((now - gLastTreeCheck) < 0.5) return;          // 0.5s 节奏
    gLastTreeCheck = now;
    NSString *snap = HSDTreeSnapshot();
    if (!gLastTreeDesc || ![snap isEqualToString:gLastTreeDesc]) {
        HSDLog(@"STOCK TREE %@", snap);
        [gLastTreeDesc release];
        gLastTreeDesc = [snap retain]; // 进程级快照，刻意持有不释放
    }
}

#pragma mark - 容器定位（从窗口根 VC 递归找）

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

#pragma mark - 填 item（数据从自建按钮读，图缩到 28x28pt）

// 源图是 144x144px@1x（=144pt），不缩直接塞进 item 会撑爆；统一缩到 28x28pt、
// 按屏幕 scale 出图，渲染模式钉 AlwaysOriginal——颜色由图本身携带，与自建按钮一致。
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

static void *gLastImgPtr[16];
static void *gLastSelPtr[16];

// 按按钮顺序把 title/两态图填进各子 VC 的 tabBarItem；返回填充成功的个数。
static NSInteger HSDFillItems(NSString *via) {
    NSArray *vcs = gContainer.viewControllers;
    NSArray *btns = HSDSortedButtons(gCustomBar);
    NSUInteger n = MIN(vcs.count, btns.count);
    if (n > 16) n = 16;
    NSInteger filled = 0;
    for (NSUInteger i = 0; i < n; i++) {
        UIViewController *vc = vcs[i];
        UITabBarItem *item = vc.tabBarItem;
        UIView *btn = btns[i];
        NSString *title = HPGetObj(btn, @"title");
        UIImage *imgN = (UIImage *)HPGetObj(btn, @"normalImage");
        UIImage *imgH = (UIImage *)HPGetObj(btn, @"hightlightImage");
        BOOL ptrChanged = (gLastImgPtr[i] != (void *)imgN) || (gLastSelPtr[i] != (void *)imgH);
        gLastImgPtr[i] = (void *)imgN;
        gLastSelPtr[i] = (void *)imgH;
        UIImage *rN = HSDResize28(imgN);
        UIImage *rH = HSDResize28(imgH);
        if (item) {
            if (title) item.title = title;
            if (rN) item.image = rN;
            if (rH) item.selectedImage = rH;
        }
        HSDLog(@"ITEM idx=%lu title=%@ img=%d selImg=%d via=%@ imgPtrChanged=%d",
               (unsigned long)i, title ? title : @"(nil)", rN ? 1 : 0, rH ? 1 : 0, via, ptrChanged ? 1 : 0);
        if (title.length && rN) filled++;
    }
    gFillTotal = (NSInteger)n;
    gFilledCount = filled;
    HSDLog(@"ITEM fill done via=%@ filled=%ld of %lu", via, (long)filled, (unsigned long)n);
    return filled;
}

// 换装前置条件用的数据就绪检查：前 need 个按钮须个个有非空标题与普通图。
static BOOL HSDButtonsReady(NSArray *btns, NSUInteger need, NSMutableString *maskOut) {
    BOOL all = YES;
    for (NSUInteger i = 0; i < need; i++) {
        int ready = 0;
        if (i < btns.count) {
            NSString *title = HPGetObj(btns[i], @"title");
            id imgN = HPGetObj(btns[i], @"normalImage");
            ready = (title.length > 0 && imgN) ? 1 : 0;
        }
        if (maskOut) [maskOut appendFormat:@"%d", ready];
        if (!ready) all = NO;
    }
    return all;
}

#pragma mark - 换装（候选 A：同一条 KVC 通道二次换装）

static BOOL HSDDoSwap(void) {
    UITabBar *custom = gContainer.tabBar;
    CGRect f = custom.frame;
    HSDLog(@"SWAP start customBar=%p frame=%@", (void *)custom, HSDFrameDesc(f));
    gCustomBar = [custom retain]; // 刻意持有：数据源 + 回滚件（所有权说明见 AUDIT）
    Class stockCls = NSClassFromString(@"UITabBar");
    UITabBar *stock = [[stockCls alloc] initWithFrame:f];
    BOOL threw = NO;
    @try { [gContainer setValue:stock forKey:@"tabBar"]; }
    @catch (NSException *e) { threw = YES; HSDLog(@"SWAP KVC exception: %@", e); }
    if (threw || gContainer.tabBar != stock) {
        HSDLog(@"SWAP FAILED currentTabBar=%p class=%@ (stock was %p)",
               (void *)gContainer.tabBar, NSStringFromClass([gContainer.tabBar class]), (void *)stock);
        [stock release];
        HSDUnhideCustomBar(custom, "swap KVC failed"); // 自建栏仍是现任栏：把提前藏写回去
        [gCustomBar release]; gCustomBar = nil;
        return NO;
    }
    gStockBar = stock;   // assign：所有权已随 KVC 赋值转给控制器
    [stock release];     // 释放我方 alloc 引用，控制器持有
    gSwapCompleted = YES;
    HSDLog(@"SWAP done stockBar=%p customBar=%p", (void *)stock, (void *)custom);
    gSwapElapsed = HSDElapsed();
    gLastSel = gContainer.selectedIndex;
    HSDLog(@"SEL index=%ld (at swap)", (long)gLastSel);
    if (gContainer.traitCollection) gLastStyle = (NSInteger)gContainer.traitCollection.userInterfaceStyle;
    gLastTraitCheck = gSwapElapsed;
    HSDFillItems(@"swap");
    return YES;
}

#pragma mark - 保险丝（换装 +2s 检查一次；数据不过关即装回自建栏并转只读观测）
// v0.7 口径：只查数据——所填 item 个个有标题有图、且 stock 栏 items 非空。
// frame/经典形态只作 formInfo 记进日志，绝不参与判定（v0.6 真机已证伪：
// frame 恒全宽与胶囊悬浮并存，frame 不是形态判据）。

static void HSDRunFuse(void) {
    gFuseDone = YES;
    if (!gStockBar || gContainer.tabBar != gStockBar) {
        HSDLog(@"FUSE SKIP: stock bar no longer current (current=%p class=%@)",
               (void *)gContainer.tabBar, NSStringFromClass([gContainer.tabBar class]));
        return;
    }
    NSArray *vcs = gContainer.viewControllers;
    BOOL fillOK = (gFillTotal > 0 && gFilledCount == gFillTotal);
    for (NSInteger i = 0; i < gFillTotal && fillOK; i++) {
        if (i >= (NSInteger)vcs.count) { fillOK = NO; break; }
        UITabBarItem *item = [(UIViewController *)vcs[i] tabBarItem];
        if (!item || item.title.length == 0 || !item.image) fillOK = NO;
    }
    NSUInteger stockItems = gStockBar.items.count;
    if (stockItems == 0) {
        // 控制器没把 items 同步到新栏上：填得再对也不显示，按填充失败处理。
        HSDLog(@"FUSE stock items empty (controller did not sync items to stock bar)");
        fillOK = NO;
    }
    CGRect f = gStockBar.frame;
    CGSize scr = [UIScreen mainScreen].bounds.size;
    BOOL classic = (f.size.width >= scr.width - 1.0) && (CGRectGetMaxY(f) >= scr.height - 1.0);
    HSDLog(@"FUSE check fillOK=%d stockItems=%lu formInfo=frame:%@ classic:%d screen:%.0fx%.0f",
           fillOK ? 1 : 0, (unsigned long)stockItems, HSDFrameDesc(f), classic ? 1 : 0, scr.width, scr.height);
    if (!fillOK) {
        BOOL restored = NO;
        @try {
            [gContainer setValue:gCustomBar forKey:@"tabBar"];
            restored = (gContainer.tabBar == gCustomBar);
        } @catch (NSException *e) { HSDLog(@"FUSE restore exception: %@", e); }
        HSDLog(@"FUSE RESTORED reason=fill frame=%@ restored=%d", HSDFrameDesc(f), restored ? 1 : 0);
        HSDUnhideCustomBar(gCustomBar, "fuse restored"); // 自建栏重新上岗：把提前藏写回去
        gStockBar = nil;
        gPhase = 4; // 转只读观测：SEL 轮询全程保留（v0.7 D 条），但绝不再换装/回滚——不形成 装回→再换 的循环
    } else {
        HSDLog(@"FUSE OK frame=%@", HSDFrameDesc(f));
    }
}

#pragma mark - 轮询状态机（0.3s/tick，全程主队列）

static void HSDPollSel(void) {
    if (!gContainer) return;
    NSInteger idx = gContainer.selectedIndex;
    if (idx != gLastSel) {
        gLastSel = idx;
        HSDLog(@"SEL index=%ld", (long)idx);
    }
}

static void HSDTickBody(void) {
    double now = HSDElapsed();

    if (gPhase == 0) {
        // 找容器（上限约 20s；RECON2 实测容器约 +1s 即就位）
        UIViewController *found = HSDFindContainer();
        if (found) {
            gContainer = (UITabBarController *)[found retain];
            HSDLog(@"CONTAINER found ptr=%p class=%@", (void *)found, NSStringFromClass([found class]));
            gPhase = 1;
        } else if (now > 20.0) {
            HSDLog(@"CONTAINER not found in 20s; swap disabled (class-level hooks still observe)");
            HSDUnhideCustomBar(nil, "container not found"); // 钩子可能已把自建栏藏了：实验放弃，必须写回
            gPhase = 3;
            gStopped = YES;
        }
        return;
    }

    if (gPhase == 1) {
        // 待换装：现任 tabBar 须已是自建栏、子 VC 就位、按钮数据全部到位才动手。
        UITabBar *cur = gContainer.tabBar;
        NSArray *vcs = gContainer.viewControllers;
        BOOL isCustom = (cur && gSwiftBarCls && [cur isKindOfClass:gSwiftBarCls]);
        // v0.7 兜底藏栏：万一 layoutSubviews 钩子没赶上（或没装上），容器侧
        // 第一次见到自建栏时补藏一次，保证原栏不上屏。
        if (isCustom && !gHideAttempted) {
            gHideAttempted = YES;
            cur.hidden = YES;
            gHiddenBar = cur;
            HSDLog(@"HIDE customBar early bar=%p (via container poll fallback)", (void *)cur);
        }
        NSArray *btns = isCustom ? HSDSortedButtons(cur) : nil;
        NSUInteger need = vcs.count;
        NSMutableString *mask = [NSMutableString string];
        BOOL dataReady = btns ? HSDButtonsReady(btns, need, mask) : NO;
        BOOL ready = isCustom && need > 0 && btns.count >= need && dataReady;
        if (ready) {
            if (HSDDoSwap()) {
                gPhase = 2;
            } else {
                gPhase = 4; // 换装动作本身失败：已在 HSDDoSwap 内写回 hidden；转只读观测，不重试、不循环
            }
            return;
        }
        if ((++gWaitLogCounter % 10) == 1) {
            HSDLog(@"WAITING tabBarClass=%@ vcs=%lu btns=%lu readyMask=%@",
                   cur ? NSStringFromClass([cur class]) : @"(nil)",
                   (unsigned long)need, (unsigned long)btns.count, mask);
        }
        if (now > 35.0) {
            HSDLog(@"SWAP ABORTED preconditions unmet after 35s: tabBarClass=%@ vcs=%lu btns=%lu readyMask=%@",
                   cur ? NSStringFromClass([cur class]) : @"(nil)",
                   (unsigned long)need, (unsigned long)btns.count, mask);
            HSDUnhideCustomBar(isCustom ? cur : nil, "swap aborted"); // 放弃换装：自建栏继续当班，写回可见
            gPhase = 5; // 放弃换装，仅保留 SEL 轮询与类级观测钩子
        }
        return;
    }

    if (gPhase == 2) {
        HSDPollSel();
        if (gStockBar) {
            if (gContainer.tabBar != gStockBar) {
                // 现任 tabBar 已不是我们的 stock 栏（虎扑自己换回/换走了）：
                // 只记一次、全停，绝不抢回（v0.7 C 条）。保险丝的装回走的是
                // HSDRunFuse 内部路径、不会进到这里，所以这里只会是外部改动。
                if (!gRevertedLogged) {
                    gRevertedLogged = YES;
                    HSDLog(@"REVERTED-BY-OTHER newClass=%@ current=%p",
                           NSStringFromClass([gContainer.tabBar class]), (void *)gContainer.tabBar);
                    if (!gFuseDone) gFuseDone = YES; // 不再跑保险丝
                }
                gStockBar = nil;
                gPhase = 3;
                gStopped = YES;
            } else {
                CGRect f = gStockBar.frame;
                if (!gStockFrameInit || !CGRectEqualToRect(f, gLastStockFrame)) {
                    gStockFrameInit = YES;
                    gLastStockFrame = f;
                    HSDLog(@"STOCK frame=%@ hidden=%d items=%lu superview=%@",
                           HSDFrameDesc(f), gStockBar.hidden ? 1 : 0,
                           (unsigned long)gStockBar.items.count,
                           gStockBar.superview ? NSStringFromClass([gStockBar.superview class]) : @"(nil)");
                }
                HSDPollTree(now); // v0.7：子视图几何实录（0.5s/20s 窗，变化才记）
                // 深浅翻转重填：换装后 60s 内、每约 1s 查一次容器 trait。
                double sinceSwap = now - gSwapElapsed;
                if (sinceSwap < 60.0 && (now - gLastTraitCheck) >= 1.0) {
                    gLastTraitCheck = now;
                    NSInteger style = (NSInteger)gContainer.traitCollection.userInterfaceStyle;
                    if (gLastStyle >= 0 && style != gLastStyle) {
                        HSDLog(@"TRAIT style=%ld -> %ld; refilling items", (long)gLastStyle, (long)style);
                        gLastStyle = style;
                        HSDFillItems(@"trait");
                    } else {
                        gLastStyle = style;
                    }
                }
                if (!gFuseDone && sinceSwap >= 2.0) HSDRunFuse();
            }
        }
        return;
    }

    if (gPhase == 4) {
        // 只读观测相（保险丝回滚 / 换装失败后）：只轮询 SEL，全程运行；
        // 一切写操作已停，绝不再换装或回滚。
        HSDPollSel();
        return;
    }

    if (gPhase == 5) {
        HSDPollSel();
        return;
    }
}

static void HSDTick(void) {
    if (gStopped) return;
    @try { HSDTickBody(); }
    @catch (NSException *e) { HSDLog(@"tick exception: %@", e); }
    if (!gStopped) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ HSDTick(); });
    }
}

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
        HSDLog(@"HPSelfDraw-v0.7 swap-experiment install start");
    }
    if (!gSwiftBarCls) gSwiftBarCls = HPFindClass(@"_TtC4HPUI10HPUITabBar", @"HPUITabBar", @[@"Button", @"Config"]);
    if (!gSwiftBtnCls) gSwiftBtnCls = HPFindClass(@"_TtC4HPUI16HPUITabBarButton", @"HPUITabBarButton", @[]);
    if (!gContainerCls) gContainerCls = HPFindClass(@"HPContainerTabBarViewController", @"HPContainerTabBarViewController", @[]);
    if (gContainerCls) HSDInstallTrio();
    if (gSwiftBarCls) HSDInstallTabbr();
    if (gSwiftBarCls) HSDInstallBarLayoutHide();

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
        HSDLog(@"install done: barCls=%@ containerCls=%@ trioEntries=%d tabbrOrig=%p barLayoutOrig=%p",
               NSStringFromClass(gSwiftBarCls), NSStringFromClass(gContainerCls),
               gTrioCount, (void *)gOrigTabbr, (void *)gOrigBarLayout);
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
