// HPGlassBar.m — 虎扑悬浮底栏 v12.1 (2026-11-27)：v12 原样 + 场景桥接嫁接，仅此而已；无任何滑动隐藏逻辑。
// 沿革：v1 挂错类零反应；v2 挂对 Swift 真底栏但玻璃自拼、槽位自算差 34pt；v3 修位置；v4 照 XHSNative
//   plateOn 配方重做玻璃盘并过滤隐藏 button；v5 按用户定的做法重构按钮层（同 XHSNative 的 rebuildTabs 路线）：
//   自建按钮复制原按钮的图标/标题/颜色/内部布局，原按钮隐藏；点击不走原按钮的触摸，直接调底栏自己的
//   didClickedWithButton:(原按钮) —— 与真实点击同一入口，其后 hp_delegate 的 shouleSelectedAt /
//   willSelectedAt / didSelectedAt、容器 VC 切页、重选刷新全部由 App 原链路完成，插件不碰路由本身。
// 玻璃盘 = XHS 配方：UIVisualEffectView(UIGlassEffect Regular) + UICornerConfiguration capsuleConfiguration
//   + contentView 掩角 + 动态填充（浅 白α.50 / 深 RGB .13,.13,.15 α.50）；选区为无填充玻璃透镜。
// 挂点：HPUITabBar layoutSubviews / updateButtonWithButton:selected:（ObjC 旧栏保留 v4 覆盖式布局兼容）。
// 纯运行时 swizzle + +load 安装，无 substrate 依赖；玻璃类全部动态解析。本文件按 MRC 编写。

// ===== HPGlassBar-v116（2026-12-25）：v109（= v12.1 基线）原样 + 滚动源侦察模块，仅此而已。
// v109 的玻璃胶囊/自建按钮/场景桥接/全部钩子一字未动；新增的只有本文件中的
// 「v116 滚动源侦察」一节（发现选中页的 UIScrollView + KVO 只读观察 contentOffset +
// 日志文件 + 导出按钮）与两个接线点（Swift 栏 layoutSubviews 钩子尾加一行栏感知、
// +load 里加一个 1.0s 的侦察启动）。为 v110–v115 无证据失败的滑动隐藏线补侦察证据。
// 本版零行为改动：不写任何 App 视图的 frame/transform/hidden/contentOffset。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

static char kCapsuleKey;
static char kLensKey;
static char kSelBtnKey;
static char kRowKey;
static char kRowSigKey;
static char kMyHiddenKey;

#pragma mark - 工具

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

static void HPCollectButtons(UIView *root, Class btnCls, NSMutableArray *out) {
    for (UIView *v in root.subviews) {
        if (btnCls && [v isKindOfClass:btnCls]) [out addObject:v];
        else HPCollectButtons(v, btnCls, out);
    }
}
// 可见性：被本插件隐藏的原按钮（kMyHiddenKey 标记）视为可见；其余按 hidden/alpha/尺寸/位置过滤
static BOOL HPButtonVisible(UIView *bar, UIView *b) {
    if ([objc_getAssociatedObject(b, &kMyHiddenKey) boolValue]) {
        CGRect f0 = [bar convertRect:b.bounds fromView:b];
        return f0.size.width >= 1 && f0.size.height >= 1;
    }
    if (b.hidden || b.alpha < 0.01) return NO;
    UIView *p = b.superview;
    while (p && p != bar) {
        if (p.hidden || p.alpha < 0.01) return NO;
        p = p.superview;
    }
    CGRect f = [bar convertRect:b.bounds fromView:b];
    if (f.size.width < 1 || f.size.height < 1) return NO;
    CGPoint c = CGPointMake(CGRectGetMidX(f), CGRectGetMidY(f));
    return CGRectContainsPoint(CGRectInset(bar.bounds, -20, -20), c);
}
static NSArray *HPBarButtons(UIView *bar, Class btnCls) {
    NSMutableArray *all = [NSMutableArray array];
    HPCollectButtons(bar, btnCls, all);
    NSMutableArray *out = [NSMutableArray array];
    for (UIView *b in all) if (HPButtonVisible(bar, b)) [out addObject:b];
    [out sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        CGFloat ax = CGRectGetMidX([bar convertRect:a.bounds fromView:a]);
        CGFloat bx = CGRectGetMidX([bar convertRect:b.bounds fromView:b]);
        return ax < bx ? NSOrderedAscending : (ax > bx ? NSOrderedDescending : NSOrderedSame);
    }];
    return out;
}

// 视图在底栏坐标系中的真实矩形
static CGRect HPRectInBar(UIView *bar, UIView *v) {
    return [bar convertRect:v.bounds fromView:v];
}
// 按钮内容（图标+文字+边框）并集
static CGRect HPButtonContentRect(UIView *bar, UIView *btn) {
    CGRect u = CGRectNull;
    NSArray<NSString *> *names = @[@"label", @"tabImageView", @"tabImageBorderView", @"titleLabel", @"imageView"];
    for (NSString *name in names) {
        UIView *v = HPGetObj(btn, name);
        if (v && [v isKindOfClass:[UIView class]] && [v isDescendantOfView:bar]) {
            CGRect r = HPRectInBar(bar, v);
            if (r.size.width > 0 && r.size.height > 0)
                u = CGRectIsNull(u) ? r : CGRectUnion(u, r);
        }
    }
    if (CGRectIsNull(u)) u = HPRectInBar(bar, btn);
    return u;
}

static BOOL HPIsAncestorOfAny(UIView *v, NSArray *btns) {
    for (UIView *b in btns) if ([b isDescendantOfView:v]) return YES;
    return NO;
}

#pragma mark - v116 滚动源侦察（纯观察：发现 + KVO + 日志/导出；零行为改动）
// 目的：为「滑动隐藏底栏」找真正的滚动源。v110–v115 帧式隐藏六版全废且无证据，
// 本版只回答：每个 tab 下到底哪个 UIScrollView 在动（类/frame/父链/嵌套）、
// 切 tab 与外观重建后集合变不变。观察手段仅 KVO contentOffset（只读），
// 不写任何 App 视图的 frame/transform/hidden/contentOffset，不改滚动行为。
// KVO 安全口径：观察者是进程级单例、永不释放、永不 dealloc；注册表用弱键 NSMapTable，
// 视图死了弱键自动失效；回调第一件事就是在表锁内查状态，查不到（已摘除/已死）直接丢弃；
// 摘除只发生在 prune（视图已不在窗口）时，且 removeObserver 包 @try。
// 本节按 MRC 编写；单例（日志/注册表/观察者/导出处理器）刻意永不释放，同 v109/HPSD 口径。

static NSMutableString *gScrollLog = nil;   // 进程内单例，永不释放
static NSDate *gScrollStart = nil;
static long gScrollSeq = 0;
static BOOL gScrollWritePending = NO;

static NSString *HPScrollDocPath(void) {
    NSArray *dirs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *base = dirs.count ? dirs[0] : NSTemporaryDirectory();
    return [base stringByAppendingPathComponent:@"HPGlassBar-v116-scroll.txt"];
}

static void HPScrollWriteFileNow(void) {
    if (!gScrollLog) return;
    @synchronized (gScrollLog) {
        @try { [gScrollLog writeToFile:HPScrollDocPath() atomically:YES encoding:NSUTF8StringEncoding error:nil]; }
        @catch (NSException *e) { }
    }
}

static void HPScrollScheduleWrite(void) {
    if (gScrollWritePending) return;
    gScrollWritePending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        gScrollWritePending = NO;
        HPScrollWriteFileNow();
    });
}

// 全部侦察输出走这里：序号 + 相对启动秒数；除写日志文件外无副作用。
static void HPScrollLog(NSString *fmt, ...) {
    if (!gScrollLog) { gScrollLog = [[NSMutableString alloc] init]; gScrollStart = [[NSDate alloc] init]; }
    va_list ap; va_start(ap, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    @synchronized (gScrollLog) {
        double t = gScrollStart ? [[NSDate date] timeIntervalSinceDate:gScrollStart] : 0;
        [gScrollLog appendFormat:@"[#%ld +%.2fs] %@\n", ++gScrollSeq, t, msg];
    }
    NSLog(@"[HPGlass116] %@", msg);
    [msg release];
    HPScrollScheduleWrite();
}

static NSString *HPScrollFrameDesc(CGRect f) {
    return [NSString stringWithFormat:@"(%.1f,%.1f,%.1f,%.1f)", f.origin.x, f.origin.y, f.size.width, f.size.height];
}

// 父视图类名链（自下而上最多 6 层），看嵌套结构用
static NSString *HPScrollChainDesc(UIView *v) {
    NSMutableArray *names = [NSMutableArray array];
    UIView *p = v.superview;
    int n = 0;
    while (p && n < 6) { [names addObject:NSStringFromClass([p class])]; p = p.superview; n++; }
    return [names componentsJoinedByString:@"<"];
}

static UIWindow *HPScrollKeyWindow(void) {
    NSArray *wins = [UIApplication sharedApplication].windows;
    for (UIWindow *w in wins) if (w.isKeyWindow) return w;
    return wins.firstObject;
}

// 从根 VC 广度优先找 UITabBarController（容器可能被包在别的容器里）
static UITabBarController *HPScrollFindTabController(void) {
    UIWindow *kw = HPScrollKeyWindow();
    if (!kw || !kw.rootViewController) return nil;
    NSMutableArray *queue = [NSMutableArray arrayWithObject:kw.rootViewController];
    NSUInteger guard = 0;
    while (queue.count && guard++ < 512) {
        UIViewController *vc = [queue objectAtIndex:0];
        [queue removeObjectAtIndex:0];
        if ([vc isKindOfClass:[UITabBarController class]]) return (UITabBarController *)vc;
        [queue addObjectsFromArray:vc.childViewControllers];
        if (vc.presentedViewController) [queue addObject:vc.presentedViewController];
    }
    return nil;
}

// 选中 VC：逐层剥 UINavigationController 到 topViewController
static UIViewController *HPScrollSelectedVC(UITabBarController *tbc) {
    UIViewController *vc = tbc.selectedViewController;
    int guard = 0;
    while ([vc isKindOfClass:[UINavigationController class]] && guard++ < 8) {
        UIViewController *top = [(UINavigationController *)vc topViewController];
        if (!top || top == vc) break;
        vc = top;
    }
    return vc;
}

// 收集子树里全部 UIScrollView（含嵌套在滚动视图内部的）
static void HPScrollCollect(UIView *root, NSMutableArray *out) {
    for (UIView *v in root.subviews) {
        if ([v isKindOfClass:[UIScrollView class]]) [out addObject:v];
        HPScrollCollect(v, out);
    }
}

@interface HPScrollState : NSObject
@property (nonatomic, assign) CGFloat lastY;          // 上次回调的 offY
@property (nonatomic, assign) CGFloat lastLogY;       // 上次打 MOVE 行时的 offY
@property (nonatomic, assign) NSTimeInterval lastLogT;
@property (nonatomic, assign) BOOL firstMoved;
@end
@implementation HPScrollState
@end

static char kHPScrollKVOContext;
static NSMapTable *gScrollMap = nil;   // 弱键 UIScrollView* -> 强值 HPScrollState*，单例永不释放
static id gScrollObserver = nil;       // HPScrollObserver 单例，永不释放

@interface HPScrollObserver : NSObject
@end
@implementation HPScrollObserver
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object
                        change:(NSDictionary *)change context:(void *)context {
    if (context != &kHPScrollKVOContext) return; // 本对象只以这一 context 注册过，其余一律不处理
    if (![object isKindOfClass:[UIScrollView class]]) return;
    UIScrollView *sv = (UIScrollView *)object;
    // 查状态、用状态、打日志全程持表锁：prune 的 removeObjectForKey 同样要这把锁，
    // 因此不存在「查到状态后、被摘除释放、再用悬空指针」的窗口。
    @synchronized (gScrollMap) {
        HPScrollState *st = [gScrollMap objectForKey:sv];
        if (!st) return; // 已摘除或弱键已失效：迟到的回调直接丢弃
        CGFloat y = sv.contentOffset.y;
        CGFloat dy = y - st.lastY;
        if (dy == 0) return;
        st.lastY = y;
        NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
        if (!st.firstMoved) {
            st.firstMoved = YES; st.lastLogT = now; st.lastLogY = y;
            HPScrollLog(@"SCROLL FIRST-MOVE ptr=%p class=%@ dy=%.1f offY=%.1f",
                        (void *)sv, NSStringFromClass([sv class]), dy, y);
        } else if (now - st.lastLogT >= 1.0) {
            HPScrollLog(@"SCROLL MOVE ptr=%p class=%@ dy=%.1f offY=%.1f",
                        (void *)sv, NSStringFromClass([sv class]), y - st.lastLogY, y);
            st.lastLogT = now; st.lastLogY = y;
        }
    }
}
@end

#pragma mark - 导出按钮（侦察版唯一新增 UI，同 HPSelfDraw 口径）

@interface HPScrollExportHandler : NSObject
@property (nonatomic, assign) UIButton *btn;
- (void)onExport:(UIButton *)sender;
@end

static HPScrollExportHandler *gScrollExportHandler = nil;

@implementation HPScrollExportHandler
- (void)onExport:(UIButton *)sender {
    NSString *full = nil;
    @synchronized (gScrollLog) { full = [gScrollLog copy]; }
    NSUInteger len = full.length;
    if (len) [UIPasteboard generalPasteboard].string = full;
    [full release];
    [sender setTitle:@"已复制" forState:UIControlStateNormal];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [sender setTitle:@"导出" forState:UIControlStateNormal];
    });
    HPScrollLog(@"export button tapped: log copied to pasteboard (%lu chars)", (unsigned long)len);
}
@end

// 普通 UIButton 直接挂 key window：不建覆盖窗口、不加全屏视图，按钮以外区域与它无关。
// key window 变了就摘旧挂新，同一 window 里绝不重复加。
static void HPScrollEnsureExportButton(void) {
    UIWindow *kw = HPScrollKeyWindow();
    if (!kw) return;
    if (!gScrollExportHandler) gScrollExportHandler = [[HPScrollExportHandler alloc] init]; // 单例，永不释放
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        NSMutableArray *found = [NSMutableArray array];
        for (UIView *v in w.subviews) if (v.tag == 0x48505243) [found addObject:v];
        for (UIView *v in found) if (w != kw || v != found.firstObject) [v removeFromSuperview];
    }
    UIButton *btn = (UIButton *)[kw viewWithTag:0x48505243];
    if (!btn) {
        btn = [UIButton buttonWithType:UIButtonTypeCustom];
        btn.tag = 0x48505243;
        btn.frame = CGRectMake(kw.bounds.size.width - 50, kw.bounds.size.height * 0.45, 44, 44);
        btn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin |
                               UIViewAutoresizingFlexibleTopMargin |
                               UIViewAutoresizingFlexibleBottomMargin;
        btn.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
        btn.layer.cornerRadius = 22;
        btn.titleLabel.font = [UIFont systemFontOfSize:11];
        [btn setTitle:@"导出" forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        [btn addTarget:gScrollExportHandler action:@selector(onExport:) forControlEvents:UIControlEventTouchUpInside];
        [kw addSubview:btn];
        HPScrollLog(@"export button attached to window %p", (void *)kw);
    }
    gScrollExportHandler.btn = btn;
    [kw bringSubviewToFront:btn];
}

#pragma mark - 发现 / 摘除

// 摘除：只摘已不在窗口的（切走的 tab、已销毁页面的残留）。removeObserver 包 @try 兜底。
static void HPScrollPrune(void) {
    if (!gScrollMap) return;
    NSArray *keys = nil;
    @synchronized (gScrollMap) { keys = [[gScrollMap keyEnumerator] allObjects]; }
    for (UIScrollView *sv in keys) {
        if (sv.window) continue;
        @try { [sv removeObserver:gScrollObserver forKeyPath:@"contentOffset" context:&kHPScrollKVOContext]; }
        @catch (NSException *e) { }
        @synchronized (gScrollMap) { [gScrollMap removeObjectForKey:sv]; }
        HPScrollLog(@"SCROLL PRUNE ptr=%p class=%@ (window=nil)", (void *)sv, NSStringFromClass([sv class]));
    }
}

static NSUInteger HPScrollObservedCount(void) {
    if (!gScrollMap) return 0;
    @synchronized (gScrollMap) { return [gScrollMap count]; }
}

// 一次发现：找 tab 容器 -> 选中 VC -> 先 prune 再遍历其视图树，新面孔登记 + KVO。
// 只在主线程跑（调用点全部是 dispatch_after 到主队列或主线程钩子）。
static void HPScrollDiscover(NSString *reason) {
    if (!gScrollMap) return;
    UITabBarController *tbc = HPScrollFindTabController();
    if (!tbc) { HPScrollLog(@"SCROLL DISCOVER reason=%@ tabController=nil", reason); return; }
    UIViewController *sel = HPScrollSelectedVC(tbc);
    if (!sel) { HPScrollLog(@"SCROLL DISCOVER reason=%@ selectedVC=nil", reason); return; }
    HPScrollPrune();
    NSMutableArray *found = [NSMutableArray array];
    if (sel.view) HPScrollCollect(sel.view, found);
    NSUInteger added = 0;
    for (UIScrollView *sv in found) {
        BOOL known = NO;
        @synchronized (gScrollMap) { known = [gScrollMap objectForKey:sv] != nil; }
        if (known) continue; // 同一实例绝不重复 addObserver
        HPScrollState *st = [[HPScrollState alloc] init];
        st.lastY = sv.contentOffset.y;
        st.lastLogY = st.lastY;
        @synchronized (gScrollMap) { [gScrollMap setObject:st forKey:sv]; }
        [st release];
        [sv addObserver:gScrollObserver forKeyPath:@"contentOffset"
                options:NSKeyValueObservingOptionOld | NSKeyValueObservingOptionNew
                context:&kHPScrollKVOContext];
        added++;
        HPScrollLog(@"SCROLL NEW ptr=%p class=%@ frame=%@ chain=%@ inWindow=%d",
                    (void *)sv, NSStringFromClass([sv class]), HPScrollFrameDesc(sv.frame),
                    HPScrollChainDesc(sv), sv.window ? 1 : 0);
    }
    HPScrollLog(@"SCROLL DISCOVER reason=%@ tab=%lu selVC=%@ found=%lu observed=%lu added=%lu",
                reason, (unsigned long)tbc.selectedIndex, NSStringFromClass([sel class]),
                (unsigned long)found.count, (unsigned long)HPScrollObservedCount(), (unsigned long)added);
    HPScrollEnsureExportButton();
}

#pragma mark - 触发点（切 tab 钩子 / 栏重建感知 / 启动）

// 切 tab：钩 UITabBarController setSelectedIndex:（v0.1 已验证此钩在本 App 里装得上、
// 真的会响，类型编码 v24@0:8Q16、argc=3）。装前照例打编码 + 验 argc，不符就跳过不装。
static IMP gOrigTabSetIndex = NULL;
static void HP_Tab_setSelectedIndex(UITabBarController *self, SEL _cmd, NSUInteger idx) {
    ((void (*)(id, SEL, NSUInteger))gOrigTabSetIndex)(self, _cmd, idx);
    HPScrollLog(@"SCROLL TAB index=%lu", (unsigned long)idx);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HPScrollDiscover(@"tab"); });
    // 新 tab 内容常懒加载，1.2s 再补一轮（prune 兜底，重复发现零副作用）
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HPScrollDiscover(@"tab-late"); });
}

static BOOL gScrollTabHookTried = NO;
static void HPScrollInstallTabHook(void) {
    if (gScrollTabHookTried) return;
    gScrollTabHookTried = YES;
    Method m = class_getInstanceMethod([UITabBarController class], @selector(setSelectedIndex:));
    if (!m) { HPScrollLog(@"SCROLL TABHOOK missing setSelectedIndex: on UITabBarController"); return; }
    const char *enc = method_getTypeEncoding(m);
    NSUInteger argc = method_getNumberOfArguments(m);
    HPScrollLog(@"SCROLL TABHOOK setSelectedIndex: enc=%s argc=%lu", enc ? enc : "?", (unsigned long)argc);
    if (argc != 3) { HPScrollLog(@"SCROLL TABHOOK argcount mismatch, skip"); return; }
    gOrigTabSetIndex = method_setImplementation(m, (IMP)HP_Tab_setSelectedIndex);
    if (!gOrigTabSetIndex) HPScrollLog(@"SCROLL TABHOOK swap failed");
}

// 栏重建感知：由 v109 已有的 Swift 栏 layoutSubviews 钩子在 orig 之后调用；
// 只有栏指针变了才动作（普通布局直接返回，开销一次指针比较）。
static void *gScrollLastBar = NULL;
static BOOL gScrollBarPending = NO;
static void HPScrollReconBarSeen(UIView *bar) {
    if (!bar || (void *)bar == gScrollLastBar) return;
    gScrollLastBar = bar;
    HPScrollLog(@"SCROLL BARSEEN bar=%p class=%@", (void *)bar, NSStringFromClass([bar class]));
    if (gScrollBarPending) return;
    gScrollBarPending = YES;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ gScrollBarPending = NO; HPScrollDiscover(@"bar"); });
}

// 空集重试：装后 5s 起、每 5s 一轮，直到观察集非空（上限 24 轮防无意义空转）
static int gScrollRetryCount = 0;
static void HPScrollRetryTick(void) {
    if (HPScrollObservedCount() > 0) return;
    gScrollRetryCount++;
    if (gScrollRetryCount > 24) {
        HPScrollLog(@"SCROLL DISCOVER give-up: observed set still empty after %d retries", gScrollRetryCount);
        return;
    }
    HPScrollDiscover(@"retry-empty");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HPScrollRetryTick(); });
}

static BOOL gScrollStarted = NO;
static void HPScrollReconStart(void) {
    if (gScrollStarted) return;
    gScrollStarted = YES;
    if (!gScrollLog) { gScrollLog = [[NSMutableString alloc] init]; gScrollStart = [[NSDate alloc] init]; }
    if (!gScrollMap) gScrollMap = [[NSMapTable alloc] initWithKeyOptions:NSPointerFunctionsWeakMemory
                                                           valueOptions:NSPointerFunctionsStrongMemory capacity:16];
    if (!gScrollObserver) gScrollObserver = [[HPScrollObserver alloc] init];
    HPScrollLog(@"HPGlassBar-v116 scroll-recon install start");
    HPScrollInstallTabHook();
    HPScrollDiscover(@"install");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HPScrollRetryTick(); });
}


#pragma mark - 玻璃盘（照 XHSNative plateOn 配方）

static UIColor *HPPlateFillColor(void) {
    return [UIColor colorWithDynamicProvider:^UIColor * _Nonnull(UITraitCollection * _Nonnull traits) {
        if (traits.userInterfaceStyle == UIUserInterfaceStyleDark)
            return [UIColor colorWithRed:0.13 green:0.13 blue:0.15 alpha:0.50];
        return [UIColor colorWithWhite:1.0 alpha:0.50];
    }];
}
// 透镜填充：无填充的玻璃盘在深色下只剩一块黑（采样的是身后胶囊的深色填充），浅色下又几乎看不见；
// 给透镜一层轻动态填充（浅 黑8% / 深 白18%），让它在两种模式下都读得出是高亮
static UIColor *HPLensFillColor(void) {
    return [UIColor colorWithDynamicProvider:^UIColor * _Nonnull(UITraitCollection * _Nonnull traits) {
        if (traits.userInterfaceStyle == UIUserInterfaceStyleDark)
            return [UIColor colorWithWhite:1.0 alpha:0.18];
        return [UIColor colorWithWhite:0.0 alpha:0.08];
    }];
}

// 玻璃盘构造（v11 按用户要求恢复 v9 的玻璃版、不用 v10 的毛玻璃）：UIGlassEffect Clear +
// 效果视图自身 layer 圆角裁剪。在 8.1.9 的兼容模式下玻璃不采样背景、渲染为随深浅色变色的
// 不透明片（v7/v9/v10 像素定案），用户知情后仍指定用这版。
// fillKind: 0 无填充 / 2 透镜填充。胶囊（kind 0）返回带投影的外壳视图（tag 1001），内嵌效果视图。
static UIView *HPMakePlate(int fillKind) {
    UIVisualEffect *fx = nil;
    fx = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial]; // 毛玻璃
    UIVisualEffectView *v = [[UIVisualEffectView alloc] initWithEffect:nil];
    UIViewPropertyAnimator *anim = [[UIViewPropertyAnimator alloc] initWithDuration:0 curve:UIViewAnimationCurveLinear animations:^{ v.effect = fx; }];
    anim.fractionComplete = 0.5;
    v.contentView.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return tc.userInterfaceStyle == UIUserInterfaceStyleDark ? [UIColor colorWithWhite:0.0 alpha:0.35] : [UIColor colorWithWhite:1.0 alpha:0.35];
    }];
    objc_setAssociatedObject(v, "hpBlurAnim", anim, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [anim release];
    v.userInteractionEnabled = NO;
    v.layer.masksToBounds = YES;
    if (fillKind == 2) {
        v.contentView.backgroundColor = HPLensFillColor();
        return v;
    }
    UIView *shell = [[UIView alloc] initWithFrame:CGRectZero];
    shell.backgroundColor = [UIColor clearColor];
    shell.userInteractionEnabled = NO;
    shell.tag = 1001;
    [shell addSubview:v];
    [v release];
    return shell;
}

static void HPSetPlateFrame(UIView *plate, CGRect f) {
    plate.frame = f;
    if (plate.tag == 1001) {
        UIView *fx = plate.subviews.firstObject;
        fx.frame = plate.bounds;
        fx.layer.cornerRadius = f.size.height / 2;
        // 夜间亮边（v12 用户定）：黑色阴影在黑底上显不出来，给胶囊加 0.5pt 淡白边定轮廓；
        // 白天不加（borderWidth 0），保持原样。trait 切换会触发重新布局、边随之刷新。
        BOOL dark = plate.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
        fx.layer.borderWidth = dark ? 0.5 : 0.0;
        fx.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.08].CGColor;
    } else {
        plate.layer.cornerRadius = f.size.height / 2;
    }
}

// 胶囊投影：挂在外壳层上（效果视图自身要 masksToBounds 裁剪，投影不能挂它身上）
static void HPApplyCapsuleShadow(UIView *plate) {
    CALayer *l = plate.layer;
    BOOL dark = plate.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    l.shadowColor = dark ? [UIColor colorWithWhite:0.45 alpha:1.0].CGColor : [UIColor blackColor].CGColor;
    l.shadowOpacity = dark ? 0.35 : 0.22;
    l.shadowRadius = 8;
    l.shadowOffset = CGSizeMake(0, 0);
    l.shadowPath = [UIBezierPath bezierPathWithRoundedRect:plate.bounds
                                              cornerRadius:plate.bounds.size.height / 2].CGPath;
}

#pragma mark - 自建按钮

// 透镜闪现（v11 用户定）：选中透镜不再常驻，只在按下按钮时在该槽位亮起（0.12s 淡入、
// 停留约 0.38s、0.3s 淡出后隐藏）。代数计数防连点时旧的淡出把新闪现掐掉；
// 布局函数见 kLensFlashActiveKey 为真时不碰透镜的 hidden/alpha。
static char kLensFlashGenKey;
static char kLensFlashActiveKey;
static void HPFlashLens(UIView *bar, CGRect lensFrame) {
    UIView *lens = objc_getAssociatedObject(bar, &kLensKey);
    if (!lens) return;
    NSNumber *g = objc_getAssociatedObject(bar, &kLensFlashGenKey);
    NSInteger gen = g ? g.integerValue + 1 : 1;
    objc_setAssociatedObject(bar, &kLensFlashGenKey, @(gen), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(bar, &kLensFlashActiveKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    HPSetPlateFrame(lens, lensFrame);
    lens.hidden = NO;
    [UIView animateWithDuration:0.12 delay:0
                        options:UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState
                     animations:^{ lens.alpha = 1.0; } completion:nil];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.38 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        NSNumber *cur = objc_getAssociatedObject(bar, &kLensFlashGenKey);
        if (!cur || cur.integerValue != gen) return; // 已被更新的点击接管
        [UIView animateWithDuration:0.3 delay:0 options:UIViewAnimationOptionCurveEaseIn
                         animations:^{ lens.alpha = 0.0; }
                         completion:^(BOOL finished) {
            NSNumber *cur2 = objc_getAssociatedObject(bar, &kLensFlashGenKey);
            if (cur2 && cur2.integerValue == gen) {
                lens.hidden = YES;
                objc_setAssociatedObject(bar, &kLensFlashActiveKey, @NO, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }];
    });
}

@interface HPGlassButton : UIControl
@property (nonatomic, retain) UIImageView *iconView;
@property (nonatomic, retain) UIImageView *borderView;
@property (nonatomic, retain) UILabel *textLabel;
@property (nonatomic, retain) UIView *badgeDot;
@property (nonatomic, assign) UIView *origButton;
@property (nonatomic, assign) UIView *bar;
@property (nonatomic, retain) UIImage *normalImage;
@property (nonatomic, retain) UIImage *selectedImage;
@property (nonatomic, retain) UIColor *normalColor;
@property (nonatomic, retain) UIColor *selectedColor;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, assign) BOOL hpSelected;
- (void)refreshAppearance;
@end

@implementation HPGlassButton
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _iconView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        [self addSubview:_iconView];
        _borderView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _borderView.contentMode = UIViewContentModeScaleAspectFit;
        [self addSubview:_borderView];
        _textLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _textLabel.textAlignment = NSTextAlignmentCenter;
        [self addSubview:_textLabel];
        _badgeDot = [[UIView alloc] initWithFrame:CGRectZero];
        _badgeDot.hidden = YES;
        _badgeDot.userInteractionEnabled = NO;
        [self addSubview:_badgeDot];
        [self addTarget:self action:@selector(hpTapped) forControlEvents:UIControlEventTouchUpInside];
        [self addTarget:self action:@selector(hpDown) forControlEvents:UIControlEventTouchDown];
        [self addTarget:self action:@selector(hpUp) forControlEvents:UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    }
    return self;
}
- (void)dealloc {
    [_iconView release];
    [_borderView release];
    [_textLabel release];
    [_badgeDot release];
    [_normalImage release];
    [_selectedImage release];
    [_normalColor release];
    [_selectedColor release];
    [_title release];
    [super dealloc];
}
- (void)refreshAppearance {
    UIImage *img = self.hpSelected ? (self.selectedImage ?: self.normalImage) : self.normalImage;
    self.iconView.image = img;
    self.textLabel.text = self.title;
    self.textLabel.textColor = self.hpSelected ? (self.selectedColor ?: self.normalColor) : self.normalColor;
}
- (void)hpDown {
    self.iconView.alpha = 0.55;
    if (self.bar) HPFlashLens(self.bar, CGRectInset(self.frame, 4, 5)); // 焦点只在点击时展示
}
- (void)hpUp { self.iconView.alpha = 1.0; }
- (void)hpTapped {
    self.iconView.alpha = 1.0;
    UIView *bar = self.bar;
    UIView *orig = self.origButton;
    if (bar && orig && [bar respondsToSelector:@selector(didClickedWithButton:)])
        ((void (*)(id, SEL, id))objc_msgSend)(bar, @selector(didClickedWithButton:), orig);
}
@end

// 从原按钮只取数据（标题/两态图标/两态颜色/字体），内部布局用自有固定规格，不再量原按钮的几何：
// 图标框 27pt 居中在上、文字在下成组居中；红点只借原按钮判「有没有」，位置自定于图标右上角。
// （v9 起与原按钮脱钩——v5–v8 的槽位/摆位都量自原按钮，长度与焦点问题反复，系此耦合。）
static void HPSyncGlassButton(HPGlassButton *gb, UIView *bar, UIView *orig) {
    gb.normalImage = HPGetObj(orig, @"normalImage");
    gb.selectedImage = HPGetObj(orig, @"hightlightImage");
    gb.normalColor = HPGetObj(orig, @"normalTitleColor");
    gb.selectedColor = HPGetObj(orig, @"highlightTitleColor");
    gb.title = HPGetObj(orig, @"title");

    CGFloat W = gb.bounds.size.width, H = gb.bounds.size.height;
    CGFloat iconS = 27.0;
    CGRect iconF = CGRectMake((W - iconS) / 2, 7.0, iconS, iconS);
    gb.iconView.frame = iconF;
    UIView *oIcon = HPGetObj(orig, @"tabImageView");
    if (!oIcon) oIcon = HPGetObj(orig, @"imageView");
    gb.iconView.hidden = oIcon ? oIcon.hidden : NO;
    UIView *oLabel = HPGetObj(orig, @"label");
    if (!oLabel) oLabel = HPGetObj(orig, @"titleLabel");
    gb.textLabel.frame = CGRectMake(0, CGRectGetMaxY(iconF) + 2.0, W, 15.0);
    if (oLabel) gb.textLabel.font = [(UILabel *)oLabel font];
    gb.textLabel.hidden = gb.title.length == 0;
    UIView *oBorder = HPGetObj(orig, @"tabImageBorderView");
    if (oBorder && [oBorder isDescendantOfView:bar]) {
        gb.borderView.frame = iconF;
        gb.borderView.image = [(UIImageView *)oBorder image];
        gb.borderView.hidden = oBorder.hidden || gb.borderView.image == nil;
    } else {
        gb.borderView.hidden = YES;
    }
    // 红点：原按钮上有小尺寸可见子视图（非图标/文字/边框）即视为有红点，自画 8pt 点于图标右上
    gb.badgeDot.hidden = YES;
    for (UIView *sub in orig.subviews) {
        if (sub == oIcon || sub == oLabel || sub == oBorder) continue;
        if (sub.hidden || sub.alpha < 0.01) continue;
        if (sub.frame.size.width > 20 || sub.frame.size.height > 20) continue;
        if (sub.frame.size.width < 2 || sub.frame.size.height < 2) continue;
        gb.badgeDot.frame = CGRectMake(CGRectGetMaxX(iconF) - 4.0, iconF.origin.y - 2.0, 8.0, 8.0);
        gb.badgeDot.backgroundColor = sub.backgroundColor ?: [UIColor redColor];
        gb.badgeDot.layer.cornerRadius = 4.0;
        gb.badgeDot.hidden = NO;
        break;
    }
    [gb refreshAppearance];
}

#pragma mark - 布局（Swift 真底栏：重构按钮层）

static void HPEnsurePlates(UIView *bar) {
    if (objc_getAssociatedObject(bar, &kCapsuleKey)) return;
    UIView *capsule = HPMakePlate(0); // 胶囊无填充：XHS fillForBar 默认仅 noteBottom 为 50、其余（含主页栏）为 0（v7 复查二进制定案）
    [bar insertSubview:capsule atIndex:0];
    objc_setAssociatedObject(bar, &kCapsuleKey, capsule, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIView *lens = HPMakePlate(2);
    [bar insertSubview:lens atIndex:1];
    objc_setAssociatedObject(bar, &kLensKey, lens, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void HPHideBarBackground(UIView *bar, NSArray *btns) {
    UIView *capsule = objc_getAssociatedObject(bar, &kCapsuleKey);
    UIView *lens = objc_getAssociatedObject(bar, &kLensKey);
    NSArray *mine = objc_getAssociatedObject(bar, &kRowKey);
    if ([bar respondsToSelector:@selector(backgroundView)]) {
        UIView *bg = ((id (*)(id, SEL))objc_msgSend)(bar, @selector(backgroundView));
        if (bg && !HPIsAncestorOfAny(bg, btns)) bg.hidden = YES;
    }
    CGRect bounds = bar.bounds;
    for (UIView *v in bar.subviews) {
        if (v == capsule || v == lens) continue;
        if ([mine containsObject:v]) continue;
        if (HPIsAncestorOfAny(v, btns)) continue;
        CGRect f = v.frame;
        BOOL fullBg = f.size.width >= bounds.size.width * 0.9 && f.size.height >= bounds.size.height * 0.9;
        BOOL topLine = f.size.height <= 1.0 && f.size.width >= bounds.size.width * 0.9;
        if (fullBg || topLine) v.hidden = YES;
    }
    bar.backgroundColor = [UIColor clearColor];
}

static void HPLayoutSwiftBar(UIView *bar, Class btnCls) {
    CGRect bounds = bar.bounds;
    if (bounds.size.width < 50 || bounds.size.height < 30) return;
    NSArray *btns = HPBarButtons(bar, btnCls);
    if (btns.count == 0) return;
    HPEnsurePlates(bar);
    HPHideBarBackground(bar, btns);

    // 按钮集合签名（指针序列）变了才重建自建行
    NSMutableString *sig = [NSMutableString string];
    for (UIView *b in btns) [sig appendFormat:@"%p;", (void *)b];
    NSString *oldSig = objc_getAssociatedObject(bar, &kRowSigKey);
    NSMutableArray *row = objc_getAssociatedObject(bar, &kRowKey);
    if (!row || ![sig isEqualToString:oldSig]) {
        if (row) for (HPGlassButton *gb in row) [gb removeFromSuperview];
        row = [NSMutableArray array];
        for (UIView *orig in btns) {
            HPGlassButton *gb = [[HPGlassButton alloc] initWithFrame:CGRectZero];
            gb.origButton = orig;
            gb.bar = bar;
            [bar addSubview:gb];
            [row addObject:gb];
            [gb release];
            objc_setAssociatedObject(orig, &kMyHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        objc_setAssociatedObject(bar, &kRowKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(bar, &kRowSigKey, [sig copy], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    // 槽位几何：固定规格（槽宽 86、高 58、端部留白 12），只借原按钮行定纵向位置；宽度只随按钮数变
    CGRect rowRect = CGRectNull;
    for (UIView *orig in btns) {
        CGRect f = HPRectInBar(bar, orig);
        rowRect = CGRectIsNull(rowRect) ? f : CGRectUnion(rowRect, f);
    }
    CGFloat slotW = 86.0;
    CGFloat capH = 58.0;
    CGFloat capW = slotW * (CGFloat)btns.count + 24;
    if (capW > bounds.size.width - 20) {
        capW = bounds.size.width - 20;
        slotW = (capW - 24) / (CGFloat)btns.count;
    }
    CGFloat capX = (bounds.size.width - capW) / 2;
    CGFloat capY = CGRectGetMidY(rowRect) - capH / 2;
    if (capY < 2) capY = 2;
    if (capY + capH > bounds.size.height - 4) capY = bounds.size.height - 4 - capH;
    CGRect capRect = CGRectMake(capX, capY, capW, capH);

    // 同步数据 + 隐藏原按钮
    for (NSUInteger i = 0; i < btns.count; i++) {
        UIView *orig = btns[i];
        HPGlassButton *gb = row[i];
        gb.frame = CGRectMake(capX + 12 + (CGFloat)i * slotW, capY, slotW, capH);
        HPSyncGlassButton(gb, bar, orig);
        orig.hidden = YES;
    }

    // 选中态：以 updateButton 钩子记录的原按钮为准
    UIView *selBtn = objc_getAssociatedObject(bar, &kSelBtnKey);
    NSUInteger sel = selBtn ? [btns indexOfObject:selBtn] : NSNotFound;
    if (sel == NSNotFound) sel = 0;
    for (NSUInteger i = 0; i < row.count; i++) {
        HPGlassButton *gb = row[i];
        BOOL s = (i == sel);
        if (gb.hpSelected != s) { gb.hpSelected = s; [gb refreshAppearance]; }
    }

    // 胶囊 + 透镜：透镜贴合整个槽位（横向内缩 4、纵向内缩 5），不再比按钮小一圈
    UIView *capsule = objc_getAssociatedObject(bar, &kCapsuleKey);
    UIView *lens = objc_getAssociatedObject(bar, &kLensKey);
    HPSetPlateFrame(capsule, capRect);
    HPApplyCapsuleShadow(capsule);
    CGFloat lensH = capH - 10;
    HPSetPlateFrame(lens, CGRectMake(capX + 12 + (CGFloat)sel * slotW + 4,
                                     capY + (capH - lensH) / 2, slotW - 8, lensH));
    // 透镜不常驻：布局只管把它放到选中槽位，显隐由点击闪现控制（闪现中则不干预）
    NSNumber *flashing = objc_getAssociatedObject(bar, &kLensFlashActiveKey);
    if (!flashing.boolValue) { lens.hidden = YES; lens.alpha = 0.0; }

    // 层级：胶囊 < 透镜 < 自建按钮
    [bar bringSubviewToFront:lens];
    for (HPGlassButton *gb in row) [bar bringSubviewToFront:gb];
}

#pragma mark - 布局（ObjC 旧栏：v4 覆盖式，仅兼容）

static void HPLayoutObjcBar(UIView *bar, Class btnCls) {
    CGRect bounds = bar.bounds;
    if (bounds.size.width < 50 || bounds.size.height < 30) return;
    NSArray *btns = HPBarButtons(bar, btnCls);
    if (btns.count == 0) return;
    HPEnsurePlates(bar);
    HPHideBarBackground(bar, btns);
    CGRect rowRect = CGRectNull;
    NSMutableArray *contents = [NSMutableArray array];
    for (UIView *b in btns) {
        CGRect f = HPRectInBar(bar, b);
        [contents addObject:[NSValue valueWithCGRect:HPButtonContentRect(bar, b)]];
        rowRect = CGRectIsNull(rowRect) ? f : CGRectUnion(rowRect, f);
    }
    UIView *capsule = objc_getAssociatedObject(bar, &kCapsuleKey);
    UIView *lens = objc_getAssociatedObject(bar, &kLensKey);
    CGFloat capH = 58.0;
    CGFloat capX = MAX(10.0, rowRect.origin.x - 12);
    CGFloat capR = MIN(bounds.size.width - 10, CGRectGetMaxX(rowRect) + 12);
    CGFloat capY = CGRectGetMidY(rowRect) - capH / 2;
    if (capY < 2) capY = 2;
    if (capY + capH > bounds.size.height - 4) capY = bounds.size.height - 4 - capH;
    CGRect capRect = CGRectMake(capX, capY, capR - capX, capH);
    HPSetPlateFrame(capsule, capRect);
    HPApplyCapsuleShadow(capsule);
    UIView *selBtn = objc_getAssociatedObject(bar, &kSelBtnKey);
    NSUInteger sel = selBtn ? [btns indexOfObject:selBtn] : NSNotFound;
    if (sel == NSNotFound) {
        sel = 0;
        if ([bar respondsToSelector:@selector(selectedIndex)]) {
            NSInteger si = ((NSInteger (*)(id, SEL))objc_msgSend)(bar, @selector(selectedIndex));
            if (si >= 0 && si < (NSInteger)btns.count) sel = (NSUInteger)si;
        }
    }
    CGRect cr = [contents[sel] CGRectValue];
    CGFloat lensW = MIN(MAX(cr.size.width + 30, 60.0), 110.0);
    CGFloat lensH = capH - 16;
    HPSetPlateFrame(lens, CGRectMake(CGRectGetMidX(cr) - lensW / 2,
                                     capRect.origin.y + (capH - lensH) / 2, lensW, lensH));
    lens.hidden = YES; // 旧栏无点击拦截点，透镜同样不常驻（与 Swift 栏口径一致）
    [bar bringSubviewToFront:lens];
    for (UIView *b in btns) {
        UIView *top = b;
        while (top.superview && top.superview != bar) top = top.superview;
        if (top.superview == bar) [bar bringSubviewToFront:top];
    }
}

#pragma mark - Hook

static IMP gOrigSwiftLayout, gOrigSwiftUpdateBtn;
static IMP gOrigObjcLayout, gOrigObjcSetSel, gOrigObjcSetupSel, gOrigObjcReload;
static Class gSwiftBarCls, gSwiftBtnCls, gObjcBarCls, gObjcBtnCls;

static void HP_SwiftBar_layoutSubviews(UIView *self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigSwiftLayout)(self, _cmd);
    HPScrollReconBarSeen(self); // v116 侦察接线：栏指针变了才触发一轮滚动源发现，其余直接返回
    HPLayoutSwiftBar(self, gSwiftBtnCls);
}
static void HP_SwiftBar_updateButton(UIView *self, SEL _cmd, UIView *btn, BOOL selected) {
    ((void (*)(id, SEL, id, BOOL))gOrigSwiftUpdateBtn)(self, _cmd, btn, selected);
    if (selected && btn) {
        objc_setAssociatedObject(self, &kSelBtnKey, btn, OBJC_ASSOCIATION_ASSIGN);
        [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
            HPLayoutSwiftBar(self, gSwiftBtnCls);
        } completion:nil];
    }
}
static void HP_ObjcBar_layoutSubviews(UIView *self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigObjcLayout)(self, _cmd);
    HPLayoutObjcBar(self, gObjcBtnCls);
}
static void HP_ObjcBar_setSelectedIndex(UIView *self, SEL _cmd, NSInteger idx) {
    ((void (*)(id, SEL, NSInteger))gOrigObjcSetSel)(self, _cmd, idx);
    [UIView animateWithDuration:0.25 delay:0 options:UIViewAnimationOptionCurveEaseInOut animations:^{
        HPLayoutObjcBar(self, gObjcBtnCls);
    } completion:nil];
}
static void HP_ObjcBar_setupSelectedIndex(UIView *self, SEL _cmd, NSInteger idx) {
    ((void (*)(id, SEL, NSInteger))gOrigObjcSetupSel)(self, _cmd, idx);
    HPLayoutObjcBar(self, gObjcBtnCls);
}
static void HP_ObjcBar_reload(UIView *self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigObjcReload)(self, _cmd);
    HPLayoutObjcBar(self, gObjcBtnCls);
}

static IMP HPSwap(Class cls, SEL sel, IMP newImp) {
    if (!cls) return NULL;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) { NSLog(@"[HPGlass] missing %@ on %@", NSStringFromSelector(sel), NSStringFromClass(cls)); return NULL; }
    return method_setImplementation(m, newImp);
}

static BOOL gInstalled = NO;
static void HPInstall(void) {
    if (gInstalled) return;
    gSwiftBarCls = HPFindClass(@"_TtC4HPUI10HPUITabBar", @"HPUITabBar", @[@"Button", @"Config"]);
    gSwiftBtnCls = HPFindClass(@"_TtC4HPUI16HPUITabBarButton", @"HPUITabBarButton", @[]);
    gObjcBarCls = NSClassFromString(@"HPTabBar");
    gObjcBtnCls = NSClassFromString(@"HPTabBarButton");
    BOOL any = NO;
    if (gSwiftBarCls) {
        gOrigSwiftLayout = HPSwap(gSwiftBarCls, @selector(layoutSubviews), (IMP)HP_SwiftBar_layoutSubviews);
        gOrigSwiftUpdateBtn = HPSwap(gSwiftBarCls, @selector(updateButtonWithButton:selected:), (IMP)HP_SwiftBar_updateButton);
        any = (gOrigSwiftLayout != NULL);
    }
    if (gObjcBarCls) {
        gOrigObjcLayout = HPSwap(gObjcBarCls, @selector(layoutSubviews), (IMP)HP_ObjcBar_layoutSubviews);
        gOrigObjcSetSel = HPSwap(gObjcBarCls, @selector(setSelectedIndex:), (IMP)HP_ObjcBar_setSelectedIndex);
        gOrigObjcSetupSel = HPSwap(gObjcBarCls, @selector(setupSelectedIndex:), (IMP)HP_ObjcBar_setupSelectedIndex);
        gOrigObjcReload = HPSwap(gObjcBarCls, @selector(reloadImageAndTitles), (IMP)HP_ObjcBar_reload);
    }
    gInstalled = any;
    NSLog(@"[HPGlass] v12.1 install: swiftBar=%@ swiftBtn=%@ objcBar=%@ installed=%d",
          gSwiftBarCls, gSwiftBtnCls, gObjcBarCls, gInstalled);
}

// ===== 场景桥接（v14 新增）：改戳包带 UIScene 清单启动时，App 仍按老式在 AppDelegate 里建 window，
// 没挂到场景上会黑屏（v44 实测）。本类在清单里被指名为场景委托，场景连接时把 AppDelegate 的
// window 挂到该场景并 makeKeyAndVisible。无清单的老包永远不会实例化本类，无副作用。MRC。
@interface HPSceneBridge : NSObject <UISceneDelegate>
@property (nonatomic, retain) UIWindow *window;
@property (nonatomic, retain) NSMutableSet *hpPendingURLs;
@property (nonatomic, retain) NSMutableSet *hpPendingActs;
@property (nonatomic, assign) BOOL hpFlushed;
@end

@implementation HPSceneBridge

- (void)hpFixSafeArea:(UIWindow *)w scene:(UIScene *)scene {
    // App 在场景存在前读到的安全区是 0、顶部按 0 排版被灵动岛压住（v45/v46 实测，
    // 全树重排无效——它读的是启动那一刻的值）。这里用场景的真实状态栏高度补差：
    // 自然安全区涨上来后补差自动收回，不会叠加。
    if (![scene isKindOfClass:[UIWindowScene class]]) return;
    UIViewController *root = w.rootViewController;
    if (!root) return;
    CGFloat targetTop = ((UIWindowScene *)scene).statusBarManager.statusBarFrame.size.height;
    if (targetTop <= 0) targetTop = 59;
    CGFloat targetBottom = (w.bounds.size.height >= 812) ? 34 : 0;
    UIEdgeInsets nat = w.safeAreaInsets;
    CGFloat needTop = targetTop - nat.top; if (needTop < 0) needTop = 0;
    CGFloat needBottom = targetBottom - nat.bottom; if (needBottom < 0) needBottom = 0;
    UIEdgeInsets add = root.additionalSafeAreaInsets;
    if (fabs(add.top - needTop) > 0.5 || fabs(add.bottom - needBottom) > 0.5) {
        add.top = needTop; add.bottom = needBottom;
        root.additionalSafeAreaInsets = add;
        NSLog(@"[HPGlass] safe area fix: natural top=%.0f bottom=%.0f -> add top=%.0f bottom=%.0f",
              nat.top, nat.bottom, needTop, needBottom);
    }
}

- (void)hpForwardURL:(NSURL *)url sourceApp:(NSString *)sourceApp {
    if (!url) return;
    id ad = [[UIApplication sharedApplication] delegate];
    SEL sel = @selector(application:openURL:options:);
    if (!ad || ![ad respondsToSelector:sel]) return;
    NSDictionary *opts = sourceApp ? @{UIApplicationOpenURLOptionsSourceApplicationKey: sourceApp} : @{};
    ((BOOL (*)(id, SEL, id, id, id))objc_msgSend)(ad, sel, [UIApplication sharedApplication], url, opts);
    NSLog(@"[HPGlass] bridge forwarded openURL: %@", url);
}

- (void)hpForwardActivity:(NSUserActivity *)act {
    if (!act) return;
    id ad = [[UIApplication sharedApplication] delegate];
    SEL sel = @selector(application:continueUserActivity:restorationHandler:);
    if (!ad || ![ad respondsToSelector:sel]) return;
    ((BOOL (*)(id, SEL, id, id, id))objc_msgSend)(ad, sel, [UIApplication sharedApplication], act,
        (id)^(NSArray *restorableObjects) { (void)restorableObjects; });
    NSLog(@"[HPGlass] bridge forwarded userActivity: %@", act.activityType);
}

// 场景清单一旦声明，系统就不再向 AppDelegate 投递链接/通用链接事件（深链静默失效），
// 而虎扑的分享回跳等正走 AppDelegate 的 openURL——桥接必须转发。冷启动事件先暂存，
// 首次 sceneDidBecomeActive 后统一补发（同一 URL 只发一次，防双发）。
- (void)hpFlushPending {
    if (self.hpFlushed) return;
    self.hpFlushed = YES;
    NSMutableSet *seen = [NSMutableSet set];
    for (UIOpenURLContext *c in [[self.hpPendingURLs copy] autorelease]) {
        NSString *k = c.URL.absoluteString ?: @"";
        if ([seen containsObject:k]) continue;
        [seen addObject:k];
        [self hpForwardURL:c.URL sourceApp:c.options.sourceApplication];
    }
    [self.hpPendingURLs removeAllObjects];
    for (NSUserActivity *a in [[self.hpPendingActs copy] autorelease]) [self hpForwardActivity:a];
    [self.hpPendingActs removeAllObjects];
}

- (void)scene:(UIScene *)scene openURLContexts:(NSSet<UIOpenURLContext *> *)URLContexts {
    if (!self.hpFlushed) {
        if (!self.hpPendingURLs) self.hpPendingURLs = [NSMutableSet set];
        [self.hpPendingURLs unionSet:URLContexts];
        return;
    }
    for (UIOpenURLContext *c in URLContexts) [self hpForwardURL:c.URL sourceApp:c.options.sourceApplication];
}

- (void)scene:(UIScene *)scene continueUserActivity:(NSUserActivity *)userActivity {
    if (!self.hpFlushed) {
        if (!self.hpPendingActs) self.hpPendingActs = [NSMutableSet set];
        [self.hpPendingActs addObject:userActivity];
        return;
    }
    [self hpForwardActivity:userActivity];
}

- (void)hpAttachWindowToScene:(UIScene *)scene {
    if (![scene isKindOfClass:[UIWindowScene class]]) return;
    if (self.window && self.window.windowScene == (UIWindowScene *)scene) return;
    id appDelegate = [[UIApplication sharedApplication] delegate];
    UIWindow *w = nil;
    if (appDelegate && [appDelegate respondsToSelector:@selector(window)]) {
        w = [appDelegate performSelector:@selector(window)];
    }
    if (!w) w = self.window;
    if (w) {
        w.windowScene = (UIWindowScene *)scene;
        self.window = w;
        [w makeKeyAndVisible];
        NSLog(@"[HPGlass] scene bridge attached window: %@", w);
    }
}

- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)connectionOptions {
    if (connectionOptions.URLContexts.count) {
        if (!self.hpPendingURLs) self.hpPendingURLs = [NSMutableSet set];
        [self.hpPendingURLs unionSet:connectionOptions.URLContexts];
    }
    if (connectionOptions.userActivities.count) {
        if (!self.hpPendingActs) self.hpPendingActs = [NSMutableSet set];
        [self.hpPendingActs unionSet:connectionOptions.userActivities];
    }
    [self hpAttachWindowToScene:scene];
    if (self.window) [self hpFixSafeArea:self.window scene:scene];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ [self hpAttachWindowToScene:scene]; });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ [self hpAttachWindowToScene:scene]; });
}

- (void)sceneDidBecomeActive:(UIScene *)scene {
    [self hpAttachWindowToScene:scene];
    if (self.window) [self hpFixSafeArea:self.window scene:scene];
    [self hpFlushPending];
}

- (void)dealloc {
    [_window release];
    [_hpPendingURLs release];
    [_hpPendingActs release];
    [super dealloc];
}

@end

@interface HPGlassLoader : NSObject
@end
@implementation HPGlassLoader
+ (void)load {
    HPInstall();
    dispatch_async(dispatch_get_main_queue(), ^{ HPInstall(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HPScrollReconStart(); }); // v116 侦察启动（安装后 1s 首轮发现）
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HPInstall(); });
}
@end

