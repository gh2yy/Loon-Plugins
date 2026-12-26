// HPSelfDraw-v1.15.m — 喂数版（feed-only）：底层补丁路线的数据面（v125 戳版 + 主程序 4 字节 NOP 专用）
// v1.15 增量（诊断版 DIAGNOSTIC，测试包 v144 专用、非定版；基底 =
//   v1.14 逐字本体，改动只在文末「重按刷新」节 + 本头注 + 安装行
//   注释 + +load 横幅）：v143 真机日志（2026-12-26 09:38 用户导
//   出）一锤定音——每次安装尝试都记 `RETAP install FAILED: no
//   tabBar:didSelectItem: in hierarchy`：v1.13/v1.14 的安装把
//   「继承链上存在 orig IMP」当前提，找不到就整体放弃，钩子根本
//   没装上（v142 同因，只是当时无日志、静默失败；与落点无关）。
//   同一日志另证：dataBarHidden=0（isHidden 门嫌疑正式排除）、
//   数据栏捕获正常、填充健康（updateCalls=3）、funnelCalls=0。
//   本版只修安装 + 加一位运行时探针，其余与 v1.14 逐字不变：
//   ① 安装不再要求 orig：继承链无此方法时（即真机世界）直接
//      class_addMethod 给容器类加上本层（类型编码按协议声明手
//      写 v@:@@），gHasOrig=NO、orig=NULL；addMethod 若报类自
//      有方法表里已存在，则退到对该自有方法直接换 IMP、被换下
//      者即 orig；继承链有 orig 的世界保留 v1.14 全部分支（签名
//      校验 + 自有换 IMP / 继承加层）。失败兜底的不对称只在
//      hasOrig 分支内成立——无 orig 分支里漏斗前置条件不齐时只
//      记日志返回（无 orig 可兜；且 didSelectItem 本是事后通
//      知、不决定选中与否：v143 在全继承链无此方法时切 tab 照
//      常，即为实证）。
//   ② PATCH-ABSENT 口径随之收紧为「全惰性」：锁存时钩子直接
//      返回——漏斗不调、orig 也不调（两个分支同）。理由：补丁
//      不在时原版链（自建栏装配 + 它自己的按钮 target-action）
//      自活，且 v143 已证该方法在继承链上根本不存在——原版世
//      界里系统从不曾向容器递送这个回调；本层方法纵然存在，
//      也只是多一个不作声的通知接收者，而 didSelectItem 无返
//      回值、不参与选中决策（选中由栏/控制器内部机制驱动，
//      全链无实现时切 tab 照常即证），no-op 与不存在等价，不
//      存在「系统期待的通知被吞」一说；反之若在此世界里调漏
//      斗，才会与原链双重驱动选中——那正是要避免的。完整论
//      证见 v1.15/AUDIT.md。
//   ③ 运行时探针（一次性诊断，与导出同生命周期）：安装动作之
//      前先记类级事实——容器超类链、装层前容器类与
//      UITabBarController 对该选择子的 instancesRespondToSelec-
//      tor、继承链 Method 有无（必须装层前捕获，否则本层加上
//      的方法会把读数污染成 1）；容器实例捕获到后记实例级事
//      实——容器 .tabBar（现任系统栏）类名、其 delegate 指针/
//      类名、delegate 是否即容器实例。delegateIsContainer 一
//      位定生死：=1 则本层方法会被栏递送（本层在 +load 期即
//      已加上，早于栏创建与 delegate 赋值）；=0 则递送口在别
//      的对象上，下一案照探针给出的类名改挂点。探针全程
//      @try 包裹、任一环缺位记 n/a 且不锁存，后续调用（安装
//      重试/导出快照/钩子首入）自动补记，捕获即锁存、之后空
//      转。探针不新增任何调度点。
//   ④ 落点（漏斗头 didClickedWithButton:）、hidden 归位读数、
//      诊断节、喂数本体、图标 25x25、间距节与 v1.14 逐字不变。
// v1.12 增量（对 v1.11 的唯一改动：底栏图标再缩小一点，用户定版 v140
//   后反馈图标略大）：填充时 item 图标目标尺寸 28x28pt → 25x25pt
//   （HSDResize28 改 HSDResize25，普通图/选中图同口径）；标题、标题
//   色、间距节、填充逻辑全部与 v1.11 逐字不变，文字大小不动。
// v1.11 增量（对 v1.8 的改动只有间距节：守卫按 v1.10 诊断日志实证
//   修正 + 覆盖面补齐到五个 item 类；底栏喂数本体与 v1.4 逐字不变）：
//   v1.10 诊断版真机日志（2026-12-25 18:23 用户导出）定案——触发点
//   全线存活（Thread bind=4、layout=4、两子视图 setFrame: 宿主=
//   Thread 各 4 次，setVM=0），类认定无误（活 cell 的 currentView
//   即 HCRecommendListThreadItemView）；活帧与静态估值不同：
//   nameInfoView.x = 48.3（suit 现算），实测 gap = 48.3 − 48 =
//   0.31pt。台账 16 次尝试 SHIFTED=0：REJ_GAP=13 全部卡在旧守卫
//   的位移窗 [4,6]——从 0.31 到 7 需位移 6.69，被窗误杀；
//   REJ_FRAME=3 是创建瞬间 name 帧未就绪的正确拒绝。新守卫：
//   gap ≥ 6.5 视为已达标 no-op；否则 delta = 7 − gap，仅当
//   delta ≤ 12 且收窄后宽度 ≥ 100pt 才整帧写入（右缘不动），其余
//   静默跳过；修后 gap ≈ 7，后续触发天然幂等。覆盖面：Thread/
//   Game/Live 之外补 ScoreItemA/ScoreItemB（v1.10 已证同构、同属
//   性同宿主判据，日志场次未出场而已）；setFrame: 直换分支
//   expectedArgs 4 → 3（沿用 v1.10 修掉的潜伏 bug）。干净版：无
//   日志、无捕获、无导出按钮、无新增定时器——v1.10 诊断版偶发闪
//   退的那一整面（日志/捕获/悬浮按钮）在本版根本不存在。
// v1.8 增量（对 v1.4 的唯一改动：信息流头像间距节换触发点，底栏喂数
//   本体与 v1.4 逐字不变；本版按用户指定基于 v1.4 分叉，不含 v1.6 的
//   标题门修复与 v1.7 的图标去底）：v1.3 起的间距修正只钩三个 item
//   view 的 layoutSubviews，真机三版（v133/v134/v135 截图）gap 恒为
//   2pt、从未生效。二进制复核（v1.8/AUDIT.md）：nameInfoView 的帧只在
//   item view 的 initWithFrame: 构建序列里写；bindViewModel: 本体与
//   layoutSubviews 本体都不写子视图帧，直接 setFrame: 写子视图帧也不
//   触发父视图 layoutSubviews——单点钩 layoutSubviews 等不到帧就绪后
//   的触发。v1.8 保留原修正逻辑与守卫（gap<4 且位移∈[4,6] 才钉到
//   7pt、右缘不动），触发点改为四路：item view 的 bindViewModel: 与
//   setCurrentVM: 之后、HCRecommendListUserNameView 的 setFrame: 本身
//   （宿主须为三个 item 类之一）、HCUserAvatarViewView 的 setFrame:
//   之后，外加原 layoutSubviews 钩子兜底。子视图两钩为类自身覆写
//   （class_addMethod + 继承实现作 orig），不动 UIView 父类表；无日
//   志、无定时器、无 UI 新增，纪律沿 v1.2/v1.4。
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
//   把 title/image/selectedImage 写进各子 VC 的 tabBarItem（图缩 25x25pt、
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
//   逻辑、无 HPSceneBridge、无文件 I/O、无剪贴板、无常驻定时器。
// 纯运行时 swizzle（method_setImplementation，沿 v0.1 的 HSDSwap 风格），
//   无 substrate 依赖。本文件按 MRC 编写。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <string.h>

#pragma mark - 计时（仅供落定/启动窗判据；v1.2 起无任何日志设施）

static CFAbsoluteTime gStartAbs = 0;

static void HSDEnsureStart(void) {
    if (!gStartAbs) gStartAbs = CFAbsoluteTimeGetCurrent();
}

static double HSDElapsed(void) {
    HSDEnsureStart();
    return (double)(CFAbsoluteTimeGetCurrent() - gStartAbs);
}

#pragma mark - 诊断核心（v1.14 诊断版新增；沿 v1.5/v1.10 图样，下一版整体删除）
// 内存日志（仅进程内累积，无文件 I/O、无 NSLog 镜像）+ 悬浮导出按钮
// →剪贴板。本节只为重按链取证：HSDLog 的调用点全部落在文末「重按
// 刷新」节、updateButton 捕获口的一行标注与本节自身（安装/导出）。
// 导出按钮的在位维护借道既有启动序列步（HSDLaunchStep 内一呼）与回
// 前台通知（HSDInstall 内注册一次），不新增任何定时器/周期调度。

static NSMutableString *gLog = nil;          // 进程内单例，永不释放（MRC 下刻意）
static long gSeq = 0;

// 重按链仪表（本节与文末重按节共用）：updateButton 总命中数与「漏斗
// 调用后首达」标注旗（漏斗调用前置位，updateButton 首达时消费并记
// 一行——漏斗链是否真跑到逐按钮 updateButton 的直接证据）。
static long gUpdateCalls = 0;
static BOOL gFunnelNotePending = NO;

static void HSDLog(NSString *fmt, ...) {
    if (!gLog) gLog = [[NSMutableString alloc] init];
    va_list ap; va_start(ap, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    @synchronized (gLog) {
        [gLog appendFormat:@"[#%ld +%.2fs] %@\n", ++gSeq, HSDElapsed(), msg];
    }
    [msg release];
}

static UIWindow *HSDKeyWindow(void) {
    UIWindow *kw = nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) if (w.isKeyWindow) { kw = w; break; }
    if (!kw) kw = [UIApplication sharedApplication].windows.lastObject;
    return kw;
}

// 重按链状态快照（定义在文末「重按刷新」节；导出时先打一份最新版）。
static void HSDRetapDiagDump(const char *why);

#pragma mark - 导出按钮（唯一新增 UI，沿 v1.10 原样）

@interface HPSDExportHandler : NSObject
@property (nonatomic, assign) UIButton *btn;
- (void)onExport:(UIButton *)sender;
@end

static HPSDExportHandler *gExportHandler = nil;

@implementation HPSDExportHandler
- (void)onExport:(UIButton *)sender {
    HSDRetapDiagDump("export"); // 先把重按链最新状态打进日志再复制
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

// plain UIButton 直接挂 key window：不建覆盖窗口、不加全屏视图，按钮
// 以外区域触摸与它无关。key window 变了就摘旧挂新，同一 window 里绝
// 不重复加。（沿 v1.10）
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

#pragma mark - 换 IMP 工具（沿 v0.1/v0.5 HSDSwap）

// 类/方法不存在或（expectedArgs 非 0 时）参数个数不符，一律静默跳过；返回原 IMP。
static IMP HSDSwap(Class cls, SEL sel, IMP newImp, unsigned expectedArgs, const char *label) {
    (void)label; // v1.1 仅用于日志标签，v1.2 无日志，保留形参维持调用点不变
    if (!cls) return NULL;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return NULL;
    unsigned argc = method_getNumberOfArguments(m);
    if (expectedArgs && argc != expectedArgs) return NULL;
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
// 只原样转调 orig（v1.1 的日志已删）。VO/VOI 形态的参数即自建栏实例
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

static HSDTrioEntry *HSDFindTrio(SEL cmd) {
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
    
    if (e && e->orig) ((void (*)(id, SEL))e->orig)(self, _cmd);
}
static BOOL HSD_Trio_B0(id self, SEL _cmd) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    BOOL r = e && e->orig ? ((BOOL (*)(id, SEL))e->orig)(self, _cmd) : YES;
    
    return r;
}
static void HSD_Trio_VI(id self, SEL _cmd, NSInteger a) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    
    if (e && e->orig) ((void (*)(id, SEL, NSInteger))e->orig)(self, _cmd, a);
}
static BOOL HSD_Trio_BI(id self, SEL _cmd, NSInteger a) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    BOOL r = e && e->orig ? ((BOOL (*)(id, SEL, NSInteger))e->orig)(self, _cmd, a) : YES;
    
    return r;
}
static void HSD_Trio_VO(id self, SEL _cmd, id a) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    
    HSDCaptureFromTrio(a);
    if (e && e->orig) ((void (*)(id, SEL, id))e->orig)(self, _cmd, a);
}
static BOOL HSD_Trio_BO(id self, SEL _cmd, id a) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    BOOL r = e && e->orig ? ((BOOL (*)(id, SEL, id))e->orig)(self, _cmd, a) : YES;
    
    HSDCaptureFromTrio(a);
    return r;
}
static void HSD_Trio_VOI(id self, SEL _cmd, id a, NSInteger b) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    
    HSDCaptureFromTrio(a);
    if (e && e->orig) ((void (*)(id, SEL, id, NSInteger))e->orig)(self, _cmd, a, b);
}
static BOOL HSD_Trio_BOI(id self, SEL _cmd, id a, NSInteger b) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    BOOL r = e && e->orig ? ((BOOL (*)(id, SEL, id, NSInteger))e->orig)(self, _cmd, a, b) : YES;
    
    HSDCaptureFromTrio(a);
    return r;
}
static void HSD_Trio_VII(id self, SEL _cmd, NSInteger a, NSInteger b) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    
    if (e && e->orig) ((void (*)(id, SEL, NSInteger, NSInteger))e->orig)(self, _cmd, a, b);
}
static BOOL HSD_Trio_BII(id self, SEL _cmd, NSInteger a, NSInteger b) {
    HSDTrioEntry *e = HSDFindTrio(_cmd);
    BOOL r = e && e->orig ? ((BOOL (*)(id, SEL, NSInteger, NSInteger))e->orig)(self, _cmd, a, b) : YES;
    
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
        if (!m) {  continue; }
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
            
            if (ret) free(ret);
            continue;
        }
        // 先登记条目再换 IMP：万一换 IMP 的瞬间就有调用进来，IMP 查表能找到条目。
        HSDTrioEntry *e = &gTrio[gTrioCount];
        e->sel = sel; e->kind = kind; e->orig = NULL;
        gTrioCount++;
        IMP orig = HSDSwap(gContainerCls, sel, HSDTrioIMPForKind(kind), 0, "trio");
        e->orig = orig;
        if (!orig) gTrioCount--; // 换 IMP 失败：撤销登记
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
    return YES;
}

#pragma mark - 数据栏指针捕获（updateButton 接收者为主、三件套参数为辅）

// 记下数据来源栏：同一实例重复到达直接返回；指针变了 = 虎扑重建了
// 自建栏（深浅切换整栏重造，RECON3 Q1），换用新栏（填充由调用方/去抖
// 链随后触发；此处只在「已有旧栏」时才算重建，首捕获不算）。这就是
// 无轮询下的重建侦测：重建后的新栏必然经 updateButton 轮次或三件套
// 参数到达本函数，指针比对即判据，不需要任何周期性检查。
static void HSDNoteDataBar(id bar, const char *src) {
    (void)src; // v1.1 仅用于日志来源标记，v1.2 无日志，保留形参维持调用点不变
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
    }
}

// （v1.0 曾有的第三条捕获路径——按 RECON3 全局量 VA 0x104f489e0 直读
// 容器属性偏移兜底找指针——已在 v1.1 整段删除：那是两级未验证的裸指针
// 解引用，落在开场窗口执行，@try/@catch 兜不住 EXC_BAD_ACCESS，是
// v1.0「首次进入闪退」的独立嫌疑。数据栏指针只保留上面两条已验证
// 路径：updateButton 接收者、三件套 VO/VOI 参数。）

#pragma mark - 标题色（沿 v0.9 HSDApplyColors 口径：只写标题色、不碰背景）
// 数据口：数据栏按钮的 normalTitleColor / highlightTitleColor（v0.1 已验证
// 的访问器），以 idx 0 为准；其余按钮逐个用 isEqual: 核对（v1.1 只记
// 日志，v1.2 静默，口径不变：一律以 idx 0 为准）。落点：新建
// UITabBarAppearance，只给 stacked / inline / compactInline 三套布局
// 外观写 normal/selected 标题文字色——绝不调任何 configure*Background；
// standardAppearance 与 scrollEdgeAppearance 共用同一实例，另把系统栏
// tintColor 设为 highlight 色。图标不设 iconColor（原图 AlwaysOriginal，
// 颜色自带）。任一环缺失整段静默跳过，绝不猜色。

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
    if (!stockBar || btns.count == 0) return;
    UIColor *normalColor = (UIColor *)HPGetObj(btns[0], @"normalTitleColor");
    UIColor *selectedColor = (UIColor *)HPGetObj(btns[0], @"highlightTitleColor");
    if (!normalColor || !selectedColor) return;
    Class appCls = NSClassFromString(@"UITabBarAppearance");
    if (!appCls) return;
    id appearance = [[appCls alloc] init];
    BOOL ok = HSDConfigLayoutAppearance(HPGetObj(appearance, @"stackedLayoutAppearance"), normalColor, selectedColor)
           && HSDConfigLayoutAppearance(HPGetObj(appearance, @"inlineLayoutAppearance"), normalColor, selectedColor)
           && HSDConfigLayoutAppearance(HPGetObj(appearance, @"compactInlineLayoutAppearance"), normalColor, selectedColor);
    if (!ok) {
        [appearance release];
        return;
    }
    stockBar.standardAppearance = appearance;
    stockBar.scrollEdgeAppearance = appearance;
    stockBar.tintColor = selectedColor;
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
    if (tintMatch && appMatch) return;
    if (!gDataBar) return;
    if (retriesLeft <= 0) return;
    HSDApplyColors(bar, HSDSortedButtons(gDataBar));
    int newGen = gColorGen;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        HSDColorReadback(newGen, retriesLeft - 1);
    });
}

#pragma mark - 填充（数据栏按钮 → 系统栏 item；幂等）

// 源图是 144x144px@1x（=144pt），不缩直接塞进 item 会撑爆；统一缩到 25x25pt、
// 按屏幕 scale 出图，渲染模式钉 AlwaysOriginal（沿 v0.9；v1.12 由 28 改 25）。
static UIImage *HSDResize25(UIImage *src) {
    if (!src || src.size.width <= 0 || src.size.height <= 0) return nil;
    CGSize sz = CGSizeMake(25, 25);
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.scale = [UIScreen mainScreen].scale;
    fmt.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:sz format:fmt];
    UIImage *out = [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        (void)ctx;
        [src drawInRect:CGRectMake(0, 0, 25, 25)];
    }];
    [renderer release];
    if (!out) return nil;
    return [out imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
}

// 一次填充尝试（本体；异常包裹见下方 HSDAttemptFill）。顺序：
// PATCH ABSENT 守卫 → 落定期推迟 → 数据就绪检查 → 签名幂等 →
// 写 VC item → 标题色 → 排有界颜色回读。
// 任何前置不过都静默返回，绝不半写。
// 【v1.0 定案】本体绝不直写系统栏 items/selectedItem——控制器托管的
// UITabBar 禁止外部改它的 items，v1.0 的 stockBar.items = … 抛
// NSException「Directly modifying a tab bar managed by a tab bar
// controller is not allowed.」（v1.0 真机日志逐 tick 实录），且该行在
// HSDApplyColors 之前，异常一抛颜色永远到不了——蓝色即由此来。
static void HSDAttemptFillBody(const char *via) {
    (void)via; // v1.1 仅用于日志来源标记，v1.2 无日志，保留形参维持调用点不变
    if (gPatchAbsent) return; // 锁存：补丁不在，永不写
    if (!HSDEnsureContainer() || !gDataBar) return;
    UITabBar *stockBar = gContainer.tabBar;
    if (!stockBar) return;
    // PATCH ABSENT 守卫：现任 tabBar 若仍是自建栏，说明装配没被掐断、
    // 底层补丁不在这个包里——置位锁存并永久停喂。
    if (gSwiftBarCls && [stockBar isKindOfClass:gSwiftBarCls]) {
        gPatchAbsent = YES;
        return;
    }
    // 落定期推迟：重建事务未落定前不写（钩子路径的调度本身已按落定
    // 延迟，这里是双保险；启动序列在窗口内会再试）。
    if (gSettleMode && HSDElapsed() < gSettleDeadline) return;
    NSArray *vcs = gContainer.viewControllers;
    NSArray *btns = HSDSortedButtons(gDataBar);
    NSUInteger n = vcs.count;
    if (n == 0 || btns.count < n) return;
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
    if (!allReady) return;
    if (gLastFillSig && [sig isEqualToString:gLastFillSig]) return; // 幂等：数据未变，不重复写
    // 写各子 VC 的 tabBarItem——v1.1 唯一的 item 写入面（沿 v0.6–v0.9
    // 已验证口径）。系统栏 items/selectedItem 绝不直设（见函数头定案）。
    NSUInteger written = 0;
    for (NSUInteger i = 0; i < n; i++) {
        UIViewController *vc = vcs[i];
        UITabBarItem *item = vc.tabBarItem;
        UIView *btn = btns[i];
        NSString *title = HPGetObj(btn, @"title");
        UIImage *rN = HSDResize25((UIImage *)HPGetObj(btn, @"normalImage"));
        UIImage *rH = HSDResize25((UIImage *)HPGetObj(btn, @"hightlightImage"));
        if (item) {
            if (title) item.title = title;
            if (rN) item.image = rN;
            if (rH) item.selectedImage = rH;
            written++;
        }
    }
    if (written != n) return;
    HSDApplyColors(stockBar, btns);
    [gLastFillSig release];
    gLastFillSig = [sig copy];
    gSettleMode = NO; // 本次填充即落定后的重填（或普通填充），落定模式服务完毕
    // （v1.1 的 SYNC 回读是纯遥测——只读 items 数记日志、无任何功能分支
    // 依赖它——随日志设施一并删除。）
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
    if (gHealPending || gHealRetries >= 8) return;
    gHealPending = YES;
    gHealRetries++;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        gHealPending = NO;
        HSDAttemptFill("heal");
    });
}

// 填充入口：全程 @try/@catch。喂数链里的任何 NSException 一律静默
// 吞掉并降级为不填——绝不许把 App 带崩（v1.0 的钩子路径无包裹，异常
// 直达未捕获即闪退）。注：EXC_BAD_ACCESS 类硬信号 catch 不住，那一类
// 靠删除裸指针路径（v1.1 ②）本身解决。
static void HSDAttemptFill(const char *via) {
    @try {
        HSDAttemptFillBody(via);
    } @catch (NSException *e) {
        (void)e; // 静默降级（v1.2 无日志）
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

static void HSD_UpdateButton(id self, SEL _cmd, id btn, BOOL selected) {
    if (gOrigUpdateButton) ((void (*)(id, SEL, id, BOOL))gOrigUpdateButton)(self, _cmd, btn, selected);
    // v1.14 诊断（仅计数与标注，行为与 v1.12 逐字不变）：漏斗调用后
    // 首达的一次带 afterFunnel=1——漏斗链真跑到逐按钮 updateButton
    // 的直接证据（见诊断核心节的 gFunnelNotePending）。
    gUpdateCalls++;
    HSDLog(@"UPDATE total=%ld btn=%p selected=%d afterFunnel=%d",
           gUpdateCalls, (void *)btn, selected ? 1 : 0, gFunnelNotePending ? 1 : 0);
    if (gFunnelNotePending) gFunnelNotePending = NO;
    HSDNoteDataBar(self, "update");
    HSDScheduleFill();
}

static void HSDInstallUpdateHook(void) {
    if (gUpdateHookInstalled) return;
    if (!gSwiftBarCls) return;
    // v1.4 卫生：锁存 gUpdateHookInstalled 改到校验与换 IMP 全部成功
    // 之后才置位（v1.3 及以前在校验前先置位，早期瞬时失败会把钩子
    // 永久锁死、后续 HSDInstall 一律空转——EMPTYBAR-RECON Q1 指出）。
    SEL sel = NSSelectorFromString(@"updateButtonWithButton:selected:");
    Class defCls = HSDFindDefiningClass(gSwiftBarCls, sel, [UITabBar class]);
    if (!defCls) return;
    Method m = class_getInstanceMethod(defCls, sel);
    unsigned argc = method_getNumberOfArguments(m);
    char *rt = method_copyReturnType(m);
    int a1 = -1, a2 = -1;
    if (argc >= 3) { char *t = method_copyArgumentType(m, 2); a1 = HSDClassifyType(t); free(t); }
    if (argc >= 4) { char *t = method_copyArgumentType(m, 3); a2 = HSDClassifyType(t); free(t); }
    BOOL sigOK = (argc == 4 && a1 == 1 && a2 == 0 && rt && strcmp(rt, "v") == 0);
    if (rt) free(rt);
    if (!sigOK) return;
    gOrigUpdateButton = HSDSwap(defCls, sel, (IMP)HSD_UpdateButton, 4, "update-button");
    if (gOrigUpdateButton) gUpdateHookInstalled = YES;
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
        (void)e; // 静默（v1.2 无日志）
    }
    HSDEnsureExportButton(); // v1.14 诊断：启动窗内顺带确保导出按钮在位（幂等，沿 v1.10）
    if (gLastFillSig || HSDElapsed() >= 30.0 || ++gLaunchSteps > 120) {
        gLaunchDone = YES; // 成功即停 / 到点自停：不再调度下一步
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

#pragma mark - 信息流头像间距修正（v1.3 新增；v1.8 改为多点钉帧；v1.11 守卫按实证修正 + 五类全覆盖；与底栏喂数完全独立）
// RECON 定案（~/workspace/hupu-feed-spacing/RECON.md）：信息流作者行是
// 纯 frame 布局——nameInfoView 的 x 由 suit VM 帧数据决定，静态设计值
// gap = 2pt（16 边距 + 32 头像 + 2），详情页同结构为 7pt；v1.10 真机
// 日志实测活帧 nameInfoView.x = 48.3，实测 gap = 0.31pt（suit 现算，
// 与静态估值不同——守卫必须按活帧口径设计，见下）。本节把五个
// 信息流 item view 的 gap 钉到 7pt：
//   nameInfoView.x := userAvatarView.maxX + 7，宽度同量收窄，右缘不动。
// 类与属性（二进制 __objc_classlist 逐项核对，v1.3 构建时复核）：
//   HCRecommendListThreadItemView / HCRecommendListGameItemView /
//   HCRecommendListLiveItemView / HCRecommendListScoreItemAView /
//   HCRecommendListScoreItemBView 五者都有同名同型的
//   userAvatarView : HCUserAvatarViewView 与
//   nameInfoView : HCRecommendListUserNameView（属性 + 同名 ivar 并存）。
// 子视图解析：属性 getter 优先，同名 ivar 兜底（object_getIvar）。
// 守卫（任一不过即静默 no-op，帧原样）：
//   - 两子视图须同为 UIView、同属一个父视图、均未 hidden、帧尺寸为正；
//   - gap ≥ 6.5pt 视为已达标（含修后状态）直接放行——幂等在此保证，
//     上游将来把 gap 改宽本节自动失效；
//   - 否则 delta = 7 − gap，仅当 delta ≤ 12pt 且收窄后 nameInfoView
//     宽度仍 ≥ 100pt 才动手（v1.11 口径：真机实测 gap = 0.31 →
//     delta = 6.69；v1.3–v1.10 的 [4,6] 位移窗正是误杀点，已废弃）。
//     位移过大（异常帧/重用中途态）一律不碰。
// 帧写全程一帧整写（先算完再赋值），不存在半写状态。
//
// v1.8 改动（v1.3/v1.4 的 layoutSubviews 单点钩子在真机上无可见效果，
// 2026-12-25 二进制复核定案，见 v1.8/AUDIT.md）：
//   - nameInfoView 的帧只在 item view 的 initWithFrame: 构建序列里写
//     （该函数体内有成串 setFrame: 调用）；item view 的 bindViewModel:
//     本体与 layoutSubviews 本体都不写子视图帧（layoutSubviews 只同步
//     背景渐变层的帧）。v1.3 的假设「layoutSubviews 在每次帧赋值后都
//     运行」对直接 setFrame: 写子视图帧不成立——写子视图帧既不触发
//     父视图 layoutSubviews，item view 自身 bounds 不变时也没有新的
//     layout 遍；钩子即使命中也是在帧就绪之前，于是调整永不生效。
//   - v1.8 改为多点钉帧（修正逻辑与守卫与 v1.3 逐字同口径，只换触发点）：
//     ① item view（×3）的 bindViewModel: 与 setCurrentVM: 之后——数据
//        绑定是创建之后最晚的数据面传递，届时双帧已定；
//     ② HCRecommendListUserNameView 的 setFrame: 本身——谁写、什么时候
//        写都当场钉（父视图须为五个 item 类之一才动手，否则原样放行，
//        详情页等其他宿主不受影响）；
//     ③ HCUserAvatarViewView 的 setFrame: 之后——创建序列里两个子视图
//        谁后落帧，都会触发对兄弟视图的钉帧，覆盖写序不确定性；
//     ④ item view（×3）的 layoutSubviews 之后（v1.3 原钩子保留作兜底）。
//   - ②③ 是给子视图类自身加覆写（class_addMethod + 继承来的 UIView
//     实现作 orig），只作用于这两个类的实例，绝不动 UIView 父类表；
//     钉帧时 adjust 会再写一次 nameInfoView.frame，递归进入 ② 时 gap
//     已 = 7 被守卫拒绝，深度 ≤ 2。
// 本节无日志、无定时器、无 UI 新增，全程 @try/@catch 静默兜底。

#define HSD_FEEDGAP_TARGET 7.0
#define HSD_FEEDGAP_MAXCLASSES 5

static Class gFeedGapCls[HSD_FEEDGAP_MAXCLASSES];
static IMP gFeedGapLayoutOrig[HSD_FEEDGAP_MAXCLASSES];
static IMP gFeedGapBindOrig[HSD_FEEDGAP_MAXCLASSES];
static IMP gFeedGapVMOrig[HSD_FEEDGAP_MAXCLASSES];
static int gFeedGapCount = 0;

static IMP gFeedGapNameSetFrameOrig = NULL;
static IMP gFeedGapAvatarSetFrameOrig = NULL;
static BOOL gFeedGapNameHooked = NO;
static BOOL gFeedGapAvatarHooked = NO;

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

// 属性 getter 优先、同名 ivar 兜底；任一路径异常/缺失返回 nil。
static id HSDFeedGapSubview(id obj, NSString *name) {
    id v = HPGetObj(obj, name);
    if (v) return v;
    if (!obj) return nil;
    Ivar iv = class_getInstanceVariable(object_getClass(obj), [name UTF8String]);
    if (!iv) return nil;
    return object_getIvar(obj, iv);
}

static void HSDFeedGapAdjust(id self) {
    @try {
        UIView *avatar = (UIView *)HSDFeedGapSubview(self, @"userAvatarView");
        UIView *nameInfo = (UIView *)HSDFeedGapSubview(self, @"nameInfoView");
        if (!avatar || !nameInfo) return;
        if (![avatar isKindOfClass:[UIView class]] || ![nameInfo isKindOfClass:[UIView class]]) return;
        if (avatar.isHidden || nameInfo.isHidden) return;
        if (!avatar.superview || avatar.superview != nameInfo.superview) return;
        CGRect af = avatar.frame;
        CGRect nf = nameInfo.frame;
        if (af.size.width <= 0 || nf.size.width <= 0 || nf.size.height <= 0) return;
        CGFloat gap = nf.origin.x - CGRectGetMaxX(af);
        if (gap >= 6.5) return; // 已达标（含修后 gap ≈ 7）：幂等 no-op
        CGFloat delta = HSD_FEEDGAP_TARGET - gap;
        if (!(delta > 0 && delta <= 12.0)) return; // 位移异常（重用中途态等）不碰
        nf.origin.x = CGRectGetMaxX(af) + HSD_FEEDGAP_TARGET;
        nf.size.width -= delta; // 右缘保持不变
        if (nf.size.width < 100.0) return; // 收窄后过窄则不写
        nameInfo.frame = nf;
    } @catch (NSException *e) {
        (void)e; // 静默：帧未写或已整帧写完，不存在半写状态
    }
}

static void HSD_FeedGap_LayoutSubviews(id self, SEL _cmd) {
    int slot = HSDFeedGapSlotFor(self);
    IMP orig = (slot >= 0) ? gFeedGapLayoutOrig[slot] : NULL;
    if (orig) ((void (*)(id, SEL))orig)(self, _cmd);
    HSDFeedGapAdjust(self);
}

static void HSD_FeedGap_BindViewModel(id self, SEL _cmd, id vm) {
    int slot = HSDFeedGapSlotFor(self);
    IMP orig = (slot >= 0) ? gFeedGapBindOrig[slot] : NULL;
    if (orig) ((void (*)(id, SEL, id))orig)(self, _cmd, vm);
    HSDFeedGapAdjust(self);
}

static void HSD_FeedGap_SetCurrentVM(id self, SEL _cmd, id vm) {
    int slot = HSDFeedGapSlotFor(self);
    IMP orig = (slot >= 0) ? gFeedGapVMOrig[slot] : NULL;
    if (orig) ((void (*)(id, SEL, id))orig)(self, _cmd, vm);
    HSDFeedGapAdjust(self);
}

// 子视图 setFrame: 钉帧：orig 落帧后，若宿主是五个 item view 之一，
// 立刻在宿主上跑一次 adjust。宿主不符（详情页/评论区等其他用法）
// 第一步即返回，除 orig 调用外零副作用。
static void HSD_FeedGap_NameSetFrame(id self, SEL _cmd, CGRect frame) {
    if (gFeedGapNameSetFrameOrig) ((void (*)(id, SEL, CGRect))gFeedGapNameSetFrameOrig)(self, _cmd, frame);
    @try {
        UIView *host = [(UIView *)self superview];
        if (host && HSDFeedGapIsItemView(host)) HSDFeedGapAdjust(host);
    } @catch (NSException *e) { (void)e; }
}

static void HSD_FeedGap_AvatarSetFrame(id self, SEL _cmd, CGRect frame) {
    if (gFeedGapAvatarSetFrameOrig) ((void (*)(id, SEL, CGRect))gFeedGapAvatarSetFrameOrig)(self, _cmd, frame);
    @try {
        UIView *host = [(UIView *)self superview];
        if (host && HSDFeedGapIsItemView(host)) HSDFeedGapAdjust(host);
    } @catch (NSException *e) { (void)e; }
}

// 给未覆写 setFrame: 的子视图类加一层覆写：orig = 继承来的实现，
// 类型编码从运行时方法表原样取。类自有 setFrame: 时改走换 IMP。
static void HSDInstallFeedGapSetFrameHook(Class cls, IMP newImp, IMP *origOut, BOOL *doneFlag) {
    if (!cls || *doneFlag) return;
    SEL sel = @selector(setFrame:);
    IMP orig = NULL;
    if (HSDDirectMethod(cls, sel)) {
        orig = HSDSwap(cls, sel, newImp, 3, "feedgap-setframe"); // argc=3（v1.10 修掉的潜伏 bug：v1.8 误写 4）
        if (!orig) return;
    } else {
        orig = class_getMethodImplementation(cls, sel);
        if (!orig) return;
        Method m = class_getInstanceMethod(cls, sel);
        const char *types = m ? method_getTypeEncoding(m) : NULL;
        if (!types) types = "v32@0:8{CGRect={CGPoint=dd}{CGSize=dd}}16";
        if (!class_addMethod(cls, sel, newImp, types)) return;
    }
    *origOut = orig;
    *doneFlag = YES;
}

static void HSDInstallFeedGapForClass(Class cls) {
    if (!cls) return;
    for (int i = 0; i < gFeedGapCount; i++) if (gFeedGapCls[i] == cls) return; // 幂等：已装
    if (gFeedGapCount >= HSD_FEEDGAP_MAXCLASSES) return;
    int slot = gFeedGapCount;
    // 1) layoutSubviews（v1.3 原钩子，保留作兜底）
    SEL lsSel = @selector(layoutSubviews);
    IMP lOrig = NULL;
    if (HSDDirectMethod(cls, lsSel)) {
        // 类自有 layoutSubviews（如 Thread）：换 IMP，orig 即其原实现。
        lOrig = HSDSwap(cls, lsSel, (IMP)HSD_FeedGap_LayoutSubviews, 2, "feedgap");
        if (!lOrig) return;
    } else {
        // 类未覆写（如 Game/Live）：先取继承来的实现，再给类自身加一层
        // 覆写（IMP 内转调该实现，等价 super）。父类方法表不动。
        lOrig = class_getMethodImplementation(cls, lsSel);
        if (!lOrig) return;
        if (!class_addMethod(cls, lsSel, (IMP)HSD_FeedGap_LayoutSubviews, "v@:")) return;
    }
    // 2) bindViewModel: / setCurrentVM:（三类均自有定义，只走换 IMP；
    //    非自有则跳过该钩子，绝不误改父类方法表）
    IMP bOrig = NULL, vOrig = NULL;
    SEL bSel = NSSelectorFromString(@"bindViewModel:");
    if (HSDDirectMethod(cls, bSel)) bOrig = HSDSwap(cls, bSel, (IMP)HSD_FeedGap_BindViewModel, 3, "feedgap-bind");
    SEL vSel = @selector(setCurrentVM:);
    if (HSDDirectMethod(cls, vSel)) vOrig = HSDSwap(cls, vSel, (IMP)HSD_FeedGap_SetCurrentVM, 3, "feedgap-vm");
    gFeedGapCls[slot] = cls;
    gFeedGapLayoutOrig[slot] = lOrig;
    gFeedGapBindOrig[slot] = bOrig;
    gFeedGapVMOrig[slot] = vOrig;
    gFeedGapCount++;
}

static void HSDInstallFeedGap(void) {
    HSDInstallFeedGapForClass(HPFindClass(@"_TtC13HCBBSBusiness29HCRecommendListThreadItemView", @"HCRecommendListThreadItemView", @[@"ViewModel", @"Presenter"]));
    HSDInstallFeedGapForClass(HPFindClass(@"_TtC13HCBBSBusiness27HCRecommendListGameItemView", @"HCRecommendListGameItemView", @[@"ViewModel", @"Presenter"]));
    HSDInstallFeedGapForClass(HPFindClass(@"_TtC13HCBBSBusiness27HCRecommendListLiveItemView", @"HCRecommendListLiveItemView", @[@"ViewModel", @"Presenter"]));
    HSDInstallFeedGapForClass(HPFindClass(@"_TtC13HCBBSBusiness29HCRecommendListScoreItemAView", @"HCRecommendListScoreItemAView", @[@"ViewModel", @"Presenter"]));
    HSDInstallFeedGapForClass(HPFindClass(@"_TtC13HCBBSBusiness29HCRecommendListScoreItemBView", @"HCRecommendListScoreItemBView", @[@"ViewModel", @"Presenter"]));
    // 子视图 setFrame: 钉帧（须在 item 类登记之后：宿主判据读 gFeedGapCls）
    HSDInstallFeedGapSetFrameHook(HPFindClass(@"_TtC13HCBBSBusiness27HCRecommendListUserNameView", @"HCRecommendListUserNameView", @[@"ViewModel"]),
                                  (IMP)HSD_FeedGap_NameSetFrame, &gFeedGapNameSetFrameOrig, &gFeedGapNameHooked);
    HSDInstallFeedGapSetFrameHook(HPFindClass(@"_TtC15HCBusinessViews20HCUserAvatarViewView", @"HCUserAvatarViewView", @[@"ViewModel"]),
                                  (IMP)HSD_FeedGap_AvatarSetFrame, &gFeedGapAvatarSetFrameOrig, &gFeedGapAvatarHooked);
}

#pragma mark - 重按刷新（v1.14 新增、v1.15 修安装+加探针；漏斗重入，与喂数/间距两节独立）
// RECON-DIANPING 定案（retap-recon/RECON-DIANPING.md）：三家同构——
// 检测点都在「选择回调内比对已选状态」，刷新落点都是 App 现成函数；
// 点评/知乎的共同形态是点选原样进 App 自己的点击漏斗头，检测与刷新
// 全在漏斗内部。本节落点 = 孤儿栏的漏斗头
// -[HPUITabBar didClickedWithButton:]（IMP 0x10201c63c），入参为被
// 点序号的按钮（HSDSortedButtons 排序取 index，与填充同一枚举口
// 径；按钮 tag 即序号，RECON 已证漏斗以 button.tag 取 index）。漏
// 斗内部 will → shoule（容器实现恒真）→ [容器 setSelectedIndex:] →
// 逐按钮 updateButtonWithButton:selected: → hp_tabbar:didSelectedAt:
// （同序号比对 + isHidden 门 + 簿记回写）→ Presenter
// checkRefreshSubViewController（0.4s 防抖）→ 当前页 beginRefreshing
// （回顶 + MJRefresh 头刷新），全是虎扑原函数，本节一行刷新逻辑都
// 不重写、不记任何自有序号状态。
// v1.15 修订（v143 真机日志定案，见文件头注）：v1.13/v1.14 的安装
// 把「继承链上存在 orig IMP」当前提——真机上该方法在容器继承链里
// 根本不存在（class_getInstanceMethod 返回 NULL），安装每次都在
// 同一处整体放弃，钩子从未装上。本版安装改三分支（见
// HSDInstallRetap）：有 orig 的世界保留 v1.14 全部分支与不对称兜
// 底；无 orig 的世界直接 class_addMethod 加层（无 orig 可兜，漏
// 斗前置不齐时只记日志返回）；addMethod 报自有已存在则退到直接
// 换 IMP。另加一位运行时探针（HSDRetapProbe）把仅剩的递送未知
// 数（系统栏的 delegate 到底是谁）与本版同机收口。
// orig 不对称（刻意，且只在 hasOrig 分支内成立）：正常路径不调
// orig IMP——漏斗内的 setSelectedIndex: 就是原版的选中处理（原版
// 里点选根本不经 didSelectItem 的 UIKit 递送，按钮 target-action
// 直进漏斗），再叠 orig 等于双重选中处理；知乎 v4.14 的成功形态
// 同理（路由进漏斗即替代原点选处理，而非叠加）。orig 只作失败兜
// 底：数据栏未捕获 / 序号解不出（NSNotFound）或越界 / 按钮数不
// 足 / 漏斗选择子不存在——任一成立且 hasOrig 时才跑 orig，保证
// 一次点选永远有完整的 UIKit 选中处理；无 orig 时同条件只记日志
// 返回——didSelectItem 是事后通知、无返回值、不决定选中与否
// （v143 全链无实现时切 tab 照常工作即实证），缺它不缺选中。若
// 漏斗已被调用却异常中断，则两个分支都不补 orig（半程状态上再
// 叠一遍 UIKit 处理风险更大），只记日志。
// hidden 归位：漏斗调用前先读 gDataBar.hidden 记日志，再置 NO。
// did 的 isHidden 门读的正是入参栏（RECON 全解码定案）；v143 真
// 机日志 dataBarHidden=0 已证本机该值本就是 NO、此嫌疑排除——读
// 数与归位保留（零成本、且把原版「发出点选的栏在岗可见」这一状
// 态前提原样还给孤儿栏），归位仍是全文件唯一写 hidden 的地方
// （基底禁区的定点豁免，审计单独列明）；写的是数据栏，不是容器
// 现任的系统栏。
// PATCH-ABSENT 口径（v1.15 收紧为全惰性）：守卫锁存 = 底层补丁
// 不在、原版链（自建栏装配 + 它自己的按钮 target-action）自
// 活——本层整体 inert：不调漏斗（原链自己会喊），也不调 orig
// （无论 hasOrig 与否），进入即记一行日志直接返回。论证：v143
// 已证该方法在容器继承链上不存在，原版世界里系统从不向容器递
// 送此回调；本层方法纵然在场，也只是多一个不作声的通知接收
// 者——didSelectItem 无返回值、不参与选中决策（选中由栏/控制
// 器内部机制驱动），no-op 与不存在等价，不存在「系统期待的通
// 知被吞」；真正要防的是在此世界里调漏斗造成的双重驱动，故全
// 惰性。填充本体的守卫代码逐字未动（在 diff 之外）；锁存由填
// 充本体置位，启动序列的填充尝试先于任何用户点选，时序足够。
// 完整论证见 v1.15/AUDIT.md。
// 无递归：漏斗全链（RECON 全解码）从不回调 tabBar:didSelectItem:；
// 本层调 orig 走存储的函数指针、调漏斗走 msgSend 直调、探针的调
// 用图（HSDEnsureContainer/HSDFindContainer/HSDLog 与运行时查
// 询）不含本钩子，均无选择子自调。安装幂等：自 IMP 预检防自换
// 自；gRetapInstalled 锁存只在全部成功后置位，HSDInstall 多次调
// 用天然幂等；探针有自己的双锁存、与安装锁存独立。
// 触发纯度：tabBar:didSelectItem: 是 UIKit 的用户点选入口，程序化
// 切 tab/深链 selectTabTo: 不经此路；程序化切 tab 后容器记录序号
// 仍可能差一次，下一次重按被 did 比对吞掉、再按自愈（与记录 ivar
// -1 初值的冷启首按记账同理，RECON 口径）。

static IMP gRetapOrig = NULL;
static BOOL gHasOrig = NO; // v1.15：orig 是否存在与 orig 指针分开记（无 orig 世界里指针恒 NULL 是正常态）
static BOOL gRetapInstalled = NO;
static long gFunnelCalls = 0;

// 探针锁存与装层前读数（v1.15 新增）：类级读数必须在首次安装动作
// 之前捕获——本层一旦加上方法，容器类的 instancesRespondToSelec-
// tor 就会被污染成 1，事后无从分辨「本来有」还是「我加上去的」。
// HSDInstallRetap 的第一行就是探针，时序上保证这一点。
static BOOL gProbeClassDone = NO;
static BOOL gProbeInstDone = NO;
static BOOL gProbeClsResponds = NO;     // 装层前：容器类（含继承）是否响应 didSelectItem
static BOOL gProbeTbcResponds = NO;     // 装层前：UITabBarController 是否响应 didSelectItem
static BOOL gProbeHierarchyMethod = NO; // 装层前：继承链上是否存在该方法的 Method

// 运行时探针（v1.15 新增，一次性诊断）：类级事实（容器超类链 +
// 装层前 responds/Method 读数）与实例级事实（容器实例、现任系统
// 栏、其 delegate 的类名与同一性）各捕获一次即锁存；任一环缺位
// （类未解析/容器未捕获）记 n/a 且不锁存，由后续调用（安装重试/
// 导出快照/钩子首入）自动补记。全程 @try 包裹、失败只记日志，绝
// 不影响安装与钩子本体；不新增任何调度点。
static void HSDRetapProbe(const char *why) {
    @try {
        SEL sel = @selector(tabBar:didSelectItem:);
        if (!gProbeClassDone) {
            if (!gContainerCls) {
                HSDLog(@"RETAP-PROBE why=%s class=n/a (container class nil)", why);
            } else {
                NSMutableString *chain = [NSMutableString string];
                Class c = gContainerCls;
                for (int depth = 0; c && depth < 16; depth++) { // 封顶防环
                    if (depth) [chain appendString:@">"];
                    [chain appendString:NSStringFromClass(c)];
                    c = class_getSuperclass(c);
                }
                gProbeClsResponds = [gContainerCls instancesRespondToSelector:sel];
                Class tbc = objc_getClass("UITabBarController");
                gProbeTbcResponds = tbc ? [tbc instancesRespondToSelector:sel] : NO;
                gProbeHierarchyMethod = (class_getInstanceMethod(gContainerCls, sel) != NULL);
                gProbeClassDone = YES;
                HSDLog(@"RETAP-PROBE why=%s class chain=%@ clsRespondsPre=%d tbcRespondsPre=%d hierarchyMethod=%d",
                       why, chain, gProbeClsResponds ? 1 : 0, gProbeTbcResponds ? 1 : 0,
                       gProbeHierarchyMethod ? 1 : 0);
            }
        }
        if (!gProbeInstDone) {
            if (HSDEnsureContainer() && gContainer) {
                UITabBar *stockBar = gContainer.tabBar;
                id delegate = stockBar ? stockBar.delegate : nil;
                gProbeInstDone = YES;
                HSDLog(@"RETAP-PROBE why=%s inst container=%p stockBar=%p stockBarCls=%@ delegate=%p delegateCls=%@ delegateIsContainer=%d",
                       why, (void *)gContainer, (void *)stockBar,
                       stockBar ? NSStringFromClass([stockBar class]) : @"n/a",
                       (void *)delegate,
                       delegate ? NSStringFromClass([delegate class]) : @"n/a",
                       (delegate && delegate == (id)gContainer) ? 1 : 0);
            } else {
                HSDLog(@"RETAP-PROBE why=%s inst=n/a (container not captured yet)", why);
            }
        }
    } @catch (NSException *e) {
        HSDLog(@"RETAP-PROBE why=%s exception name=%@ reason=%@", why, e.name, e.reason);
    }
}

// 导出前/诊断读数：重按链当前状态一行打进日志（先补探针，保证导
// 出里必有探针行）。
static void HSDRetapDiagDump(const char *why) {
    HSDRetapProbe(why);
    HSDLog(@"RETAP-DIAG why=%s installed=%d hasOrig=%d orig=%p patchAbsent=%d dataBar=%p dataBarHidden=%d funnelCalls=%ld updateCalls=%ld probeClass=%d probeInst=%d",
           why, gRetapInstalled ? 1 : 0, gHasOrig ? 1 : 0, (void *)gRetapOrig, gPatchAbsent ? 1 : 0,
           (void *)gDataBar, gDataBar ? (gDataBar.hidden ? 1 : 0) : -1,
           gFunnelCalls, gUpdateCalls, gProbeClassDone ? 1 : 0, gProbeInstDone ? 1 : 0);
}

static void HSD_TabBar_DidSelectItem(id self, SEL _cmd, UITabBar *tabBar, UITabBarItem *item) {
    HSDRetapProbe("entry"); // 探针补捕获（全锁存后为空转）；探针自带 @try，先于本体执行
    BOOL funnelCalled = NO;
    BOOL funnelAttempted = NO;
    const char *skip = NULL;
    NSInteger index = NSNotFound;
    @try {
        if (gPatchAbsent) {
            skip = "patchAbsent-inert"; // 补丁不在、原链自活：本层全惰性（见节头），下方直接返回
        } else if (!tabBar || !item) {
            skip = "nil-arg";
        } else if (!gDataBar) {
            skip = "no-data-bar";
        } else {
            // 序号取自被点 item 本身（勿事后读控制器当前选中序号：
            // 重按时它不变、语义不是「被点的是哪个」，RECON 口径）。
            NSArray *items = tabBar.items;
            if (items) index = (NSInteger)[items indexOfObject:item];
            if (index == NSNotFound) {
                // 兜底：按各子 VC 的 tabBarItem 同一性比对。
                NSArray *vcs = [(UITabBarController *)self viewControllers];
                for (NSUInteger i = 0; i < vcs.count; i++) {
                    if (((UIViewController *)vcs[i]).tabBarItem == item) { index = (NSInteger)i; break; }
                }
            }
            if (index == NSNotFound) {
                skip = "index-notfound";
            } else if (items && index >= (NSInteger)items.count) {
                skip = "index-oob";
            } else {
                NSArray *btns = HSDSortedButtons(gDataBar);
                if (index >= (NSInteger)btns.count) {
                    skip = "button-oob";
                } else {
                    UIView *button = (UIView *)btns[index];
                    SEL funnelSel = NSSelectorFromString(@"didClickedWithButton:");
                    if (![gDataBar respondsToSelector:funnelSel]) {
                        skip = "funnel-absent";
                    } else {
                        BOOL hiddenPre = gDataBar.hidden;
                        HSDLog(@"RETAP entry idx=%ld item=%p dataBar=%p hiddenPre=%d btn=%p btnTag=%ld btnCount=%lu -> FUNNEL didClickedWithButton:",
                               (long)index, (void *)item, (void *)gDataBar, hiddenPre ? 1 : 0,
                               (void *)button, (long)button.tag, (unsigned long)btns.count);
                        gDataBar.hidden = NO; // 定点豁免：孤儿栏 hidden 归位（见节头）
                        gFunnelNotePending = YES;
                        funnelAttempted = YES;
                        ((void (*)(id, SEL, id))objc_msgSend)(gDataBar, funnelSel, button);
                        funnelCalled = YES;
                        gFunnelCalls++;
                        HSDLog(@"RETAP idx=%ld funnel returned (funnelCalls=%ld)", (long)index, gFunnelCalls);
                    }
                }
            }
        }
    } @catch (NSException *e) {
        HSDLog(@"RETAP exception idx=%ld name=%@ reason=%@ funnelAttempted=%d",
               (long)index, e.name, e.reason, funnelAttempted ? 1 : 0);
    }
    if (funnelCalled) return;
    if (funnelAttempted) {
        // 漏斗已进入却未返回：半程状态上不叠 orig，只记日志（见节头）。
        HSDLog(@"RETAP idx=%ld funnel attempted but did not return; NO orig fallback", (long)index);
        return;
    }
    if (gPatchAbsent) {
        // 全惰性（v1.15）：漏斗不调、orig 也不调，直接返回（论证见节头）。
        HSDLog(@"RETAP entry idx=%ld item=%p action=inert reason=patchAbsent (no funnel, no orig)",
               (long)index, (void *)item);
        return;
    }
    if (gHasOrig && gRetapOrig) {
        HSDLog(@"RETAP entry idx=%ld item=%p dataBar=%p action=fallback-orig reason=%s",
               (long)index, (void *)item, (void *)gDataBar, skip ? skip : "?");
        ((void (*)(id, SEL, id, id))gRetapOrig)(self, _cmd, tabBar, item);
    } else {
        // 无 orig 可兜（真机世界）：只记日志返回。didSelectItem 是
        // 事后通知、不决定选中与否，缺它不缺选中（见节头）。
        HSDLog(@"RETAP entry idx=%ld item=%p dataBar=%p action=fallback-none reason=%s (no orig in hierarchy; notification-only method, selection not gated here)",
               (long)index, (void *)item, (void *)gDataBar, skip ? skip : "?");
    }
}

static void HSDInstallRetap(void) {
    HSDRetapProbe("install"); // 先探针后安装：类级读数必须是装层前的（见探针节头）
    if (gRetapInstalled) return;
    if (!gContainerCls) { HSDLog(@"RETAP install: container class nil, deferred"); return; }
    SEL sel = @selector(tabBar:didSelectItem:);
    // 防自换自：方法若已是本层 IMP（重复安装的异常路径），orig 与
    // hasOrig 必然已在首装流程里存好，直接锁存返回，绝不把自己当
    // orig 再换一次。
    Method dm = HSDDirectMethod(gContainerCls, sel);
    if (dm && method_getImplementation(dm) == (IMP)HSD_TabBar_DidSelectItem) {
        gRetapInstalled = YES;
        HSDLog(@"RETAP install: already layered (self-IMP pre-check), hasOrig=%d orig=%p", gHasOrig ? 1 : 0, (void *)gRetapOrig);
        return;
    }
    Method m = class_getInstanceMethod(gContainerCls, sel);
    IMP orig = NULL;
    BOOL hasOrig = NO;
    const char *path = "?";
    if (m) {
        // 分支 A：继承链上有现成实现（v143 真机世界里不存在，保留
        // v1.14 全部分支）。签名校验（argc==4、两参皆对象、返回
        // void）全过才接。
        unsigned argc = method_getNumberOfArguments(m);
        char *rt = method_copyReturnType(m);
        int a1 = -1, a2 = -1;
        if (argc >= 3) { char *t = method_copyArgumentType(m, 2); a1 = HSDClassifyType(t); free(t); }
        if (argc >= 4) { char *t = method_copyArgumentType(m, 3); a2 = HSDClassifyType(t); free(t); }
        BOOL sigOK = (argc == 4 && a1 == 1 && a2 == 1 && rt && strcmp(rt, "v") == 0);
        if (rt) free(rt);
        if (!sigOK) { HSDLog(@"RETAP install FAILED: signature argc=%u a1=%d a2=%d", argc, a1, a2); return; }
        if (dm) {
            // 容器自有定义：直接换 IMP，作用域仅限容器类自有方法表。
            orig = HSDSwap(gContainerCls, sel, (IMP)HSD_TabBar_DidSelectItem, 4, "retap");
            path = "swap";
            if (!orig || orig == (IMP)HSD_TabBar_DidSelectItem) { HSDLog(@"RETAP install FAILED: swap orig=%p", (void *)orig); return; }
        } else {
            // 只有继承实现：给容器类加一层覆写，orig = 继承来的实
            // 现；父类方法表不动。
            orig = class_getMethodImplementation(gContainerCls, sel);
            if (!orig) { HSDLog(@"RETAP install FAILED: no inherited impl"); return; }
            const char *types = method_getTypeEncoding(m);
            if (!types) types = "v@:@@";
            if (!class_addMethod(gContainerCls, sel, (IMP)HSD_TabBar_DidSelectItem, types)) { HSDLog(@"RETAP install FAILED: class_addMethod (orig branch)"); return; }
            path = "addMethod-orig";
        }
        hasOrig = YES;
    } else {
        // 分支 B（v143 真机定案的世界）：继承链上根本没有这个方
        // 法——不等 orig，直接给容器类加上本层。类型编码按
        // UITabBarDelegate 协议声明手写 v@:@@（void + self + _cmd
        // + 两个对象参数）。本层 IMP 的函数签名与之逐项同构。
        if (class_addMethod(gContainerCls, sel, (IMP)HSD_TabBar_DidSelectItem, "v@:@@")) {
            path = "addMethod-noorig";
        } else {
            // addMethod 报「类自有方法表里已存在」：退到对该自有
            // 方法直接换 IMP，被换下来的实现即 orig。
            Method dm2 = HSDDirectMethod(gContainerCls, sel);
            if (!dm2) { HSDLog(@"RETAP install FAILED: addMethod-noorig failed and no direct method to swizzle"); return; }
            orig = method_setImplementation(dm2, (IMP)HSD_TabBar_DidSelectItem);
            if (!orig || orig == (IMP)HSD_TabBar_DidSelectItem) { HSDLog(@"RETAP install FAILED: addfail-swizzle orig=%p", (void *)orig); return; }
            hasOrig = YES;
            path = "addfail-swizzle";
        }
    }
    gRetapOrig = orig;
    gHasOrig = hasOrig;
    gRetapInstalled = YES; // 锁存最后置位：任一环失败可被后续 HSDInstall 重试
    HSDLog(@"RETAP install OK path=%s hasOrig=%d orig=%p container=%@", path, hasOrig ? 1 : 0, (void *)orig, NSStringFromClass(gContainerCls));
}

#pragma mark - 安装

static BOOL gInstalled = NO;

static void HSDInstall(void) {
    HSDEnsureStart();
    if (!gSwiftBarCls) gSwiftBarCls = HPFindClass(@"_TtC4HPUI10HPUITabBar", @"HPUITabBar", @[@"Button", @"Config"]);
    if (!gSwiftBtnCls) gSwiftBtnCls = HPFindClass(@"_TtC4HPUI16HPUITabBarButton", @"HPUITabBarButton", @[]);
    if (!gContainerCls) gContainerCls = HPFindClass(@"HPContainerTabBarViewController", @"HPContainerTabBarViewController", @[]);
    if (gContainerCls) HSDInstallTrio();
    if (gContainerCls) HSDInstallRetap(); // v1.14 新增、v1.15 修安装+加探针：重按刷新漏斗重入（独立一节，幂等；须在类解析后）
    if (gSwiftBarCls) HSDInstallUpdateHook();
    HSDInstallFeedGap(); // v1.3 新增 / v1.8 多点钉帧 / v1.11 守卫修正+五类：信息流头像间距修正（独立一节，幂等）
    // v1.14 诊断：回前台时重挂导出按钮（key window 可能已换），沿 v1.10。
    static BOOL sExportObsAdded = NO;
    if (!sExportObsAdded) {
        sExportObsAdded = YES;
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
            object:nil queue:[NSOperationQueue mainQueue]
            usingBlock:^(NSNotification *note) { (void)note; HSDEnsureExportButton(); }];
    }
    if (!gInstalled && gSwiftBarCls && gContainerCls) gInstalled = YES;
}

@interface HPSDLoader : NSObject
@end
@implementation HPSDLoader
+ (void)load {
    HSDEnsureStart();
    HSDLog(@"HPSelfDraw-v1.15 DIAGNOSTIC +load (v1.14 base + no-orig retap install + runtime probe; test build, NOT a final)");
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
