// HPSelfDraw-v0.9.m — 换栏实验 v0.9：安装即藏 + 再换装临时填充（消开场/深浅切换的原栏闪现）（v125 戳版专用）
// 目标：虎扑 8.1.9 v125 包（SDK 戳 26.0、v41 基线、无任何玻璃插件）。
// 本版 = v0.8 全量逻辑 + 以下三处增量（v0.8 真机已验证其余全通：胶囊稳定、
//   标题色正确、深色再换装成立；唯一遗留缺陷 = 开场与深浅切换时原栏仍闪现）：
//   A) 安装即藏：v0.8 在自建栏第一次 layoutSubviews 才藏、且换装要等按钮
//      数据到位，栏被 KVC 装上（createTabBar 内 setValue:forKeyPath:
//      @"tabBar"）后到藏/换之间有一段上屏窗口。本版在「安装」这一刻就藏：
//      钩容器 setTabBar:（运行时查自有+继承方法表确认存在与签名才装，钩内
//      先调 orig、再验接收者确为已知容器类、且装入的是自建栏且非当班栏
//      才藏并立即戳状态机）；钩自建栏 didMoveToWindow 作第二层（自有表
//      没有就用 class_addMethod 只在本类上加影子方法，orig = 继承到的
//      UIView 实现，绝不动 UIView 的方法表）；v0.8 的 layout 藏栏保留为
//      最后一层。三层都只经 HSDHideBar 一个写点藏栏。
//      我们自己的 KVC 写（换装装 stock 栏、保险丝装回自建栏）用
//      gSelfInstall 计数围栏，钩子见围栏一律收手——尤其保险丝装回若被
//      安装钩误藏，用户会当场没底栏，这是本版头号防线。
//   B) 再换装临时填充（周期 ≥2）：重建被察觉时不再回相位 1 等新栏数据
//      轮次——若持有上一周期「确认填充」时留存的快照（标题/两态图/两态
//      色，逐个 retain），当场就换装并先按快照填 item、刷快照色（记
//      RESWAP provisional），新栏从第一帧起就是胶囊形态、没有等数据的
//      空窗；新栏自己的按钮数据到位后再按新栏数据确认填充（via=
//      reswap-confirm，重刷标题色并更新快照）。本周期保险丝在确认填充
//      之后跑；确认等满 10s 仍不来（数据轮次实测约 0.5s，留 20 倍余量；
//      35s 是相位 1 的放弃预算、不是保险丝的等待口径），就对临时填充跑
//      保险丝并记明这个选择——保险丝查的是 item 的实时状态（标题/图在
//      不在 + stock 栏 items 非空），临时填充伪造不了。首周期无快照，
//      沿 v0.8 相位 1 等数据。
//   C) 闪现记账：逐周期记一行 FLASH——安装被察觉（钩子或轮询，先到为
//      准、按栏指针记账）、藏栏、换装三个时刻，installToHide /
//      installToSwap 以毫秒计，src 标明安装是被钩子还是轮询先看到的；
//      周期以放弃/失败收场时 installToSwap=n/a。下一轮真机直接读数判
//      闪现窗口还剩多少。
// 本版基线 = v0.8 全量逻辑（换栏实验 v0.8：重建再换装 + 标题色取虎扑原色 + 逐实例提前藏栏）：
//   A) 重建再换装（修 v0.7 遗留问题 2、4）：v0.7 真机定案——切深浅时虎扑把
//      整栏拆掉重建、新自建栏直接装回成现任 tabBar（日志 REVERTED-BY-OTHER
//      实录，新栏指针 ≠ 换出的旧栏），v0.7 当场全停，深色便跑回自建栏。
//      v0.8 改为：换装后持续看守，现任 tabBar 变成指针不同的新自建栏（且
//      不是保险丝自己装回的那条）即开一个新换装周期——藏新栏、等它自己的
//      按钮数据到位（深色图变体就在新栏数据里）、新建 stock 栏换装、按新栏
//      数据填 item、本周期再跑一遍数据保险丝。周期上限 6/会话，超限记
//      RESWAP capped 转只读观测；短时间内反复重建（≥3 次间隔 <1s）触发
//      快速重建熔断，同样转只读观测，绝不与虎扑抢栏成环。
//   B) 标题色取虎扑原色（修问题 3）：浅色下 stock 栏的选中标题走系统蓝，
//      不是虎扑原色。v0.8 在每次填充时读当前自建栏按钮的
//      normalTitleColor / highlightTitleColor（以 idx 0 为准，逐个核对、
//      不一致只记日志），构造 UITabBarAppearance——只写 stacked / inline /
//      compactInline 三套布局外观的 normal/selected 标题文字色，绝不碰
//      背景配置（胶囊的玻璃底由系统给，不动）——赋给 stock 栏的
//      standardAppearance 与 scrollEdgeAppearance，并把 stock 栏
//      tintColor 设为 highlight 色。颜色取不到（nil）就整段跳过并记日志，
//      绝不猜色。图标不设 iconColor：图是 AlwaysOriginal 原图，颜色自带。
//   C) 逐实例提前藏栏（收紧问题 1）：v0.7 的藏栏是一次性全局标志，新栏
//      逃过被藏。v0.8 改为逐实例集合（上限 8）：每个新自建栏实例第一次
//      layoutSubviews 时、只要它有待跑/在跑的换装周期就藏掉；且布局钩子
//      藏完立即 dispatch 到主队列戳一次状态机，不等 0.3s 轮询——开场原栏
//      露脸窗口从「藏 +0.55s、换装 +0.95s」再往前压。保险丝装回/放弃/
//      熔断等一切「自建栏重新上岗」路径仍逐实例写回 hidden=NO。
//   D) 保险丝逐周期：每个（再）换装周期各跑一遍数据保险丝（判据同 v0.7：
//      只看数据不看形态）；保险丝装回只结束本周期——自建栏写回可见、
//      重新上岗，状态机转入「自建栏在岗看守」，该装回不算重建触发、
//      不重复开周期；之后虎扑再重建出新栏，仍按 A 条开新周期。
// v0.7 的实证基础（沿 v0.6/v0.7，不复述全文）：换装 stock 栏可得真悬浮
//   胶囊（实测药丸子视图 274x62pt 居中悬浮于全宽 frame 内）+ 真液态透镜；
//   保险丝只看数据（frame 不是形态判据）；虎扑经 KVC setValue:forKey:
//   @"tabBar" 装自建栏、items 是 UIKit 自动生成的空壳、选中真相源是
//   容器 selectedIndex；深浅切换整栏重建（见上 A 条）。
// 其余一律不做：不写 stock 栏的 frame/hidden（standardAppearance /
//   scrollEdgeAppearance / tintColor 只写我们自己新建的 stock 栏，且只写
//   标题色、不碰背景）、不带场景桥接（v125 基线不需要）、不镜像二楼
//   隐藏信号。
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
    return [base stringByAppendingPathComponent:@"HPSelfDraw-v0.9-log.txt"];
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
static UITabBar *gCustomBar = nil;           // 当前周期换出的自建栏，换装时 retain 保活：虎扑内部的数据源 + 保险丝回滚件（刻意持有；开新周期时先 release 旧的）
static UITabBar *gStockBar = nil;            // assign：装上后所有权归控制器；只在它仍是现任 tabBar 时才解引用
static int gPhase = 0;                       // 0 找容器 / 1 待换装（本周期） / 2 已换装观测（含保险丝装回后的自建栏在岗看守子状态：gStockBar==nil） / 3 全停（仅容器未找到） / 4 只读观测（KVC 失败 / 周期上限 / 快速重建熔断 / 被换成非自建栏后：只轮询 SEL，绝不再写） / 5 放弃换装仅观测
static BOOL gStopped = NO;                   // tick 链全停标志（仅容器未找到一条路径置位）
static BOOL gTickStarted = NO;
static NSInteger gLastSel = -1;
static double gSwapElapsed = -1;             // 本周期换装时刻（相对启动秒）
static BOOL gFuseDone = NO;
static NSInteger gFillTotal = 0;             // 最近一次填充尝试的 item 数
static NSInteger gFilledCount = 0;           // 其中标题+图都填上的数
static NSInteger gLastStyle = -1;            // 最近一次见到的 UIUserInterfaceStyle（-1 未知）
static double gLastTraitCheck = 0;
static CGRect gLastStockFrame;
static BOOL gStockFrameInit = NO;
static int gWaitLogCounter = 0;
// v0.7 沿用状态
static BOOL gSwapCompleted = NO;             // 本周期换装成功后置位：提前藏栏钩子据此收手（开新周期时清零）
static BOOL gRevertedLogged = NO;            // REVERTED-BY-OTHER 只记一次
static double gLastTreeCheck = 0;            // STOCK TREE 上次采样时刻
static NSString *gLastTreeDesc = nil;        // STOCK TREE 上次快照（变化才记日志）；进程级持有，刻意不释放
// v0.8 新增状态：逐实例藏栏 + 再换装周期机
#define HSD_HIDDEN_MAX 8
static UITabBar *gHiddenSet[HSD_HIDDEN_MAX]; // assign 弱引用表：被我们置 hidden=YES 的自建栏实例（逐实例记账）
static int gHiddenCount = 0;
static UITabBar *gDoNotHide = nil;           // assign：正当班的自建栏（保险丝装回/放弃/熔断后上岗的那条）——布局钩子对它收手，它后续 layout 不许再被藏
static UITabBar *gInChargeCustom = nil;      // assign：自建栏在岗看守子状态下当班的那条（== gDoNotHide 的看守视角）；指针变了即虎扑重建
static int gCycle = 0;                       // 已开启的换装周期数（首周期 =1；上限 6）
static double gPhase1Start = -1;             // 本周期进入相位 1 的时刻（放弃判据逐周期计时，不再用全局 35s）
static double gRebuildTimes[16];             // 历次「检测到重建」的时刻（快速重建熔断判据）
static int gRebuildCount = 0;
// v0.9 新增状态：自写围栏 + 再换装临时填充 + 快照 + 闪现记账
static int gSelfInstall = 0;                 // >0 表示正处在我们自己的 tabBar KVC 写里（换装装 stock / 保险丝装回）：安装/窗口钩子见此一律收手
static BOOL gAwaitConfirm = NO;              // 临时填充周期：stock 栏已按快照上岗，等新栏数据到位做确认填充
static double gConfirmStart = -1;            // 临时填充换装时刻（确认等待起点；10s 未确认则对临时填充跑保险丝）
static NSArray *gSnapTitles = nil;           // retained：上一确认填充的标题快照（逐周期在确认填充时整表替换）
static NSArray *gSnapImgN = nil;             // retained：上一确认填充的普通图快照（已缩 28pt 的成品图；缺图位为 NSNull）
static NSArray *gSnapImgH = nil;             // retained：上一确认填充的选中图快照（同上）
static UIColor *gSnapColorN = nil;           // retained：上一确认填充成功刷上的 normal 标题色
static UIColor *gSnapColorH = nil;           // retained：上一确认填充成功刷上的 highlight 标题色
static UITabBar *gFlashBar = nil;            // assign：当前 FLASH 记账属于哪条自建栏（按指针换账，新栏指针一变即开新账）
static double gFlashInstallT = -1;           // 该栏被察觉为「已安装」的时刻（钩子或轮询，先到为准）
static double gFlashHideT = -1;              // 该栏被我们藏掉的时刻
static char gFlashSrc[16] = "";              // 安装察觉来源："hook" / "poll"

#pragma mark - v0.9 闪现记账（安装/藏/换装三时刻，按栏指针记账）
// 安装时刻 = 钩子（setTabBar: / didMoveToWindow）或轮询（相位 1 首见 /
// 再换装察觉）先看到这条新栏的那一刻；同一条栏只记第一次（gFlashBar 换
// 指针才开新账）。藏时刻由 HSDHideBar 回填（定义在藏栏一节，故此处只声明
// 记账函数、由其调用）。FLASH 行在周期收场（换装成功/放弃/失败）时由
// HSDLogFlashForBar 汇总输出。

static void HSDFlashNoteInstall(UITabBar *bar, const char *src) {
    if (!bar) return;
    if (gFlashBar == bar) return; // 同一条栏：第一次察觉已记账，后续不覆盖
    gFlashBar = bar;
    gFlashInstallT = HSDElapsed();
    gFlashHideT = -1;
    strncpy(gFlashSrc, src ? src : "?", sizeof(gFlashSrc) - 1);
    gFlashSrc[sizeof(gFlashSrc) - 1] = '\0';
}

static void HSDFlashNoteHide(UITabBar *bar) {
    if (bar && gFlashBar == bar && gFlashHideT < 0) gFlashHideT = HSDElapsed();
}

static void HSDLogFlashForBar(UITabBar *bar, BOOL swapped) {
    if (bar && gFlashBar == bar && gFlashInstallT >= 0) {
        NSString *ith = (gFlashHideT >= 0)
            ? [NSString stringWithFormat:@"%d", (int)((gFlashHideT - gFlashInstallT) * 1000.0)]
            : @"n/a";
        NSString *its = swapped
            ? [NSString stringWithFormat:@"%d", (int)((gSwapElapsed - gFlashInstallT) * 1000.0)]
            : @"n/a";
        HSDLog(@"FLASH cycle=%d installToHide=%@ installToSwap=%@ src=%s",
               gCycle, ith, its, gFlashSrc);
    } else {
        HSDLog(@"FLASH cycle=%d installToHide=n/a installToSwap=n/a src=none", gCycle);
    }
}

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

#pragma mark - v0.8 逐实例提前藏栏（每个新自建栏实例首次 layout 即藏；上岗路径逐实例写回）
// 动机（v0.6 真机录屏 + v0.7 真机日志实证）：换装要等按钮数据到位，这之前
// 自建栏已经上屏，用户先看到原栏、再眼看着它变成胶囊；且切深浅时虎扑
// 重建出的新栏在 v0.7 的一次性全局标志下逃过被藏。本版逐实例记账：
// 每个自建栏实例第一次 layoutSubviews 时、只要它有待跑/在跑的换装周期
// （HSDSwapsArmed），就先 hidden=YES 藏掉；藏完立即戳一次状态机，不等
// 0.3s 轮询，尽量让换装在它露脸的同一轮回里就发生。
// 纪律：hidden 只写自建栏实例，绝不写 stock 栏；一切「自建栏重新上岗」
// 路径（保险丝装回 / KVC 失败 / 放弃 / 上限 / 熔断 / 被抢位）都经
// HSDUnhideBar 把当事栏写回 NO 并记日志，绝不让用户落得个没底栏；
// 正当班的自建栏登记在 gDoNotHide，布局钩子对它收手。

static void HSDTickBody(void); // 前置声明：布局钩子戳状态机用（实现见轮询状态机一节）

static BOOL HSDSwapsArmed(void) {
    // 相位 3（全停）/ 4（只读观测）/ 5（已放弃）下不再有换装周期，新栏不许藏。
    return gPhase != 3 && gPhase != 4 && gPhase != 5;
}

static BOOL HSDHiddenSetContains(UITabBar *bar) {
    for (int i = 0; i < gHiddenCount; i++) if (gHiddenSet[i] == bar) return YES;
    return NO;
}

static void HSDHiddenSetAdd(UITabBar *bar) {
    if (!bar || HSDHiddenSetContains(bar)) return;
    if (gHiddenCount >= HSD_HIDDEN_MAX) {
        HSDLog(@"HIDE set full (%d); hiding %p untracked", HSD_HIDDEN_MAX, (void *)bar);
        return;
    }
    gHiddenSet[gHiddenCount++] = bar;
}

static void HSDHiddenSetRemove(UITabBar *bar) {
    for (int i = 0; i < gHiddenCount; i++) {
        if (gHiddenSet[i] == bar) {
            gHiddenSet[i] = gHiddenSet[--gHiddenCount];
            gHiddenSet[gHiddenCount] = nil;
            return;
        }
    }
}

// 藏一条自建栏（幂等：已在集合里就不重复记账）。
static void HSDHideBar(UITabBar *bar, const char *via) {
    if (!bar) return;
    BOOL tracked = HSDHiddenSetContains(bar);
    bar.hidden = YES;
    HSDFlashNoteHide(bar); // v0.9：闪现记账回填藏时刻（仅当记账正属于这条栏时生效）
    if (!tracked) {
        HSDHiddenSetAdd(bar);
        HSDLog(@"HIDE customBar bar=%p via=%s", (void *)bar, via);
    }
}

// 把一条被我们藏过的自建栏写回可见并销账（未在集合里且本来可见则静默）。
static void HSDUnhideBar(UITabBar *bar, const char *why) {
    if (!bar) return;
    BOOL tracked = HSDHiddenSetContains(bar);
    BOOL was = bar.hidden;
    if (tracked || was) {
        bar.hidden = NO;
        HSDLog(@"UNHIDE customBar bar=%p was=%d why=%s", (void *)bar, was ? 1 : 0, why);
    }
    HSDHiddenSetRemove(bar);
    if (gDoNotHide == bar) { /* 调用方按语义自行维护 gDoNotHide */ }
}

// 兼容 v0.7 调用点签名：bar 为 nil 时把集合里所有栏一并写回
// （容器未找到等没有确切当事栏的放弃路径用）。
static void HSDUnhideCustomBar(UITabBar *bar, const char *why) {
    if (bar) { HSDUnhideBar(bar, why); return; }
    while (gHiddenCount > 0) HSDUnhideBar(gHiddenSet[0], why);
}

// 藏完立即戳一次状态机（异步派到主队列：不重入当前 layout 调用栈，
// 也不等下一拍 0.3s 轮询；状态机自身幂等，与轮询并发无碍）。
static void HSDPoke(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        @try { HSDTickBody(); }
        @catch (NSException *e) { HSDLog(@"poke exception: %@", e); }
    });
}

static IMP gOrigBarLayout = NULL;
static BOOL gBarLayoutInstalled = NO;

static void HSD_BarLayoutSubviews(id self, SEL _cmd) {
    if (gOrigBarLayout) ((void (*)(id, SEL))gOrigBarLayout)(self, _cmd);
    UITabBar *bar = (UITabBar *)self;
    if (!HSDSwapsArmed()) return;          // 已转只读/放弃：新栏不再藏
    if (bar == gDoNotHide) return;         // 正当班的自建栏：收手
    if (HSDHiddenSetContains(bar)) return; // 本实例已藏过：逐实例一次性
    HSDHideBar(bar, "first layoutSubviews");
    // 若它已是容器的现任 tabBar，立刻戳状态机推进本周期换装；还没装上
    // （createTabBar 先布局后 KVC 安装）则等轮询/安装后的布局再戳。
    if (gContainer && gContainer.tabBar == bar) HSDPoke();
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

#pragma mark - v0.9 安装即藏（第一层 setTabBar: / 第二层 didMoveToWindow；layout 藏是第三层）
// 动机（v0.8 真机实证）：栏经 KVC 装上后到第一次 layout 之间已能上屏，
// layout 藏再快也留一帧以上的窗口。本节把藏的时机提到「安装」本身：
//   第一层：容器 setTabBar: —— KVC 装栏必经之路（若运行时有此方法）。
//     安装时逐级查容器类的自有+继承方法表定位定义类，签名须 v@:@
//     （argc=3、参数为对象、返回 void）才装；钩内先原样调 orig，再验：
//     接收者须是已知容器类（钩子若装在 UITabBarController 的方法上，
//     全应用的标签控制器都会路过，非容器类一律放行不动）、装入的须是
//     自建栏、非当班栏、不在我们自己的 KVC 写围栏内（gSelfInstall）、
//     换装仍武装——全过才经 HSDHideBar 藏掉并 HSDPoke 立即戳状态机。
//   第二层：自建栏 didMoveToWindow —— 进窗口即藏。自有表里有定义就
//     正常换 IMP；没有就用 class_addMethod 只在自建栏类上加一个影子
//     方法（orig 取继承到的 UIView 实现），绝不动 UIView 的方法表。
//     加不上（运行时拒绝）就记日志跳过，靠第一/三层兜底。
// 两层都只记账（FLASH 安装时刻）+ 经 HSDHideBar 藏 + 戳状态机，
// hidden 写点仍只有 HSDHideBar / HSDUnhideBar 两处（见审计）。

static IMP gOrigSetTabBar = NULL;
static BOOL gSetTabBarHookInstalled = NO;

static void HSD_ContainerSetTabBar(id self, SEL _cmd, UITabBar *bar) {
    if (gOrigSetTabBar) ((void (*)(id, SEL, UITabBar *))gOrigSetTabBar)(self, _cmd, bar);
    if (!bar || !gSwiftBarCls || ![bar isKindOfClass:gSwiftBarCls]) return; // 装入的不是自建栏（比如我们的 stock 栏）
    if (!gContainerCls || ![self isKindOfClass:gContainerCls]) return;     // 非已知容器类：不归我们管
    if (gSelfInstall > 0) return;                                          // 我们自己的 KVC 写（保险丝装回等）：收手
    if (!HSDSwapsArmed()) return;
    if (bar == gDoNotHide) return;                                         // 当班栏（装回/放弃后上岗）：不许藏
    HSDFlashNoteInstall(bar, "hook");
    if (!HSDHiddenSetContains(bar)) {
        HSDHideBar(bar, "setTabBar: install");
        HSDLog(@"INSTALL hide bar=%p", (void *)bar);
    }
    HSDPoke(); // 异步戳状态机：不重入当前 KVC 调用栈
}

static void HSDInstallSetTabBarHook(void) {
    if (gSetTabBarHookInstalled) return;
    if (!gContainerCls) return;
    gSetTabBarHookInstalled = YES;
    SEL sel = NSSelectorFromString(@"setTabBar:");
    // 逐级查自有方法表定位定义类（容器类自身 → … → UITabBarController 一带）。
    Class defCls = nil;
    for (Class c = gContainerCls; c && c != [NSObject class]; c = class_getSuperclass(c)) {
        if (HSDDirectMethod(c, sel)) { defCls = c; break; }
    }
    if (!defCls) {
        HSDLog(@"INSTALL hook skipped: setTabBar: not found in container class chain (KVC likely writes the ivar directly); relying on window/layout hide layers");
        return;
    }
    Method m = class_getInstanceMethod(defCls, sel);
    unsigned argc = method_getNumberOfArguments(m);
    char *at = (argc >= 3) ? method_copyArgumentType(m, 2) : NULL;
    int acls = at ? HSDClassifyType(at) : 2;
    char *rt = method_copyReturnType(m);
    const char *enc = method_getTypeEncoding(m);
    HSDLog(@"INSTALL setTabBar: defined on %@ types=%s argc=%u argClass=%d ret=%s",
           NSStringFromClass(defCls), enc ? enc : "?", argc, acls, rt ? rt : "?");
    BOOL sigOK = (argc == 3 && acls == 1 && rt && strcmp(rt, "v") == 0);
    if (at) free(at);
    if (rt) free(rt);
    if (!sigOK) {
        HSDLog(@"INSTALL hook skipped: setTabBar: signature mismatch (need v@:@)");
        return;
    }
    gOrigSetTabBar = HSDSwap(defCls, sel, (IMP)HSD_ContainerSetTabBar, 3, "install-settabbar");
    if (gOrigSetTabBar) HSDLog(@"INSTALL hook ready: setTabBar: on %@", NSStringFromClass(defCls));
    else HSDLog(@"INSTALL hook FAILED: setTabBar: swap returned nil orig");
}

static IMP gOrigBarWindow = NULL;
static BOOL gBarWindowHookInstalled = NO;

static void HSD_BarDidMoveToWindow(id self, SEL _cmd) {
    if (gOrigBarWindow) ((void (*)(id, SEL))gOrigBarWindow)(self, _cmd);
    UITabBar *bar = (UITabBar *)self;
    if (!bar.window) return;                    // 离窗不管，只管进窗
    if (gSelfInstall > 0) return;               // 我们自己的 KVC 写途中：收手
    if (!HSDSwapsArmed()) return;
    if (bar == gDoNotHide) return;              // 当班栏收手
    if (HSDHiddenSetContains(bar)) return;      // 已藏过：逐实例一次性
    HSDFlashNoteInstall(bar, "hook");
    HSDHideBar(bar, "didMoveToWindow");
    HSDLog(@"WINDOW hide bar=%p", (void *)bar);
    HSDPoke();
}

static void HSDInstallBarWindowHook(void) {
    if (gBarWindowHookInstalled) return;
    if (!gSwiftBarCls) return;
    gBarWindowHookInstalled = YES;
    SEL sel = @selector(didMoveToWindow);
    if (HSDDirectMethod(gSwiftBarCls, sel)) {
        // 自有表里有定义：常规换 IMP（HSDSwap 内含 argc=2 校验）。
        gOrigBarWindow = HSDSwap(gSwiftBarCls, sel, (IMP)HSD_BarDidMoveToWindow, 2, "bar-window-hide");
        if (gOrigBarWindow) HSDLog(@"WINDOW hook ready: didMoveToWindow (own method) on %@", NSStringFromClass(gSwiftBarCls));
        return;
    }
    // 自有表没有：取继承到的实现作 orig，用 class_addMethod 只在自建栏类上
    // 加影子方法遮蔽它——作用域仅限自建栏实例，UIView 方法表一字不动。
    Method inh = class_getInstanceMethod(gSwiftBarCls, sel);
    if (!inh) { HSDLog(@"WINDOW hook skipped: didMoveToWindow not found at all"); return; }
    unsigned argc = method_getNumberOfArguments(inh);
    const char *enc = method_getTypeEncoding(inh);
    HSDLog(@"WINDOW didMoveToWindow inherited types=%s argc=%u (no own method; trying shadow-add)", enc ? enc : "?", argc);
    if (argc != 2 || !enc) { HSDLog(@"WINDOW hook skipped: inherited signature mismatch (need v16@0:8)"); return; }
    gOrigBarWindow = method_getImplementation(inh);
    BOOL added = class_addMethod(gSwiftBarCls, sel, (IMP)HSD_BarDidMoveToWindow, enc);
    if (!added) {
        gOrigBarWindow = NULL;
        HSDLog(@"WINDOW hook FAILED: class_addMethod rejected on %@; relying on install/layout hide layers", NSStringFromClass(gSwiftBarCls));
        return;
    }
    HSDLog(@"WINDOW hook ready: didMoveToWindow (shadow-added) on %@", NSStringFromClass(gSwiftBarCls));
}

// 把集合里残留的旧版 HSDUnhideCustomBar 定义清掉：v0.8 的实现已移至
// 上方「逐实例提前藏栏」一节（HSDUnhideBar / HSDUnhideCustomBar）。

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

static void HSDApplyColors(void); // 前置声明：实现在填充一节之后（v0.8 标题色）
static void HSDApplyColorsWithColors(UIColor *normalColor, UIColor *selectedColor, BOOL capture, const char *via); // 前置声明：临时填充刷快照色用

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
// v0.9：一次完整填充（个个有标题有图）即把标题/两态图整表留存为快照
//（SNAPSHOT），供下一周期再换装的临时填充使用；不完整的填充不覆盖旧快照。
static NSInteger HSDFillItems(NSString *via) {
    NSArray *vcs = gContainer.viewControllers;
    NSArray *btns = HSDSortedButtons(gCustomBar);
    NSUInteger n = MIN(vcs.count, btns.count);
    if (n > 16) n = 16;
    NSInteger filled = 0;
    NSMutableArray *capT = [NSMutableArray array];
    NSMutableArray *capN = [NSMutableArray array];
    NSMutableArray *capH = [NSMutableArray array];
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
        [capT addObject:title ? title : @""];
        [capN addObject:rN ? (id)rN : (id)[NSNull null]];
        [capH addObject:rH ? (id)rH : (id)[NSNull null]];
        HSDLog(@"ITEM idx=%lu title=%@ img=%d selImg=%d via=%@ imgPtrChanged=%d",
               (unsigned long)i, title ? title : @"(nil)", rN ? 1 : 0, rH ? 1 : 0, via, ptrChanged ? 1 : 0);
        if (title.length && rN) filled++;
    }
    gFillTotal = (NSInteger)n;
    gFilledCount = filled;
    HSDLog(@"ITEM fill done via=%@ filled=%ld of %lu", via, (long)filled, (unsigned long)n);
    if (filled == (NSInteger)n && n > 0) {
        // 完整填充才更新快照：copy 出不可变表并由全局持有（MRC：copy 即 +1，
        // 旧表先 release）。图是 HSDResize28 的成品、标题是不可变串，数组
        // retain 住元素即足够跨周期存活（源按钮属上一周期自建栏，可能已释放）。
        [gSnapTitles release]; gSnapTitles = [capT copy];
        [gSnapImgN release];   gSnapImgN = [capN copy];
        [gSnapImgH release];   gSnapImgH = [capH copy];
        HSDLog(@"SNAPSHOT captured items=%lu (provisional source for next reswap cycle)", (unsigned long)n);
    }
    HSDApplyColors(); // v0.8：每次填充后按当前自建栏数据刷标题色（定义见下一节，内部自带在岗校验）
    return filled;
}

// v0.9 临时填充：再换装周期不等新栏数据，先用上一周期的快照把 item 填上、
// 刷快照色，让新 stock 栏从第一帧起就是完整的胶囊形态。本函数只读快照、
// 绝不覆盖快照（覆盖只发生在 HSDFillItems 的完整填充处）；gFillTotal /
// gFilledCount 按临时填充的实绩记账，供确认超时后保险丝按同一口径判读。
static NSInteger HSDFillProvisional(void) {
    NSArray *vcs = gContainer.viewControllers;
    NSUInteger n = MIN(vcs.count, gSnapTitles.count);
    if (n > 16) n = 16;
    NSInteger filled = 0;
    for (NSUInteger i = 0; i < n; i++) {
        UITabBarItem *item = [(UIViewController *)vcs[i] tabBarItem];
        NSString *t = (NSString *)gSnapTitles[i];
        id oN = (i < gSnapImgN.count) ? gSnapImgN[i] : nil;
        id oH = (i < gSnapImgH.count) ? gSnapImgH[i] : nil;
        UIImage *rN = [oN isKindOfClass:[UIImage class]] ? (UIImage *)oN : nil;
        UIImage *rH = [oH isKindOfClass:[UIImage class]] ? (UIImage *)oH : nil;
        if (item) {
            if (t.length) item.title = t;
            if (rN) item.image = rN;
            if (rH) item.selectedImage = rH;
        }
        HSDLog(@"ITEM idx=%lu title=%@ img=%d selImg=%d via=provisional imgPtrChanged=0",
               (unsigned long)i, t ? t : @"(nil)", rN ? 1 : 0, rH ? 1 : 0);
        if (t.length && rN) filled++;
    }
    gFillTotal = (NSInteger)n;
    gFilledCount = filled;
    HSDLog(@"ITEM fill done via=provisional filled=%ld of %lu", (long)filled, (unsigned long)n);
    if (gSnapColorN && gSnapColorH) {
        HSDApplyColorsWithColors(gSnapColorN, gSnapColorH, NO, "provisional");
    } else {
        HSDLog(@"COLORS skip: no snapshot colors for provisional fill");
    }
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

#pragma mark - v0.8 标题色（取当前自建栏按钮的两态色，只写 stock 栏标题色、不碰背景）
// 用户点名：浅色下选中标题是系统蓝，要用虎扑原来的颜色。数据口：自建按钮
// 的 normalTitleColor / highlightTitleColor（v0.1 已验证的访问器），以
// idx 0 为准；其余按钮逐个用 isEqual: 核对，不一致只记日志、仍用 idx 0。
// 落点：新建 UITabBarAppearance（运行时取类），只给 stacked / inline /
// compactInline 三套布局外观写 normal/selected 的标题文字色字典
// @{NSForegroundColorAttributeName: 色}——绝不调任何 configure*Background，
// 胶囊的玻璃底保持系统原样；standardAppearance 与 scrollEdgeAppearance
// 共用同一个外观实例（同一份颜色配置，两处指同一对象，简单且无分叉），
// 另把 stock 栏 tintColor 设为 highlight 色。图标不设 iconColor（原图
// AlwaysOriginal，颜色自带）。任一环缺失（类不存在、布局外观链不全、
// 颜色为 nil）整段跳过并记日志，绝不猜色、绝不半装。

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

// v0.9 拆分：真正干活的是 WithColors（给定两色 → 建外观 → 只刷标题色）。
// capture=YES 时把这两色留存为快照色（仅 live 路径用：颜色来自当周期自建栏
// 按钮的实时数据、且外观赋值成功才留存）；临时填充以 capture=NO 刷快照色，
// 不反写快照。在岗校验在此处统一把关：stock 栏不在岗一律不写。
static void HSDApplyColorsWithColors(UIColor *normalColor, UIColor *selectedColor, BOOL capture, const char *via) {
    if (!gStockBar || !gContainer || gContainer.tabBar != gStockBar) return;
    if (!normalColor || !selectedColor) {
        HSDLog(@"COLORS skip via=%s: nil color normal=%d selected=%d (never guess)",
               via, normalColor ? 1 : 0, selectedColor ? 1 : 0);
        return;
    }
    Class appCls = NSClassFromString(@"UITabBarAppearance");
    if (!appCls) { HSDLog(@"COLORS skip via=%s: UITabBarAppearance class missing", via); return; }
    id appearance = [[appCls alloc] init];
    BOOL ok = HSDConfigLayoutAppearance(HPGetObj(appearance, @"stackedLayoutAppearance"), normalColor, selectedColor)
           && HSDConfigLayoutAppearance(HPGetObj(appearance, @"inlineLayoutAppearance"), normalColor, selectedColor)
           && HSDConfigLayoutAppearance(HPGetObj(appearance, @"compactInlineLayoutAppearance"), normalColor, selectedColor);
    if (!ok) {
        HSDLog(@"COLORS skip via=%s: layout appearance chain incomplete; nothing assigned", via);
        [appearance release];
        return;
    }
    // 只写我们自己新建的 stock 栏；两处共用同一实例（同一份标题色配置）。
    gStockBar.standardAppearance = appearance;
    gStockBar.scrollEdgeAppearance = appearance;
    gStockBar.tintColor = selectedColor;
    HSDLog(@"COLORS normal=%@ selected=%@ via=%s", HSDColorDesc(normalColor), HSDColorDesc(selectedColor), via);
    [appearance release];
    if (capture) {
        [gSnapColorN release]; gSnapColorN = [normalColor retain];
        [gSnapColorH release]; gSnapColorH = [selectedColor retain];
    }
}

// live 路径：从当前周期自建栏按钮读两色（idx 0 为准、其余核对），再转调
// WithColors 并留存快照色。每次 HSDFillItems 后调用，入口自带在岗校验。
static void HSDApplyColors(void) {
    if (!gStockBar || !gContainer || gContainer.tabBar != gStockBar || !gCustomBar) return;
    NSArray *btns = HSDSortedButtons(gCustomBar);
    if (btns.count == 0) { HSDLog(@"COLORS skip: no buttons on current custom bar"); return; }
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
    HSDApplyColorsWithColors(normalColor, selectedColor, YES, "live");
}

#pragma mark - 换装（候选 A：同一条 KVC 通道二次换装）
// v0.9：填充方式参数化——provisional=NO 走实时数据填充（首周期/相位 1）；
// provisional=YES 走快照临时填充（再换装周期，见 HSDHandleReplacement）。
// KVC 写全程抬 gSelfInstall 围栏：setTabBar: 安装钩在围栏内一律收手，
// 不许把我们自己装上的栏（尤其保险丝装回的自建栏）误判成虎扑新装的栏。

static BOOL HSDDoSwapWithFill(BOOL provisional) {
    UITabBar *custom = gContainer.tabBar;
    CGRect f = custom.frame;
    HSDLog(@"SWAP start cycle=%d customBar=%p frame=%@", gCycle, (void *)custom, HSDFrameDesc(f));
    if (gCustomBar && gCustomBar != custom) {
        // 上一周期的自建栏已被虎扑弃用：交还我方 retain，并从藏栏集合销账
        // （它已离岗，hidden 状态无意义）；本周期的数据源/回滚件换成本栏。
        HSDHiddenSetRemove(gCustomBar);
        [gCustomBar release];
        gCustomBar = nil;
    }
    gCustomBar = [custom retain]; // 刻意持有：数据源 + 回滚件（所有权说明见 AUDIT）
    Class stockCls = NSClassFromString(@"UITabBar");
    UITabBar *stock = [[stockCls alloc] initWithFrame:f];
    BOOL threw = NO;
    gSelfInstall++;
    @try { [gContainer setValue:stock forKey:@"tabBar"]; }
    @catch (NSException *e) { threw = YES; HSDLog(@"SWAP KVC exception: %@", e); }
    gSelfInstall--;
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
    gStockFrameInit = NO;                    // 逐周期复位：新 stock 栏的 frame/子视图重新实录
    [gLastTreeDesc release]; gLastTreeDesc = nil;
    HSDLog(@"SWAP done cycle=%d stockBar=%p customBar=%p", gCycle, (void *)stock, (void *)custom);
    gSwapElapsed = HSDElapsed();
    gLastSel = gContainer.selectedIndex;
    HSDLog(@"SEL index=%ld (at swap)", (long)gLastSel);
    if (gContainer.traitCollection) gLastStyle = (NSInteger)gContainer.traitCollection.userInterfaceStyle;
    gLastTraitCheck = gSwapElapsed;
    if (provisional) HSDFillProvisional();
    else HSDFillItems(@"swap");
    HSDLogFlashForBar(custom, YES); // v0.9：本周期闪现记账汇总（安装→藏→换装）
    return YES;
}

static BOOL HSDDoSwap(void) {
    return HSDDoSwapWithFill(NO);
}

#pragma mark - 保险丝（每周期换装 +2s 检查一次；数据不过关即装回本周期自建栏并转看守）
// v0.7 口径沿用：只查数据——所填 item 个个有标题有图、且 stock 栏 items 非空。
// frame/经典形态只作 formInfo 记进日志，绝不参与判定（v0.6 真机已证伪：
// frame 恒全宽与胶囊悬浮并存，frame 不是形态判据）。
// v0.8 口径：保险丝逐周期运行；装回只结束本周期——自建栏写回可见、登记为
// 当班栏（gInChargeCustom / gDoNotHide），状态机留在相位 2 的看守子状态，
// 该装回不算重建触发；之后虎扑再重建出新栏，仍开新周期（见状态机）。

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
        gSelfInstall++; // v0.9：装回是我们的写，setTabBar: 钩子见围栏收手（防误藏当班栏）
        @try {
            [gContainer setValue:gCustomBar forKey:@"tabBar"];
            restored = (gContainer.tabBar == gCustomBar);
        } @catch (NSException *e) { HSDLog(@"FUSE restore exception: %@", e); }
        gSelfInstall--;
        HSDLog(@"FUSE RESTORED cycle=%d reason=fill frame=%@ restored=%d (custom bar back in charge; watching for rebuild)",
               gCycle, HSDFrameDesc(f), restored ? 1 : 0);
        HSDUnhideCustomBar(gCustomBar, "fuse restored"); // 自建栏重新上岗：把提前藏写回去
        gStockBar = nil;
        gInChargeCustom = gCustomBar;   // 看守子状态以它为当班栏：指针不变就不算重建
        gDoNotHide = gCustomBar;        // 它后续 layout 不许被布局钩子再藏
        gPhase = 2; // 留在相位 2 的看守子状态（gStockBar==nil）：SEL 轮询保留，虎扑再重建仍可开新周期；本装回不触发新周期
    } else {
        HSDLog(@"FUSE OK frame=%@", HSDFrameDesc(f));
    }
}

#pragma mark - v0.8 重建处理（现任 tabBar 被虎扑换成新自建栏 → 开新周期；其余换人 → 只读观测）
// 触发点：相位 2 发现现任 tabBar 已不是本周期 stock 栏，或看守子状态发现
// 当班栏指针变了。判定：新栏是自建栏类、且指针 ≠ 本周期换出的那条（或
// 看守中的当班栏）→ 是虎扑重建，开新周期；被换回我们换出的旧栏、或换成
// 其他类 → REVERTED-BY-OTHER，转只读观测（相位 4），把当事栏写回可见。
// 环安全：周期计数 gCycle 上限 6，超限记 RESWAP capped；重建时刻逐个记账，
// 最近不足 3s 内挤进 ≥4 次重建（即 ≥3 个 <1s 间隔）记 RESWAP standdown；
// 两条熔断都先把新栏写回可见、登记 gDoNotHide，再转相位 4，绝不抢栏成环。

static void HSDHandleReplacement(void) {
    gAwaitConfirm = NO; // v0.9：任何换人处理都先终结上一周期的确认等待（新周期按需重新置位）
    UITabBar *cur = gContainer.tabBar;
    UITabBar *known = gStockBar ? gCustomBar : gInChargeCustom;
    BOOL isCustom = (cur && gSwiftBarCls && [cur isKindOfClass:gSwiftBarCls]);
    if (isCustom && cur != known) {
        double now = HSDElapsed();
        if (gRebuildCount < 16) gRebuildTimes[gRebuildCount] = now;
        gRebuildCount++;
        int recent = 0;
        for (int i = 0; i < gRebuildCount && i < 16; i++) if (now - gRebuildTimes[i] < 3.0) recent++;
        if (recent >= 4) {
            HSDLog(@"RESWAP standdown: %d rebuilds within 3s (>=3 sub-1s intervals); custom bar left in charge, observe-only", recent);
            HSDUnhideBar(cur, "reswap standdown");
            gDoNotHide = cur;
            gInChargeCustom = cur;
            gStockBar = nil;
            gPhase = 4;
            return;
        }
        if (gCycle >= 6) {
            HSDLog(@"RESWAP capped cycles=%d; custom bar left in charge, observe-only", gCycle);
            HSDUnhideBar(cur, "reswap capped");
            gDoNotHide = cur;
            gInChargeCustom = cur;
            gStockBar = nil;
            gPhase = 4;
            return;
        }
        gCycle++;
        HSDLog(@"RESWAP cycle=%d newCustom=%p", gCycle, (void *)cur);
        gStockBar = nil;
        gFuseDone = NO;
        gSwapCompleted = NO;
        gInChargeCustom = cur;
        gDoNotHide = nil;              // 新栏在本周期内该被藏（钩子可能已先藏并记账）
        gPhase1Start = now;
        gWaitLogCounter = 0;
        HSDFlashNoteInstall(cur, "poll"); // 钩子没先看到这条栏时，安装时刻以察觉 tick 为准（已记账则不覆盖）
        if (gSnapTitles.count > 0) {
            // v0.9 临时填充路径：不等新栏数据，当场换装 + 快照填充，新栏
            // 没有「原栏形态」的空窗；本周期保险丝推迟到确认填充之后
            // （或确认超时后对临时填充执行），由相位 2 的确认等待块负责。
            if (!HSDHiddenSetContains(cur)) HSDHideBar(cur, "reswap provisional");
            if (HSDDoSwapWithFill(YES)) {
                gAwaitConfirm = YES;
                gConfirmStart = gSwapElapsed;
                gPhase = 2;
                HSDLog(@"RESWAP provisional cycle=%d (snapshot fill in place; awaiting confirmed fill from new bar)", gCycle);
            } else {
                gPhase = 4; // 换装动作失败：HSDDoSwapWithFill 内已写回 hidden 并记 FLASH；转只读观测
            }
        } else {
            gPhase = 1;                    // 无快照可用（首周期确认填充未成形）：沿 v0.8 回相位 1 等新栏数据
        }
        return;
    }
    // 不是新自建栏：旧栏被装回、或换成了别的类——不抢，转只读观测。
    if (!gRevertedLogged) {
        gRevertedLogged = YES;
        HSDLog(@"REVERTED-BY-OTHER newClass=%@ current=%p",
               cur ? NSStringFromClass([cur class]) : @"(nil)", (void *)cur);
    }
    if (cur) HSDUnhideBar(cur, "reverted-by-other"); // 万一当事栏被我们藏过，写回可见
    if (isCustom) { gDoNotHide = cur; gInChargeCustom = cur; }
    gStockBar = nil;
    gPhase = 4;
}

#pragma mark - 轮询状态机（0.3s/tick，全程主队列；布局钩子可戳一次）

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
            gCycle = 1; // 首个换装周期
            gPhase1Start = now;
            gPhase = 1;
        } else if (now > 20.0) {
            HSDLog(@"CONTAINER not found in 20s; swap disabled (class-level hooks still observe)");
            HSDUnhideCustomBar(nil, "container not found"); // 钩子可能已把自建栏藏了：实验放弃，集合全量写回
            gPhase = 3;
            gStopped = YES;
        }
        return;
    }

    if (gPhase == 1) {
        // 待换装（本周期）：现任 tabBar 须已是自建栏、子 VC 就位、按钮数据全部到位才动手。
        UITabBar *cur = gContainer.tabBar;
        NSArray *vcs = gContainer.viewControllers;
        BOOL isCustom = (cur && gSwiftBarCls && [cur isKindOfClass:gSwiftBarCls]);
        // v0.8 兜底藏栏：万一 layoutSubviews 钩子没赶上（或没装上），相位 1
        // 第一次见到本周期自建栏时补藏一次（逐实例记账），保证原栏不上屏。
        if (isCustom && cur != gDoNotHide && !HSDHiddenSetContains(cur)) {
            HSDHideBar(cur, "container poll fallback");
        }
        if (isCustom) HSDFlashNoteInstall(cur, "poll"); // v0.9：钩子没先记账时，安装时刻以轮询首见为准（已记账不覆盖）
        NSArray *btns = isCustom ? HSDSortedButtons(cur) : nil;
        NSUInteger need = vcs.count;
        NSMutableString *mask = [NSMutableString string];
        BOOL dataReady = btns ? HSDButtonsReady(btns, need, mask) : NO;
        BOOL ready = isCustom && need > 0 && btns.count >= need && dataReady;
        if (ready) {
            if (HSDDoSwap()) {
                gPhase = 2;
            } else {
                HSDLogFlashForBar(cur, NO); // v0.9：失败收场也汇总一行（installToSwap=n/a）
                gPhase = 4; // 换装动作本身失败：已在 HSDDoSwap 内写回 hidden；转只读观测，不重试、不循环
            }
            return;
        }
        if ((++gWaitLogCounter % 10) == 1) {
            HSDLog(@"WAITING cycle=%d tabBarClass=%@ vcs=%lu btns=%lu readyMask=%@",
                   gCycle, cur ? NSStringFromClass([cur class]) : @"(nil)",
                   (unsigned long)need, (unsigned long)btns.count, mask);
        }
        if (gPhase1Start >= 0 && (now - gPhase1Start) > 35.0) {
            HSDLog(@"SWAP ABORTED cycle=%d preconditions unmet after 35s in phase: tabBarClass=%@ vcs=%lu btns=%lu readyMask=%@",
                   gCycle, cur ? NSStringFromClass([cur class]) : @"(nil)",
                   (unsigned long)need, (unsigned long)btns.count, mask);
            HSDLogFlashForBar(isCustom ? cur : nil, NO); // v0.9：放弃收场汇总（installToSwap=n/a）
            HSDUnhideCustomBar(isCustom ? cur : nil, "swap aborted"); // 放弃换装：自建栏继续当班，写回可见
            if (isCustom) gDoNotHide = cur;
            gPhase = 5; // 放弃换装，仅保留 SEL 轮询与类级观测钩子
        }
        return;
    }

    if (gPhase == 2) {
        HSDPollSel();
        if (gStockBar) {
            if (gContainer.tabBar != gStockBar) {
                // 现任 tabBar 已不是我们的 stock 栏：虎扑重建（开新周期）或
                // 被换回/换走（只读观测），由 HSDHandleReplacement 分流。
                // 保险丝的装回走 HSDRunFuse 内部路径、不会进到这里。
                HSDHandleReplacement();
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
                HSDPollTree(now); // 子视图几何实录（0.5s/20s 窗，变化才记；窗口逐周期以 gSwapElapsed 起算）
                double sinceSwap = now - gSwapElapsed;
                if (gAwaitConfirm) {
                    // v0.9 临时填充周期的确认等待：每 tick 查新栏（gCustomBar
                    // 已在换装时换成本周期新栏）自己的按钮数据是否到位。
                    // 到位 → 确认填充（via=reswap-confirm，按新栏数据重填 +
                    // 重刷标题色 + 更新快照），随即跑本周期保险丝；10s 仍不
                    // 到位 → 记明选择、对临时填充跑保险丝（保险丝查 item
                    // 实时状态，临时填充伪造不了，见审计）。确认等待期间
                    // trait 重填让路：新栏数据就绪判据本身就覆盖外观翻转
                    // 带来的数据更新，避免半成品数据先落进 item。
                    NSArray *btns = HSDSortedButtons(gCustomBar);
                    NSUInteger need = gContainer.viewControllers.count;
                    NSMutableString *mask = [NSMutableString string];
                    BOOL dataReady = (need > 0 && btns.count >= need && HSDButtonsReady(btns, need, mask));
                    if (dataReady) {
                        HSDFillItems(@"reswap-confirm");
                        gAwaitConfirm = NO;
                        HSDLog(@"RESWAP confirm cycle=%d new-bar data ready (readyMask=%@); confirmed fill applied, running fuse", gCycle, mask);
                        if (!gFuseDone) HSDRunFuse();
                    } else if ((now - gConfirmStart) > 10.0) {
                        gAwaitConfirm = NO;
                        HSDLog(@"RESWAP confirm timeout cycle=%d after 10s (readyMask=%@); running fuse on provisional fill", gCycle, mask);
                        if (!gFuseDone) HSDRunFuse();
                    }
                } else {
                    // 深浅翻转重填：本周期换装后 60s 内、每约 1s 查一次容器 trait。
                    // （虎扑切深浅通常整栏重建、走再换装路径；此路兜底无重建的翻转。）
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
        } else {
            // 看守子状态（保险丝装回后）：自建栏在岗，只看当班栏指针变没变。
            UITabBar *cur = gContainer.tabBar;
            if (cur != gInChargeCustom) HSDHandleReplacement();
        }
        return;
    }

    if (gPhase == 4) {
        // 只读观测相（KVC 失败 / 周期上限 / 快速重建熔断 / 被换成非自建栏后）：
        // 只轮询 SEL，全程运行；一切写操作已停，绝不再换装或回滚。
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
        HSDLog(@"HPSelfDraw-v0.9 swap-experiment install start");
    }
    if (!gSwiftBarCls) gSwiftBarCls = HPFindClass(@"_TtC4HPUI10HPUITabBar", @"HPUITabBar", @[@"Button", @"Config"]);
    if (!gSwiftBtnCls) gSwiftBtnCls = HPFindClass(@"_TtC4HPUI16HPUITabBarButton", @"HPUITabBarButton", @[]);
    if (!gContainerCls) gContainerCls = HPFindClass(@"HPContainerTabBarViewController", @"HPContainerTabBarViewController", @[]);
    if (gContainerCls) HSDInstallTrio();
    if (gSwiftBarCls) HSDInstallTabbr();
    if (gSwiftBarCls) HSDInstallBarLayoutHide();
    if (gContainerCls) HSDInstallSetTabBarHook(); // v0.9 第一层：安装即藏
    if (gSwiftBarCls) HSDInstallBarWindowHook();  // v0.9 第二层：进窗即藏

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
        HSDLog(@"install done: barCls=%@ containerCls=%@ trioEntries=%d tabbrOrig=%p barLayoutOrig=%p setTabBarOrig=%p barWindowOrig=%p",
               NSStringFromClass(gSwiftBarCls), NSStringFromClass(gContainerCls),
               gTrioCount, (void *)gOrigTabbr, (void *)gOrigBarLayout,
               (void *)gOrigSetTabBar, (void *)gOrigBarWindow);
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
