// HPSelfDraw-v0.4.m — 虎扑自绘底栏新线 · MVP 版
// 目标：虎扑 8.1.9 改包。基线 = v0.2 接管逻辑（overlay/藏原栏/点击转交/隐藏镜像/
// 栏重建重挂/角标兜底均经 v0.2 真机日志验证），只改三处（v0.3 侦察定案驱动）：
//   1. 数据修复（核心）：虎扑按钮数据（title/两态图/两色）是栏建好之后经
//      updateButtonWithButton:selected: 轮次才到位的（v0.3 DATA 日志定案：
//      +0.49s ALL-READY via=updateButton）。v0.2 只在 setup 瞬间读一次、读空即
//      永久空槽。本版在 updateButton 钩子里逐轮重读该按钮数据、变了才刷新槽位；
//      setup/重建后 5s 内再加 0.2s 轮询兜底，直到数据到位。
//   2. 材质：全线禁用系统液态玻璃效果类——v0.3 截图实证它在本包（主程序 iOS 17.5
//      SDK）里渲染成不透明填充、零采样。胶囊改纯 UIBlurEffect
//      UltraThinMaterial + 高光描边 + 投影；透镜 ThinMaterial + 稀释动态填充。
//   3. 透镜静态化（MVP 口径）：透镜只随选中弹簧落位，不做拖动跟随/拉伸/
//      覆盖度变色放大；槽位渲染二值（选中=高亮图+高亮色，未选=普通态）。
//      逐帧覆盖度引擎下一阶段再启用（v0.2 实现保留在 git 历史）。
// 其余沿 v0.2：原栏渲染全关（backgroundColor 清空 + 子视图 hidden，不写
// bar.hidden）、点击以原按钮调 [bar didClickedWithButton: orig] 走原生链、
// 角标镜像兜底、HPSceneBridge 逐字原样、轻量日志 + 导出按钮。
// 纯运行时 swizzle，无 substrate 依赖。本文件按 MRC 编写：静态/全局对象一律 retain。

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>

#pragma mark - 轻量日志（只记关键事件，不再做全量 dump）

static NSMutableString *gLog = nil;          // 进程内单例，永不释放（MRC 下刻意）
static NSDate *gStart = nil;
static long gSeq = 0;
static BOOL gWritePending = NO;

static NSString *HSDocPath(void) {
    NSArray *dirs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *base = dirs.count ? dirs[0] : NSTemporaryDirectory();
    return [base stringByAppendingPathComponent:@"HPSelfDraw-v0.4-log.txt"];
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

static void HSDLog(NSString *fmt, ...) {
    if (!gLog) return;
    va_list ap; va_start(ap, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    @synchronized (gLog) {
        double t = gStart ? [[NSDate date] timeIntervalSinceDate:gStart] : 0;
        [gLog appendFormat:@"[#%ld +%.2fs] %@\n", ++gSeq, t, msg];
    }
    NSLog(@"[HPSD4] %@", msg);
    [msg release];
    HSDScheduleWrite();
}

#pragma mark - 工具（HPFindClass / HPGetObj 与 v109/v0.1 同款）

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

#pragma mark - 类与全局状态

static Class gSwiftBarCls = nil;   // _TtC4HPUI10HPUITabBar
static Class gSwiftBtnCls = nil;   // _TtC4HPUI16HPUITabBarButton

static UIView *gBar = nil;         // 当前原栏（assign：由层级持有，我们不持有）
static UIView *gOverlay = nil;     // 自绘层根视图（retain 全局持有，另被 superview 持有）
static NSMutableArray *gSlots = nil;   // HSDSlotView 数组（retain）
static NSMutableArray *gSlotData = nil; // HSDSlotData 数组（retain）：原按钮 assign + 数据 retain
static NSInteger gSelectedIndex = 0;
static NSString *gBtnSig = nil;    // 原按钮指针序列签名（retain），变了即数据重读

// 透镜动画状态（overlay 坐标系，x 为透镜中心）
static CGFloat gLensX = 0, gLensV = 0, gLensTargetX = 0;
static BOOL gAnimating = NO;
// MVP 无拖动：gDragging/gDragVelX 已随拖动跟随一并移除（下一阶段覆盖度引擎再引入）

// 数据到位重试截止（安装起算秒）：setup/重建后数据未全到位时置为 now+5，
// 同步定时器在此之前每 0.2s 轮询重读（主路是 updateButton 钩子重读，这里兜底）。
static double gDataRetryUntil = 0;

static BOOL gInSetup = NO; // setup 进行中标志：防 layoutSubviews 钩子重入 + 槽位重读在 setup 内跳过

#pragma mark - 槽位数据

@interface HSDSlotData : NSObject
@property (nonatomic, assign) UIView *origButton;
@property (nonatomic, retain) UIImage *normalImage;
@property (nonatomic, retain) UIImage *highlightImage;
@property (nonatomic, retain) UIColor *normalColor;
@property (nonatomic, retain) UIColor *highlightColor;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, retain) UIFont *font;
// 颜色分量缓存（按当前 trait 解析后填，lerp 用）
@property (nonatomic, assign) CGFloat nR, nG, nB, nA, hR, hG, hB, hA;
@property (nonatomic, assign) BOOL colorsOK;
@end
@implementation HSDSlotData
- (void)dealloc {
    [_normalImage release]; [_highlightImage release];
    [_normalColor release]; [_highlightColor release];
    [_title release]; [_font release];
    [super dealloc];
}
@end

#pragma mark - 槽位视图（纯显示，不吃触摸）

@interface HSDSlotView : UIView
@property (nonatomic, retain) UIView *content;       // 缩放组（图标+标签）
@property (nonatomic, retain) UIImageView *iconN;    // 普通态图
@property (nonatomic, retain) UIImageView *iconH;    // 高亮态图（叠在上面，alpha=t）
@property (nonatomic, retain) UILabel *label;
@property (nonatomic, retain) UIView *badgeDot;
@property (nonatomic, assign) NSInteger index;
@end
@implementation HSDSlotView
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.userInteractionEnabled = NO;
        _content = [[UIView alloc] initWithFrame:self.bounds];
        _content.userInteractionEnabled = NO;
        [self addSubview:_content];
        _iconN = [[UIImageView alloc] initWithFrame:CGRectZero];
        _iconN.contentMode = UIViewContentModeScaleAspectFit;
        [_content addSubview:_iconN];
        _iconH = [[UIImageView alloc] initWithFrame:CGRectZero];
        _iconH.contentMode = UIViewContentModeScaleAspectFit;
        _iconH.alpha = 0;
        [_content addSubview:_iconH];
        _label = [[UILabel alloc] initWithFrame:CGRectZero];
        _label.textAlignment = NSTextAlignmentCenter;
        [_content addSubview:_label];
        _badgeDot = [[UIView alloc] initWithFrame:CGRectZero];
        _badgeDot.backgroundColor = [UIColor redColor];
        _badgeDot.hidden = YES;
        _badgeDot.userInteractionEnabled = NO;
        [self addSubview:_badgeDot];
    }
    return self;
}
- (void)dealloc {
    [_content release]; [_iconN release]; [_iconH release];
    [_label release]; [_badgeDot release];
    [super dealloc];
}
@end

#pragma mark - 前置声明

static void HSDSetupBar(UIView *bar);
static void HSDApplyCoverage(void);
static void HSDStartSpringToIndex(NSInteger idx);
static void HSDRouteTap(NSInteger idx);
static void HSDRefreshColors(void);
static void HSDScanBadges(void);
static void HSDHideOriginalContent(UIView *bar);
static UIWindow *HSDKeyWindow(void);
static void HSDEnsureExportButton(void);
static void HSDSampleData(UIView *bar, NSString *via);
static void HSDRefreshButtonData(UIView *btn);
static BOOL HSDBarDataReady(UIView *bar);

#pragma mark - 自绘层根视图（只吃点按；胶囊外穿透；MVP 无拖动）

@interface HSDOverlayView : UIView
@property (nonatomic, assign) CGPoint touchStart;
@property (nonatomic, assign) NSInteger startIndex; // 按下时命中的槽位，-1 = 没命中
@end
@implementation HSDOverlayView
// 胶囊外区域不拦触摸（overlay 与原栏同 frame，栏外/胶囊外都要穿透给 App）
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *capsule = [self viewWithTag:2001];
    if (!capsule || !CGRectContainsPoint(capsule.frame, point)) return nil;
    return self;
}
- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    if (previousTraitCollection &&
        previousTraitCollection.userInterfaceStyle != self.traitCollection.userInterfaceStyle) {
        HSDRefreshColors();
        HSDApplyCoverage();
    }
}
- (NSInteger)slotIndexAtPoint:(CGPoint)p {
    for (HSDSlotView *s in gSlots)
        if (CGRectContainsPoint(s.frame, p)) return s.index;
    return -1;
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UITouch *t = touches.anyObject;
    self.touchStart = [t locationInView:self];
    self.startIndex = [self slotIndexAtPoint:self.touchStart];
}
// 不覆写 touchesMoved：MVP 无拖动跟随，手指划过不产生任何效果（下一阶段再加）。
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UITouch *t = touches.anyObject;
    CGPoint p = [t locationInView:self];
    NSInteger endIndex = [self slotIndexAtPoint:p];
    // 安全口径：按下与抬起在同一槽位才算一次点击；拖动划到别的槽位松手不触发。
    if (endIndex >= 0 && endIndex == self.startIndex) {
        HSDStartSpringToIndex(endIndex);
        HSDRouteTap(endIndex);
    }
    self.startIndex = -1;
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    self.startIndex = -1; // 不路由、不动透镜（透镜从未被拖动，无需回位）
}
@end

#pragma mark - 材质（纯 UIBlurEffect 系；系统液态玻璃类已证伪、禁用）

// 胶囊：UIBlurEffect SystemUltraThinMaterial（随 trait 自适应），不叠任何实色填充——
// v0.2 的死白一半来自系统液态玻璃类在本包退化成不透明填充（v0.3 截图定案），
// 另一半来自配方里的实色层；本版胶囊只留模糊本身 + 高光描边 + 外壳投影。
static UIView *HSDMakeCapsule(void) {
    UIVisualEffectView *v = [[UIVisualEffectView alloc] initWithEffect:
        [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial]];
    v.userInteractionEnabled = NO;
    v.layer.masksToBounds = YES;
    UIView *shell = [[UIView alloc] initWithFrame:CGRectZero];
    shell.backgroundColor = [UIColor clearColor];
    shell.userInteractionEnabled = NO;
    shell.tag = 2001;
    [shell addSubview:v];
    [v release];
    return shell;
}

static void HSDSetCapsuleFrame(UIView *shell, CGRect f) {
    shell.frame = f;
    UIView *fx = shell.subviews.firstObject;
    fx.frame = shell.bounds;
    fx.layer.cornerRadius = f.size.height / 2;
    BOOL dark = shell.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    fx.layer.borderWidth = 0.5; // 高光描边：深 白22% / 浅 黑10%，两态都留
    fx.layer.borderColor = dark ? [UIColor colorWithWhite:1.0 alpha:0.22].CGColor
                                : [UIColor colorWithWhite:0.0 alpha:0.10].CGColor;
    CALayer *l = shell.layer;
    l.shadowColor = [UIColor blackColor].CGColor;
    l.shadowOpacity = 0.20;
    l.shadowRadius = 14;
    l.shadowOffset = CGSizeMake(0, 5);
    l.shadowPath = [UIBezierPath bezierPathWithRoundedRect:shell.bounds
                                              cornerRadius:shell.bounds.size.height / 2].CGPath;
}

// 透镜：ThinMaterial 模糊 + 稀释填充（浅 黑5% / 深 白14%，比 v0.2 再压薄）+ 描边高光（沿 v0.2）。
static UIVisualEffectView *HSDMakeLens(void) {
    UIVisualEffectView *v = [[UIVisualEffectView alloc] initWithEffect:
        [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial]];
    v.userInteractionEnabled = NO;
    v.layer.masksToBounds = YES;
    v.contentView.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return tc.userInterfaceStyle == UIUserInterfaceStyleDark
            ? [UIColor colorWithWhite:1.0 alpha:0.14]
            : [UIColor colorWithWhite:0.0 alpha:0.05];
    }];
    v.layer.borderWidth = 0.5;
    v.layer.borderColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return tc.userInterfaceStyle == UIUserInterfaceStyleDark
            ? [UIColor colorWithWhite:1.0 alpha:0.25]
            : [UIColor colorWithWhite:1.0 alpha:0.55];
    }].CGColor;
    return v;
}

#pragma mark - 几何（全部从原栏实际 frame 算，不写死机型数值）

// 胶囊几何：横向内缩 12、高 58（v109 定版规格）、纵向对齐原按钮行中心并夹进栏内。
static CGRect HSDCapsuleRect(UIView *bar, NSArray *btns) {
    CGRect b = bar.bounds;
    CGFloat rowMidY = 24.5; // 兜底：按钮行 49 高时的中心
    if (btns.count) {
        CGRect u = CGRectNull;
        for (UIView *btn in btns) {
            CGRect f = [bar convertRect:btn.bounds fromView:btn];
            u = CGRectIsNull(u) ? f : CGRectUnion(u, f);
        }
        if (!CGRectIsNull(u)) rowMidY = CGRectGetMidY(u);
    }
    CGFloat capH = 58.0;
    CGFloat capY = rowMidY - capH / 2;
    if (capY < 2) capY = 2;
    if (capY + capH > b.size.height - 4) capY = b.size.height - 4 - capH;
    return CGRectMake(12, capY, b.size.width - 24, capH);
}

static CGFloat HSDSlotWidth(void) {
    UIView *capsule = [gOverlay viewWithTag:2001];
    if (!capsule || gSlots.count == 0) return 0;
    return (capsule.bounds.size.width - 12) / (CGFloat)gSlots.count; // 胶囊内左右各 6 内边距
}

static CGFloat HSDSlotCenterX(NSInteger idx) {
    UIView *capsule = [gOverlay viewWithTag:2001];
    if (!capsule) return 0;
    return capsule.frame.origin.x + 6 + HSDSlotWidth() * ((CGFloat)idx + 0.5);
}

static CGRect HSDLensRestFrame(NSInteger idx) {
    UIView *capsule = [gOverlay viewWithTag:2001];
    CGFloat slotW = HSDSlotWidth();
    CGFloat h = capsule ? capsule.bounds.size.height - 12 : 46;
    CGFloat cx = HSDSlotCenterX(idx);
    return CGRectMake(cx - (slotW - 10) / 2, capsule ? capsule.frame.origin.y + 6 : 6, slotW - 10, h);
}

#pragma mark - 渲染（MVP 二值口径；逐帧覆盖度引擎下一阶段再启用）

static CGFloat HSDClampLensX(CGFloat x) {
    if (gSlots.count == 0) return x;
    CGFloat lo = HSDSlotCenterX(0), hi = HSDSlotCenterX((NSInteger)gSlots.count - 1);
    if (x < lo) x = lo;
    if (x > hi) x = hi;
    return x;
}

// 函数名沿用 v0.2（弹簧 tick 与各刷新点都调它），但 MVP 语义是二值渲染：
//   - 透镜：以 gLensX 为中心静态落位（弹簧负责把 gLensX 送到位），宽度恒为 rest 宽、无拉伸；
//   - 槽位：选中槽 iconH 全显 + 标签用高亮色；未选槽 iconH 全隐 + 标签用普通色；缩放恒 1.0。
// v0.2 的逐帧覆盖度（按距离 lerp 颜色分量 + 1+0.18t 缩放 + 速度拉伸）整段保留在
// git 历史（appicon-build 上 v0.2 的提交），下一阶段按同一函数签名换回。
static void HSDApplyCoverage(void) {
    if (!gOverlay || gSlots.count == 0) return;
    gLensX = HSDClampLensX(gLensX);
    UIView *capsule = [gOverlay viewWithTag:2001];
    UIVisualEffectView *lens = (UIVisualEffectView *)[gOverlay viewWithTag:2002];
    if (capsule && lens) {
        CGRect rest = HSDLensRestFrame(0);
        lens.frame = CGRectMake(gLensX - rest.size.width / 2, rest.origin.y,
                                rest.size.width, rest.size.height);
        lens.layer.cornerRadius = rest.size.height / 2;
    }
    for (NSUInteger i = 0; i < gSlots.count; i++) {
        HSDSlotView *s = gSlots[i];
        HSDSlotData *d = (i < gSlotData.count) ? gSlotData[i] : nil;
        BOOL sel = ((NSInteger)i == gSelectedIndex);
        s.iconH.alpha = sel ? 1.0 : 0.0;
        s.iconN.alpha = 1.0;
        if (d) {
            UIColor *c = sel ? d.highlightColor : d.normalColor;
            if (c) s.label.textColor = c; // 数据未到位（色为 nil）时不动，保持现状等重读刷新
        }
        s.content.transform = CGAffineTransformIdentity;
    }
}

#pragma mark - 弹簧动画（CADisplayLink 驱动，覆盖度在 tick 里逐帧刷）

@interface HSDAnimDriver : NSObject
@property (nonatomic, retain) CADisplayLink *link;
@property (nonatomic, assign) NSTimeInterval lastT;
- (void)tick:(CADisplayLink *)link;
- (void)ensureRunning;
- (void)stop;
@end

static HSDAnimDriver *gDriver = nil; // 单例，永不释放

@implementation HSDAnimDriver
- (void)ensureRunning {
    if (self.link) return;
    self.lastT = 0;
    self.link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
    [self.link addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}
- (void)stop {
    [self.link invalidate];
    self.link = nil;
    gAnimating = NO;
}
- (void)tick:(CADisplayLink *)link {
    NSTimeInterval now = link.timestamp;
    NSTimeInterval dt = self.lastT > 0 ? now - self.lastT : 0.016;
    self.lastT = now;
    if (dt > 0.05) dt = 0.05;
    if (dt <= 0) dt = 0.016;
    // 欠阻尼弹簧：k=170, c=24（略带回弹的液体感）
    CGFloat k = 170.0, c = 24.0;
    CGFloat a = k * (gLensTargetX - gLensX) - c * gLensV;
    gLensV += a * (CGFloat)dt;
    gLensX += gLensV * (CGFloat)dt;
    HSDApplyCoverage();
    if (fabs(gLensTargetX - gLensX) < 0.3 && fabs(gLensV) < 5.0) {
        gLensX = gLensTargetX;
        gLensV = 0;
        HSDApplyCoverage();
        [self stop];
    }
}
- (void)dealloc { [_link release]; [super dealloc]; }
@end

static void HSDStartSpringToIndex(NSInteger idx) {
    if (gSlots.count == 0) return;
    if (idx < 0) idx = 0;
    if (idx >= (NSInteger)gSlots.count) idx = (NSInteger)gSlots.count - 1;
    gLensTargetX = HSDSlotCenterX(idx);
    gAnimating = YES;
    if (!gDriver) gDriver = [[HSDAnimDriver alloc] init]; // 永不释放
    [gDriver ensureRunning];
}

#pragma mark - 点击路由（唯一入口：以原按钮调原栏 didClickedWithButton:）

static void HSDRouteTap(NSInteger idx) {
    if (!gBar || idx < 0 || idx >= (NSInteger)gSlotData.count) return;
    UIView *orig = ((HSDSlotData *)gSlotData[idx]).origButton;
    if (!orig) return;
    SEL sel = @selector(didClickedWithButton:);
    if ([gBar respondsToSelector:sel])
        ((void (*)(id, SEL, id))objc_msgSend)(gBar, sel, orig);
    else
        HSDLog(@"ANOMALY route: bar %p does not respond to didClickedWithButton:", (void *)gBar);
}

#pragma mark - 原栏处理（藏渲染、留对象）

static void HSDHideOriginalContent(UIView *bar) {
    if (!bar) return;
    bar.backgroundColor = [UIColor clearColor];
    for (UIView *v in bar.subviews) v.hidden = YES;
}

// 原按钮签名（指针序列）——深浅重建换按钮、栏内重排都靠它发现
static NSString *HSDButtonsSignature(NSArray *btns) {
    NSMutableString *sig = [NSMutableString string];
    for (UIView *b in btns) [sig appendFormat:@"%p;", (void *)b];
    return sig;
}

static void HSDCollectViews(UIView *root, Class cls, NSMutableArray *out) {
    if (!root) return;
    if (cls && [root isKindOfClass:cls]) [out addObject:root];
    for (UIView *v in root.subviews) HSDCollectViews(v, cls, out);
}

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

// 当前 trait 下解析颜色分量（lerp 用；解析不了就退回交叉淡入由 colorsOK=NO 标记，标签色走二值）
static void HSDResolveColors(HSDSlotData *d, UITraitCollection *traits) {
    d.colorsOK = NO;
    if (!d.normalColor || !d.highlightColor) return;
    UIColor *nc = [d.normalColor resolvedColorWithTraitCollection:traits];
    UIColor *hc = [d.highlightColor resolvedColorWithTraitCollection:traits];
    CGFloat nr, ng, nb, na, hr, hg, hb, ha;
    if ([nc getRed:&nr green:&ng blue:&nb alpha:&na] && [hc getRed:&hr green:&hg blue:&hb alpha:&ha]) {
        d.nR = nr; d.nG = ng; d.nB = nb; d.nA = na;
        d.hR = hr; d.hG = hg; d.hB = hb; d.hA = ha;
        d.colorsOK = YES;
    }
}

static void HSDRefreshColors(void) {
    if (!gOverlay) return;
    for (HSDSlotData *d in gSlotData) HSDResolveColors(d, gOverlay.traitCollection);
}

// 从原按钮读数据（v0.1/v109 定案的取数口）
static void HSDLoadSlotData(NSArray *btns) {
    [gSlotData release];
    gSlotData = [[NSMutableArray alloc] init];
    for (UIView *btn in btns) {
        HSDSlotData *d = [[HSDSlotData alloc] init];
        d.origButton = btn;
        d.normalImage = HPGetObj(btn, @"normalImage");
        d.highlightImage = HPGetObj(btn, @"hightlightImage");
        d.normalColor = HPGetObj(btn, @"normalTitleColor");
        d.highlightColor = HPGetObj(btn, @"highlightTitleColor");
        d.title = HPGetObj(btn, @"title");
        UIView *oLabel = HPGetObj(btn, @"label");
        if (!oLabel) oLabel = HPGetObj(btn, @"titleLabel");
        if ([oLabel isKindOfClass:[UILabel class]]) d.font = [(UILabel *)oLabel font];
        [gSlotData addObject:d];
        [d release];
    }
}

#pragma mark - DATA 记录器（沿 v0.3：状态位变化才打行 + ALL-READY）
// 状态位：title（非空字符串）/ imgN（normalImage 非 nil）/ imgH（hightlightImage 非 nil）/
//         col（normalTitleColor 非 nil）。状态按栏指针分开存（重建换栏 = 新一组记录）。
// 采样点：updateButton 钩子（via=updateButton）/ setup（via=setup）/ 到位重试轮询（via=poll）。

static NSMutableDictionary *gDataState = nil; // @"%p"(栏) -> NSMutableArray<NSNumber*>(位掩码)，单例永不释放
static BOOL gDataAllReadyLogged = NO;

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

// 数据是否全到位（与 v0.3 的 allReady 同判据：每按钮 title 非空 + normalImage 非 nil）
static BOOL HSDBarDataReady(UIView *bar) {
    NSArray *btns = HSDSortedButtons(bar);
    if (btns.count == 0) return NO;
    for (UIView *btn in btns) {
        id t = HPGetObj(btn, @"title");
        id n = HPGetObj(btn, @"normalImage");
        if (!([t isKindOfClass:[NSString class]] && [(NSString *)t length] > 0) || !n) return NO;
    }
    return YES;
}

#pragma mark - 槽位内容重读（v0.4 数据修复主路）

// 把某个原按钮的最新数据重读进它的槽位：任一字段（两态图指针 / 标题 / 两色 / 字体）
// 与槽位现存不一致才动手，换完打一行 SLOTREFRESH。overlay/槽位还没建好、setup 进行中、
// 按钮不在当前栏数据里——全部静默跳过（nil-safe），调用方无需预判状态。
static void HSDRefreshButtonData(UIView *btn) {
    if (!btn || gInSetup) return;
    if (!gBar || !gOverlay || !gSlots || !gSlotData) return;
    NSInteger idx = -1;
    for (NSUInteger i = 0; i < gSlotData.count; i++)
        if (((HSDSlotData *)gSlotData[i]).origButton == btn) { idx = (NSInteger)i; break; }
    if (idx < 0 || idx >= (NSInteger)gSlots.count) return;
    HSDSlotData *d = gSlotData[idx];
    HSDSlotView *s = gSlots[idx];

    UIImage *nImg = HPGetObj(btn, @"normalImage");
    UIImage *hImg = HPGetObj(btn, @"hightlightImage");
    UIColor *nCol = HPGetObj(btn, @"normalTitleColor");
    UIColor *hCol = HPGetObj(btn, @"highlightTitleColor");
    NSString *title = HPGetObj(btn, @"title");
    UIView *oLabel = HPGetObj(btn, @"label");
    if (!oLabel) oLabel = HPGetObj(btn, @"titleLabel");
    UIFont *font = [oLabel isKindOfClass:[UILabel class]] ? [(UILabel *)oLabel font] : nil;

    BOOL changed = NO;
    if (nImg != d.normalImage) changed = YES;
    if (hImg != d.highlightImage) changed = YES;
    if ((title == nil) != (d.title == nil) ||
        (title && d.title && ![title isEqualToString:d.title])) changed = YES;
    if (nCol != d.normalColor && !(nCol && d.normalColor && [nCol isEqual:d.normalColor])) changed = YES;
    if (hCol != d.highlightColor && !(hCol && d.highlightColor && [hCol isEqual:d.highlightColor])) changed = YES;
    if (font && font != d.font) changed = YES;
    if (!changed) return;

    // 属性 setter 负责 retain 新值 / release 旧值（title 为 copy），不额外持有。
    d.normalImage = nImg;
    d.highlightImage = hImg;
    d.normalColor = nCol;
    d.highlightColor = hCol;
    d.title = title;
    if (font) d.font = font;
    HSDResolveColors(d, gOverlay.traitCollection); // 分量缓存同步（下一阶段覆盖度用）

    s.iconN.image = d.normalImage;
    s.iconH.image = d.highlightImage ?: d.normalImage;
    s.label.text = d.title;
    s.label.hidden = (d.title.length == 0);
    if (d.font) s.label.font = d.font;
    HSDApplyCoverage(); // 按当前选中态重算二值渲染（含新标签色）
    HSDLog(@"SLOTREFRESH idx=%ld title=%@", (long)idx, d.title ?: @"");
}

// 容器当前选中（沿响应链找 UITabBarController；找不到回退到已知的 gSelectedIndex）
static NSInteger HSDQuerySelectedIndex(UIView *bar) {
    UIResponder *r = bar;
    while (r) {
        if ([r isKindOfClass:[UITabBarController class]])
            return ((UITabBarController *)r).selectedIndex;
        r = [r nextResponder];
    }
    return gSelectedIndex;
}

#pragma mark - 角标兜底扫描

static NSMutableDictionary *gBadgeSeen = nil; // "idx|class|frame" -> 已记录标记（retain，全局）

static void HSDScanBadges(void) {
    if (!gBar || gSlotData.count == 0 || gSlots.count == 0) return;
    if (!gBadgeSeen) gBadgeSeen = [[NSMutableDictionary alloc] init]; // 永不释放
    for (NSUInteger i = 0; i < gSlotData.count && i < gSlots.count; i++) {
        UIView *orig = ((HSDSlotData *)gSlotData[i]).origButton;
        HSDSlotView *slot = gSlots[i];
        if (!orig) { slot.badgeDot.hidden = YES; continue; }
        UIView *oIcon = HPGetObj(orig, @"tabImageView");
        UIView *oLabel = HPGetObj(orig, @"label");
        UIView *oBorder = HPGetObj(orig, @"tabImageBorderView");
        UIView *found = nil;
        for (UIView *sub in orig.subviews) {
            if (sub == oIcon || sub == oLabel || sub == oBorder) continue;
            if (sub.hidden || sub.alpha < 0.01) continue;
            if (sub.frame.size.width < 2 || sub.frame.size.height < 2) continue;
            found = sub; break;
        }
        if (!found) { slot.badgeDot.hidden = YES; continue; }
        // 相对位置镜像：原按钮内中心比例 → 自绘槽内同比例位置；点径夹在 6..14
        CGFloat relX = orig.bounds.size.width > 0 ? CGRectGetMidX(found.frame) / orig.bounds.size.width : 1;
        CGFloat relY = orig.bounds.size.height > 0 ? CGRectGetMidY(found.frame) / orig.bounds.size.height : 0;
        CGFloat dia = MAX(6.0, MIN(14.0, MAX(found.frame.size.width, found.frame.size.height)));
        slot.badgeDot.frame = CGRectMake(relX * slot.bounds.size.width - dia / 2,
                                         relY * slot.bounds.size.height - dia / 2, dia, dia);
        slot.badgeDot.layer.cornerRadius = dia / 2;
        slot.badgeDot.backgroundColor = found.backgroundColor ?: [UIColor redColor];
        slot.badgeDot.hidden = NO;
        NSString *key = [NSString stringWithFormat:@"%lu|%@|%@", (unsigned long)i,
                         NSStringFromClass([found class]), HSDFrameDesc(found.frame)];
        if (!gBadgeSeen[key]) {
            gBadgeSeen[key] = @YES;
            HSDLog(@"BADGE mirror: idx=%lu class=%@ frame=%@ -> dot %@", (unsigned long)i,
                   NSStringFromClass([found class]), HSDFrameDesc(found.frame),
                   HSDFrameDesc(slot.badgeDot.frame));
        }
    }
}

#pragma mark - Setup（新栏出现/重建时整套重挂）

static void HSDTeardownOverlay(void) {
    if (gDriver) [gDriver stop];
    gAnimating = NO;
    [gOverlay removeFromSuperview];
    [gOverlay release]; gOverlay = nil;
    [gSlots release]; gSlots = nil;
    [gSlotData release]; gSlotData = nil;
    [gBtnSig release]; gBtnSig = nil;
}

static void HSDSetupBar(UIView *bar) {
    if (!bar || gInSetup) return;
    if (!bar.superview) return; // 还没上屏，等下一轮
    gInSetup = YES;
    BOOL isRebuild = (gBar != nil && gBar != bar);
    HSDTeardownOverlay();
    gBar = bar;

    NSArray *btns = HSDSortedButtons(bar);
    if (btns.count == 0) {
        HSDLog(@"SETUP bar=%p: no buttons found yet, will retry", (void *)bar);
        gBar = nil; // 不认这根栏，定时器下一轮重试
        gInSetup = NO;
        return;
    }
    HSDLoadSlotData(btns);
    gBtnSig = [HSDButtonsSignature(btns) retain];
    HSDSampleData(bar, @"setup");
    // 数据可能还没到位（栏先建好、数据后经 updateButton 轮到达，v0.3 定案）：
    // 没全到位就开 5s 重试窗，由同步定时器轮询重读直到 ALL-READY（主路仍是钩子重读）。
    BOOL dataReady = YES;
    for (HSDSlotData *d in gSlotData)
        if (!d.normalImage || d.title.length == 0) { dataReady = NO; break; }
    gDataRetryUntil = dataReady ? 0
        : ((gStart ? [[NSDate date] timeIntervalSinceDate:gStart] : 0) + 5.0);

    // 自绘层：与原栏同 frame，挂在原栏 superview 里、压在原栏之上
    HSDOverlayView *ov = [[HSDOverlayView alloc] initWithFrame:bar.frame];
    ov.backgroundColor = [UIColor clearColor];
    ov.clipsToBounds = NO;
    [bar.superview insertSubview:ov aboveSubview:bar];
    gOverlay = [ov retain];
    [ov release];

    UIView *capsule = HSDMakeCapsule();
    CGRect capRect = HSDCapsuleRect(bar, btns);
    [ov addSubview:capsule];
    HSDSetCapsuleFrame(capsule, capRect);
    [capsule release];

    UIVisualEffectView *lens = HSDMakeLens();
    lens.tag = 2002;
    [ov addSubview:lens];
    [lens release];

    // 槽位：胶囊内左右各 6 内边距，等分
    gSlots = [[NSMutableArray alloc] init];
    CGFloat slotW = HSDSlotWidth();
    CGFloat capH = capRect.size.height;
    for (NSUInteger i = 0; i < btns.count; i++) {
        HSDSlotData *d = gSlotData[i];
        HSDSlotView *s = [[HSDSlotView alloc] initWithFrame:
            CGRectMake(capRect.origin.x + 6 + slotW * (CGFloat)i, capRect.origin.y, slotW, capH)];
        s.index = (NSInteger)i;
        s.content.frame = s.bounds;
        // 内容规格（状态选择）：图标 24x24 居中、y=7；标签 y=33、高 14——按原按钮
        // 49 高内 图标 y≈2.7/h24、标签 y≈32.3/h14.3 的比例放大到 58 高槽位。
        s.iconN.frame = CGRectMake((slotW - 24) / 2, 7, 24, 24);
        s.iconH.frame = s.iconN.frame;
        s.iconN.image = d.normalImage;
        s.iconH.image = d.highlightImage ?: d.normalImage;
        s.label.frame = CGRectMake(0, 33, slotW, 14);
        s.label.text = d.title;
        s.label.font = d.font ?: [UIFont systemFontOfSize:10.5];
        s.label.hidden = (d.title.length == 0);
        [ov addSubview:s];
        [gSlots addObject:s];
        [s release];
    }

    HSDHideOriginalContent(bar);
    HSDRefreshColors();

    NSInteger sel = HSDQuerySelectedIndex(bar);
    if (sel < 0 || sel >= (NSInteger)gSlots.count) sel = 0;
    gSelectedIndex = sel;
    gLensX = HSDSlotCenterX(sel);
    gLensV = 0;
    gLensTargetX = gLensX;
    HSDApplyCoverage();
    ov.hidden = bar.hidden; // 与系统隐藏信号对齐
    HSDLog(@"SETUP %@bar=%p btns=%lu sel=%ld cap=%@",
           isRebuild ? @"REBUILD " : @"", (void *)bar,
           (unsigned long)btns.count, (long)sel, HSDFrameDesc(capRect));
    HSDScanBadges();
    gInSetup = NO;
}

// 栏没换、按钮集合换了（栏内重排/换按钮）：只重读数据重建槽位
static void HSDRefreshIfButtonsChanged(void) {
    if (!gBar || gInSetup) return;
    NSArray *btns = HSDSortedButtons(gBar);
    if (btns.count == 0) return;
    NSString *sig = HSDButtonsSignature(btns);
    if (gBtnSig && [sig isEqualToString:gBtnSig]) return;
    HSDLog(@"SETUP buttons changed on same bar %p, re-setup", (void *)gBar);
    UIView *bar = gBar;
    gBar = nil; // 让 HSDSetupBar 不算作 REBUILD 误报……仍走整套重挂最稳
    HSDSetupBar(bar);
}

#pragma mark - 同步定时器（0.2s：发现新栏 / 同步 hidden 与 frame / 角标与按钮签名 1s 一查）

@interface HSDSyncTimer : NSObject
@property (nonatomic, retain) NSTimer *timer;
@property (nonatomic, assign) NSInteger tickCount;
- (void)tick:(NSTimer *)t;
@end

static HSDSyncTimer *gSync = nil; // 单例，永不释放

static UIWindow *HSDKeyWindow(void) {
    UIWindow *kw = nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) if (w.isKeyWindow) { kw = w; break; }
    if (!kw) kw = [UIApplication sharedApplication].windows.lastObject;
    return kw;
}

static UIView *HSDFindCurrentBar(void) {
    if (!gSwiftBarCls) return nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        NSMutableArray *bars = [NSMutableArray array];
        HSDCollectViews(w, gSwiftBarCls, bars);
        for (UIView *b in bars) if (b.superview) return b;
    }
    return nil;
}

@implementation HSDSyncTimer
- (void)tick:(NSTimer *)t {
    (void)t;
    self.tickCount++;
    UIView *cur = HSDFindCurrentBar();
    if (cur && cur != gBar) { HSDSetupBar(cur); return; }
    if (!gBar || !gOverlay) return;
    // frame / hidden 同步（系统只翻 hidden；frame 恒定但仍逐轮对齐，零成本兜底）
    if (!CGRectEqualToRect(gOverlay.frame, gBar.frame)) gOverlay.frame = gBar.frame;
    if (gOverlay.hidden != gBar.hidden) gOverlay.hidden = gBar.hidden;
    // 数据到位重试（setup/重建后 5s 窗内、每 tick 一轮）：采样 + 逐按钮重读，
    // 全到位或超时即关窗。updateButton 钩子重读是主路，这里只兜「钩子没覆盖到」的漏。
    if (gDataRetryUntil > 0) {
        double now = gStart ? [[NSDate date] timeIntervalSinceDate:gStart] : 0;
        if (now > gDataRetryUntil) {
            gDataRetryUntil = 0;
        } else {
            HSDSampleData(gBar, @"poll");
            NSArray *btns = HSDSortedButtons(gBar);
            for (UIView *b in btns) HSDRefreshButtonData(b);
            if (HSDBarDataReady(gBar)) gDataRetryUntil = 0;
        }
    }
    if (self.tickCount % 5 == 0) { // ≈1s
        HSDRefreshIfButtonsChanged();
        HSDScanBadges();
        HSDEnsureExportButton();
    }
}
- (void)dealloc { [_timer release]; [super dealloc]; }
@end

#pragma mark - 导出按钮（与 v0.1 同款：plain UIButton 挂 key window，点它复制日志）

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
}
@end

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
    }
    gExportHandler.btn = btn;
    [kw bringSubviewToFront:btn];
}

#pragma mark - 钩子（只钩 v0.1 已验证编码的两个方法；C 函数换 IMP，无 imp_implementationWithBlock）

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

// --- updateButtonWithButton:selected:（v28@0:8@16B24 已验证）：选中态真源 + 数据到达通道 ---
static IMP gOrigUpdateBtn = NULL;
static void HSD_UpdateBtn(id self, SEL _cmd, id btn, BOOL selected) {
    ((void (*)(id, SEL, id, BOOL))gOrigUpdateBtn)(self, _cmd, btn, selected);
    if (!btn) return;
    UIView *bar = (UIView *)self;
    HSDSampleData(bar, @"updateButton"); // 每轮都采样：DATA 行记录数据到位的确切轮次
    if (bar != gBar) { HSDSetupBar(bar); }
    if (bar != gBar) return; // setup 没认下这根栏（如无按钮），不硬套
    // 数据修复主路（v0.3 定案）：虎扑的数据正是经这一轮才填进按钮——每一轮都把
    // 本按钮的最新数据重读进槽位（变了才换）。v0.2 只在 setup 读一次是全空根因。
    HSDRefreshButtonData((UIView *)btn);
    if (!selected) return;
    NSInteger idx = -1;
    for (NSUInteger i = 0; i < gSlotData.count; i++)
        if (((HSDSlotData *)gSlotData[i]).origButton == (UIView *)btn) { idx = (NSInteger)i; break; }
    if (idx < 0) {
        HSDLog(@"ANOMALY updateButton: selected btn %p not in slot data (bar %p)", (void *)btn, (void *)bar);
        return;
    }
    if (idx != gSelectedIndex) {
        gSelectedIndex = idx;
        HSDStartSpringToIndex(idx);
    }
}

// --- layoutSubviews（v16@0:8 已验证）：新栏发现 + 藏渲染兜底 + 显隐/frame 同步 ---
static IMP gOrigSwiftLayout = NULL;
static void HSD_SwiftLayout(id self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigSwiftLayout)(self, _cmd);
    UIView *bar = (UIView *)self;
    if (gInSetup) return;
    if (bar != gBar) { HSDSetupBar(bar); return; }
    // 虎扑 layout 后可能把子视图 hidden 改回去——逐个核，发现复活就重新藏
    for (UIView *v in bar.subviews) {
        if (!v.hidden) { HSDHideOriginalContent(bar); break; }
    }
    if (gOverlay) {
        if (!CGRectEqualToRect(gOverlay.frame, bar.frame)) gOverlay.frame = bar.frame;
        if (gOverlay.hidden != bar.hidden) gOverlay.hidden = bar.hidden;
    }
}

#pragma mark - 安装

static BOOL gInstalled = NO;

static void HSDInstall(void) {
    if (gInstalled) return;
    if (!gLog) {
        gLog = [[NSMutableString alloc] init];
        gStart = [[NSDate alloc] init];
        HSDLog(@"HPSelfDraw-v0.4 install start");
    }
    gSwiftBarCls = HPFindClass(@"_TtC4HPUI10HPUITabBar", @"HPUITabBar", @[@"Button", @"Config"]);
    gSwiftBtnCls = HPFindClass(@"_TtC4HPUI16HPUITabBarButton", @"HPUITabBarButton", @[]);
    if (!gSwiftBarCls) { HSDLog(@"swift bar class not found yet (will retry)"); return; }

    if (!gOrigUpdateBtn)
        gOrigUpdateBtn = HSDSwap(gSwiftBarCls, @selector(updateButtonWithButton:selected:), (IMP)HSD_UpdateBtn, 4, "swift-updateButton");
    if (!gOrigSwiftLayout)
        gOrigSwiftLayout = HSDSwap(gSwiftBarCls, @selector(layoutSubviews), (IMP)HSD_SwiftLayout, 2, "swift-layoutSubviews");
    if (!gOrigUpdateBtn || !gOrigSwiftLayout) return; // 任一没钩上都不算装好，下一轮重试
    gInstalled = YES;

    if (!gSync) {
        gSync = [[HSDSyncTimer alloc] init]; // 永不释放
        gSync.timer = [NSTimer timerWithTimeInterval:0.2 target:gSync selector:@selector(tick:)
                                            userInfo:nil repeats:YES];
        [[NSRunLoop mainRunLoop] addTimer:gSync.timer forMode:NSRunLoopCommonModes];
    }
    HSDLog(@"install done: updateBtn=%p layout=%p", (void *)gOrigUpdateBtn, (void *)gOrigSwiftLayout);
    UIView *cur = HSDFindCurrentBar();
    if (cur) HSDSetupBar(cur);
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
                   dispatch_get_main_queue(), ^{ HSDInstall(); HSDEnsureExportButton(); });
}
@end
