// HPSelfDraw-v1.10.m — 间距诊断版（DIAGNOSTIC）：v1.4 底栏喂数 + v1.8 间距四点钉帧全量仪表化
// v1.10 增量（对 v1.5 诊断底子的改动仅两处）：
//   ① 信息流间距节换成 v1.8 的多点钉帧（bindViewModel:/setCurrentVM:/双子视图
//     setFrame:/layoutSubviews 四触发，调整核与守卫逐字同 v1.8），并按
//     feedgap-recon2/RECON.md §2 全量仪表化：五类（含新增 ScoreItemA/B）×三触发
//     命中计数、包装 cell bindViewModel: 计数、setFrame: 宿主分桶、调整台账
//     （结果码 + 最近 20 条）、安装自报、单 cell 捕获（currentView/currentVM/
//     viewClass 类名 + 三层树转储 + 1s 再转储）；调整保持 ACTIVE。顺手修
//     v1.8 setFrame: 直换分支 argc 4→3 的潜伏 bug。
//   ② 导出按钮点按时先打一份 FEEDGAP-DIAG 最新快照再复制日志；日志文件名
//     随版号为 HPSelfDraw-v1.10-log.txt。底栏喂数本体与 v1.4/v1.5 逐字不变。
// ————————————————————————————————————————————————————————————
// HPSelfDraw-v1.5.m — 诊断版（DIAGNOSTIC）：v1.4 全部逻辑 + 恢复 v1.1 诊断设施（用户点名要回日志导出）
// v1.5 增量（对 v1.4 的唯一改动：诊断设施全量恢复，功能逻辑逐字不变）：
//   v1.3/v1.4 在真机上底栏全空、纯代码理论已穷尽，用户明确要求下个包
//   把日志导出带回来——本版的存在目的就是取证，不是修复。恢复内容：
//   ① v1.1 日志核心原样：内存日志（序号 + 相对启动秒数）+ 沙盒文件
//     落盘（Documents/HPSelfDraw-v1.10-log.txt，0.5s 去抖刷盘）+ NSLog 镜像；
//   ② v1.1 悬浮导出按钮原样（key window 右缘中部「导出」，点按复制
//     全量日志到剪贴板、按钮变「已复制」1.2s）；另在启动链每步顺带
//     确保按钮在位、回前台通知重挂；
//   ③ 填充链每个决策门逐门记日志：安装序列与各类解析、三个钩子
//     （update / 三件套 / 间距）的安装结果、数据栏捕获（时点 + 指针 +
//     来源）、每次填充尝试的触发源与逐门结果（容器 / 数据栏 / 系统栏 /
//     PATCH 守卫 / 落定期 / 计数 / 逐按钮 title+图就绪 / allReady 判定 /
//     签名 / 写入数 / 成功签名）、启动链每步快照（elapsed + 全部门状态）
//     与终止原因、自愈链调度与耗尽、颜色回读结论、间距首调一发日志；
//   ④ v1.2 起的「无日志 / 无文件 I/O / 无剪贴板 / 无悬浮按钮」禁区
//     本版经用户点名豁免；其余禁区（不直写系统栏 items/selectedItem、
//     不写容器 tabBar、无换装/藏栏/保险丝、无常驻定时器）全保留。
// HPSelfDraw-v1.4.m — 喂数版（feed-only）：底层补丁路线的数据面（v125 戳版 + 主程序 4 字节 NOP 专用）
// v1.4 增量（对 v1.3 的改动仅三处，均为「空栏」定案修复，底栏喂数本体与
//   信息流间距节逐字不变）：EMPTYBAR-RECON 定案——v1.2 的有界启动序列
//   约 4 秒自停，全新安装时底栏 config 走网络、无缓存，填充的 allReady
//   门（每个按钮须有标题+普通图）成熟晚于窗口关闭；填充各门全是裸
//   return、无一再调度，于是整场空栏。v1.1 的常驻轮询恰有约 30 秒视界
//   把这个时序吸收了。修复：① 启动序列视界放宽到约 30 秒（0.25s 一拍，
//   步数 ≤120 与 elapsed ≤30s 双上限）且首次填充成功（gLastFillSig 置
//   位）即提前终止——以有界链复刻 v1.1 的已验证视界，不恢复常驻轮询；
//   ② 自愈再试：任一填充尝试跑完后，若尚未有成功填充、数据栏已捕获、
//   守卫未锁存，则排一发 +0.5s 再试，全程 ≤8 次、在途去重、成功即停
//   （见 HSDMaybeHeal）；③ 卫生：HSDInstallUpdateHook 的
//   gUpdateHookInstalled 锁存改为签名校验与换 IMP 都成功后才置位，
//   瞬时失败可被后续 HSDInstall 重试。v1.2 禁区全保留：无日志、无文件
//   I/O、无剪贴板、无悬浮按钮、无常驻定时器。
// v1.3 增量（对 v1.2 的唯一改动：新增信息流头像间距修正，见文末
//   「信息流头像间距修正」节）：实测信息流作者行头像右缘→文字列的横向
//   间距只有 ≈2pt（设计值），详情页为 7pt，用户要求对齐。做法：swizzle
//   三个信息流 item view 的 layoutSubviews，原实现跑完后把 nameInfoView
//   的 x 钉到 userAvatarView.maxX + 7、宽度同量收窄（右缘不动）。带守卫：
//   仅当当前 gap < 4pt 且所需位移 ∈ [4,6]pt 时才动手（现行 gap=2 → 位移
//   +5），重复布局天然幂等、上游若修好自动失效。底栏喂数逻辑与 v1.2
//   逐字同口径，本节纯增量、互不相干；无日志、无定时器、无 UI 新增，
//   全程 @try/@catch 静默兜底。
// v1.2 增量（对 v1.1 的唯一改动：去诊断化，用户定案日常版不留常驻诊断）：
//   ① 删除悬浮导出按钮与全部导出/剪贴板代码；
//   ② 删除全部日志设施——无日志文件写入（本文件无任何文件 I/O）、无内存
//     日志累积、无 NSLog；所有诊断分支改为静默返回，行为口径与 v1.1 一致；
//   ③ 删除 v1.1 的常驻轮询（0.3s/0.5s 无限自调度 tick）：稳态填充只由事件
//     钩子驱动——自建栏 updateButtonWithButton:selected: 的轮次、容器
//     hp_tabbar:* 三件套捕获到新数据栏；外加一条有界启动序列（加载后约
//     4 秒内、0.25s 一拍、到点自停）负责找容器与补首填，此后不再有任何
//     周期性调度。标题色回读再断言保留功能本体，改为每次填充后最多 2 次
//     的有界单发复查（+0.6s/次），复查通过或次数耗尽即停。
//   ④ 其余与 v1.1 逐字同口径：填充只写各子 VC 的 tabBarItem（绝不直写
//     系统栏 items/selectedItem——那是 v1.0 三症状的定案病灶）；数据栏指针
//     只来自 updateButton 接收者与三件套参数；重建落定延迟 0.3s；PATCH
//     ABSENT 守卫；填充全程 @try/@catch 静默包裹（异常降级为不填）。
// 架构前提（RECON3 定案，设计 (c)）：主程序 createTabBar 末尾唯一的装配调用
//   （0x1025b17c4 的 KVC setValue:forKeyPath:@"tabBar"）已被 NOP 掐断——
//   虎扑自建栏照常被造、存入容器属性、被 config/换肤/选中簿记消费，但永远
//   装不上；控制器的 tabBar 自始至终是 UIKit 的原装系统栏。本 dylib 因此
//   不再换装、不再藏栏、不再设保险丝——唯一职责：把「孤儿」自建栏按钮上的
//   数据（标题/两态图/两态标题色）搬进系统栏的 item，并在虎扑重建自建栏
//   （深浅切换等）后按新栏数据重喂。
// 数据触发：钩自建栏 updateButtonWithButton:selected:（v0.1 已验证签名
//   v28@0:8@16B24）——接收者即数据来源栏本身；每次调用原样转调 orig 后，
//   以去抖调度一次填充尝试（一轮 3 个按钮的调用合并为一次填充；首填
//   0.05s、重建落定模式 0.3s）。三件套 VO/VOI 形态的参数即自建栏，捕获到
//   新数据栏时同样调度一次填充。深浅切换等重建的侦测不靠轮询：虎扑重造
//   自建栏后必然在新栏上走 updateButton 轮次（且三件套会带新栏参数），
//   接收者/参数指针一变即判重建（见 HSDNoteDataBar）。
// 填充：3 个按钮须个个有非空标题与普通图才动手（数据未齐等下一轮事件）；
//   把 title/image/selectedImage 写进各子 VC 的 tabBarItem（图缩 28x28pt、
//   AlwaysOriginal，沿 v0.9）。系统栏 items 不直设——本架构下栏从未被替换，
//   控制器把 VC item 同步进栏是初始 setup 的标准流程。标题色沿 v0.9
//   HSDApplyColors 口径：只写标题文字色的外观 + tintColor，不碰背景。
//   填充幂等：以（栏指针 + 每按钮标题/两态图指针/两态色指针）为签名，
//   签名未变直接跳过，重复轮次不重复写。
// PATCH ABSENT 守卫：填充前先验容器现任 tabBar——若它仍是自建栏类，
//   说明底层补丁不在这个包里，置位锁存并永久停喂（此后填充尝试一律
//   直接返回，绝不写任何东西）。
// 硬禁区（审计以 grep 作证）：不写容器 tabBar（无 setValue:forKeyPath:、
//   无 setTabBar:）、不对任何栏调 setHidden:/写 hidden、无保险丝/恢复
//   逻辑、无 HPSceneBridge、无常驻定时器。（文件 I/O / 剪贴板 / 悬浮
//   按钮三项自 v1.5 起为诊断设施，经用户点名恢复，不再属禁区。）
// 纯运行时 swizzle（method_setImplementation，沿 v0.1 的 HSDSwap 风格），
//   无 substrate 依赖。本文件按 MRC 编写。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <string.h>

#pragma mark - 日志核心（v1.5 恢复 v1.1 原样：内存日志 + 沙盒落盘 + NSLog 镜像）
// 与 v1.1 的唯一差异：HSDLog 入口先 HSDEnsureLog() 惰性建核（v1.1 靠
// HSDInstall 首行建核，早期日志可能丢；本版 +load 首行即建核，一条不丢），
// 以及日志文件名按版号为 HPSelfDraw-v1.10-log.txt。计时 HSDElapsed 沿
// v1.1 的 NSDate 口径（v1.4 的 CFAbsoluteTime 口径等价，落定/启动窗
// 判据不变）；HSDEnsureStart 保留为兼容垫片（v1.4 调用点不变）。

static NSMutableString *gLog = nil;          // 进程内单例，永不释放（MRC 下刻意）
static NSDate *gStart = nil;
static long gSeq = 0;
static BOOL gWritePending = NO;

static void HSDEnsureLog(void) {
    if (!gLog) gLog = [[NSMutableString alloc] init];
    if (!gStart) gStart = [[NSDate alloc] init];
}

static void HSDEnsureStart(void) { HSDEnsureLog(); }

static double HSDElapsed(void) {
    HSDEnsureLog();
    return gStart ? [[NSDate date] timeIntervalSinceDate:gStart] : 0;
}

static NSString *HSDocPath(void) {
    NSArray *dirs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *base = dirs.count ? dirs[0] : NSTemporaryDirectory();
    return [base stringByAppendingPathComponent:@"HPSelfDraw-v1.10-log.txt"];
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

// 所有诊断输出走这里：带序号 + 相对启动秒数。
static void HSDLog(NSString *fmt, ...) {
    HSDEnsureLog();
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

// v1.5 恢复（导出按钮用，沿 v1.1）。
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

// v1.10 诊断：间距节全量快照（定义在文末间距节，导出时先打一份最新版）。
static void HSDFeedGapDiagDump(const char *why);

#pragma mark - 导出按钮（唯一新增 UI，v1.5 恢复 v1.1 原样）

@interface HPSDExportHandler : NSObject
@property (nonatomic, assign) UIButton *btn;
- (void)onExport:(UIButton *)sender;
@end

static HPSDExportHandler *gExportHandler = nil;

@implementation HPSDExportHandler
- (void)onExport:(UIButton *)sender {
    HSDFeedGapDiagDump("export"); // v1.10：先把间距仪表最新状态打进日志再复制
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

static UITabBarController *gContainer = nil; // 找到后 retain（根 VC，进程级寿命；刻意持有）
static UITabBar *gDataBar = nil;             // retained：当前数据来源自建栏（容器属性里那条孤儿栏）；指针一变即虎扑重建
static BOOL gPatchAbsent = NO;               // PATCH ABSENT 锁存：置位后填充一律直接返回、永不写任何东西
static BOOL gStockClassNoted = NO;           // v1.5 恢复：系统栏类名非 UITabBar 本尊的提示只记一次（纯诊断）
static NSString *gLastFillSig = nil;         // retained：上一次完整填充的数据签名（幂等判据）
// 重建落定：数据栏换人即置位，此后填充一律推迟到最后一轮
// updateButton 之后 0.3s（gSettleDeadline 随每轮调度顺延）；一次填充
// 成功后清位。首轮填充（无换人）不进落定模式，沿用 0.05s 去抖。
static BOOL gSettleMode = NO;
static double gSettleDeadline = 0;
// 标题色回读：记住最近一次成功刷色的落点（外观实例 + 选中色 +
// 目标栏 + 代际），每次填充后最多 2 次 +0.6s 单发复查，被踩即重刷、
// 复查通过或次数耗尽即停（v1.2 有界化，见 HSDColorReadback）。外观/颜色 retained。
static UITabBarAppearance *gAppliedAppearance = nil;
static UIColor *gAppliedSelectedColor = nil;
static UITabBar *gAppliedBar = nil;          // assign：栏与控制器同为进程级寿命
static int gColorGen = 0;

static void HSDNoteDataBar(id bar, const char *src); // 前置声明：三件套捕获口共用
static void HSDScheduleFill(void);                   // 前置声明
static void HSDInstall(void);                        // 前置声明：启动序列共用
static void HSDAttemptFill(const char *via);         // 前置声明：v1.4 自愈再试共用

#pragma mark - 容器 hp_tabbar:* 三件套（沿 v0.9，签名运行时定型，通用 IMP 转调）
// 原样转调 orig；v1.5 恢复 v1.1 的逐调用日志（参数指针/类名/返回值全记）。
// VO/VOI 形态的参数即自建栏实例
//（v0.9 真机实录），作数据栏指针的第二捕获口：参数过自建栏类校验才
// 交给 HSDNoteDataBar；捕获到新数据栏时顺带调度一次填充。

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

static int gTrioCalls = 0; // v1.5 诊断：三件套钩子总调用数（HSDFindTrio 是每个三件套 IMP 的唯一公共入口，借道计数）
static HSDTrioEntry *HSDFindTrio(SEL cmd) {
    gTrioCalls++;
    for (int i = 0; i < gTrioCount; i++) if (gTrio[i].sel == cmd) return &gTrio[i];
    return NULL;
}

// 三件套参数捕获口：参数过自建栏类校验才记为数据栏；确为新数据栏
//（指针变了）时顺带调度一次填充——这是无轮询下三件套的填充触发路径。
static void HSDCaptureFromTrio(id a) {
    if (!a || !gSwiftBarCls || ![a isKindOfClass:gSwiftBarCls]) return;
    UITabBar *before = gDataBar;
    HSDNoteDataBar(a, "trio");
    if (gDataBar != before) HSDScheduleFill();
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
    HSDCaptureFromTrio(a);
    if (e && e->orig) ((void (*)(id, SEL, id))e->orig)(self, _cmd, a);
}
static BOOL HSD_Trio_BO(id self, SEL _cmd, id a) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    BOOL r = e && e->orig ? ((BOOL (*)(id, SEL, id))e->orig)(self, _cmd, a) : YES;
    HSDLog(@"TRIO %@ arg=%p class=%@ -> %d", NSStringFromSelector(_cmd), (void *)a,
           a ? NSStringFromClass([a class]) : @"(nil)", r ? 1 : 0);
    HSDCaptureFromTrio(a);
    return r;
}
static void HSD_Trio_VOI(id self, SEL _cmd, id a, NSInteger b) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    HSDLog(@"TRIO %@ arg=%p class=%@ idx=%ld", NSStringFromSelector(_cmd), (void *)a,
           a ? NSStringFromClass([a class]) : @"(nil)", (long)b);
    HSDCaptureFromTrio(a);
    if (e && e->orig) ((void (*)(id, SEL, id, NSInteger))e->orig)(self, _cmd, a, b);
}
static BOOL HSD_Trio_BOI(id self, SEL _cmd, id a, NSInteger b) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    BOOL r = e && e->orig ? ((BOOL (*)(id, SEL, id, NSInteger))e->orig)(self, _cmd, a, b) : YES;
    HSDLog(@"TRIO %@ arg=%p class=%@ idx=%ld -> %d", NSStringFromSelector(_cmd), (void *)a,
           a ? NSStringFromClass([a class]) : @"(nil)", (long)b, r ? 1 : 0);
    HSDCaptureFromTrio(a);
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
            gTrioCount--; // 换 IMP 失败：撤销登记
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

// 容器定位的事件化入口（v1.1 由轮询负责，v1.2 改由启动序列与每次填充
// 尝试按需调用）：已找到直接返回；未找到才走一遍窗口树，找到即 retain。
static BOOL HSDEnsureContainer(void) {
    if (gContainer) return YES;
    UIViewController *found = HSDFindContainer();
    if (!found) return NO;
    gContainer = (UITabBarController *)[found retain];
    HSDLog(@"CONTAINER found ptr=%p class=%@", (void *)found, NSStringFromClass([found class]));
    return YES;
}

#pragma mark - 数据栏指针捕获（updateButton 接收者为主、三件套参数为辅）

// 记下数据来源栏：同一实例重复到达直接返回；指针变了 = 虎扑重建了
// 自建栏（深浅切换整栏重造，RECON3 Q1），换用新栏（填充由调用方/去抖
// 链随后触发；此处只在「已有旧栏」时才算重建，首捕获不算）。这就是
// 无轮询下的重建侦测：重建后的新栏必然经 updateButton 轮次或三件套
// 参数到达本函数，指针比对即判据，不需要任何周期性检查。
static void HSDNoteDataBar(id bar, const char *src) {
    if (!bar || !gSwiftBarCls || ![bar isKindOfClass:gSwiftBarCls]) return;
    if (gDataBar == (UITabBar *)bar) return;
    BOOL rebuild = (gDataBar != nil);
    UITabBar *old = gDataBar;
    gDataBar = [(UITabBar *)bar retain];
    [old release];
    if (rebuild) {
        // 重建即进落定模式——虎扑的重建事务（整栏重造 + config +
        // UIKit trait 切换）先跑完，填充推迟到最后一轮 updateButton 后
        // 0.3s。截止点由 HSDScheduleFill 随每轮调度顺延。
        gSettleMode = YES;
        gSettleDeadline = HSDElapsed() + 0.3;
        HSDLog(@"REFILL newBar=%p (custom bar rebuilt; settle mode on, refill deferred until rebuild settles, via=%s)", (void *)bar, src);
    } else {
        HSDLog(@"BARSRC dataBar=%p via=%s", (void *)bar, src);
    }
}

// （v1.0 曾有的第三条捕获路径——按 RECON3 全局量 VA 0x104f489e0 直读
// 容器属性偏移兜底找指针——已在 v1.1 整段删除：那是两级未验证的裸指针
// 解引用，落在开场窗口执行，@try/@catch 兜不住 EXC_BAD_ACCESS，是
// v1.0「首次进入闪退」的独立嫌疑。数据栏指针只保留上面两条已验证
// 路径：updateButton 接收者、三件套 VO/VOI 参数。）

#pragma mark - 标题色（沿 v0.9 HSDApplyColors 口径：只写标题色、不碰背景）
// 数据口：数据栏按钮的 normalTitleColor / highlightTitleColor（v0.1 已验证
// 的访问器），以 idx 0 为准；其余按钮逐个用 isEqual: 核对（v1.5 恢复
// v1.1 的只记日志口径：一律以 idx 0 为准）。落点：新建
// UITabBarAppearance，只给 stacked / inline / compactInline 三套布局
// 外观写 normal/selected 标题文字色——绝不调任何 configure*Background；
// standardAppearance 与 scrollEdgeAppearance 共用同一实例，另把系统栏
// tintColor 设为 highlight 色。图标不设 iconColor（原图 AlwaysOriginal，
// 颜色自带）。任一环缺失整段静默跳过，绝不猜色。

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
    // 记下这次刷色的落点，供有界回读比对（见 HSDColorReadback）。
    [gAppliedAppearance release];
    gAppliedAppearance = [appearance retain];
    [gAppliedSelectedColor release];
    gAppliedSelectedColor = [selectedColor retain];
    gAppliedBar = stockBar;
    gColorGen++;
    [appearance release];
}

// 标题色回读（v1.2 有界版）：每次填充后排最多 2 次 +0.6s 单发复查
//（retriesLeft 递减、耗尽即停，绝不自续成周期调度）。代际已变说明已
// 有更新一次刷色，本次复查作废。复查内容与 v1.1 同：回读目标栏的
// tintColor 与 standardAppearance 实例，与刷色落点比对；任一对不上 =
// 被外部（控制器/UIKit 在 setup 收尾或 trait 切换时的自有刷新）踩掉，
// 当场按当前数据栏按钮重刷一次并排下一次复查（若还有次数）。
static void HSDColorReadback(int gen, int retriesLeft) {
    if (gPatchAbsent) return;
    if (gen != gColorGen) return;
    UITabBar *bar = gAppliedBar;
    if (!bar || !gAppliedAppearance || !gAppliedSelectedColor) return;
    BOOL tintMatch = [bar.tintColor isEqual:gAppliedSelectedColor];
    BOOL appMatch = (bar.standardAppearance == gAppliedAppearance);
    HSDLog(@"COLORS readback tintMatch=%d appMatch=%d retriesLeft=%d", tintMatch ? 1 : 0, appMatch ? 1 : 0, retriesLeft);
    if (tintMatch && appMatch) return;
    if (!gDataBar) { HSDLog(@"COLORS readback: stomped but no data bar to re-assert from"); return; }
    if (retriesLeft <= 0) { HSDLog(@"COLORS readback: stomped, re-assert budget exhausted"); return; }
    HSDLog(@"COLORS readback: appearance/tint stomped after apply; re-asserting");
    HSDApplyColors(bar, HSDSortedButtons(gDataBar));
    int newGen = gColorGen;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        HSDColorReadback(newGen, retriesLeft - 1);
    });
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

// 一次填充尝试（本体；异常包裹见下方 HSDAttemptFill）。顺序：
// PATCH ABSENT 守卫 → 落定期推迟 → 数据就绪检查 → 签名幂等 →
// 写 VC item → 标题色 → 排有界颜色回读。
// 任何前置不过都记一行门结论返回，绝不半写（v1.5 诊断：逐门日志即
// 本版存在的意义；判定与写入逻辑与 v1.4 逐字一致）。
// 【v1.0 定案】本体绝不直写系统栏 items/selectedItem——控制器托管的
// UITabBar 禁止外部改它的 items，v1.0 的 stockBar.items = … 抛
// NSException「Directly modifying a tab bar managed by a tab bar
// controller is not allowed.」（v1.0 真机日志逐 tick 实录），且该行在
// HSDApplyColors 之前，异常一抛颜色永远到不了——蓝色即由此来。
static void HSDAttemptFillBody(const char *via) {
    HSDLog(@"FILL via=%s begin container=%p dataBar=%p patchAbsent=%d settle=%d filled=%d",
           via, (void *)gContainer, (void *)gDataBar, gPatchAbsent ? 1 : 0,
           gSettleMode ? 1 : 0, gLastFillSig ? 1 : 0);
    if (gPatchAbsent) { HSDLog(@"FILL via=%s gate=patchAbsent LATCHED -> skip (feed permanently disabled)", via); return; } // 锁存：补丁不在，永不写
    BOOL hasContainer = HSDEnsureContainer();
    if (!hasContainer) { HSDLog(@"FILL via=%s gate=container MISSING -> skip", via); return; }
    if (!gDataBar) { HSDLog(@"FILL via=%s gate=dataBar MISSING (no capture yet) -> skip", via); return; }
    UITabBar *stockBar = gContainer.tabBar;
    if (!stockBar) { HSDLog(@"FILL via=%s gate=stockBar NIL -> skip", via); return; }
    // PATCH ABSENT 守卫：现任 tabBar 若仍是自建栏，说明装配没被掐断、
    // 底层补丁不在这个包里——记一笔、置位锁存并永久停喂。
    if (gSwiftBarCls && [stockBar isKindOfClass:gSwiftBarCls]) {
        gPatchAbsent = YES;
        HSDLog(@"PATCH ABSENT: container.tabBar is %@ (custom bar installed) -- binary patch not in effect; feed disabled, nothing will be written", NSStringFromClass([stockBar class]));
        return;
    }
    if (!gStockClassNoted && [stockBar class] != [UITabBar class]) {
        gStockClassNoted = YES;
        HSDLog(@"STOCK class=%@ (UITabBar subclass, not Hupu's custom bar) -- feeding as the stock bar", NSStringFromClass([stockBar class]));
    }
    // 落定期推迟：重建事务未落定前不写（钩子路径的调度本身已按落定
    // 延迟，这里是双保险；启动序列在窗口内会再试）。
    if (gSettleMode && HSDElapsed() < gSettleDeadline) {
        HSDLog(@"FILL DEFER via=%s: rebuild settling (%.2fs left)", via, gSettleDeadline - HSDElapsed());
        return;
    }
    NSArray *vcs = gContainer.viewControllers;
    NSArray *btns = HSDSortedButtons(gDataBar);
    NSUInteger n = vcs.count;
    HSDLog(@"FILL via=%s gate=counts vcs=%lu btns=%lu stockItems=%lu", via,
           (unsigned long)n, (unsigned long)btns.count, (unsigned long)stockBar.items.count);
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
        HSDLog(@"FILL via=%s btn[%lu] title='%@' imgN=%p imgH=%p colN=%p colH=%p ready=%d",
               via, (unsigned long)i, title ? title : @"(nil)", (void *)imgN, (void *)imgH,
               (void *)colN, (void *)colH, ready);
    }
    if (!allReady) {
        HSDLog(@"FILL SKIP via=%s: button data not ready readyMask=%@ allReady=0", via, mask);
        return;
    }
    HSDLog(@"FILL via=%s gate=allReady PASS readyMask=%@", via, mask);
    if (gLastFillSig && [sig isEqualToString:gLastFillSig]) {
        HSDLog(@"FILL SKIP via=%s: signature unchanged (idempotent) sig=%@", via, sig);
        return; // 幂等：数据未变，不重复写
    }
    // 写各子 VC 的 tabBarItem——唯一的 item 写入面（沿 v0.6–v0.9
    // 已验证口径）。系统栏 items/selectedItem 绝不直设（见函数头定案）。
    NSUInteger written = 0;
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
            written++;
        }
    }
    if (written != n) {
        HSDLog(@"FILL SKIP via=%s: only %lu of %lu VC items available", via, (unsigned long)written, (unsigned long)n);
        return;
    }
    HSDLog(@"FILL items=%lu src=%p via=%s sig=%@", (unsigned long)n, (void *)gDataBar, via, sig);
    HSDApplyColors(stockBar, btns);
    [gLastFillSig release];
    gLastFillSig = [sig copy];
    gSettleMode = NO; // 本次填充即落定后的重填（或普通填充），落定模式服务完毕
    // SYNC 回读（+0.4s，恢复 v1.1 纯遥测）：读系统栏现任 items 数，证明
    // 控制器已把 VC item 同步进栏。若同步未发生，这行就是 SYNC
    // stockItems=0，日志可判。
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.4 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        UITabBar *b = gContainer ? gContainer.tabBar : nil;
        HSDLog(@"SYNC stockItems=%lu", (unsigned long)(b ? b.items.count : 0));
    });
    // 标题色回读（有界版：首查 + 最多再 2 次，+0.6s/次）：见 HSDColorReadback。
    int gen = gColorGen;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        HSDColorReadback(gen, 2);
    });
}

#pragma mark - 自愈再试（v1.4 新增）
// 任一填充尝试（钩子去抖 / 启动序列 / 自愈自身）跑完后，若仍未有一次
// 成功填充（gLastFillSig 未置位）、数据栏已捕获、且 PATCH ABSENT 守卫
// 未锁存，则排一发 +0.5s 的再试——补上 EMPTYBAR-RECON 指出的「门不过
// 关无人再试」缺口：全新安装时底栏 config 走网络无缓存，allReady 门
// 的成熟可能晚于任何单次触发的时点。
// 有界性（写死，无周期调度）：再试只能经本函数排出，每排一次
// gHealRetries +1 且封顶 8 次；gHealPending 保证至多一发在途；首次填
// 充成功后 gLastFillSig 非空，本函数直接返回并清零计数、永久停摆。
// 故成功前自愈再试至多 8 发（约 4 秒），与 30 秒启动链叠加覆盖成熟窗。

static int gHealRetries = 0;
static BOOL gHealPending = NO;

static void HSDMaybeHeal(void) {
    if (gLastFillSig) { gHealRetries = 0; return; } // 已有成功填充：自愈使命结束
    if (gPatchAbsent) return;                        // 守卫锁存：再试无意义
    if (!gDataBar) return;                           // 数据栏未捕获：靠事件钩子/启动链，不在此空转
    if (gHealPending) return;
    if (gHealRetries >= 8) {
        static BOOL healExhaustNoted = NO; // v1.5 诊断：耗尽只记一次，免刷屏
        if (!healExhaustNoted) { healExhaustNoted = YES; HSDLog(@"HEAL exhausted: 8 retries used, no successful fill yet"); }
        return;
    }
    gHealPending = YES;
    gHealRetries++;
    HSDLog(@"HEAL schedule retry #%d (+0.5s)", gHealRetries);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        gHealPending = NO;
        HSDAttemptFill("heal");
    });
}

// 填充入口：全程 @try/@catch。喂数链里的任何 NSException 只记
// FILL EXCEPTION 并降级为不填——绝不许把 App 带崩（v1.0 的钩子路径
// 无包裹，异常直达未捕获即闪退）。注：EXC_BAD_ACCESS 类硬信号
// catch 不住，那一类靠删除裸指针路径（v1.1 ②）本身解决。
static void HSDAttemptFill(const char *via) {
    @try {
        HSDAttemptFillBody(via);
    } @catch (NSException *e) {
        HSDLog(@"FILL EXCEPTION %@ %@ via=%s", e.name, e.reason, via);
    }
    HSDMaybeHeal(); // v1.4：未成功且数据栏已捕获时，排有界自愈再试
}

// 去抖调度：updateButton 一轮连发多次（每按钮一次），以代际计数合并为
// 最后一发之后的一次填充尝试。延迟：首填 0.05s；重建落定模式 0.3s，
// 且每轮调度顺延落定截止点——代际计数天然实现「最后一轮之后 0.3s」，
// 等虎扑重建事务（整栏重造 + config + trait 切换）落定再写。
static int gFillGen = 0;
static void HSDScheduleFill(void) {
    int gen = ++gFillGen;
    double delay = gSettleMode ? 0.3 : 0.05;
    if (gSettleMode) gSettleDeadline = HSDElapsed() + 0.3;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)),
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
static int gUpdateCalls = 0; // v1.5 诊断：updateButton 钩子总调用数（启动链快照读它判钩子是否真被打过）

static void HSD_UpdateButton(id self, SEL _cmd, id btn, BOOL selected) {
    gUpdateCalls++;
    if (gOrigUpdateButton) ((void (*)(id, SEL, id, BOOL))gOrigUpdateButton)(self, _cmd, btn, selected);
    HSDNoteDataBar(self, "update");
    HSDScheduleFill();
}

static void HSDInstallUpdateHook(void) {
    if (gUpdateHookInstalled) return;
    if (!gSwiftBarCls) return;
    // v1.4 卫生：锁存 gUpdateHookInstalled 改到校验与换 IMP 全部成功
    // 之后才置位（v1.3 及以前在校验前先置位，早期瞬时失败会把钩子
    // 永久锁死、后续 HSDInstall 一律空转——EMPTYBAR-RECON Q1 指出）。
    // v1.5 只恢复各失败/成功点的日志，锁存顺序不变。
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
    if (gOrigUpdateButton) {
        gUpdateHookInstalled = YES;
        HSDLog(@"UPDATE hook ready on %@", NSStringFromClass(defCls));
    } else {
        HSDLog(@"UPDATE hook FAILED: swap returned nil orig");
    }
}

#pragma mark - 有界启动序列（v1.2 替代 v1.1 的常驻轮询；v1.4 视界放宽）
// 加载后约 30 秒窗口内以 0.25s 一拍重试：装钩（幂等）→ 找容器 → 补首
// 填（防 updateButton 轮次早于钩子安装的极端情况）。终止条件写死在
// HSDLaunchStep 内：首次填充成功（gLastFillSig 置位）、elapsed ≥ 30.0s、
// 步数 > 120 三者任一满足即置 gLaunchDone 并 return、不再调度——链条
// 成功即停 / 到点自停，窗口过后进程内不存在任何周期性调度。稳态填充
// 全部由事件钩子驱动（updateButton 轮次 / 三件套捕获新数据栏，见
// HSDScheduleFill / HSDCaptureFromTrio），外加 v1.4 的有界自愈再试。
// v1.4 视界由 v1.2 的约 4 秒放宽到约 30 秒：EMPTYBAR-RECON 定案全新
// 安装时 allReady 门（底栏 config 走网络、无缓存）成熟晚于 4 秒窗口；
// v1.1 的常驻轮询恰有约 30 秒的填充视界吸收之。本节以有界链复刻该
// 视界，不恢复常驻轮询。

static BOOL gLaunchStarted = NO;
static BOOL gLaunchDone = NO;
static int gLaunchSteps = 0;

static void HSDLaunchStep(void) {
    if (gLaunchDone) return;
    @try {
        HSDInstall();
        HSDAttemptFill("launch");
    } @catch (NSException *e) {
        HSDLog(@"LAUNCH EXCEPTION %@ %@", e.name, e.reason);
    }
    HSDEnsureExportButton(); // v1.5 诊断：启动窗内顺带确保导出按钮在位（幂等）
    // v1.5 诊断快照：每步记全部门状态——导出再晚，时间线也完整可读。
    HSDLog(@"LAUNCH step=%d elapsed=%.2f container=%d dataBar=%p patchAbsent=%d settle=%d filled=%d healRetries=%d trioEntries=%d trioCalls=%d updateHook=%d updateCalls=%d",
           gLaunchSteps, HSDElapsed(), gContainer ? 1 : 0, (void *)gDataBar,
           gPatchAbsent ? 1 : 0, gSettleMode ? 1 : 0, gLastFillSig ? 1 : 0,
           gHealRetries, gTrioCount, gTrioCalls, gUpdateHookInstalled ? 1 : 0, gUpdateCalls);
    // 终止判定与 v1.4 同序短路（gLaunchSteps 的自增时点不变），只多记原因。
    const char *reason = NULL;
    if (gLastFillSig) reason = "fill-success";
    else if (HSDElapsed() >= 30.0) reason = "elapsed>=30s";
    else if (++gLaunchSteps > 120) reason = "steps>120";
    if (reason) {
        gLaunchDone = YES; // 成功即停 / 到点自停：不再调度下一步
        HSDLog(@"LAUNCH END reason=%s steps=%d elapsed=%.2f filled=%d", reason, gLaunchSteps, HSDElapsed(), gLastFillSig ? 1 : 0);
        return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HSDLaunchStep(); });
}

static void HSDStartLaunchSequence(void) {
    if (gLaunchStarted) return;
    gLaunchStarted = YES;
    HSDLaunchStep();
}

#pragma mark - 信息流头像间距修正（v1.3 新增；v1.8 多点钉帧；v1.10 诊断版全量仪表化）
// v1.10 诊断增量（feedgap-recon2/RECON.md §2 定案规格，用户 2026-12-25
// 点名「出诊断版，一次查清」）：v1.3 的 layoutSubviews 单点与 v1.8 的四点
// 钉帧在真机上都无可见效果，静态分析已到极限（Rank 1 Swift 原生直调绕过
// 钩子 / Rank 2 setFrame: 钩子只在创建瞬间命中且守卫脆弱 / Rank 3 宿主
// 层级不符，三者与全部静态事实都相容）。本节 = v1.8 全部钩子与调整核
// 逐字同口径（调整保持 ACTIVE：哪个触发点真活，它就顺手把间距修好），
// 外加全量仪表：
//   ① 命中计数：五个 item 类（Thread/Game/Live + 本版新增 ScoreItemA/
//      ScoreItemB）× 三触发（layoutSubviews / bindViewModel: /
//      setCurrentVM:）各自计数；外加包装 cell HCCollectionViewCell 的
//      bindViewModel: 计数（IGListKit 的绑定只发给 cell——cell 计数 ≫
//      item 计数即 Rank 1 的相关性检验）；
//   ② 子视图 setFrame: 计数按调用时宿主分桶（五类 / 其他（记类名）/
//      nil）；
//   ③ 调整台账：每次 HSDFeedGapAdjust 调用记一行结果（SHIFTED /
//      REJ_NIL / REJ_SIBLING / REJ_HIDDEN / REJ_FRAME / REJ_GAP + 细节），
//      维护直方图与最近 20 条环形缓冲（带时间戳）；
//   ④ 安装自报：每个钩子一行（类名是否解析到、路径 swap/addMethod/
//      missing、orig 是否为空、argc 实测）；
//   ⑤ 单 cell 捕获：首次 adjust 入口与首次 SHIFTED 各触发一次（每启
//      动）：从 key window 找第一个可见 HCCollectionViewCell，记 cell
//      类、currentView 类（cell ivar @40）、currentVM 类（cell ivar
//      @8）、VM 的 viewClass 类名（VM ivar @248，该字段一锤定 Rank 4）、
//      currentView 三层视图树转储（类/帧/hidden，标注头像与昵称节点）、
//      两子视图的父视图类名与 nameLabel 帧；+1s 后对同一 cell 再转储
//      一次（抓创建后改帧）。捕获与导出时各打一份 FEEDGAP-DIAG 全量
//      快照（安装自报 + 全部计数 + 台账直方图与环形缓冲）进日志。
// 顺手修 v1.8 的潜在 bug：setFrame: 直换分支 expectedArgs 4 → 3
// （setFrame: 实参个数为 3；v1.8 时两子视图类均未自有定义该方法、
// 该分支不可达，属潜伏修正）。
// 计数器为普通静态自增（钩子路径实际都在主线程）；台账在 gLog 锁内
// 更新。导出沿 v134 图样：悬浮按钮点按先打一份最新快照、再把全量
// 日志复制到剪贴板（见 HPSDExportHandler）。
// ————————————————————————————————————————————————————————————
// 以下为 v1.8 原节说明（调整核与触发点口径不变）：
// RECON 定案（~/workspace/hupu-feed-spacing/RECON.md）：信息流作者行是
// 纯 frame 布局——nameInfoView 的 x 由 suit VM 帧数据决定，现行设计值
// gap = 2pt（16 边距 + 32 头像 + 2），详情页同结构为 7pt。本节把信息流
// item view 的 gap 钉到 7pt：
//   nameInfoView.x := userAvatarView.maxX + 7，宽度同量收窄，右缘不动。
// 类与属性（二进制 __objc_classlist 逐项核对）：五个 item 类都有同名
// 同型的 userAvatarView : HCUserAvatarViewView 与
// nameInfoView : HCRecommendListUserNameView（属性 + 同名 ivar 并存）。
// 子视图解析：属性 getter 优先，同名 ivar 兜底（object_getIvar）。
// 守卫（任一不过即 no-op，帧原样；v1.10 起每个拒绝点都记台账）：
//   - 两子视图须同为 UIView、同属一个父视图、均未 hidden、帧尺寸为正；
//   - 仅当当前 gap < 4pt 且所需位移 delta = 7 - gap ∈ [4,6]pt 才动手
//     （现行 gap = 2 → delta = +5）。修好后 gap = 7 ≥ 4，重复触发
//     天然幂等；上游将来把 gap 改到 ≥4 本节自动失效。
// 触发点（v1.8 定案）：
//   ① item view 的 bindViewModel: 与 setCurrentVM: 之后；
//   ② HCRecommendListUserNameView 的 setFrame: 本身（宿主须为 item 类
//      之一才动手，详情页等其他宿主不受影响）；
//   ③ HCUserAvatarViewView 的 setFrame: 之后（覆盖双子视图写序）；
//   ④ item view 的 layoutSubviews 之后（v1.3 原钩子兜底）。
//   ②③ 是给子视图类自身加覆写（class_addMethod + 继承来的 UIView
//     实现作 orig），只作用于这两个类的实例，绝不动 UIView 父类表；
//     钉帧时 adjust 会再写一次 nameInfoView.frame，递归进入 ② 时 gap
//     已 = 7 被守卫拒绝，深度 ≤ 2。

#define HSD_FEEDGAP_TARGET 7.0
#define HSD_FEEDGAP_MAXCLASSES 5

// 槽位序：0 Thread / 1 Game / 2 Live / 3 ScoreItemA / 4 ScoreItemB
static const char *gFGSlotNames[HSD_FEEDGAP_MAXCLASSES] = { "Thread", "Game", "Live", "ScoreItemA", "ScoreItemB" };
static Class gFeedGapCls[HSD_FEEDGAP_MAXCLASSES];
static IMP gFeedGapLayoutOrig[HSD_FEEDGAP_MAXCLASSES];
static IMP gFeedGapBindOrig[HSD_FEEDGAP_MAXCLASSES];
static IMP gFeedGapVMOrig[HSD_FEEDGAP_MAXCLASSES];
static BOOL gFeedGapLayoutAdd[HSD_FEEDGAP_MAXCLASSES]; // YES=addMethod 路径（诊断自报用）
static BOOL gFeedGapBindAdd[HSD_FEEDGAP_MAXCLASSES];
static BOOL gFeedGapVMAdd[HSD_FEEDGAP_MAXCLASSES];
static int gFeedGapCount = 0;

static IMP gFeedGapNameSetFrameOrig = NULL;
static IMP gFeedGapAvatarSetFrameOrig = NULL;
static BOOL gFeedGapNameHooked = NO;
static BOOL gFeedGapAvatarHooked = NO;

static Class gFGCellCls = nil; // HPUI.HCCollectionViewCell（包装 cell）
static IMP gFGCellBindOrig = NULL;
static BOOL gFGCellHookDone = NO;

// —— 命中计数（普通静态自增）——
static long gFGHitLayout[HSD_FEEDGAP_MAXCLASSES];
static long gFGHitBind[HSD_FEEDGAP_MAXCLASSES];
static long gFGHitVM[HSD_FEEDGAP_MAXCLASSES];
static long gFGCellBindHits = 0;
// setFrame: 宿主分桶：0..4=槽位，5=其他，6=nil
static long gFGNameSF[7];
static long gFGAvatarSF[7];
static NSString *gFGNameSFOther = nil;   // retained：最近一次「其他」宿主类名
static NSString *gFGAvatarSFOther = nil; // retained

// —— 调整台账 ——
static long gFGLedgerTotal = 0;
static long gFGHistShifted = 0, gFGHistNil = 0, gFGHistSibling = 0;
static long gFGHistHidden = 0, gFGHistFrame = 0, gFGHistGap = 0;
static NSMutableArray *gFGRing = nil; // retained：最近 20 条（NSString）

// —— 安装自报 ——
static NSMutableArray *gFGInstallReport = nil; // retained：NSString 行

static void HSDFGReport(NSString *line) {
    if (!gFGInstallReport) gFGInstallReport = [[NSMutableArray alloc] init];
    [gFGInstallReport addObject:line];
    HSDLog(@"FEEDGAP install: %@", line);
}

static int HSDFeedGapSlotFor(id self) {
    Class c = object_getClass(self);
    for (int i = 0; i < gFeedGapCount; i++) if (gFeedGapCls[i] == c) return i;
    for (int i = 0; i < gFeedGapCount; i++) if (gFeedGapCls[i] && [self isKindOfClass:gFeedGapCls[i]]) return i;
    return -1;
}

static BOOL HSDFeedGapIsItemView(id obj) {
    if (!obj) return NO;
    Class c = object_getClass(obj);
    for (int i = 0; i < gFeedGapCount; i++) if (gFeedGapCls[i] == c) return YES;
    for (int i = 0; i < gFeedGapCount; i++) if (gFeedGapCls[i] && [obj isKindOfClass:gFeedGapCls[i]]) return YES;
    return NO;
}

// 宿主分桶：0..4 槽位 / 5 其他（带出类名）/ 6 nil。
static int HSDFeedGapHostBucket(id host, NSString **otherName) {
    if (!host) return 6;
    Class c = object_getClass(host);
    for (int i = 0; i < gFeedGapCount; i++) if (gFeedGapCls[i] == c) return i;
    for (int i = 0; i < gFeedGapCount; i++) if (gFeedGapCls[i] && [host isKindOfClass:gFeedGapCls[i]]) return i;
    if (otherName) *otherName = NSStringFromClass(c);
    return 5;
}

// 属性 getter 优先、同名 ivar 兜底；任一路径异常/缺失返回 nil。
static id HSDFeedGapSubview(id obj, NSString *name) {
    id v = HPGetObj(obj, name);
    if (v) return v;
    if (!obj) return nil;
    Ivar iv = class_getInstanceVariable(object_getClass(obj), [name UTF8String]);
    if (!iv) return nil;
    return object_getIvar(obj, iv);
}

#pragma mark - 台账与全量快照

static void HSDFeedGapLedger(const char *code, NSString *detail) {
    @synchronized (gLog) {
        gFGLedgerTotal++;
        if (!strcmp(code, "SHIFTED")) gFGHistShifted++;
        else if (!strcmp(code, "REJ_NIL")) gFGHistNil++;
        else if (!strcmp(code, "REJ_SIBLING")) gFGHistSibling++;
        else if (!strcmp(code, "REJ_HIDDEN")) gFGHistHidden++;
        else if (!strcmp(code, "REJ_FRAME")) gFGHistFrame++;
        else if (!strcmp(code, "REJ_GAP")) gFGHistGap++;
        if (!gFGRing) gFGRing = [[NSMutableArray alloc] init];
        NSString *entry = [NSString stringWithFormat:@"[+%.2fs] %s %@", HSDElapsed(), code, detail ? detail : @""];
        [gFGRing addObject:entry];
        while (gFGRing.count > 20) [gFGRing removeObjectAtIndex:0];
    }
}

// 全量快照：安装自报 + 全部计数 + 台账。捕获点与导出按钮点按时各打一份，
// 保证导出的日志永远带最新状态（计数器本体只在内存里）。
static void HSDFeedGapDiagDump(const char *why) {
    HSDLog(@"FEEDGAP-DIAG ==== snapshot why=%s ====", why);
    if (gFGInstallReport) for (NSString *line in gFGInstallReport) HSDLog(@"FEEDGAP-DIAG install | %@", line);
    else HSDLog(@"FEEDGAP-DIAG install | (none yet)");
    for (int i = 0; i < HSD_FEEDGAP_MAXCLASSES; i++) {
        HSDLog(@"FEEDGAP-DIAG hits | %s layout=%ld bind=%ld setVM=%ld installed=%d",
               gFGSlotNames[i], gFGHitLayout[i], gFGHitBind[i], gFGHitVM[i],
               (i < gFeedGapCount && gFeedGapCls[i]) ? 1 : 0);
    }
    HSDLog(@"FEEDGAP-DIAG hits | CELL bindViewModel=%ld", gFGCellBindHits);
    HSDLog(@"FEEDGAP-DIAG setframe | name host[Thread=%ld Game=%ld Live=%ld ScoreA=%ld ScoreB=%ld other=%ld(%@) nil=%ld]",
           gFGNameSF[0], gFGNameSF[1], gFGNameSF[2], gFGNameSF[3], gFGNameSF[4],
           gFGNameSF[5], gFGNameSFOther ? gFGNameSFOther : @"-", gFGNameSF[6]);
    HSDLog(@"FEEDGAP-DIAG setframe | avatar host[Thread=%ld Game=%ld Live=%ld ScoreA=%ld ScoreB=%ld other=%ld(%@) nil=%ld]",
           gFGAvatarSF[0], gFGAvatarSF[1], gFGAvatarSF[2], gFGAvatarSF[3], gFGAvatarSF[4],
           gFGAvatarSF[5], gFGAvatarSFOther ? gFGAvatarSFOther : @"-", gFGAvatarSF[6]);
    HSDLog(@"FEEDGAP-DIAG ledger | total=%ld SHIFTED=%ld REJ_NIL=%ld REJ_SIBLING=%ld REJ_HIDDEN=%ld REJ_FRAME=%ld REJ_GAP=%ld",
           gFGLedgerTotal, gFGHistShifted, gFGHistNil, gFGHistSibling, gFGHistHidden, gFGHistFrame, gFGHistGap);
    if (gFGRing) for (NSString *e in gFGRing) HSDLog(@"FEEDGAP-DIAG entry | %@", e);
    HSDLog(@"FEEDGAP-DIAG ==== end snapshot why=%s ====", why);
}

#pragma mark - 单 cell 捕获（首次 adjust 入口 / 首次 SHIFTED，各一次）

// ivar 按名读；名字查不到时按已知偏移兜底裸读（仅诊断捕获用，不 retain）。
static id HSDFGIvarOrOffset(id obj, const char *name, long fallbackOffset) {
    if (!obj) return nil;
    Ivar iv = class_getInstanceVariable(object_getClass(obj), name);
    if (iv) return object_getIvar(obj, iv);
    return *(id *)((char *)(void *)obj + fallbackOffset);
}

static NSString *HSDFGFrameStr(CGRect f) {
    return [NSString stringWithFormat:@"(%.1f,%.1f,%.1f,%.1f)", f.origin.x, f.origin.y, f.size.width, f.size.height];
}

static void HSDFeedGapDumpNode(UIView *v, int depth, NSMutableString *out, UIView *avatar, UIView *nameInfo) {
    for (int i = 0; i < depth; i++) [out appendString:@"  "];
    NSString *mark = (v == avatar) ? @" <== userAvatarView" : ((v == nameInfo) ? @" <== nameInfoView" : @"");
    [out appendFormat:@"%@ frame=%@ hidden=%d%@\n", NSStringFromClass(object_getClass(v)),
     HSDFGFrameStr(v.frame), v.isHidden ? 1 : 0, mark];
    if (depth >= 3) return;
    for (UIView *s in v.subviews) HSDFeedGapDumpNode(s, depth + 1, out, avatar, nameInfo);
}

static id gFGCaptureCell = nil; // retained（+1s 再转储要对同一 cell）
static id gFGCaptureView = nil; // retained

static void HSDFeedGapDumpCellState(const char *tag, id cell) {
    @try {
        id curView = HSDFGIvarOrOffset(cell, "currentView", 40);
        id curVM = HSDFGIvarOrOffset(cell, "currentVM", 8);
        Class viewClass = Nil;
        if (curVM) {
            Ivar iv = class_getInstanceVariable(object_getClass(curVM), "viewClass");
            if (iv) viewClass = (Class)object_getIvar(curVM, iv);
            else viewClass = *(Class *)((char *)(void *)curVM + 248);
        }
        HSDLog(@"FEEDGAP-CAPTURE %s | cell=%@(%p) currentView=%@(%p) currentVM=%@ viewClass=%@",
               tag, NSStringFromClass(object_getClass(cell)), (void *)cell,
               curView ? NSStringFromClass(object_getClass(curView)) : @"(nil)", (void *)curView,
               curVM ? NSStringFromClass(object_getClass(curVM)) : @"(nil)",
               viewClass ? NSStringFromClass(viewClass) : @"(nil)");
        if (!curView || ![curView isKindOfClass:[UIView class]]) return;
        UIView *avatar = (UIView *)HSDFeedGapSubview(curView, @"userAvatarView");
        UIView *nameInfo = (UIView *)HSDFeedGapSubview(curView, @"nameInfoView");
        if (avatar || nameInfo) {
            id nameLabel = nameInfo ? HSDFeedGapSubview(nameInfo, @"nameLabel") : nil;
            HSDLog(@"FEEDGAP-CAPTURE %s | header avatar=%@ frame=%@ super=%@ hidden=%d | nameInfo=%@ frame=%@ super=%@ hidden=%d | nameLabel frame=%@",
                   tag,
                   avatar ? NSStringFromClass(object_getClass(avatar)) : @"(nil)",
                   avatar ? HSDFGFrameStr(avatar.frame) : @"-",
                   avatar.superview ? NSStringFromClass(object_getClass(avatar.superview)) : @"(nil)",
                   avatar ? (avatar.isHidden ? 1 : 0) : -1,
                   nameInfo ? NSStringFromClass(object_getClass(nameInfo)) : @"(nil)",
                   nameInfo ? HSDFGFrameStr(nameInfo.frame) : @"-",
                   nameInfo.superview ? NSStringFromClass(object_getClass(nameInfo.superview)) : @"(nil)",
                   nameInfo ? (nameInfo.isHidden ? 1 : 0) : -1,
                   (nameLabel && [nameLabel isKindOfClass:[UIView class]]) ? HSDFGFrameStr(((UIView *)nameLabel).frame) : @"-");
        } else {
            HSDLog(@"FEEDGAP-CAPTURE %s | header pair NOT resolvable on currentView", tag);
        }
        NSMutableString *tree = [NSMutableString stringWithFormat:@"FEEDGAP-CAPTURE %s | tree of currentView (depth<=3):\n", tag];
        HSDFeedGapDumpNode((UIView *)curView, 0, tree, avatar, nameInfo);
        HSDLog(@"%@", tree);
    } @catch (NSException *e) {
        HSDLog(@"FEEDGAP-CAPTURE %s EXCEPTION %@ %@", tag, e.name, e.reason);
    }
}

static void HSDFeedGapCapture(const char *why) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ HSDFeedGapCapture(why); });
        return;
    }
    @try {
        UIWindow *kw = HSDKeyWindow();
        NSMutableArray *cells = [NSMutableArray array];
        if (kw && gFGCellCls) HSDCollectViews(kw, gFGCellCls, cells);
        UIView *cell = nil;
        for (UIView *c in cells) if (!c.isHidden && c.window) { cell = c; break; }
        HSDLog(@"FEEDGAP-CAPTURE begin why=%s keyWindow=%p cellsFound=%lu picked=%p",
               why, (void *)kw, (unsigned long)cells.count, (void *)cell);
        if (!cell) {
            HSDLog(@"FEEDGAP-CAPTURE why=%s: no visible HCCollectionViewCell in key window (adjust fired before cells on screen?)", why);
            HSDFeedGapDiagDump(why);
            return;
        }
        [gFGCaptureCell release]; gFGCaptureCell = [cell retain];
        id curView = HSDFGIvarOrOffset(cell, "currentView", 40);
        [gFGCaptureView release]; gFGCaptureView = [curView retain];
        HSDFeedGapDumpCellState(why, cell);
        HSDFeedGapDiagDump(why);
        // +1s 对同一 cell 再转储一次：抓创建之后是否有改帧（诊断专用单发）。
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            if (gFGCaptureCell) {
                HSDLog(@"FEEDGAP-CAPTURE redump (+1s) for why=%s cell=%p", why, (void *)gFGCaptureCell);
                HSDFeedGapDumpCellState("redump+1s", gFGCaptureCell);
            }
        });
    } @catch (NSException *e) {
        HSDLog(@"FEEDGAP-CAPTURE why=%s EXCEPTION %@ %@", why, e.name, e.reason);
    }
}

static BOOL gFGCaptureEntryDone = NO;
static BOOL gFGCaptureShiftDone = NO;

static void HSDFeedGapNoteAdjustEntry(void) {
    if (gFGCaptureEntryDone) return;
    gFGCaptureEntryDone = YES;
    HSDFeedGapCapture("first-adjust-entry");
}

static void HSDFeedGapNoteShifted(void) {
    if (gFGCaptureShiftDone) return;
    gFGCaptureShiftDone = YES;
    HSDFeedGapCapture("first-shifted");
}

#pragma mark - 调整核（与 v1.8 逐字同口径；v1.10 起每个出口记台账）

static void HSDFeedGapAdjust(id self) {
    HSDFeedGapNoteAdjustEntry();
    const char *code = NULL;
    NSString *detail = nil;
    @try {
        UIView *avatar = (UIView *)HSDFeedGapSubview(self, @"userAvatarView");
        UIView *nameInfo = (UIView *)HSDFeedGapSubview(self, @"nameInfoView");
        NSString *hostCls = NSStringFromClass(object_getClass(self));
        if (!avatar || !nameInfo) {
            code = "REJ_NIL"; detail = [NSString stringWithFormat:@"host=%@ missing=%@", hostCls, !avatar ? @"avatar" : @"nameInfo"];
        } else if (![avatar isKindOfClass:[UIView class]] || ![nameInfo isKindOfClass:[UIView class]]) {
            code = "REJ_NIL"; detail = [NSString stringWithFormat:@"host=%@ notUIView avatar=%@ nameInfo=%@", hostCls,
                                        NSStringFromClass(object_getClass(avatar)), NSStringFromClass(object_getClass(nameInfo))];
        } else if (avatar.isHidden || nameInfo.isHidden) {
            code = "REJ_HIDDEN"; detail = [NSString stringWithFormat:@"host=%@ hidden avatar=%d nameInfo=%d", hostCls,
                                           avatar.isHidden ? 1 : 0, nameInfo.isHidden ? 1 : 0];
        } else if (!avatar.superview || avatar.superview != nameInfo.superview) {
            code = "REJ_SIBLING"; detail = [NSString stringWithFormat:@"host=%@ avatarSuper=%@ nameSuper=%@", hostCls,
                                             avatar.superview ? NSStringFromClass(object_getClass(avatar.superview)) : @"(nil)",
                                             nameInfo.superview ? NSStringFromClass(object_getClass(nameInfo.superview)) : @"(nil)"];
        } else {
            CGRect af = avatar.frame;
            CGRect nf = nameInfo.frame;
            if (af.size.width <= 0 || nf.size.width <= 0 || nf.size.height <= 0) {
                code = "REJ_FRAME"; detail = [NSString stringWithFormat:@"host=%@ avatarFrame=%@ nameFrame=%@", hostCls,
                                               HSDFGFrameStr(af), HSDFGFrameStr(nf)];
            } else {
                CGFloat gap = nf.origin.x - CGRectGetMaxX(af);
                CGFloat delta = HSD_FEEDGAP_TARGET - gap;
                if (!(gap < 4.0 && delta >= 4.0 && delta <= 6.0)) { // 幂等 + 只认 ≈+5 的预期位移
                    code = "REJ_GAP"; detail = [NSString stringWithFormat:@"host=%@ gap=%.2f delta=%.2f", hostCls, gap, delta];
                } else {
                    nf.origin.x = CGRectGetMaxX(af) + HSD_FEEDGAP_TARGET;
                    nf.size.width -= delta; // 右缘保持不变
                    if (nf.size.width <= 0) {
                        code = "REJ_FRAME"; detail = [NSString stringWithFormat:@"host=%@ shrinkWidth<=0 avatarFrame=%@ nameFrame=%@", hostCls,
                                                       HSDFGFrameStr(af), HSDFGFrameStr(nf)];
                    } else {
                        nameInfo.frame = nf;
                        code = "SHIFTED"; detail = [NSString stringWithFormat:@"host=%@ gap=%.2f->7.00", hostCls, gap];
                    }
                }
            }
        }
    } @catch (NSException *e) {
        if (!code) { code = "REJ_FRAME"; detail = [NSString stringWithFormat:@"exception %@ %@", e.name, e.reason]; }
    }
    if (code) HSDFeedGapLedger(code, detail);
    if (code && !strcmp(code, "SHIFTED")) HSDFeedGapNoteShifted();
}

#pragma mark - 触发钩子（v1.8 同口径 + 命中计数）

static void HSD_FeedGap_LayoutSubviews(id self, SEL _cmd) {
    int slot = HSDFeedGapSlotFor(self);
    if (slot >= 0) gFGHitLayout[slot]++;
    IMP orig = (slot >= 0) ? gFeedGapLayoutOrig[slot] : NULL;
    if (orig) ((void (*)(id, SEL))orig)(self, _cmd);
    HSDFeedGapAdjust(self);
}

static void HSD_FeedGap_BindViewModel(id self, SEL _cmd, id vm) {
    int slot = HSDFeedGapSlotFor(self);
    if (slot >= 0) gFGHitBind[slot]++;
    IMP orig = (slot >= 0) ? gFeedGapBindOrig[slot] : NULL;
    if (orig) ((void (*)(id, SEL, id))orig)(self, _cmd, vm);
    HSDFeedGapAdjust(self);
}

static void HSD_FeedGap_SetCurrentVM(id self, SEL _cmd, id vm) {
    int slot = HSDFeedGapSlotFor(self);
    if (slot >= 0) gFGHitVM[slot]++;
    IMP orig = (slot >= 0) ? gFeedGapVMOrig[slot] : NULL;
    if (orig) ((void (*)(id, SEL, id))orig)(self, _cmd, vm);
    HSDFeedGapAdjust(self);
}

// 子视图 setFrame: 钉帧：orig 落帧后，若宿主是 item 类之一，立刻在宿主上
// 跑一次 adjust。宿主不符第一步即返回，除 orig 调用与计数外零副作用。
static void HSD_FeedGap_NameSetFrame(id self, SEL _cmd, CGRect frame) {
    if (gFeedGapNameSetFrameOrig) ((void (*)(id, SEL, CGRect))gFeedGapNameSetFrameOrig)(self, _cmd, frame);
    @try {
        UIView *host = [(UIView *)self superview];
        NSString *other = nil;
        int b = HSDFeedGapHostBucket(host, &other);
        gFGNameSF[b]++;
        if (b == 5 && other) { [gFGNameSFOther release]; gFGNameSFOther = [other retain]; }
        if (host && HSDFeedGapIsItemView(host)) HSDFeedGapAdjust(host);
    } @catch (NSException *e) { (void)e; }
}

static void HSD_FeedGap_AvatarSetFrame(id self, SEL _cmd, CGRect frame) {
    if (gFeedGapAvatarSetFrameOrig) ((void (*)(id, SEL, CGRect))gFeedGapAvatarSetFrameOrig)(self, _cmd, frame);
    @try {
        UIView *host = [(UIView *)self superview];
        NSString *other = nil;
        int b = HSDFeedGapHostBucket(host, &other);
        gFGAvatarSF[b]++;
        if (b == 5 && other) { [gFGAvatarSFOther release]; gFGAvatarSFOther = [other retain]; }
        if (host && HSDFeedGapIsItemView(host)) HSDFeedGapAdjust(host);
    } @catch (NSException *e) { (void)e; }
}

// 包装 cell 的 bindViewModel: 计数钩（Rank 1 相关性检验：IGListKit 的
// 绑定经 ObjC 发给 cell——此钩只计数 + 原样转调，绝不做别的）。
static void HSD_FG_CellBind(id self, SEL _cmd, id vm) {
    gFGCellBindHits++;
    if (gFGCellBindOrig) ((void (*)(id, SEL, id))gFGCellBindOrig)(self, _cmd, vm);
}

#pragma mark - 安装（自报每个钩子的路径/orig/argc）

// 通用单钩安装：类自有定义 → 换 IMP；仅继承 → 取继承实现 + class_addMethod
// 给本类加覆写（父类方法表不动）。返回 orig（失败为 NULL），path 带出路径名。
static IMP HSDFGInstallOne(Class cls, SEL sel, IMP newImp, unsigned expectedArgs, const char *label, const char **pathOut) {
    if (!cls) { *pathOut = "class-nil"; return NULL; }
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) { *pathOut = "missing"; return NULL; }
    if (HSDDirectMethod(cls, sel)) {
        *pathOut = "swap";
        return HSDSwap(cls, sel, newImp, expectedArgs, label);
    }
    IMP orig = class_getMethodImplementation(cls, sel);
    if (!orig) { *pathOut = "no-inherited-impl"; return NULL; }
    const char *types = method_getTypeEncoding(m);
    if (!types) { *pathOut = "no-type-encoding"; return NULL; }
    if (!class_addMethod(cls, sel, newImp, types)) { *pathOut = "addMethod-failed"; return NULL; }
    *pathOut = "addMethod";
    return orig;
}

static void HSDInstallFeedGapForClass(Class cls, int wantSlot) {
    if (!cls) {
        static int sNilLogs = 0;
        if (sNilLogs < 5) { sNilLogs++; HSDFGReport([NSString stringWithFormat:@"slot %s: class NOT FOUND", gFGSlotNames[wantSlot]]); }
        return;
    }
    for (int i = 0; i < gFeedGapCount; i++) if (gFeedGapCls[i] == cls) return; // 幂等：已装
    if (gFeedGapCount >= HSD_FEEDGAP_MAXCLASSES) { HSDFGReport(@"install table full"); return; }
    int slot = gFeedGapCount;
    const char *pL = "?", *pB = "?", *pV = "?";
    IMP lOrig = HSDFGInstallOne(cls, @selector(layoutSubviews), (IMP)HSD_FeedGap_LayoutSubviews, 2, "feedgap", &pL);
    if (!lOrig) { HSDFGReport([NSString stringWithFormat:@"slot %s (%@): layout FAILED path=%s", gFGSlotNames[wantSlot], NSStringFromClass(cls), pL]); return; }
    IMP bOrig = HSDFGInstallOne(cls, NSSelectorFromString(@"bindViewModel:"), (IMP)HSD_FeedGap_BindViewModel, 3, "feedgap-bind", &pB);
    IMP vOrig = HSDFGInstallOne(cls, @selector(setCurrentVM:), (IMP)HSD_FeedGap_SetCurrentVM, 3, "feedgap-vm", &pV);
    unsigned aL = 0, aB = 0, aV = 0;
    Method m;
    if ((m = class_getInstanceMethod(cls, @selector(layoutSubviews)))) aL = method_getNumberOfArguments(m);
    if ((m = class_getInstanceMethod(cls, NSSelectorFromString(@"bindViewModel:")))) aB = method_getNumberOfArguments(m);
    if ((m = class_getInstanceMethod(cls, @selector(setCurrentVM:)))) aV = method_getNumberOfArguments(m);
    gFeedGapCls[slot] = cls;
    gFeedGapLayoutOrig[slot] = lOrig;
    gFeedGapBindOrig[slot] = bOrig;
    gFeedGapVMOrig[slot] = vOrig;
    gFeedGapLayoutAdd[slot] = !strcmp(pL, "addMethod");
    gFeedGapBindAdd[slot] = !strcmp(pB, "addMethod");
    gFeedGapVMAdd[slot] = !strcmp(pV, "addMethod");
    gFeedGapCount++;
    HSDFGReport([NSString stringWithFormat:@"slot %s (%@): layout=%s orig=%p argc=%u | bind=%s orig=%p argc=%u | setVM=%s orig=%p argc=%u",
                 gFGSlotNames[wantSlot], NSStringFromClass(cls),
                 pL, (void *)lOrig, aL, pB, (void *)bOrig, aB, pV, (void *)vOrig, aV]);
}

// 给未覆写 setFrame: 的子视图类加一层覆写：orig = 继承来的实现，类型编码
// 从运行时方法表原样取。类自有 setFrame: 时改走换 IMP（argc 已按 RECON
// 修正为 3——v1.8 的 4 是潜伏 bug）。
static void HSDInstallFeedGapSetFrameHook(Class cls, IMP newImp, IMP *origOut, BOOL *doneFlag, const char *label) {
    if (!cls) { HSDFGReport([NSString stringWithFormat:@"setframe %s: class NOT FOUND", label]); return; }
    if (*doneFlag) return;
    SEL sel = @selector(setFrame:);
    IMP orig = NULL;
    const char *path = "?";
    if (HSDDirectMethod(cls, sel)) {
        orig = HSDSwap(cls, sel, newImp, 3, "feedgap-setframe");
        path = "swap";
        if (!orig) { HSDFGReport([NSString stringWithFormat:@"setframe %s (%@): FAILED path=swap", label, NSStringFromClass(cls)]); return; }
    } else {
        orig = class_getMethodImplementation(cls, sel);
        if (!orig) { HSDFGReport([NSString stringWithFormat:@"setframe %s (%@): FAILED no inherited impl", label, NSStringFromClass(cls)]); return; }
        Method m = class_getInstanceMethod(cls, sel);
        const char *types = m ? method_getTypeEncoding(m) : NULL;
        if (!types) types = "v32@0:8{CGRect={CGPoint=dd}{CGSize=dd}}16";
        if (!class_addMethod(cls, sel, newImp, types)) { HSDFGReport([NSString stringWithFormat:@"setframe %s (%@): FAILED addMethod", label, NSStringFromClass(cls)]); return; }
        path = "addMethod";
    }
    *origOut = orig;
    *doneFlag = YES;
    unsigned argc = 0;
    Method m = class_getInstanceMethod(cls, sel);
    if (m) argc = method_getNumberOfArguments(m);
    HSDFGReport([NSString stringWithFormat:@"setframe %s (%@): path=%s orig=%p argc=%u", label, NSStringFromClass(cls), path, (void *)orig, argc]);
}

static void HSDInstallFeedGapCellHook(void) {
    if (gFGCellHookDone) return;
    gFGCellHookDone = YES;
    Class cls = HPFindClass(@"_TtC4HPUI20HCCollectionViewCell", @"HCCollectionViewCell", @[]);
    gFGCellCls = cls;
    if (!cls) { HSDFGReport(@"CELL HCCollectionViewCell: class NOT FOUND"); return; }
    const char *path = "?";
    IMP orig = HSDFGInstallOne(cls, NSSelectorFromString(@"bindViewModel:"), (IMP)HSD_FG_CellBind, 3, "feedgap-cellbind", &path);
    gFGCellBindOrig = orig;
    unsigned argc = 0;
    Method m = class_getInstanceMethod(cls, NSSelectorFromString(@"bindViewModel:"));
    if (m) argc = method_getNumberOfArguments(m);
    HSDFGReport([NSString stringWithFormat:@"CELL (%@) bindViewModel: path=%s orig=%p argc=%u",
                 NSStringFromClass(cls), path, (void *)orig, argc]);
}

static void HSDInstallFeedGap(void) {
    HSDInstallFeedGapForClass(HPFindClass(@"_TtC13HCBBSBusiness29HCRecommendListThreadItemView", @"HCRecommendListThreadItemView", @[@"ViewModel", @"Presenter"]), 0);
    HSDInstallFeedGapForClass(HPFindClass(@"_TtC13HCBBSBusiness27HCRecommendListGameItemView", @"HCRecommendListGameItemView", @[@"ViewModel", @"Presenter"]), 1);
    HSDInstallFeedGapForClass(HPFindClass(@"_TtC13HCBBSBusiness27HCRecommendListLiveItemView", @"HCRecommendListLiveItemView", @[@"ViewModel", @"Presenter"]), 2);
    HSDInstallFeedGapForClass(HPFindClass(@"_TtC13HCBBSBusiness29HCRecommendListScoreItemAView", @"HCRecommendListScoreItemAView", @[@"ViewModel", @"Presenter"]), 3);
    HSDInstallFeedGapForClass(HPFindClass(@"_TtC13HCBBSBusiness29HCRecommendListScoreItemBView", @"HCRecommendListScoreItemBView", @[@"ViewModel", @"Presenter"]), 4);
    // 子视图 setFrame: 钉帧（须在 item 类登记之后：宿主判据读 gFeedGapCls）
    HSDInstallFeedGapSetFrameHook(HPFindClass(@"_TtC13HCBBSBusiness27HCRecommendListUserNameView", @"HCRecommendListUserNameView", @[@"ViewModel"]),
                                  (IMP)HSD_FeedGap_NameSetFrame, &gFeedGapNameSetFrameOrig, &gFeedGapNameHooked, "name");
    HSDInstallFeedGapSetFrameHook(HPFindClass(@"_TtC15HCBusinessViews20HCUserAvatarViewView", @"HCUserAvatarViewView", @[@"ViewModel"]),
                                  (IMP)HSD_FeedGap_AvatarSetFrame, &gFeedGapAvatarSetFrameOrig, &gFeedGapAvatarHooked, "avatar");
    HSDInstallFeedGapCellHook();
}

#pragma mark - 安装

static BOOL gInstalled = NO;

static void HSDInstall(void) {
    HSDEnsureStart();
    // v1.5 诊断：类解析只在指针变化时记一行（HSDInstall 被启动链反复
    // 调用，逐次全记必刷屏；变化沿即全部信息）。
    static Class sPrevBar = nil, sPrevBtn = nil, sPrevCont = nil;
    if (!gSwiftBarCls) gSwiftBarCls = HPFindClass(@"_TtC4HPUI10HPUITabBar", @"HPUITabBar", @[@"Button", @"Config"]);
    if (!gSwiftBtnCls) gSwiftBtnCls = HPFindClass(@"_TtC4HPUI16HPUITabBarButton", @"HPUITabBarButton", @[]);
    if (!gContainerCls) gContainerCls = HPFindClass(@"HPContainerTabBarViewController", @"HPContainerTabBarViewController", @[]);
    if (gSwiftBarCls != sPrevBar || gSwiftBtnCls != sPrevBtn || gContainerCls != sPrevCont) {
        HSDLog(@"CLASSES barCls=%@ btnCls=%@ containerCls=%@",
               gSwiftBarCls ? NSStringFromClass(gSwiftBarCls) : @"(nil)",
               gSwiftBtnCls ? NSStringFromClass(gSwiftBtnCls) : @"(nil)",
               gContainerCls ? NSStringFromClass(gContainerCls) : @"(nil)");
        sPrevBar = gSwiftBarCls; sPrevBtn = gSwiftBtnCls; sPrevCont = gContainerCls;
    }
    if (gContainerCls) HSDInstallTrio();
    if (gSwiftBarCls) HSDInstallUpdateHook();
    HSDInstallFeedGap(); // v1.3：信息流头像间距修正（独立一节，幂等）

    // v1.5 诊断：回前台时重挂导出按钮（key window 可能已换），沿 v1.1。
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
    HSDEnsureStart();
    HSDLog(@"HPSelfDraw-v1.10 DIAGNOSTIC +load (v1.4 tab fill + v1.8 feedgap instrumented per feedgap-recon2 RECON S2; evidence build)");
    HSDInstall();
    // 主队列起来后走有界启动序列（约 30 秒自停、首填成功即停，见 HSDLaunchStep）；
    // +1.5s / +3.5s 两次单发补装钩与 v1.1 同（均为单发、非周期调度）。
    dispatch_async(dispatch_get_main_queue(), ^{ HSDInstall(); HSDStartLaunchSequence(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HSDInstall(); });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HSDInstall(); HSDEnsureExportButton(); });
}
@end
