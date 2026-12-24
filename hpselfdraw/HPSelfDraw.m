// HPSelfDraw-v0.3.m — 虎扑自绘底栏新线 · RECON 侦察实验版（不是产品版）
// 基线 = HPSelfDraw-v0.1 纯观察版（真机已验证），本版在其上只加两件实验仪器：
//   (1) DATA 数据生命周期记录器：追踪每个原按钮的 title/两态图/颜色从 nil 到位的时刻，
//       回答 v0.2「槽位全空」待验证问题 Q1（数据是不是挂载后才填进来）；
//   (2) MATERIAL 材质测试丸：右下角一颗 150x46 的玻璃丸（构造与 v0.2 胶囊逐行同款），
//       记录实际实例化的效果类，回答待验证问题 Q2（UIGlassEffect 在本包里到底渲不渲玻璃）。
// 除测试丸外，对 App 零视觉/行为改动：不藏原栏、不改背景、不建槽位/透镜（v0.2 接管代码全不含）。
// 目标：虎扑 8.1.9 改包。基于 HPGlassBar-v109（v12.1 + HPSceneBridge）改造：
//   - 保留 HPSceneBridge 原样（文件后半段，逐字摘自 v109，防场景清单包黑屏）；
//   - 删掉 v109 全部底栏视觉/行为改动：无胶囊、无透镜、不藏背景/按钮、
//     不建自建按钮、不改布局、不改点击——底栏长什么样、怎么响应，全是虎扑原样；
//   - 只观察：视图层级 dump、点击/选中调用链日志、按钮子树（找角标/红点源头）、
//     二级页底栏 hidden/frame 变化日志；
//   - 新增 UI 仅两件：窗口右缘 44x44 半透明「导出」按钮（点它复制全量日志到剪贴板）
//     与右下角材质测试丸（userInteractionEnabled=NO，不吃触摸、不盖底栏）。
// 纯运行时 swizzle（method_setImplementation，同 v109 的 HPSwap 风格），无 substrate 依赖。
// 本文件按 MRC 编写（同 v109）。所有钩子：方法不存在则记 "missing" 跳过；
// 参数个数与预期不符则记 "argcount mismatch" 跳过；每个钩子安装时先打类型编码备查；
// 同一方法只钩一次（gInstalled 总闸 + 每钩子独立 orig 判空）。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

#pragma mark - 日志核心

static NSMutableString *gLog = nil;          // 进程内单例，永不释放（MRC 下刻意）
static NSDate *gStart = nil;
static long gSeq = 0;
static BOOL gWritePending = NO;

static NSString *HSDocPath(void) {
    NSArray *dirs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *base = dirs.count ? dirs[0] : NSTemporaryDirectory();
    return [base stringByAppendingPathComponent:@"HPSelfDraw-observe.txt"];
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

// 所有观察输出走这里：带序号 + 相对启动秒数。禁止在钩子里做别的副作用。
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

#pragma mark - 工具（HPFindClass / HPGetObj 与 v109 同款）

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

static NSInteger HPGetInt(id obj, NSString *selName, NSInteger dflt) {
    SEL s = NSSelectorFromString(selName);
    if (!obj || ![obj respondsToSelector:s]) return dflt;
    return ((NSInteger (*)(id, SEL))objc_msgSend)(obj, s);
}

static NSString *HSDColorDesc(UIColor *c) {
    if (!c) return @"nil";
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if ([c getRed:&r green:&g blue:&b alpha:&a])
        return [NSString stringWithFormat:@"rgba(%.2f,%.2f,%.2f,%.2f)", r, g, b, a];
    return [c description];
}

static NSString *HSDFrameDesc(CGRect f) {
    return [NSString stringWithFormat:@"(%.1f,%.1f,%.1f,%.1f)", f.origin.x, f.origin.y, f.size.width, f.size.height];
}

#pragma mark - 类（安装时解析）

static Class gSwiftBarCls = nil;   // _TtC4HPUI10HPUITabBar
static Class gSwiftBtnCls = nil;   // _TtC4HPUI16HPUITabBarButton
static Class gContainerCls = nil;  // *HPContainerTabBarViewController*
static Class gObjcBarCls = nil;    // HPTabBar（旧 ObjC 栏，8.1.9 可能不存在）

#pragma mark - Dump：视图树

static void HSDCollectViews(UIView *root, Class cls, NSMutableArray *out) {
    if (!root) return;
    if (cls && [root isKindOfClass:cls]) [out addObject:root];
    for (UIView *v in root.subviews) HSDCollectViews(v, cls, out);
}

// 通用递归 dump：类名/frame（相对 root）/hidden/alpha/背景色；UILabel 带文字、UIImageView 带图尺寸；
// 类名含 Platter/Lens/Glass/Badge/TabBar/Button 的行加 >>> 标记（沿用根目录 HPGlassBar.m 诊断版做法）。
static void HSDDumpView(UIView *v, UIView *root, int depth, NSMutableString *out, int *lines) {
    if (*lines > 700 || depth > 14) return;
    (*lines)++;
    NSMutableString *ind = [NSMutableString string];
    for (int i = 0; i < depth; i++) [ind appendString:@"  "];
    NSString *cls = NSStringFromClass([v class]);
    NSString *mark = ([cls containsString:@"Platter"] || [cls containsString:@"Lens"] ||
                      [cls containsString:@"Glass"] || [cls containsString:@"Badge"] ||
                      [cls containsString:@"TabBar"] || [cls containsString:@"Button"]) ? @">>> " : @"";
    CGRect f = (v == root) ? v.frame : [v convertRect:v.bounds toView:root];
    NSMutableString *extra = [NSMutableString string];
    if ([v isKindOfClass:[UILabel class]]) {
        NSString *t = [(UILabel *)v text];
        [extra appendFormat:@" text=%@", t ? [NSString stringWithFormat:@"\"%@\"", t] : @"nil"];
    }
    if ([v isKindOfClass:[UIImageView class]]) {
        UIImage *im = [(UIImageView *)v image];
        [extra appendFormat:@" img=%@", im ? [NSString stringWithFormat:@"%.0fx%.0f", im.size.width, im.size.height] : @"nil"];
    }
    if ([v isKindOfClass:[UIControl class]])
        [extra appendFormat:@" ctrl(en=%d,sel=%d)", [(UIControl *)v isEnabled], [(UIControl *)v isSelected]];
    [out appendFormat:@"%@%@%@ f=%@ hidden=%d a=%.2f bg=%@%@\n", ind, mark, cls,
        HSDFrameDesc(f), v.hidden, v.alpha, HSDColorDesc(v.backgroundColor), extra];
    for (UIView *s in v.subviews) HSDDumpView(s, root, depth + 1, out, lines);
}

#pragma mark - Dump：按钮（点击入口 + 角标/红点源头）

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

static NSInteger HSDIndexOfButton(UIView *bar, UIView *btn) {
    if (!bar || !btn) return -1;
    NSArray *btns = HSDSortedButtons(bar);
    NSUInteger i = [btns indexOfObject:btn];
    return i == NSNotFound ? -1 : (NSInteger)i;
}

static void HSDDumpButton(UIView *bar, UIView *btn, NSInteger idx) {
    HSDLog(@"  BTN[%ld] %@ ptr=%p f=%@ hidden=%d a=%.2f", (long)idx,
           NSStringFromClass([btn class]), (void *)btn,
           HSDFrameDesc([bar convertRect:btn.bounds fromView:btn]), btn.hidden, btn.alpha);
    // v109 已知的取数口（标题/两态图/两态色/子视图属性）——只读
    HSDLog(@"    title=%@ normalImage=%@ hightlightImage=%@ normalColor=%@ highlightColor=%@",
           HPGetObj(btn, @"title"), HPGetObj(btn, @"normalImage"), HPGetObj(btn, @"hightlightImage"),
           HPGetObj(btn, @"normalTitleColor"), HPGetObj(btn, @"highlightTitleColor"));
    HSDLog(@"    label=%@ tabImageView=%@ tabImageBorderView=%@",
           HPGetObj(btn, @"label"), HPGetObj(btn, @"tabImageView"), HPGetObj(btn, @"tabImageBorderView"));
    // UIControl 的 target/action（若按钮根本不是 UIControl，这里会明说）
    if ([btn isKindOfClass:[UIControl class]]) {
        UIControl *c = (UIControl *)btn;
        for (id tgt in [c allTargets]) {
            NSArray *acts = [c actionsForTarget:tgt forControlEvent:UIControlEventTouchUpInside];
            NSArray *actsDown = [c actionsForTarget:tgt forControlEvent:UIControlEventTouchDown];
            HSDLog(@"    ctrl target=%@ actionsUpInside=%@ actionsDown=%@", tgt, acts, actsDown);
        }
        if ([c allTargets].count == 0) HSDLog(@"    ctrl: no targets (not target-action driven)");
    } else {
        HSDLog(@"    not a UIControl");
    }
    // 手势识别器：类名 + 尽量挖 target/action（私有结构，@try 包住，挖不到就记原始对象）
    for (UIGestureRecognizer *gr in btn.gestureRecognizers) {
        NSMutableString *gd = [NSMutableString stringWithFormat:@"    gesture %@ enabled=%d", NSStringFromClass([gr class]), gr.enabled];
        @try {
            id targets = [gr valueForKey:@"targets"];
            for (id t in targets) {
                @try {
                    id tgt = [t valueForKey:@"target"];
                    id act = [t valueForKey:@"action"];
                    [gd appendFormat:@" [target=%@ action=%@]", tgt, act];
                } @catch (NSException *e) { [gd appendFormat:@" [target introspect failed]"]; }
            }
            if (!targets) [gd appendString:@" [targets=nil]"];
        } @catch (NSException *e) { [gd appendString:@" [targets KVC failed]"]; }
        HSDLog(@"%@", gd);
    }
    if (btn.gestureRecognizers.count == 0) HSDLog(@"    gestures: none");
    // 子树全量（角标/红点就藏在这里：小尺寸、非 label/image/border 的可见子视图）
    NSMutableString *tree = [NSMutableString string];
    int lines = 0;
    HSDDumpView(btn, btn, 0, tree, &lines);
    HSDLog(@"    subtree (%d lines):\n%@", lines, tree);
}

#pragma mark - Dump：VC 树 / items / 全量

static void HSDDumpVC(UIViewController *vc, int depth, NSMutableString *out, int *lines) {
    if (!vc || *lines > 200 || depth > 10) return;
    (*lines)++;
    NSMutableString *ind = [NSMutableString string];
    for (int i = 0; i < depth; i++) [ind appendString:@"  "];
    NSString *mark = [vc isKindOfClass:[UITabBarController class]] ? @">>> " : @"";
    [out appendFormat:@"%@%@%@ hidesBottomBarWhenPushed=%d\n", ind, mark,
        NSStringFromClass([vc class]), vc.hidesBottomBarWhenPushed];
    if ([vc isKindOfClass:[UITabBarController class]]) {
        UITabBarController *tbc = (UITabBarController *)vc;
        [out appendFormat:@"%@  TBC selectedIndex=%ld viewControllers=%lu tabBar=%p delegate=%@\n", ind,
            (long)tbc.selectedIndex, (unsigned long)tbc.viewControllers.count,
            (void *)tbc.tabBar, NSStringFromClass([tbc.delegate class])];
    }
    if ([vc isKindOfClass:[UINavigationController class]]) {
        UINavigationController *nav = (UINavigationController *)vc;
        [out appendFormat:@"%@  NAV stack=%lu top=%@\n", ind,
            (unsigned long)nav.viewControllers.count, NSStringFromClass([nav.topViewController class])];
    }
    for (UIViewController *ch in vc.childViewControllers) HSDDumpVC(ch, depth + 1, out, lines);
    if (vc.presentedViewController) HSDDumpVC(vc.presentedViewController, depth + 1, out, lines);
}

static void HSDDumpItems(UITabBar *bar) {
    if (!bar) return;
    NSArray *items = nil;
    @try { items = bar.items; } @catch (NSException *e) { }
    HSDLog(@"  items count=%lu selectedItem=%p", (unsigned long)items.count, (void *)bar.selectedItem);
    NSUInteger i = 0;
    for (UITabBarItem *it in items) {
        HSDLog(@"    item[%lu] ptr=%p title=%@ image=%@ selectedImage=%@ badge=%@%@",
               (unsigned long)i, (void *)it, it.title ? [NSString stringWithFormat:@"\"%@\"", it.title] : @"nil",
               it.image ? [NSString stringWithFormat:@"%.0fx%.0f", it.image.size.width, it.image.size.height] : @"nil",
               it.selectedImage ? @"set" : @"nil", it.badgeValue ?: @"nil",
               it == bar.selectedItem ? @" <== selectedItem" : @"");
        i++;
    }
    HSDLog(@"  bar.delegate=%@ (%p)", NSStringFromClass([bar.delegate class]), (void *)bar.delegate);
    if ([bar respondsToSelector:@selector(backgroundView)]) {
        UIView *bg = HPGetObj(bar, @"backgroundView");
        HSDLog(@"  backgroundView=%@ ptr=%p hidden=%d", NSStringFromClass([bg class]), (void *)bg, bg ? bg.hidden : -1);
    }
}

static UIWindow *HSDKeyWindow(void) {
    UIWindow *kw = nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) if (w.isKeyWindow) { kw = w; break; }
    if (!kw) kw = [UIApplication sharedApplication].windows.lastObject;
    return kw;
}

// v0.3 实验仪器前置声明（实现在导出按钮一节之后、钩子一节之前）
static void HSDSampleData(UIView *bar, NSString *via);
static void HSDLayoutTestPill(void);
static void HSDEnsureTestPill(void);

static void HSDEnsureExportButton(void); // 前置声明，定义在导出按钮一节

static void HSDDumpAll(NSString *reason) {
    HSDLog(@"==== DUMP reason=%@ ====", reason);
    UIApplication *app = [UIApplication sharedApplication];
    HSDLog(@"windows=%lu keyWindow=%p", (unsigned long)app.windows.count, (void *)HSDKeyWindow());
    for (UIWindow *w in app.windows)
        HSDLog(@"  win %@ ptr=%p f=%@ hidden=%d level=%.1f rootVC=%@", NSStringFromClass([w class]),
               (void *)w, HSDFrameDesc(w.frame), w.hidden, w.windowLevel,
               NSStringFromClass([w.rootViewController class]));

    UIWindow *kw = HSDKeyWindow();
    if (!kw) { HSDLog(@"no key window yet"); return; }

    // VC 树
    NSMutableString *vcs = [NSMutableString string];
    int vl = 0;
    HSDDumpVC(kw.rootViewController, 0, vcs, &vl);
    HSDLog(@"VC tree:\n%@", vcs);

    // 找底栏：优先 Swift 真底栏类，其次一切 UITabBar
    NSMutableArray *bars = [NSMutableArray array];
    if (gSwiftBarCls) HSDCollectViews(kw, gSwiftBarCls, bars);
    if (bars.count == 0) HSDCollectViews(kw, [UITabBar class], bars);
    HSDLog(@"tabBars found=%lu", (unsigned long)bars.count);
    for (UIView *bar in bars) {
        HSDSampleData(bar, @"dump");
        HSDLog(@"BAR %@ ptr=%p f=%@ hidden=%d a=%.2f superview=%@", NSStringFromClass([bar class]),
               (void *)bar, HSDFrameDesc(bar.frame), bar.hidden, bar.alpha,
               NSStringFromClass([bar.superview class]));
        if ([bar isKindOfClass:[UITabBar class]]) HSDDumpItems((UITabBar *)bar);
        // 全树
        NSMutableString *tree = [NSMutableString string];
        int lines = 0;
        HSDDumpView(bar, bar, 0, tree, &lines);
        HSDLog(@"bar tree (%d lines):\n%@", lines, tree);
        // 有没有系统选择盘
        NSMutableArray *platters = [NSMutableArray array];
        HSDCollectViews(bar, NSClassFromString(@"_UITabBarItemPlatterView"), platters);
        HSDLog(@"_UITabBarItemPlatterView count=%lu", (unsigned long)platters.count);
        for (UIView *p in platters)
            HSDLog(@"  platter ptr=%p f=%@ hidden=%d", (void *)p,
                   HSDFrameDesc([bar convertRect:p.bounds fromView:p]), p.hidden);
        // 按钮逐个深挖
        NSArray *btns = HSDSortedButtons(bar);
        HSDLog(@"HPUITabBarButton count=%lu", (unsigned long)btns.count);
        for (NSUInteger i = 0; i < btns.count; i++) HSDDumpButton(bar, btns[i], (NSInteger)i);
    }
    HSDLog(@"==== DUMP END (%@) ====", reason);
    HSDEnsureExportButton();
    HSDLayoutTestPill();
    HSDWriteFileNow();
}

static void HSDScheduleDump(NSString *reason, double delay) {
    NSString *r = [reason copy];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HSDDumpAll(r); [r release]; });
}

#pragma mark - 导出按钮（唯一新增 UI）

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
//  每次 dump / 回前台都调用：key window 变了就摘旧挂新，同一 window 里绝不重复加。
static void HSDEnsureExportButton(void) {
    UIWindow *kw = HSDKeyWindow();
    if (!kw) return;
    if (!gExportHandler) gExportHandler = [[HPSDExportHandler alloc] init]; // 单例，永不释放
    // 清理其他 window 上的旧按钮 + 同 window 的重复按钮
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

#pragma mark - v0.3 实验仪器 1：DATA 数据生命周期记录器
// 目的（Q1）：v0.2 只在挂载瞬间读过一次按钮数据、之后再没重读，槽位全空。
// 本记录器在多个采样点读同一批取数口，只在「每个按钮的状态位发生变化」时打一行，
// 由此定案：数据是何时、经哪条路径（updateButton / 点击 / 自然轮询）从 nil 变到位的。
// 状态位：title（非空字符串）/ imgN（normalImage 非 nil）/ imgH（hightlightImage 非 nil）/
//         col（normalTitleColor 非 nil）。状态按栏指针分开存（重建换栏 = 新一组记录）。

static NSMutableDictionary *gDataState = nil; // @"%p"(栏) -> NSMutableArray<NSNumber*>(每 idx 的位掩码)，单例永不释放
static BOOL gDataAllReadyLogged = NO;

static UIView *HSDFindCurrentBar(void) {
    UIWindow *kw = HSDKeyWindow();
    if (!kw) return nil;
    NSMutableArray *bars = [NSMutableArray array];
    if (gSwiftBarCls) HSDCollectViews(kw, gSwiftBarCls, bars);
    if (bars.count == 0) HSDCollectViews(kw, [UITabBar class], bars);
    return bars.firstObject;
}

static void HSDSampleData(UIView *bar, NSString *via) {
    if (!bar) return;
    if (!gDataState) gDataState = [[NSMutableDictionary alloc] init]; // 单例，永不释放
    NSArray *btns = HSDSortedButtons(bar);
    if (btns.count == 0) return;
    NSString *key = [NSString stringWithFormat:@"%p", (void *)bar];
    NSMutableArray *last = [gDataState objectForKey:key];
    if (!last) { last = [NSMutableArray array]; [gDataState setObject:last forKey:key]; }
    BOOL allReady = YES;
    for (NSUInteger i = 0; i < btns.count; i++) {
        UIView *btn = btns[i];
        id titleObj = HPGetObj(btn, @"title");
        id imgN = HPGetObj(btn, @"normalImage");
        id imgH = HPGetObj(btn, @"hightlightImage");
        id colN = HPGetObj(btn, @"normalTitleColor");
        int t = ([titleObj isKindOfClass:[NSString class]] && [(NSString *)titleObj length] > 0) ? 1 : 0;
        int n = imgN ? 1 : 0;
        int h = imgH ? 1 : 0;
        int c = colN ? 1 : 0;
        int mask = (t << 3) | (n << 2) | (h << 1) | c;
        while (last.count <= i) [last addObject:@(-1)];
        int prev = [[last objectAtIndex:i] intValue];
        if (prev != mask) {
            HSDLog(@"DATA idx=%lu title=%d imgN=%d imgH=%d col=%d via=%@ bar=%p",
                   (unsigned long)i, t, n, h, c, via, (void *)bar);
            if (n && (prev < 0 || !(prev & 0x4))) { // imgN 本次刚到位：补记图尺寸
                UIImage *im = (UIImage *)imgN;
                HSDLog(@"DATA idx=%lu imgN size=%.0fx%.0f scale=%.1f px=%.0fx%.0f",
                       (unsigned long)i, im.size.width, im.size.height, im.scale,
                       im.size.width * im.scale, im.size.height * im.scale);
            }
            [last replaceObjectAtIndex:i withObject:@(mask)];
        }
        if (!(t && n)) allReady = NO;
    }
    if (allReady && !gDataAllReadyLogged) {
        gDataAllReadyLogged = YES;
        double el = gStart ? [[NSDate date] timeIntervalSinceDate:gStart] : 0;
        HSDLog(@"DATA ALL-READY after %.2fs (btns=%lu via=%@)", el, (unsigned long)btns.count, via);
    }
}

#pragma mark - v0.3 实验仪器 2：MATERIAL 材质测试丸
// 目的（Q2）：v0.2 胶囊在浅色+白信息流场景下看着是死白，结论不成立。
// 本丸构造与 v0.2 HSDMakeCapsule 逐行同款（UIGlassEffect Clear + interactive，回退
// UltraThinMaterial），浮在信息流内容上方（右下、底栏之上），供深/浅色下截屏比对。
// 创建时打一行 MATERIAL 记录实际效果类。userInteractionEnabled=NO，不吃任何触摸。

static const NSInteger kHSDPillTag = 0x48505451;

static void HSDEnsureTestPill(void) {
    UIWindow *kw = HSDKeyWindow();
    if (!kw) return;
    // 清理其他 window 上的丸 + 同 window 的重复丸（同导出按钮的口径）
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        NSMutableArray *found = [NSMutableArray array];
        for (UIView *v in w.subviews) if (v.tag == kHSDPillTag) [found addObject:v];
        for (UIView *v in found) if (w != kw || v != found.firstObject) [v removeFromSuperview];
    }
    if ([kw viewWithTag:kHSDPillTag]) return;
    // --- 效果构造：与 v0.2 胶囊逐行同款 ---
    UIVisualEffect *fx = nil;
    Class glassCls = NSClassFromString(@"UIGlassEffect");
    BOOL glassFound = (glassCls != nil);
    BOOL interactiveSet = NO;
    if (glassCls && [glassCls respondsToSelector:@selector(effectWithStyle:)]) {
        fx = ((id (*)(id, SEL, NSInteger))objc_msgSend)(glassCls, @selector(effectWithStyle:), 1); // Clear
        if (fx && [fx respondsToSelector:@selector(setInteractive:)]) {
            ((void (*)(id, SEL, BOOL))objc_msgSend)(fx, @selector(setInteractive:), YES);
            interactiveSet = YES;
        }
    }
    BOOL usedGlass = (fx != nil);
    if (!fx) fx = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial];
    HSDLog(@"MATERIAL effectClass=%@ glassClassFound=%d interactiveSet=%d",
           usedGlass ? @"UIGlassEffect" : @"UIBlurEffect-UltraThin", glassFound ? 1 : 0, interactiveSet ? 1 : 0);
    UIVisualEffectView *ev = [[UIVisualEffectView alloc] initWithEffect:fx];
    ev.userInteractionEnabled = NO;
    ev.layer.masksToBounds = YES;
    ev.layer.cornerRadius = 23; // 46 高的一半，同 v0.2 胶囊 h/2 口径
    ev.frame = CGRectMake(0, 0, 150, 46);
    UILabel *lab = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 150, 46)];
    lab.text = @"玻璃测试";
    lab.font = [UIFont systemFontOfSize:13];
    lab.textAlignment = NSTextAlignmentCenter;
    lab.textColor = [UIColor labelColor]; // 深浅自适应
    lab.userInteractionEnabled = NO;
    [ev.contentView addSubview:lab];
    [lab release];
    UIView *shell = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 150, 46)];
    shell.tag = kHSDPillTag;
    shell.backgroundColor = [UIColor clearColor];
    shell.userInteractionEnabled = NO;
    shell.layer.shadowColor = [UIColor blackColor].CGColor;
    shell.layer.shadowOpacity = 0.22;
    shell.layer.shadowRadius = 14;
    shell.layer.shadowOffset = CGSizeMake(0, 5);
    shell.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:shell.bounds cornerRadius:23].CGPath;
    [shell addSubview:ev];
    [ev release];
    [kw addSubview:shell];
    [shell release];
    HSDLog(@"MATERIAL test pill attached to window %p", (void *)kw);
}

// 丸的布局：右下角、底栏上方（右距 12，丸底 = 栏顶 - 10）；栏 hidden 时丸同步 hidden。
// 只改丸自己的 frame/hidden，绝不动任何 App 视图。
static void HSDLayoutTestPill(void) {
    UIWindow *kw = HSDKeyWindow();
    if (!kw) return;
    UIView *pill = [kw viewWithTag:kHSDPillTag];
    if (!pill) { HSDEnsureTestPill(); pill = [kw viewWithTag:kHSDPillTag]; if (!pill) return; }
    UIView *bar = HSDFindCurrentBar();
    if (!bar) return;
    CGRect barInWin = [bar convertRect:bar.bounds toView:kw];
    pill.frame = CGRectMake(kw.bounds.size.width - 12 - 150, barInWin.origin.y - 10 - 46, 150, 46);
    pill.hidden = bar.hidden;
    UIVisualEffectView *ev = (UIVisualEffectView *)pill.subviews.firstObject;
    BOOL dark = pill.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    ev.layer.borderWidth = dark ? 0.5 : 0.0; // 同 v0.2 HSDSetCapsuleFrame 口径
    ev.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.18].CGColor;
    [kw bringSubviewToFront:pill];
}

#pragma mark - v0.3 实验仪器 3：轮询器（安装后 60s 内 0.25s 一采，喂 DATA + 丸布局）

@interface HSDDataPoller : NSObject
@property (nonatomic, assign) NSInteger ticks;
- (void)tick:(NSTimer *)t;
@end

static HSDDataPoller *gDataPoller = nil; // 单例，永不释放

@implementation HSDDataPoller
- (void)tick:(NSTimer *)t {
    self.ticks++;
    UIView *bar = HSDFindCurrentBar();
    if (bar) HSDSampleData(bar, @"poll");
    HSDLayoutTestPill();
    double el = gStart ? [[NSDate date] timeIntervalSinceDate:gStart] : 0;
    if (el > 60.0) {
        [t invalidate];
        HSDLog(@"DATA poll stopped after %.1fs (%ld ticks)", el, (long)self.ticks);
    }
}
@end

static void HSDStartDataPoll(void) {
    static BOOL started = NO;
    if (started) return;
    started = YES;
    if (!gDataPoller) gDataPoller = [[HSDDataPoller alloc] init]; // 单例，永不释放
    [NSTimer scheduledTimerWithTimeInterval:0.25 target:gDataPoller
                                   selector:@selector(tick:) userInfo:nil repeats:YES];
    HSDLog(@"DATA poll started (0.25s, first 60s)");
}

#pragma mark - 钩子（全部 log-only：先记 ENTER、调原实现、再记 EXIT）

// 通用换 IMP：方法不存在记 missing；参数个数不符记 mismatch 跳过；打类型编码；返回原 IMP。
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

// 该方法是否为 cls 自己定义的（与父类 IMP 不同）。继承来的方法不钩，防误改父类全局实现。
static BOOL HSDIsOwnMethod(Class cls, SEL sel) {
    Class sup = class_getSuperclass(cls);
    if (!sup) return YES;
    Method mSub = class_getInstanceMethod(cls, sel);
    Method mSup = class_getInstanceMethod(sup, sel);
    if (!mSub) return NO;
    if (!mSup) return YES;
    return method_getImplementation(mSub) != method_getImplementation(mSup);
}

// --- Swift 真底栏：didClickedWithButton:（v109 定案的点击入口） ---
static IMP gOrigDidClicked = NULL;
static void HSD_DidClicked(id self, SEL _cmd, id btn) {
    NSInteger idx = HSDIndexOfButton((UIView *)self, (UIView *)btn);
    HSDLog(@"EVENT didClickedWithButton: ENTER bar=%p btn=%p btnClass=%@ index=%ld",
           (void *)self, (void *)btn, NSStringFromClass([btn class]), (long)idx);
    ((void (*)(id, SEL, id))gOrigDidClicked)(self, _cmd, btn);
    HSDSampleData((UIView *)self, @"didClicked");
    HSDLog(@"EVENT didClickedWithButton: EXIT");
    HSDScheduleDump(@"after didClickedWithButton", 0.8);
}

// --- Swift 真底栏：updateButtonWithButton:selected:（v109 定案的选中态刷新） ---
static IMP gOrigUpdateBtn = NULL;
static void HSD_UpdateBtn(id self, SEL _cmd, id btn, BOOL selected) {
    NSInteger idx = HSDIndexOfButton((UIView *)self, (UIView *)btn);
    HSDLog(@"EVENT updateButtonWithButton:selected: bar=%p btn=%p index=%ld selected=%d",
           (void *)self, (void *)btn, (long)idx, selected);
    ((void (*)(id, SEL, id, BOOL))gOrigUpdateBtn)(self, _cmd, btn, selected);
    HSDSampleData((UIView *)self, @"updateButton");
    if (selected) HSDScheduleDump(@"after updateButton selected", 0.8);
}

// --- Swift 真底栏：layoutSubviews（仅作 hidden/frame 变化探测，不改任何东西） ---
static IMP gOrigSwiftLayout = NULL;
static char kLastBarStateKey;
static void HSD_SwiftLayout(id self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigSwiftLayout)(self, _cmd);
    UIView *bar = (UIView *)self;
    NSString *state = [NSString stringWithFormat:@"hidden=%d f=%@", bar.hidden, HSDFrameDesc(bar.frame)];
    NSString *last = objc_getAssociatedObject(bar, &kLastBarStateKey);
    if (last && ![last isEqualToString:state]) {
        HSDLog(@"EVENT tabBar state changed: %@ -> %@", last, state);
        HSDScheduleDump(@"tabBar hidden/frame changed", 0.3);
    }
    if (![last isEqualToString:state])
        objc_setAssociatedObject(bar, &kLastBarStateKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    HSDLayoutTestPill(); // 栏 frame/hidden 变了，丸跟一次（只动丸自己）
}

// --- UITabBarController：setSelectedIndex:（容器切页的系统入口） ---
static IMP gOrigTBCSetSel = NULL;
static void HSD_TBCSetSel(id self, SEL _cmd, NSInteger idx) {
    HSDLog(@"EVENT UITabBarController setSelectedIndex: %ld self=%@ (container=%@)",
           (long)idx, NSStringFromClass([self class]),
           gContainerCls && [self isKindOfClass:gContainerCls] ? @"YES" : @"?");
    ((void (*)(id, SEL, NSInteger))gOrigTBCSetSel)(self, _cmd, idx);
    HSDScheduleDump(@"after TBC setSelectedIndex", 0.8);
}

// --- UITabBar：setSelectedItem:（系统 items 路的选中入口） ---
static IMP gOrigSetSelItem = NULL;
static void HSD_SetSelItem(id self, SEL _cmd, id item) {
    HSDLog(@"EVENT UITabBar setSelectedItem: item=%p title=%@ bar=%@",
           (void *)item, HPGetObj(item, @"title"), NSStringFromClass([self class]));
    ((void (*)(id, SEL, id))gOrigSetSelItem)(self, _cmd, item);
}

// --- UITabBar delegate：tabBar:didSelectItem:（delegate 类运行时才知道，单独延迟钩） ---
static IMP gOrigDelegateDidSelect = NULL;
static Class gDelegateHookedCls = nil;
static void HSD_DelegateDidSelect(id self, SEL _cmd, id tabBar, id item) {
    HSDLog(@"EVENT tabBar:didSelectItem: delegate=%@ bar=%p item=%p title=%@",
           NSStringFromClass([self class]), (void *)tabBar, (void *)item, HPGetObj(item, @"title"));
    ((void (*)(id, SEL, id, id))gOrigDelegateDidSelect)(self, _cmd, tabBar, item);
    HSDScheduleDump(@"after tabBar:didSelectItem", 0.8);
}
static void HSDTryHookDelegate(void) {
    UIWindow *kw = HSDKeyWindow();
    if (!kw) return;
    NSMutableArray *bars = [NSMutableArray array];
    HSDCollectViews(kw, [UITabBar class], bars);
    for (UITabBar *bar in bars) {
        id del = nil;
        @try { del = bar.delegate; } @catch (NSException *e) { }
        if (!del) continue;
        Class dc = [del class];
        if (gDelegateHookedCls == dc) continue;
        SEL sel = @selector(tabBar:didSelectItem:);
        if (!class_getInstanceMethod(dc, sel)) {
            HSDLog(@"delegate %@ does not implement tabBar:didSelectItem:", NSStringFromClass(dc));
            gDelegateHookedCls = dc; // 记下，别每次 dump 重复打
            continue;
        }
        IMP orig = HSDSwap(dc, sel, (IMP)HSD_DelegateDidSelect, 4, "delegate-didSelect");
        if (orig) { gOrigDelegateDidSelect = orig; gDelegateHookedCls = dc; }
    }
}

// --- ObjC 旧栏 HPTabBar：setSelectedIndex: / setupSelectedIndex:（v109 已用同签名钩过） ---
static IMP gOrigObjcSetSel = NULL;
static void HSD_ObjcSetSel(id self, SEL _cmd, NSInteger idx) {
    HSDLog(@"EVENT HPTabBar setSelectedIndex: %ld", (long)idx);
    ((void (*)(id, SEL, NSInteger))gOrigObjcSetSel)(self, _cmd, idx);
    HSDScheduleDump(@"after HPTabBar setSelectedIndex", 0.8);
}
static IMP gOrigObjcSetupSel = NULL;
static void HSD_ObjcSetupSel(id self, SEL _cmd, NSInteger idx) {
    HSDLog(@"EVENT HPTabBar setupSelectedIndex: %ld", (long)idx);
    ((void (*)(id, SEL, NSInteger))gOrigObjcSetupSel)(self, _cmd, idx);
}

// --- UIViewController：viewWillAppear:（看二级页是谁、hidesBottomBarWhenPushed 多少） ---
static IMP gOrigViewWillAppear = NULL;
static void HSD_ViewWillAppear(id self, SEL _cmd, BOOL animated) {
    ((void (*)(id, SEL, BOOL))gOrigViewWillAppear)(self, _cmd, animated);
    UIViewController *vc = (UIViewController *)self;
    // 只记非容器本体的页面出现，避免噪音淹没主线
    if ([vc isKindOfClass:[UITabBarController class]]) return;
    UITabBarController *tbc = vc.tabBarController;
    HSDLog(@"EVENT viewWillAppear: %@ hidesBottomBar=%d navStack=%lu tabBarHidden=%d tabBarFrame=%@",
           NSStringFromClass([vc class]), vc.hidesBottomBarWhenPushed,
           (unsigned long)vc.navigationController.viewControllers.count,
           tbc ? tbc.tabBar.hidden : -1,
           tbc ? HSDFrameDesc(tbc.tabBar.frame) : @"no-tbc");
}

#pragma mark - 安装

static BOOL gInstalled = NO;
static BOOL gDumpScheduled = NO;

static void HSDInstall(void) {
    if (gInstalled) return;
    if (!gLog) {
        gLog = [[NSMutableString alloc] init];
        gStart = [[NSDate alloc] init];
        HSDLog(@"HPSelfDraw-v0.3 recon-experiment install start (base=v0.1 observe; +DATA logger +MATERIAL pill; zero takeover)");
    }
    gSwiftBarCls = HPFindClass(@"_TtC4HPUI10HPUITabBar", @"HPUITabBar", @[@"Button", @"Config"]);
    gSwiftBtnCls = HPFindClass(@"_TtC4HPUI16HPUITabBarButton", @"HPUITabBarButton", @[]);
    gContainerCls = HPFindClass(@"HPContainerTabBarViewController", @"HPContainerTabBarViewController", @[]);
    gObjcBarCls = NSClassFromString(@"HPTabBar");
    HSDLog(@"classes: swiftBar=%@ swiftBtn=%@ container=%@ objcBar=%@",
           gSwiftBarCls, gSwiftBtnCls, gContainerCls, gObjcBarCls);

    BOOL any = NO;
    if (gSwiftBarCls) {
        if (!gOrigDidClicked)
            gOrigDidClicked = HSDSwap(gSwiftBarCls, @selector(didClickedWithButton:), (IMP)HSD_DidClicked, 3, "swift-didClicked");
        if (!gOrigUpdateBtn)
            gOrigUpdateBtn = HSDSwap(gSwiftBarCls, @selector(updateButtonWithButton:selected:), (IMP)HSD_UpdateBtn, 4, "swift-updateButton");
        if (!gOrigSwiftLayout)
            gOrigSwiftLayout = HSDSwap(gSwiftBarCls, @selector(layoutSubviews), (IMP)HSD_SwiftLayout, 2, "swift-layoutSubviews");
        any = (gOrigDidClicked != NULL || gOrigUpdateBtn != NULL);
    } else {
        HSDLog(@"swift bar class not found yet (will retry)");
    }
    // UITabBarController / UITabBar 系统入口：这两个类自己定义了目标方法（非 UIView 继承），可安全钩
    if (!gOrigTBCSetSel)
        gOrigTBCSetSel = HSDSwap([UITabBarController class], @selector(setSelectedIndex:), (IMP)HSD_TBCSetSel, 3, "tbc-setSelectedIndex");
    if (!gOrigSetSelItem) {
        if (HSDIsOwnMethod([UITabBar class], @selector(setSelectedItem:)))
            gOrigSetSelItem = HSDSwap([UITabBar class], @selector(setSelectedItem:), (IMP)HSD_SetSelItem, 3, "tabbar-setSelectedItem");
        else
            HSDLog(@"hook tabbar-setSelectedItem: not own method on UITabBar, SKIPPED");
    }
    // UITabBar 的 setHidden:/setFrame: 是 UIView 继承实现，钩之等于改 UIView 全局——不钩。
    // 底栏 hidden/frame 变化由上面的 layoutSubviews 变化探测 + dump 时点轮询覆盖。
    HSDLog(@"note: UITabBar setHidden:/setFrame: are inherited from UIView — NOT hooked (would patch UIView globally); using layoutSubviews change detection instead");
    if (gObjcBarCls) {
        if (!gOrigObjcSetSel)
            gOrigObjcSetSel = HSDSwap(gObjcBarCls, @selector(setSelectedIndex:), (IMP)HSD_ObjcSetSel, 3, "objc-setSelectedIndex");
        if (!gOrigObjcSetupSel)
            gOrigObjcSetupSel = HSDSwap(gObjcBarCls, @selector(setupSelectedIndex:), (IMP)HSD_ObjcSetupSel, 3, "objc-setupSelectedIndex");
    }
    if (!gOrigViewWillAppear)
        gOrigViewWillAppear = HSDSwap([UIViewController class], @selector(viewWillAppear:), (IMP)HSD_ViewWillAppear, 3, "vc-viewWillAppear");

    // 回前台时重挂导出按钮（key window 可能已换）
    static BOOL obsAdded = NO;
    if (!obsAdded) {
        obsAdded = YES;
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
            object:nil queue:[NSOperationQueue mainQueue]
            usingBlock:^(NSNotification *note) { (void)note; HSDEnsureExportButton(); HSDLayoutTestPill(); HSDTryHookDelegate(); }];
    }

    HSDStartDataPoll();
    gInstalled = any;
    HSDLog(@"install done: any=%d didClicked=%p updateBtn=%p tbcSetSel=%p setSelItem=%p vwa=%p",
           any, (void *)gOrigDidClicked, (void *)gOrigUpdateBtn, (void *)gOrigTBCSetSel,
           (void *)gOrigSetSelItem, (void *)gOrigViewWillAppear);

    if (!gDumpScheduled) {
        gDumpScheduled = YES;
        HSDScheduleDump(@"install+1s", 1.0);
        HSDScheduleDump(@"install+3s", 3.0);
        // delegate 要等底栏出现后再试钩
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ HSDTryHookDelegate(); });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(4.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ HSDTryHookDelegate(); HSDEnsureExportButton(); });
    }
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

@interface HPSDLoader : NSObject
@end
@implementation HPSDLoader
+ (void)load {
    HSDInstall();
    dispatch_async(dispatch_get_main_queue(), ^{ HSDInstall(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HSDInstall(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HSDInstall(); HSDTryHookDelegate(); HSDEnsureExportButton(); });
}
@end
