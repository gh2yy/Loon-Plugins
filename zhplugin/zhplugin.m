// zhplugin.m — 知乎 11.15.0 插件合集（2026-11-26）
// 同一个 dylib 两项功能，各有独立开关（设置页 contactsCellInfo 行正上方连插行）：
//   1) 液态玻璃底部导航（正式版）：探针已验真（总闸 = 宿主
//      UIDesignRequiresCompatibility，删键的 A/B 包真机实测胶囊成
//      真玻璃），本轮探针整段退场、换正式导航：原栏 ZHTabBarNew
//      摘除保留，插件在窗口底部自建悬浮玻璃胶囊导航，只留首页/我的两
//      入口——玻璃面沿用 SJJ 全序列（ZPGlassView 旗标门控 +
//      zpUpdateMaterial: 公开通道自装、空身入树、host 容器 index 0
//      垫底、样式先钉），按钮数据从原栏 item 抄（图标/头像/标题/
//      字体/色值），点击回原栏真实点选链 didClickTabBarItem:，选
//      中透镜由既有 select/unselect 钩子驱动滑动。玻璃关时还原原
//      栏、移除自建栏。
//   2) 纯黑背景：夜间模式下整体画布背景改纯黑 #000000（仿 WCBlack 路线，但走知乎主题发色点）
//
// 玻璃导航口径（正式版，2026-11-26 晚）：
//   已定案前提（勿再验证）：知乎玻璃不渲染的总闸是宿主 Info.plist
//   的 UIDesignRequiresCompatibility（App 级 UI 兼容模式）——只删
//   此键的 A/B 包真机实测：同一只 SJJ 序列胶囊立即成真玻璃、折射
//   身后内容。构造（SJJ 全序列）与成品 SDK 戳修正（27.2）均保留。
//   导航形态（用户 2026-11-26 16:09 拍板）：原栏整体隐藏、插件自
//   建一套液态玻璃底部导航，只保留首页/我的两入口（照虎扑
//   HPGlassBar v5 模式：按钮数据复制 + 几何全自定 + 点击回原链）。
//     ①原栏：玻璃开 → 出生钩在入窗同一轮摘除（removeFromSuperview）
//       并由插件强引用保留作数据源（v3.3）；玻璃关 → 按记录的原父
//       视图/位次放回、hidden=NO，并把自建栏移出窗口。
//     ②自建栏：透明 host 容器挂当前 keyWindow，底部居中贴底（底
//       边距屏幕底部 8pt，v3.2 起，参照微博悬浮栏），尺寸由两槽
//       决定：槽宽 86、栏高 58、两侧内边距 10 → 192×58。host 子
//       视图序：玻璃容器（index 0）
//       → 两按钮；容器 = UIVisualEffectView + UIGlassContainer-
//       Effect（spacing 2.0，v3.1 起），其 contentView 内依次是
//       玻璃面 → 选中透镜（容器类取不到时回落玻璃面/透镜直挂
//       host 的旧形态）。玻璃面/透镜均为 ZPGlassView（SJJ 序
//       列：空身入树、先钉 overrideUserInterfaceStyle 跟知乎夜间
//       模式、Regular、无 tint、zpUpdateMaterial: 装入）。
//     ③按钮数据：从原栏可见 item 视图抄——首页取 iconImageView
//       的图与 titleLable 的文/字体/色；我的优先 avatarImageView
//       的头像图（圆形）。槽位按 model.identifier 定（0=首页、
//       5=我的，取不到回落可见序首/尾）。每轮维护同步当前图与色
//       （原栏选中态/主题变化后图色随之变，两态图标自动跟随）。
//     ④点击：回原栏真实点选链——静态实证 itemControlClick 的链
//       是 [item.delegate didClickTabBarItem:item.model]，delegate
//       即原栏本人；自建按钮点击同调 [bar didClickTabBarItem:model]
//       （登录拦截、delegate 切换、model selected 更新全在原链内）。
//     ⑤选中与透镜：选中态读 item 的 themeSelected；既有 select/
//       unselect/setItems/主题/layout 钩子触发下一拍维护，透镜
//       滑到选中槽，按钮选中态同步。维护幂等：hidden 同步
//       / frame 变更才写 / 已在位不重排 / effect 为 nil 才装。
//   v3.1（真机反馈两修）：①冷启直达——建成前 apply 若发现 item
//     未就绪，不再干等事件：以 0.1s 一拍、最长约 3s 快重试（外加
//     安装后一只启动清扫链在窗口树里找栏），item 视图一就绪立即
//     建栏、按原栏当前选中态无动画落位透镜、隐藏原栏；按钮内容
//     （头像等异步资源）仍每轮同步补齐、不作建栏前置。点选钩子
//     只负责建成后的切换。②动效弹性——玻璃面与透镜同入一只
//     UIGlassContainerEffect（spacing 2.0）聚合：透镜位移只由弹
//     簧（0.5s / damping 0.75）驱动 center，移动中的形变由容器
//     morph 承担（灵动来自系统能力本身，不在玻璃视图上叠手工
//     拉伸 transform），以「目标槽位」记忆防维护轮次反复重启弹
//     簧；两 effect 保持 interactive=YES；按钮按压时图标缩
//     0.9、松开弹簧回弹，用户点选驱动的选中切换时图标做一次
//     1.15 弹簧弹跳（冷启首落位不弹；图标是普通 UIImageView、
//     不进玻璃合成，与容器形变不冲突）。
//   v3.2（真机反馈三修）：①冷启闪原栏——v3.1 是「数据就绪才隐
//     藏原栏」，就绪前原栏先露 1–2 秒再被换掉；改原栏出生即藏：
//     didMoveToWindow 钩子在栏入窗同一轮（首帧绘制前）就置
//     hidden=YES（ZHNavPreHideBar，记 kNavPreHideKey 认领这次隐
//     藏），apply 首触与启动清扫发现栏时同口径补藏；建栏流程不
//     变（数据就绪才建）；兜底——重试窗口（约 3s）内始终没建成
//     则在重试链到顶时恢复 hidden=NO，绝不让用户无栏可用（知乎
//     自己藏的栏不认领、不恢复）。②弹簧动效消失——审计定案见
//     PATCH_NOTES v3.2：透镜几何收敛为单一写者 ZHNavDriveLens
//     （首落位/弹簧/空闲校正全经它），在途标记 kNavLensAnimKey
//     期间维护轮次零触碰透镜几何，动画 completion 清标记并补排
//     一轮核对；空闲轮次发现 frame 与目标偏差 >0.5pt 才直写校
//     正（自愈）。弹簧改回写 frame（与 v3.0 已验可见的写形一
//     致），容器 morph 保留。③栏太高太浮——栏高 64→54（透镜内
//     缩 (6,6) → 74×42、按钮图标框 24pt、排布收紧），底边距由
//     「安全区底+12」改贴底：胶囊底边距屏幕底部 8pt（参照微博
//     悬浮栏：高约 52、底边几乎贴着小横条上方）。
//   v3.3（真机反馈两修 + 方向修正）：①冷启仍见切换过程——两个时
//     机缺口：藏栏出生钩装在 +1s 延迟段、原栏启动早期已出生扑空；
//     胶囊又要等 item 数据全齐才肯建、中间空窗。用户拍板方向修
//     正：不再「藏」原栏——出生钩提前到 +load 期装（只此一只钩
//     子，其余底栏段仍延迟），钩子在入窗同一轮直接摘除原栏并由
//     插件强引用保留作数据源、记其原父视图与子视图位次；删认领
//     旗与「3 秒未建成自动还原」兜底（不再复活原栏）；知乎重建
//     新原栏实例时出生钩同口径摘除并换保留引用。玻璃关时按记录
//     放回并 hidden=NO、自建栏移出，开关语义完整。②胶囊先到位：
//     原栏一被发现即建并显示胶囊（几何现行规格），槽位以
//     identifier 0/5 双双命中为「识别」；未识别先按可见序占位映
//     射、按钮禁用（userInteractionEnabled=NO），识别完成即启用，
//     数据后续每轮同步补齐/纠正；重试到顶仍无 item 就留空槽胶囊
//     在位、不复活原栏。③栏高 54→58（透镜内缩 (6,6) → 74×46、按
//     钮图标 y 6→8 / 标题 y 33→37）。
//   v3.4（真机反馈单修）：栏高 58→62（58 版仍觉不够、用户拍板直
//     接推到 62）。透镜内缩 (6,6) 不变 → 74×50、按钮图标 y 8→10 /
//     标题 y 37→41；总宽 192、槽宽 86、底边距 8 不变，自建栏
//     frame y = 956−8−62 = 886。其余逐字未动。
//   v3.5（真机反馈单修）：栏高 62→72（62 版仍觉不够、再往上调
//     10）。透镜内缩 (6,6) 不变 → 74×60、按钮图标 y 10→15 /
//     标题 y 41→46；总宽 192、槽宽 86、底边距 8 不变，自建栏
//     frame y = 956−8−72 = 876。其余逐字未动。
//   v3.6（口径纠正版）：用户所指「高度」实为整栏距屏幕底部的
//     距离、非栏高——v3.4/v3.5 两版误读只涨栏高。本版定案：栏高
//     回到 62（透镜内缩 (6,6) → 74×50、按钮图标 y 15→10 / 标题
//     y 46→41，即 v3.4 排布），底边距 8→15（整栏上抬 7）；总宽
//     192、槽宽 86 不变，自建栏 frame y = 956−15−62 = 879。
//     其余逐字未动。
//   v3.7（真机反馈单修）：底边距 15→23（整栏再往上抬 8）。栏高
//     62、透镜 74×50、按钮排布全不变，自建栏 frame y =
//     956−23−62 = 871。其余逐字未动。
//   v3.8（真机反馈单修）：按钮内图标与文字间隔 7→3（微博式收
//     紧排布）：图标 y 10→11、标题 y 41→38，整组在 62 高内垂直
//     居中（上下边距同为 11）。栏高、底边距 23、透镜全不变。
//     其余逐字未动。
//   v3.9（修已知边界：二级页自建栏不消失、压住答案页自带底
//     栏）：知乎原栏显隐信号静态定案——总漏斗是控制器
//     ZHInitialTabBarController 的 -showTabBar:animated:（反汇
//     编实证：navigationController:willShow:animated: 里
//     needHideTabBar: 命中即 showTabBar:NO animated:YES；
//     showTabBar: 内先 [tabBar setHidden:!show] 再
//     setIsTabBarShown:，随后 animate 块调
//     updateTabBarShownState 切 tabbarHiddenConstraint——约束
//     只管内容区停靠，栏本体的显隐就是 setHidden:）。原栏被摘
//     除不在层级内，但控制器对它的 setHidden: 照常发（方法调
//     用与在不在树无关）。故给 ZHTabBarNew 加 setHidden: 覆盖
//     （class_addMethod，super 钉父类链 IMP，同 layoutSubviews
//     铁律）：记录跟随状态（值/来源/计数），玻璃开时同轮把自
//     建 host 的 hidden 对齐（host 隐藏即不显形、也不吃触摸），
//     并排一轮 apply 对账；ZHLayoutGlassNav 每轮再以原栏当前
//     hidden 实值对账 host.hidden（实值为准、自愈任何漏记）。
//     转场不另做动画：知乎对原栏本体也是即时置 hidden（动画
//     只在内容区约束上），同轮对齐即同语义。几何与形态全保
//     v3.8 定档（栏 192×62、底边距 23、透镜 74×50、间距 3）。
//   诊断「玻璃导航」块：自建栏 frame、玻璃子树全量（背板在不
//   在）、原栏 hidden、当前选中项、effect 通道计数与 bg 写入记
//   录（保留探针时代的取证字段）。
//   v3.10（去掉压在导航栏区域的浮动推广横幅）：用户 2026-11-27
//     07:56 截图实证——首页底部一条蓝色浮动推广横幅（文案「是
//     我！我想给…一个见面礼」，服务端下发）原浮在原栏上方，原
//     栏摘除后掉到屏幕底部与自建胶囊重叠打架。用户拍板遍历普
//     查、同类全去。静态普查定案（详见 PATCH_NOTES v3.10 段）：
//     这类横幅是「应用内推广通知」（InAppNotification /
//     PromoReach）一家——服务端下发 icon+文案+链接，经请求漏斗
//     取回后以独立窗口贴底展示：
//       · 请求漏斗：ZHFloatNoticeManager 的 getFloatNotice… 四
//         方法（ObjC 侧，+shareManager 单例）；
//       · 模块漏斗：ZHInAppNotificationModuleAPI 的
//         getFloatNoticeView… 三方法 + showFloatNoticeView… 一
//         方法（模块系统按名调用，故二进制内无直接 xref）；
//       · 展示漏斗：ZHFloatNoticeView（UIWindow 子类，
//         +noticeView 以应用窗口 bounds+状态栏高建窗、
//         setWindowLevel:，show/showUpAnimation 贴底升起，
//         shouldDownToUpAnimate/swipeDown: 均证贴底）与 Swift
//         FloatNoticeView / FloatNewNoticeView（同模块新实现，
//         父类 ZHPromoWindow 亦 UIWindow，bindWithTitle:icon:
//         nightIcon:content:buttonText: + show）。
//     拦法（新段4，ZPInstall 内独立安装、与玻璃开关无关、常开）：
//     上述请求/模块方法一律换成空转实现（不调原实现、不触发完
//     成回调——回调不来即无物可展示、无状态待清理），三只窗口
//     的 show/makeKeyAndVisible/makeVisible 换成空转 + 顺手
//     hidden=YES。同轮生效、无巡逻。每次拦截按「类 名」计数，
//     诊断尾部新增「横幅拦截」块（各类计数 + 合计）供核对覆盖
//     面。不动：ZHPromoWindow 基类本身（其另一子类是等级引导
//     弹窗 LevelGuideAlertView，不属横幅）、二级页自带底栏、页
//     内 inline 推广卡、居中弹窗、功能性小窗（音频/视频 PiP）。
//   v3.11（横幅拦截补漏：段4 提前到 +load + 三窗 setHidden:
//     兜底）：v3.10 真机实测未命中——用户 2026-11-27 11:33 诊
//     断：段4 已装=YES、13 点计数全 0，而蓝色横幅（与 07:56
//     截图同一条）本进程内确实在首页出现过。逐段反汇编定案
//     （详见 PATCH_NOTES v3.11 段）：横幅确是 FloatNotice 一
//     家、且必经已钩的链——两只首页容器（ZHAppExploreA /
//     ZHFeedsContainerExploreA）的 viewDidAppear: →
//     showUserGuideIfNeed（内含 [ZHTars statusWithKey:
//     @"dev_remove_feed_fringe"] 远程开关与三个 pushGuide 前
//     置）→ 模块 API getFloatNoticeViewWithCompletion: →
//     Manager getFloatNoticeIfNeed: → getFloatNoticeSource:…
//     （ZHGET /feed_fringe）→ +[ZHFloatNoticeView noticeView]
//     建 ObjC 窗 → 完成回调回容器 block：[view
//     setDetailViewURL:] → [view show] → [container
//     setFloatNoticeView:]（weak 属性只是持窗，供
//     viewWillDisappear:/关闭通知时 dismiss，不是展示路本
//     身）。13 点全落空是时序问题：段4 原在 didFinishLaunching
//     +1s 才装，而 showUserGuideIfNeed 由启动期首次
//     viewDidAppear: 触发，取数+回调+show 整链赶在 1 秒内跑
//     完；窗就此常驻，Manager 侧又有当日次数/日期闸门，同进
//     程内不再重走整链 → 计数永远 0。两条旁路已证伪：容器属
//     性的 getter/setter 在编译代码里仅上述 block 与关闭/消
//     失路径调用（无「容器自建自展」的第二条路；先前一轮用
//     selxref 扫 __stubs 误报零调用，实为 __objc_stubs 才对，
//     本轮已用桩映射重扫为准）；ZHPromoWindow 的 visible /
//     makeKeyAndVisible 在这一家无任何调用者，Swift 两窗只经
//     自有 show 展示。本版改动：①段4 整体提前到 +load 安装
//     （与主题段/出生钩同级：只做 IMP 交换与 addMethod、不向
//     知乎对象发消息），+1s 的 ZPInstall 调用保留作补装（守
//     卫在内）；②给三只通知窗各加 setHidden: 覆盖
//     （class_addMethod 影子、只落子类不碰父类）：任何路径要
//     把窗 setHidden:NO 一律改钉 YES 并单独计数——窗口显形
//     的最终共同漏斗在此，在 show 空转之外再兜一层；顺带把
//     ZHFloatNoticeView 的 showUpAnimation 换空转（唯一调用
//     者是自家 show，防外部直调）。诊断「横幅拦截」块新增
//     v3.11 子块（安装时机 +load/+1s + 新增点计数），与
//     v3.10 的 13 点分开列。v3.10 的 13 点保留不撤。
//   v3.12（真身纠正：蓝条是直答 tab 的冷启气泡，不是
//     FloatNotice）：v3.11 装上且用户卸载重装后蓝条仍在。用
//     户判断「不是页面气泡，而是底部 AI tab 的气泡」——静态
//     复核证实其判断成立（详见 PATCH_NOTES v3.12 段）：
//     ①FloatNotice 卡片形态对不上：ZHFloatNoticeView 的
//     _container 在 setupBackground 里被钉 left=窗+8 /
//     right=窗-8（近全宽）、背景色 = 主题色 GBK99C（日间为
//     浅色），卡内是 标题+正文+查看标签+关闭钮 的多元素卡；
//     截图蓝条是饱和知乎蓝、单行文案、无关闭钮，实测占屏宽
//     约 44%→91%（x≈192→402pt）、高约 40pt 的定宽圆角条——
//     不可能是它（Swift 两窗同为 container+标题+正文+查看+
//     关闭钮的同构卡面，同理排除）。②真身 = ZHZhidaTab
//     （直答/AI tab 模块）的冷启气泡：该类自带
//     coldStartBubbleView/Timer/WorkItem 与整套状态位，入口
//     homeFeedDidFinishLoading: → tryShowColdStartBubble →
//     （状态门：feed API 的 zhidaColdStartABValue +
//     requestZhidaColdStartTabBubbleState: 服务端状态、栏显
//     示中、启动与 feed 均完成、非隐私模式）→ 以 itemView
//     bounds 换算锚点调 ZHEasyTipView 的
//     showAnimated:forPoint:inSuperView: 贴在直答 item 上方
//     出屏，再挂定时器自动收。文案走 feed API
//     zhidaColdStartTabBubbleText（配置下发——主二进制全文
//     grep「见面礼/我想给」零命中，与此吻合）。ZHEasyTipView
//     按文案自适应宽、高约 40pt、锚点定左右——与截图形态逐
//     项对上。③v3.10/v3.11 为何全落空：两版拦的都是
//     FloatNotice 一家，与本气泡零交集；v3.11 的时序结论对
//     FloatNotice 本身仍成立，但用户看到的这条从来不是它
//     （11:33 诊断计数为 0 的真正原因是拦错了家，不是漏了
//     展示路）。本版改动：在段4 内新增一点——
//     -[ZHZhidaTab tryShowColdStartBubble] 换空转（该类自
//     有实现，IMP 0x104d62298，静态已核），整条冷启气泡链
//     在唯一入口断掉；handleColdStartBubbleTimerFired 不
//     动（入口已断、定时器无从挂起；万一有未知旁路挂上，
//     它只负责收起+打点，留着反而有利）。诊断「横幅拦截」
//     块再加 v3.12 子块单独计数。FloatNotice 的 13+4 点保
//     留不撤（那一家仍是压栏横幅、用户已拍板要去）。
//
//   v4（2026-12-24，用户拍板：知乎也重新做成跟虎扑一样的效果）：
//     基线 v3.12，只换选中透镜实现——删自绘透镜（ZPGlassView lens
//     + ZHNavDriveLens 弹簧 + UIGlassContainerEffect 容器 morph：
//     容器按终位合成、把 frame 弹簧中间过程压成瞬时落位，无弹性
//     滑动，2026-12-04 已定案），换透明 UISegmentedControl 两段
//     （首页/我的）借系统透镜，照虎扑 v93（包 v93 / HPGlassBar
//     v62-diag）已真机验证写法：触摸全归分段控件、选中透镜/按住
//     拖动放大/弹簧落位全系统、栏内只有一个焦点；图标/头像/文字
//     沿用原 item 抄数据管线画在分段控件上层且不拦截触摸；点击/
//     拖动落位走 valueChanged 回原栏 didClickTabBarItem: 真实点
//     选链，同槽重点击在 touchesBegan 补路由；程序切页/冷启首落
//     位靠既有 select/unselect 钩子触发的维护同步
//     selectedSegmentIndex（编程式赋值不发 valueChanged、不回环），
//     用户刚路由后 1 秒内不采 themeSelected 检出值防换图滞后打回
//     （虎扑 v28-v30 教训）。玻璃胶囊本体保持现行清透形态（单只
//     ZPGlassView Regular 直挂 host index 0；知乎底栏自绘、无系
//     统 UITabBar 背景灰层，不搬虎扑治灰补丁）；几何定档不变
//     （192x62、底边距 23、分段控件与两槽同格 (10,6,172,50)）。
//     纯黑/设置三行/二级页跟随隐藏/横幅拦截/长按兜底/原栏摘除
//     保留作数据源，逐字不动。
//
//   v4.1（2026-12-24，v4 真机实测「很完美」，仅图标感觉偏小）：
//     先量原版——ZHTabBarItemAppearance 便利 init 默认 imageSize
//     24x24（imageTopMargin 8、titleTopMargin 4、标题字号 10），
//     与 v4 图标框同为 24；但 tab 图标源文件（Tabbar_*.json
//     Lottie）画布 28x28，「我的」头像原版约束 38x38 独占槽位
//     （setupUI 写死常量），24 框在 192x62 胶囊里衬得显小。
//     本版图标框 24→28（对齐图标源画布），头像圆角 12→14，
//     整组 28+间隔3+标题13=44 在 62 高内居中：图标 y 11→9、
//     标题 y 38→40，上下边距同为 9。其余逐字不动。
//
//   v4.2（2026-12-24，v4.1 实测「不错」，用户要求恢复以前的 tab、
//     只去中间 + 号）：两槽胶囊太短不好看，恢复原版全部 tab。
//     关键前提（静态核实）：现装底包带两 tab 补丁——layoutItems
//     只建 identifier 0/5 的 item 视图，看山/消息视图根本不存在；
//     但 bar.items 模型全量在（selectItem:/unselectItem: 枚举
//     items 做 setSelected: 实证），模型 bind 的 KVO 键含
//     badgeText/badgeType/redDotShown/selected/avatarImage。故动态
//     读 bar.items、排除 identifier==8、其余按原序全恢复（云配
//     置变了自动跟随，不写死名单）；缺视图的 tab 自建
//     ZHTabBarItemNormalView initWithModel: 离树持有读数据（不入
//     stack、不改原栏还原形态），每轮对齐 themeDark/themeSelected
//     并调 switchItemTheme 换两态图/色；已有视图（0/5）照旧抄。
//     红点/角标从 item 的 redDotLabel/dotContainerView 同步显隐
//     与数字。几何：槽宽 86、内边距 10、栏高 62/底边距 23/图标
//     28 不变，四 tab 总宽 364 居中；tab 数异常时槽宽自适应不超
//     屏。分段数/显示按钮随 tab 数增删，选中/路由/重点击逻辑
//     推广到 N 槽。纯黑/开关/二级页跟随/横幅拦截逐字不动。
//
//   v4.3（2026-12-25，顶部创作引导气泡拦截）：用户 2026-12-25
//     07:44 截图——首页顶部压着状态栏一张白卡（左图 + 粗标题
//     「我的第一次做手工」+ 灰副标题「最近做了什么手工作品」+
//     底部正中小三角），位置/形态与 v3.10 贴底 FloatNotice、
//     v3.12 直答冷启气泡全不同。静态侦察定案（详见 PATCH_NOTES
//     v4.3 段）：真身 = ZHApp 的 CreationTab 引导气泡——Swift
//     类 CreationTab.GuideManager（取数/频控/计时）+
//     CreationTab.GuideBubbleView（展示：白卡+阴影+圆角、
//     ZHImageView 图标、infoStackView 里标题/副标题两 label、
//     下方正中三角图 zhimg_vessay_ic_popup_down(_new)（字段
//     triangleImageIcon），与截图逐项吻合；源码路径
//     Pods/ZHApp/Classes/Main/Tab/CreationTab+Guide.swift）。
//     取数走全二进制唯一 xref 的 GET
//     /content-distribution-core/bubble/common/show（GuideManager
//     取数函数经 ZHHTTPClient 的
//     ZHGET:parameters:success:failure: 发出）；点击读
//     bubbleClickRoute 经 ZHRoutesManager routeURL: 跳转，展示
//     后 post NSNotification GrowthBubbleShowStatus，频控键
//     NEWBubbleShowTimeStamp（countForLast24hours 等）。
//     拦法（段4 内新增一小节、与 v3.10/3.11/3.12 分开计数、
//     与玻璃开关无关常开、随段4 在 +load 安装）：
//       A 请求漏斗：ZHSwap ZHHTTPClient 的 ZHGET… 并保存原
//         IMP——path 为 NSString 且含
//         /content-distribution-core/bubble/common/show 时计数
//         后直接 return nil（不调原实现、不调任何回调）；其余
//         请求（含 path 非 NSString）一律原 IMP 原样透传，参数
//         /返回值/block 回调全不动（这是全局 HTTP 客户端，透
//         传路径必须与原行为完全一致）。
//       B 展示漏斗（兜底，防服务端换接口或已有数据直显）：
//         定位 GuideBubbleView 类——先 NSClassFromString 候选
//         名（ZHApp.CreationTab.GuideBubbleView 及其 mangled 名
//         _TtCC5ZHApp11CreationTab15GuideBubbleView，二进制内
//         已核在位），落空则全类表一次性扫描 NSStringFromClass
//         后缀 GuideBubbleView 且含 CreationTab 者（同名类另有
//         ZHModuleTopic / ZHModuleComments 两家，靠 CreationTab
//         限定排除）；再落空只记日志跳过（A 已拦取数）。对找
//         到的类用 class_addMethod 加两只影子（只落该类，绝不
//         用 ZHSwap 改这两个选择器——会落到 UIView 实现上污染
//         全家；类已有自有实现致 addMethod 失败只跳过该影子记
//         日志）：setHidden: 要 NO 时计数并改钉 YES（super 起
//         点 = UIView 的 setHidden: IMP 直调，照 v3.11 写法）；
//         didMoveToSuperview 先调 super（UIView IMP 直调），入
//         父视图后计数、钉 hidden=YES 并 dispatch_async 主队
//         列摘除（延迟摘除避开 addSubview 调用栈重入；摘除后
//         再触发时 superview=nil、no-op 防循环）。
//     诊断「横幅拦截」块加 v4.3 子块，放在 v3.12 子块之前
//     （v3.12 子块无记录时会 return，放其后会被截断；v3.12 的
//     return 本身保持不动）。其余功能（玻璃/纯黑/设置/二级页
//     跟随/v3.10–3.12 拦截）逐字不动。
//
//   v4.4（2026-12-25，回答页右下角搜索胶囊浮窗拦截）：用户
//     2026-12-25 08:38 截图、08:39 亲口确认——问题/回答页右下
//     角、底部工具栏上方压着正文一条从右缘伸出的白色圆角胶
//     囊（放大镜图标 + 文字「同事1个月请三次丧假」= 当前问题
//     标题截断）。静态侦察定案（详见 PATCH_NOTES v4.4 段）：
//     真身 = ShortContainerFeature 的浮动搜索词胶囊——
//     Swift 类 SCFFloatingSearchWordView（展示，源码路径
//     Pods/ShortContainerFeature/ShortContainerFeature/
//     FloatingSearchWord/SCFFloatingSearchWordView.swift）+
//     SCFFloatingSearchWordController（调度，同目录）。视图本
//     体逐项对上截图：iconImageView 用 zhicon_icon_24_search
//     （放大镜）、titleLabel 系统字 14 号截断单行、白底、
//     layer.cornerRadius=15 配高 30 成整胶囊、maskedCorners
//     只圆左上/左下（贴右缘）、带阴影、初始 hidden。数据来源
//     不是单独接口：页面内容数据的 serverAttachedInfo 里的
//     SearchQueryAttachedInfo（JSON 键 search_query）→
//     MixUnifySearchQueryModel.items: [MixUnifyQueryItemModel]
//     （displayQuery=胶囊文字 / realQuery=实际搜索词 /
//     linkUrl / attachedInfo）；截图文字即该问题标题的
//     displayQuery。展示链：宿主（回答页
//     SCFPicTextListViewController 家）懒持 controller 并在内
//     容加载后排 FloatingSearchWordPostLoad 任务；controller
//     初始被 isSuppressedUntilRenderCompleted 压住，宿主调它
//     唯一 ObjC 方法 -notifyContentRenderCompleted（自有实现
//     0x1034b4334，静态已核）解压后走统一状态应用函数
//     （0x1034b36e8）展示分支：取首个合法 item → floatingView
//     若不在 hostView 上先 addSubview → 配置标题/ZA → 按
//     hostView bounds 计算 frame（高 30、右缘齐平、底边距
//     30+约15.7，即工具栏上方）→ setHidden:NO → 0.3s 动画
//     transform 滑入 → ZA 曝光打点。点击 handleTap 走
//     routeToSearchPageWithQuery:(realQuery)。明确未动：胶囊
//     上方那个圆形双下箭头钮是回答页原生「下一个回答」钮，
//     不是本段目标、不碰。
//     拦法（段4 内新增一小节、与 v3.10/3.11/3.12/v4.3 分开计
//     数、与玻璃开关无关常开、随段4 在 +load 安装）：
//       A 入口漏斗：ZHSwap SCFFloatingSearchWordController 的
//         -notifyContentRenderCompleted 换计数空转（自有实现
//         已核，类型 v16@0:8）——解压信号不来，controller 终生
//         停在 suppressed 态，展示分支无从触发；该方法是这只
//         controller 对外的唯一 ObjC 入口、其全部职责就是这
//         条胶囊，空转不影响页面本体。
//       B 展示漏斗（兜底，防宿主改走 Swift 内部路径直调展示
//         分支）：定位 SCFFloatingSearchWordView 类——先
//         NSClassFromString 候选名（ShortContainerFeature.
//         SCFFloatingSearchWordView 及其 mangled 名
//         _TtC21ShortContainerFeature25SCFFloatingSearchWordView，
//         二进制内已核在位），落空则全类表一次性扫描
//         NSStringFromClass 后缀 SCFFloatingSearchWordView 者
//         （全二进制该后缀唯一）；再落空只记日志跳过（A 已断
//         入口）。用 class_addMethod 加两只影子（只落该类，绝
//         不用 ZHSwap 改这两个选择器；该类静态已核无自有
//         setHidden:/didMoveToSuperview，addMethod 失败只跳过
//         记日志）：setHidden: 要 NO 时计数并改钉 YES（super
//         起点 = UIView 的 setHidden: IMP 直调，照 v4.3 写法）；
//         didMoveToSuperview 先调 super（UIView IMP 直调），入
//         父视图后计数、钉 hidden=YES 并 dispatch_async 主队
//         列摘除（延迟摘除避开 addSubview 调用栈重入；摘除后
//         再触发时 superview=nil、no-op 防循环）。
//     诊断「横幅拦截」块加 v4.4 子块，放在 v4.3 子块之后、
//     v3.12 子块之前（v3.12 无记录时会 return，放其后会被截
//     断；v3.12 的 return 本身保持不动）。其余功能（玻璃/纯
//     黑/设置/二级页跟随/v3.10–3.12/v4.3 拦截）逐字不动。
//
//   v4.6（2026-12-25，第 0 期探针：独立 UITabBar 形态观察）：
//     v4.5 已实测证伪「分段控件段内塞真内容能换来透镜变色」，
//     用户拍板学虎扑走通的换栏路线。侦察定案（见
//     recon-native-bar.md）：知乎容器 ZHInitialTabBarController
//     是 ZHViewController 子类、非 UITabBarController（另有同构
//     的 ZHExploreATabBarController），原栏 ZHTabBarNew 是
//     addSubview+Masonry 钉在控制器 view 底部的普通子视图，无
//     系统栏槽位；路由是对象制、唯一漏斗
//     [bar didClickTabBarItem:model]；深浅不重建栏（就地换
//     肤）；配置刷新只重填同实例 items。硬约束：controller 的
//     tabBar 属性必须永远指向原栏（数据源），绝不改指新栏
//     （construct 会往属性对象发 ZHTab 语义消息、指错必崩）。
//     全案唯一静态不可判的点：独立 UITabBar 在普通 VC 里是
//     否浮成悬浮玻璃胶囊、_UITabBarItemPlatterView 透镜是否
//     合成、滑过内容是否变色——本版即为验此而设的显示层探
//     针，不接管任何功能：
//       ①启用条件：玻璃开关 ON 即探针模式（替代自建胶囊
//         host 的显示）；玻璃关 = v4.4 原样。其余开关组合
//         行为与 v4.4 一致。
//       ②原栏处置与 v4.4 相反：探针模式下不摘原栏——它留
//         在原父视图原位照常工作（在下层、是唯一的功能
//         栏）；探针 UITabBar 加在同一父视图、同一 frame、
//         层级在原栏之上，userInteractionEnabled=NO，点击全
//         部穿透到原栏。摘除状态机加守卫：探针未判兜底
//         （未试/构建中/在位）时 ZHNavDetachBar 一律不摘，
//         防出生钩/清扫把功能栏摘掉。
//       ③填充：现行取数管线（bar.items 动态读、排除
//         identifier 8）建真 UITabBarItem——title、未选帧
//         image、选中帧 selectedImage（两态帧经逐 model 缓
//         存跨轮补齐，自建离树 item 可翻 themeSelected 同步
//         补另一帧、已有视图不碰其主题态）、两态标题属性经
//         UITabBarAppearance 逐项抄现行口径（未选抄未选
//         item 的 titleLable 字体/色、选中抄选中 item 的；
//         iconColor 抄 iconImageView 的 srcTint 两态）；图
//         标规格化 24×24（模型 appearance.imageSize 24 口
//         径），普通图标 AlwaysTemplate、头像 AlwaysOriginal
//         并圆形裁剪。数字角标 badgeValue ← model.badgeText
//         （数字型时）；纯红点 redDotShown 本期不做浮层
//         （探针只验形态，消息 tab 本期只有数字角标，红点
//         缺席是已知取舍、非故障）。
//       ④同步（复用现行维护轮次、不新造定时器）：
//         selectedItem 跟随原栏当前选中 model（点下层原栏
//         切页、探针透镜随之移动是核心观察项）；frame /
//         hidden 跟随原栏（setHidden: 钩子同轮对齐 + 每轮
//         以原栏实值对账）；overrideUserInterfaceStyle 按
//         原栏 themeDark 钉住，主题翻转后签名变化触发重建
//         两态图/色；模型数组变化（配置刷新）整表重建
//         items（签名 = identifiers + 主题 + 每 model 当前
//         图指针/标题/角标，无变化零重建）。
//       ⑤安全兜底：探针构建失败（UITabBar 类缺失、
//         models<2、item 视图取不到、构建异常、原栏未入
//         树）→ 置兜底态、本轮回落 v4.4 自建胶囊路径（摘
//         栏+建胶囊），功能零损耗；兜底原因与累计次数进
//         诊断。后续维护轮次仍先试探针（数据就绪后可自
//         动接管：先放回原栏再建探针、摘除守卫在构建中
//         态压住出生钩，防放回即被摘的死循环）。
//       ⑥诊断加探针块：状态/兜底次数与原因、探针在树与
//         否、frame、属主控制器类名（ZHInitial 或
//         ZHExploreA）、子树全量 dump 并标注
//         _UITabBarItemPlatterView / _UILiquidLensView 在不
//         在、每 item 视图帧与 selected 状态。
//     本期明确没做：探针点击路由（userInteractionEnabled=NO、
//     不设 delegate，点击全归下层原栏）、纯红点浮层、形态判
//     读（胶囊浮起/透镜变色只能真机看，未实测前不称成立）。
//     其余功能（自建胶囊兜底形态、纯黑、段4 拦截
//     v3.10–v4.4、设置开关、二级页跟随）与 v4.4 逐字一致。
//
//   v4.7（2026-12-25，第 1 期正式换装：探针栏转正）：v4.6 探针
//     真机已证（用户 2026-12-25 13:00「我的」页截图）：独立
//     UITabBar 在知乎普通 VC 里真浮成悬浮玻璃胶囊、
//     _UITabBarItemPlatterView 选中药丸在位（落在「我的」上、
//     内含知乎自家蓝色选中图），形态关已过；截图里的「两层
//     tab」是探针设计内现象（原栏留在下层当功能栏、玻璃半透
//     透出重影、原栏五槽位与原生栏四槽位分布不同致错位）。
//     本版把探针栏转正为唯一显示物，设计如下：
//       ①原栏处置反转回 v4.4 口径：出生钩摘除原栏、保留为数
//         据源（gDetachedBar）；原生栏进原栏归档的原父视图原
//         槽位（kNavOrigParentKey/kNavOrigIndexKey 记录），成
//         为唯一显示物。玻璃关 = 原样还原（原栏放回、原生栏
//         撤除），与 v4.4 一致。
//       ②原生栏转交互：设 delegate（handler 单例），
//         tabBar:didSelectItem: 按下标经 models 数组取回原
//         model 对象 → [detachedBar didClickTabBarItem:model]
//         直调漏斗（含重按当前 tab——独立栏对已选项照样回
//         调、语义由漏斗内部处理，不设 shouldSelect 类闸
//         门）。下标是过滤后序（原生栏 items 与 models 同序
//         同源），回漏斗只经 model 对象、绝不按原始下标猜
//         identifier。程序化切页（深链/推送）经原栏
//         selectItem:/unselectItem: 既有钩子触发维护轮次反向
//         同步 selectedItem（编程式赋值不回 delegate、无回
//         环）；用户路由后 1 秒内优先路由记录（自建胶囊时
//         代的防打回口径平移）。
//       ③填充与同步：沿用 v4.6 签名门控整表重建 + 每轮对齐
//         （selectedItem、badgeValue、overrideUserInterface-
//         Style 按 themeDark 钉住）；主题翻转只重拉两态图/
//         色、不换装；模型数组变化整表重建；items 一律由同
//         步回路直建在原生栏身上（虎扑 v0.9 教训：绝不依赖
//         任何控制器侧同步）。原生栏被外部移出树 → 同步回
//         路发现即重挂原槽位；新栏实例出生（容器重建）→ 出
//         生钩对新实例重跑全套换装。
//       ④红点浮层补回：redDotShown 的 tab（以原 item 视图
//         dotContainerView 显隐为判、取不到回落 model 字段；
//         数字角标在位时不叠，同原按钮口径）在原生栏对应
//         item 处叠一只不可交互小圆点（8×8、圆角 4、红色抄
//         原 dot 或 systemRed）；锚定优先用运行时 item 视图
//         的真实 frame（子树扫描类名含 TabBarItem、排除
//         Platter/Lens、按 x 排序、只数须与 tab 数相等），
//         不可达回落槽位分数定位（槽宽 = 栏宽/tab 数、图标
//         半宽 12 口径同探针规格化 24）；每轮对齐位置/显
//         隐，主题与布局变化跟随；显隐由「原栏 hidden 实值
//         + 本点应显」共同决定，setHidden: 钩子同轮重算。
//       ⑤跟随隐藏：原栏 setHidden: 影子信号（showTabBar 漏
//         斗）同轮对齐原生栏与红点（v3.9/v4.6 平移改目标），
//         同步回路每轮再以原栏 hidden 实值对账。
//       ⑥保险丝（只认数据、绝不拿 frame/形态判）：触发 =
//         items 已到但过滤后 models<2、锚点 identifier 0/5
//         任一缺失、整表重建后原生 items 数与 models 不
//         符、构建异常。任一命中 → 撤原生栏与红点、按归档
//         放回原栏（并按跟随记录恢复知乎最近一次显隐意
//         图）、本会话停用换装、落盘关态（NSUserDefaults
//         ZHPlugin.NativeSwapFuseOff）防反复横跳，原因进诊
//         断；落盘关态只在用户手动拨动玻璃开关（值真正变
//         化）时清。取数未到（items 未读到/models 为空）不
//         算数据判决——走 v4.4 未就绪占位路径（摘栏+空槽胶
//         囊+快重试），数据齐后换装自动接管。所有失败/异
//         常路径出口收敛到「原栏在位可用」：摘除守卫在回滚
//         态/落盘关态下一律不摘，保险丝放回原栏经出生钩同
//         步再入也不被摘走（无死循环）。
//       ⑦诊断：探针块升级为换装块——状态（当班/已回滚）、
//         保险丝触发次数与最近原因、落盘关态、路由计数
//         （didSelectItem 次数/漏斗直调次数）、红点锚定模式
//         （实帧/分数回落）、属主控制器类、透镜在位标记、
//         item 视图帧与子树 dump 保留。
//       ⑧自建胶囊 host 代码不删：玻璃开且换装未就绪时作占
//         位路径在位；换装当班后 host 清场；回滚/关态时不
//         启用（原栏当班）。纯黑、段4 拦截 v3.10–v4.4、设
//         置开关逐字不动。
//     本期明确没做/待真机验：拖动跟手与滑过逐帧变色（原生
//     栏接管点击后由系统透镜驱动，静态判不了、只能真机
//     看）；原生栏 frame 冻结口径（原栏摘除后 frame 不再被
//     知乎约束更新，取摘除时实值、异常时按父视图底边
//     440×84 口径推导——旋转/分屏下是否跟随待真机验）；
//     红点纵位 y+6 为口径推定（锚点横位有实帧、纵位待真
//     机对照微调）。未真机实测前不称换装成立；回滚 = v4.4。
//
//   v4.8（2026-12-25，诊断版：只加日志、零行为变更）：v4.7 真机
//     实测（用户 2026-12-25 13:25）：原生栏可拖、液态滑动成立；
//     但点其他 tab 切页后底栏消失不回来——诊断回读：换装当班、
//     保险丝 0、原生栏在树 hidden=1、原栏同样 hidden=1、路由
//     计数 1/1（漏斗通、页已切）。静态定因（本轮，二进制逐项
//     核完，结论分级）：
//       【已验证】现行容器是 ZHExploreATabBarController 而非
//         ZHInitialTabBarController——ZHTabBarNew 的 delegate
//         选择器 tabBarNew:didSelect: 全二进制只有 Explore 一
//         家实现（IMP 0x104d51af8）；v3.9 以来镜像设计依据的
//         showTabBar: 漏斗是 Initial 的，Explore 是平行但不同
//         的另一套：showTabBar:animated:（0x104ca44c0）先
//         setTabBarScreenMode:0 再尾调 baseShowTabBar:
//         animated:（0x104ca4500）；showTabBar:animated:mode:
//         （0x104ca430c）同理。baseShow 的 hidden 写入只有两
//         处：show 支路即时 setHidden:NO（0x104ca4604）；hide
//         支路主体只切约束，setHidden:YES 在动画 completion
//         block（0x104ca48a4、且 isFinished==YES 才写）。全控
//         制器代码段（0x104ca3000–0x104ca9100）+ Swift 段扫
//         setHidden:/showTabBar: 调用点，仅此两处与 willShow
//         （0x104ca5424，只藏）/didShow（0x104ca5548，只显）
//         两处调用；两者都先过 shouldHandleTabBarCallback-
//         FromNavigationController:callback:（0x104ca5130：回
//         调的 nav 必须 == 当前 tab 的 nav 才处理）。
//       【已验证】切页链 switchToTab:（0x104ca4c38）/
//         switchToViewController:fromViewController:
//         （0x104ca3b00）/didClickTabBarItem:/tabBarNew:
//         didSelect: 内无任何 hidden/show 调用；needHideTabBar:
//         （0x104ca5984）只读目标 VC 的 hidesBottomBarWhenPushed
//         与 needHideTabBarForTabBarController: 协议返回值，不
//         读栏的在树状态——「原栏离树致 needHide 恒 YES」假说
//         已证伪。show 信号也不存在绕开 setHidden: 的路径
//         （Initial/Explore 均为 setHidden: 直写）。
//       【已验证】我方自审：v4.7 对原栏 hidden 的写入只有
//         ZHRestoreOriginalBar 的 NO（玻璃关路径）与保险丝放
//         回的跟随值（本轮保险丝 0、未触发）；setHidden: 影子
//         纯透传+记录；同步回路每轮直读原栏实值（无 latch）。
//       【待验证】唯一未闭合的一环：第一次路由切页时到底哪
//         个运行时事件调了 showTabBar:NO（或是否有枚举外的
//         写入者）、以及之后 visiting 其他一级页为何无
//         showTabBar:YES 跟随——属运行时时序问题（子 nav 出
//         现时回调是否触发、动画 completion 与 isTabBarShown
//         去重的竞态、kOperateInitialTabbarNotification 投递
//         者），静态枚举已尽、定不了案。故本版只加日志：
//         ①原栏 setHidden: 每次记时刻+新值+调用方返回地址符
//         号化（dladdr+原始地址双记）；②Explore 的 showTabBar:
//         animated:/showTabBar:animated:mode:/baseShowTabBar:
//         animated: 每次记参数+调用前后 isTabBarShown 与原栏
//         hidden 实值；③两个容器的 needHideTabBar: 记参数 VC
//         类名+返回值+调用方；④Explore 的 shouldHandle 门记
//         nav 类名+callback+返回值；⑤Initial 的 showTabBar:
//         animated: 同样记（保险）。全部钩子纯透传（原 IMP 直
//         调、返回值原样），日志走进程内环形缓冲（最近 400
//         条），诊断导出时整表附在换装段之后。除日志与版本
//         标识外与 v4.7 逐字一致，不修任何行为；定因后另出
//         修复版。回滚 = v4.7（或 v4.4）。
//   v4.9（2026-12-25，修复版：原生栏上抬 + 切页后对账）：v4.7/
//     v4.8 真机两报——①原生栏离底过低、标签被切（用户「这个
//     tab离底部过低了，都看不到了」）；②点任何 tab 切页后栏
//     消失。v4.8 日志先定案的侧边栏 hide（ZHAppModuleAPI 门
//     面直调、知乎自家行为）不在本版范围、不许拦。本版两处
//     修复，定因与口径详 PATCH_NOTES v4.9 条：
//       A 位置：原生栏纵向不再照抄原栏冻结帧（摘除时冻结的
//         是布局未定型帧 {{0,906},{440,84}}，父高定型 956 后
//         整栏下沉 34pt、胶囊屏外 13pt；v4.6 探针跟随在树活
//         栏时实测胶囊底边距 21pt 为认可形态）——同步回路每
//         轮改 y = 父高 − 栏高，x/宽/高照旧，胶囊底边距回
//         21pt。红点锚定读实帧/nb.frame 自动跟随，保险丝与
//         hidden 镜像不引用 frame 数值、无连带改动。
//       B 切页后对账：定因（已验证）——Explore 的
//         baseShowTabBar: 有 isTabBarShown 账本去重（账本等
//         于目标即整段跳过），而 hide 的 setHidden:YES 推迟
//         到动画 completion 才落地且不复查账本；「藏动画未
//         完、显已处理」时 completion 把栏再写藏、账本停在
//         YES，此后正规 show 全被去重吞掉（脱钩态）。修法
//         只在我方路由切页后 +0.45s 复查一次：换装当班、原
//         栏仍藏、切页后无门面（ZHAppModuleAPI）藏调用、无
//         切页后显写入、控制器自家 needHideTabBar: 对当前
//         顶层 VC 为 NO——全满足才动手，且只走控制器自家
//         漏斗（账本脱钩先 setIsTabBarShown:NO 修账本、再
//         showTabBar:YES）；任一不满足跳过并记日志。新增
//         ZHAppModuleAPI 门面观察钩（纯透传、记最近藏时
//         刻）作判据；原栏 setHidden: 影子新增最近藏/显写
//         入时刻记录。v4.8 信号链日志全保留；除 A/B 外行
//         为与 v4.8 一致。回滚 = v4.8（或 v4.4）。
//   v4.10（2026-12-25，诊断版：信号日志落盘持久化，行为与
//     v4.9 逐字一致、不修任何功能问题）：起因——用户实测点
//     看山/消息后栏消失，而这两页到不了插件设置页（看山的
//     ☰ 是独立的首页侧栏、无设置入口；消息页无路），困在
//     无栏页只能杀 App，进程内环形缓冲随进程清零、切页证
//     据两度丢失。本版只给日志加落盘：ZPSignalLog 在写环形
//     缓冲的同时，把同一行经串行队列追加到知乎容器内固定
//     文件（Application Support/zhplugin-signals.log，逐
//     行 open-append-write-close、写失败静默）；进程启动
//     先整理文件（超 512 KB 时保留尾部约 60%，只在启动做
//     一次）并写一行会话分隔标记（版本 + 墙钟时刻 +
//     pid）。诊断导出在本进程段之后新增「信号链日志（上
//     一进程）」段：以本进程标记为界，取上一段会话的尾部
//     至多 200 行，无记录时明写。新复现法：点目标 tab 至
//     栏消失 → 杀知乎 → 重开 → 导出诊断，判读看「上一进
//     程」段。换装/frame/对账/保险丝/横幅各段与 v4.9 一
//     致。回滚 = v4.9（或 v4.4）。
//   v4.11（2026-12-25，修复版：原生栏层级维护）：起因——
//     v4.10 落盘日志实证：点「消息」（RN 页
//     ZHRNNotificationViewController）后栏不可见，但死进
//     程日志里到达时 needHide=0、show 正常落地、原栏
//     hidden 全程 0、对账以「原栏已显」正确跳过、此后零
//     藏事件直至进程被杀——知乎账上栏是显示的、用户眼里
//     不在，猎场转我方。静态定因（已验证）：知乎切页时
//     switchToViewController:fromViewController:
//     （0x104ca3b00）把新子页视图 addSubview: 追加到控制
//     器 view 顶层（0x104ca3bac、边缘钉满），switchToTab:
//     （0x104ca4c38）随即 bringSubviewToFront:[self
//     tabBar]（0x104ca4e34）把自家栏提回最前；原栏已被摘
//     除、该提层对不在树的视图是 no-op，我方原生栏按原
//     索引入树后无人提层，遂被后入的子页视图压住（RN 画
//     布铺满到底故盖得住，原生页内容在栏区不涂满故无
//     感；原生栏 alpha 无写入、窗口/frame 有诊断实证正
//     常、重挂回原索引的被埋风险由本维护一并覆盖，逐个
//     自审排除）。修法：ZPSwapSyncInner 每轮在入树后检
//     查原生栏位次——其上有非我方红点的兄弟视图即
//     bringSubviewToFront: 提回最前（红点由本函数后段
//     ZPSwapSyncDots 再钉回其上），并经 ZPSignalLog 记一
//     行落盘（压住者的类名供真机判读）。只动原生栏自身
//     位次，不碰知乎任何视图与信号；其余与 v4.10 逐字
//     一致。回滚 = v4.10（或 v4.4）。
//   v4.14（2026-12-25，修复版：v4.11 基线 + 只移植
//     v4.12 颜色修）：起因——v4.12/v4.13 的大小链（原
//     生尺寸绘入/墨迹归一）真机两度被裁边，用户拍板大
//     小回退、颜色保留：选中同色实心（v4.12 颜色修）她
//     已实测认可、唯大小出事，要的是「颜色换了、大小
//     没换」的组合。本版基线 = v4.11 逐字源码，只移植
//     v4.12 修法①（颜色）：两态图一律 AlwaysOriginal
//     直用原图（原版两态差异由图片本体携带、全模块从
//     不写 tint，模板化 + 抓来的继承 tint 给
//     appearance iconColor 染色会把选中染蓝、实测
//     #0082F7）；换装路径整条 tint 通道弃用——
//     ZHItemIcon 两处调用点（同步主循环/翻态补帧）改
//     传 NULL 不回读 srcTint，帧缓存停存 tintN/tintS，
//     同步签名串去掉两 tint 指针，appearance 删
//     normal/selected.iconColor 两行；标签两态色维持
//     v4.11 现行抄取（与原版一致）。
//     ZPSwapNormImage 的画布尺寸与 aspect-fit 缩放链
//     保持 v4.11 逐字口径（图标大小 = v4.11 的
//     17–19pt 墨迹档，即用户要的「之前大小」），仅渲
//     染模式一处由 AlwaysTemplate 改 AlwaysOriginal；
//     v4.12 的 ZPImageInkRect/原生尺寸绘入与 v4.13 的
//     连通域/目标表一概不带。层级维护/对账/保险丝/落
//     盘与 v4.11 逐字一致。回滚 = v4.11（或 v4.4）。
//   v4.18（2026-12-25，修复版：v4.14 基线 + 「我的」
//     取图优先级修复）：起因——v4.14 真机：冷启后拖
//     动原生栏透镜盖到「我的」时其图标不变色，须先真
//     点一次「我的」、之后再拖才变色；其余三格冷启即
//     变色正常。静态定因（已验证）：取图函数
//     ZHItemIcon 对每个 item 先抓 avatarImageView 的
//     图、iconImageView 字形图排第二——只有「我的」
//     带头像视图，故唯独它喂进原生栏的是头像管线位
//     图；透镜滑过时的选中态重染只认字形来源，头像
//     图只有放大/折射、没有变色。本版唯一功能改动：
//     ZHItemIcon 改三段式——字形优先（iconImageView
//     可见且有图先行、srcTint 同旧第二段带回）、头像
//     兜底（字形缺位时才走头像路，即真人照片情形：
//     照片在时 iconImageView 为空/隐藏、自动落回）、
//     末段回落 iconImageView 原样（与旧回落一致）。
//     签名与出参语义不变，各调用点未动。诊断换装块
//     追加「取图来源」行（逐槽列字形/头像，取自换装
//     主循环每轮记录的静态表）供真机判读。其余与
//     v4.14 逐字一致（大小/颜色/层级维护/对账/保险
//     丝/落盘/红点/横幅·气泡·胶囊/纯黑/设置全未
//     动）。回滚 = v4.14。
//   v4.19（2026-12-26，修复版：v4.18 基线 + 在树翻态
//     抓帧放行）：起因——v4.18 真机回执：诊断「取图来
//     源」四格全报字形（改喂已落地），但冷启拖透镜到
//     「我的」仍不变色，「图像来源决定变色」证伪。再
//     读码钉死真因（已验证）：两态帧缓存中「我的」的
//     选中帧 imgS 冷启为空——其 item 视图是知乎在树
//     视图，ZPSwapFlipCapture 只许对自建离树视图翻态
//     抓帧、在树绝不翻，只能跨轮等真选中才补上（故
//     点一次就好）；看山/消息在原栏无视图、走自建视
//     图，出生即可翻出选中帧；首页出生即选中故缺未
//     选帧看不见。建出的原生 item 的 selectedImage
//     因此回落成未选描边图，透镜滑过自然不变色。本
//     版唯一功能改动：ZPSwapFlipCapture 的门改两
//     路——made 视图与现行完全一致直接翻；非 made 视
//     图仅当原栏不上屏（bar.window == nil 硬门；换
//     装架构下原栏被摘除、hidden=1、只作数据源）时
//     才翻，在屏维持老规矩返回；翻态/读图/按
//     model.selected 权威态还原逐字不动、两路都完整
//     执行。诊断最小追加：每次在树翻态执行写一条落
//     盘信号行（ident/补帧/图非空），换装块「取图来
//     源」行后加「在树补帧: 次数=N」一行。其余与
//     v4.18 逐字一致。回滚 = v4.18（或 v4.14）。
//   v4.20（2026-12-26，用户要求版：v4.19 基线 + 消息
//     tab 红点源头屏蔽）：用户明确要求屏蔽消息 tab 的
//     红点。本版唯一功能改动：ZPSwapSyncInner 逐
//     model 算出 dotShown（含 dotContainerView 实
//     读、取不到回落 model.redDotShown、数字角标在
//     位时抑制三路）之后、写入 dotStates 之前，对
//     identifier 4（消息）强制 dotShown=NO——落在数
//     据源头、记录即为 NO，覆盖点的应显/在屏对账
//     （ZPSwapSyncDots 每轮把 dotStates 写进各点的
//     want、ZPSwapApplyDotVisibility 按 want 布尔对
//     账置 hidden）天然收敛为不显示，已在屏的点下
//     一轮同步即撤下，与其余红点同一收敛路径；硬屏
//     蔽、无设置开关。dotColors 对该槽照旧同序写入
//     （点既隐藏、色值不被消费），数组对齐口径不
//     变。其余 ident 的红点与全部数字角标逻辑逐字
//     未动；其余与 v4.19 逐字一致。回滚 = v4.19。
//   v4.21（2026-12-26，用户要求版：v4.20 基线 + 搜索
//     落地页删三段）：用户截图红框点名去掉知乎搜索落地
//     页三样——「猜你想搜」「大家都在搜」「按住提问」
//     （搜索框下方的「AI 搜索」开关胶囊未纳入本轮，不
//     在本轮点名三项内）。落地页为原生
//     ZHOmniSearchViewController →
//     AlphaSearchViewControllerV1（ZHModuleSearch，
//     IGListKit 数据源，全模块唯一带落地页形态，静态
//     已核）。两条漏斗：①数据源删段——hook 该 VC 自
//     有实现 -objectsForListAdapter:（IMP
//     0x1091da338、类型 @24@0:8@16），调 orig 后滤掉
//     段对象 ExploreContent（猜你想搜）/
//     HotSearchContent（大家都在搜）/
//     HideHotSearchContent（同段「已隐藏」占位形态，
//     删净口径）；从组装层删段、无空白占位；
//     HistoryContent（历史搜索）与 BlockContentItem
//     等其余段原样透传；段类缺失时该类不过滤、不
//     崩。②浮层摘除——「按住提问」
//     ZHVoiceSearchEntryView（ObjC 类，自有方法表无
//     didMoveToSuperview，静态已核）加类影子
//     didMoveToSuperview：入树即钉 hidden + 异步摘
//     除（v4.4 B 同型，浮层不占布局槽）。无新增设置
//     开关（与 v4.3/v4.4 同口径）。其余与 v4.20 逐字
//     一致（消息红点屏蔽/在树补帧/换装/层级维护/对
//     账/保险丝/落盘/横幅·气泡·胶囊各段/纯黑/设置全
//     未动）。回滚 = v4.20。
//   v4.22（2026-12-26，用户要求版：v4.21 基线 + 「AI 搜
//     索」胶囊摘除）：用户点名去掉搜索框下方「AI 搜索」
//     开关胶囊（v4.21 未纳入、本轮补上）。落点三轮
//     RECON 钉死：头部唯一搜索框 AISearchView
//     （ZHModuleSearch，Swift 类；两个安装点
//     ZHOmniSearchViewController 与
//     SearchSuggestionViewControllerV1 装的都是同一
//     个类，在此类落钩全覆盖），纵向约束链——文本
//     行.top = 容器.top + 13.5、文本行.bottom = 胶
//     囊.top − 13.5（文本底唯一锚）、胶囊.height =
//     26、胶囊.bottom = 容器.bottom − 14（容器底唯
//     一锚），总高 = 文本高 + 67、容器贴合内容无定
//     高；配置门不存在（aiSearchSwitch 编译常量
//     true）、安装漏斗 no-op 会端掉整个搜索框，两路
//     已判死。AISearchView 自有方法表无
//     didMoveToSuperview/didMoveToWindow（静态已
//     核）——类影子 didMoveToSuperview（v4.21 语音影
//     子同型：class_addMethod 只落该类、super 起点
//     用 UIView IMP 直调），实例落位时一次性清理
//     （每实例关联标记防重复）：按类定位胶囊
//     AISearchSwitchView 与文本视图
//     AISearchTextView（ZPFindModuleClass 同机制、
//     末组件精确比对；任一未定位整体 no-op + 信号
//     日志，不按索引/类型猜）→ 停用容器上涉及胶
//     囊的全部约束 → 胶囊 removeFromSuperview →
//     补文本视图.bottom == 容器.bottom − 13.5 补偿
//     约束（常量 −13.5 出自已解码行 195/196 的文本
//     行自身留白口径，禁改）→ setNeedsLayout。摘除
//     与未命中均写信号日志，诊断加「AI 搜索胶囊:
//     已摘除=N 次」行。无新增设置开关。其余与
//     v4.21 逐字一致（搜索滤段/语音浮层/消息红点/
//     在树补帧/换装/各拦截段/纯黑/设置全未动）。
//     回滚 = v4.21。
//   v4.23（2026-12-26，用户要求版：v4.22 基线 + 三项修
//     正）：v4.22 真机三项未生效，主会话复核钉死各自原
//     因后逐项对症，不动其余任何逻辑：
//     ①AI 胶囊改到容器层——v4.22 扫错一层：AISearchView
//     init 的 setup A（0x1091d6020）第一笔 addSubview
//     是把内层容器 AISearchContainerView（类表
//     0x10f6386f0，init 存入 [self+0x30]）挂到
//     AISearchView 上，其后六笔 addSubview 接收者全是
//     该容器——胶囊/文本视图都是容器的直接子视图，故
//     v4.22 在 AISearchView 子视图里永远找不到胶囊。
//     本版删除 AISearchView 级影子清理，改对
//     AISearchContainerView 落影子：本轮方法表复核——
//     其自有方法仅 initWithFrame:/initWithCoder:/
//     layoutSubviews/.cxx_destruct，无自有
//     didMoveToSuperview/didMoveToWindow，走
//     class_addMethod 新增（安装函数内仍按方法表扫描
//     分路：若运行时竟有自有实现则改 ZHSwap 交换调
//     orig）。容器落位时在容器自己的 subviews 中定位
//     胶囊与文本视图，摘除三步不变（停用容器自身涉胶
//     囊约束 → 摘除 → 文本.bottom == 容器.bottom −
//     13.5 补偿约束，常量原值禁改）→ setNeedsLayout；
//     未命中原因分开记（容器未命中/胶囊不在场/文本未
//     定位）。
//     ②语音入口加固——v4.21 影子只命中 1 次且页面上的
//     还在：ZHVoiceSearchEntryView 共 6 个创建点全经
//     同一类、类级覆盖完整，最自洽解释是命中的不是落
//     地页那只实例、或落地页那只被宿主
//     ZHOmniSearchViewController 以 setHidden:NO 重新
//     亮出（宿主 setupVoiceSearchIfNeeded 本体
//     0x1092fd5b4 内含 setHidden: 调用；入口类自身无
//     setHidden: 覆写，本轮方法表复核其自有方法仅 6
//     项、无 setHidden:/didMoveToSuperview）。本版在
//     既有 didMoveToSuperview 影子上加 setHidden: 影
//     子（class_addMethod 新增、super 起点用 UIView
//     IMP 直调）：无论入参真假一律按 hidden=YES 落
//     地；入参为 NO（试图复活）时计「复活否决」并记
//     信号日志（实例指针 + superview 向上 3 级类名
//     链）；didMoveToSuperview 命中日志同补指针与类
//     名链，诊断按指针去重计「命中实例」数，以区分 6
//     条创建路的实例归属。
//     ③滤段决定性诊断（只记不改）——v4.21 滤段钩子落
//     点静态全对（betaHistoryViewController 即
//     AlphaSearchViewControllerV1 本人、
//     objectsForListAdapter: 是其自有 IMP
//     0x1091da338、viewDidLoad 本体 0x1091d92a4 在
//     0x1091d93fc 处 setDataSource:self、预载器无旁
//     路），滤除为 0 只剩「钩子被调用但返回元素不是
//     那三个类」或「钩子根本没被调用」两种可能，静态
//     不可分。本版在既有钩子内只追加记录：每次调用计
//     数 +1、返回数组全部元素类名写信号日志（仅前 20
//     次，行首带 self 类名）、最近一次清单存静态量供
//     诊断读取（诊断截断 600 字符）；过滤名单与过滤
//     逻辑逐字不动、返回值零影响（先算出返回值、记
//     录、再返回）。
//     其余与 v4.22 逐字一致（换装/消息红点/在树补帧/
//     横幅·气泡·胶囊各段/纯黑/设置全未动）。
//     回滚 = v4.22。
//   v4.24（2026-12-26，诊断增量版：v4.23 基线 + 红点逐
//     tab 诊断日志）：v4.20 起对 ident 4（消息）做红点
//     源头屏蔽，但真机截图（2026-12-26 13:41）显示消息
//     槽红点仍在；源码级审计已定案——红点管线无误
//     （dotStates 全局唯一写入点、屏蔽行在已发布二进
//     制中在位且位置正确、截图红点像素实测即覆盖点本
//     人），唯一解释是消息 model 的运行时 identifier
//     ≠ 4（静态推的 4 从未被真机证过；运行时日志里出
//     现过的 ident 只有 0 与 5）。本版只加日志查真编
//     号、不改屏蔽逻辑（ident==4 那行原样保留）：
//     ①ZPSwapSyncInner 逐 model 循环内拼逐下标诊断
//     串 [i:ident=N raw=R badge=B fin=F]（raw = 回落
//     redDotShown 之后、badge 抑制与 ident 抑制之前
//     的原始点状态；badge = badgeText 是否非空；fin =
//     写入 dotStates 的最终值），存原生栏 associated
//     （kNavSwapDotDiagKey，与上轮不同才更新）；
//     ②ZPSwapSyncDots 在 ZPSwapApplyDotVisibility 置
//     hidden 后，把每点 hidden 实值以 h=[…] 并入同
//     一字符串尾部（闭环 want→hidden）；③诊断「红
//     点」行改为逐下标输出该串（读不到回落旧格式），
//     锚定/应显/在屏/总数统计保留。日志代码纯旁路记
//     录，不改变任何 dotShown/want/hidden 的计算与
//     时序。其余与 v4.23 逐字一致（换装/在树补帧/
//     搜索滤段+记录/语音否决/AI 胶囊容器层清理/各拦
//     截段/纯黑/设置全未动）。回滚 = v4.23。
//   v4.25（2026-12-26，用户要求版：v4.24 基线 + 两处修
//     复，搜索落地页删段换真名单 + AI 胶囊改挂自身）：
//     起因：v4.23 真机诊断（2026-12-26 16:04 用户导出）
//     钉死两处落点错误——
//     修复一（滤段名单换真类名）：数据源钩子确被调用
//     （4 次，self=AlphaSearchViewControllerV1），返回
//     的却是 Model 层对象（HistoryModelV2/
//     ExploreModelV2/TrendingLoadingModel），v4.21 起
//     按 SectionDataContent 层类名（ExploreContent/
//     HotSearchContent/HideHotSearchContent）过滤是错
//     层、必然零命中。静态复核工厂
//     listAdapter:sectionControllerForObject:
//     （0x1091da3f0）：Explore 三态（ModelV2/
//     LoadingModelV2/ErrorModelV2）→
//     ExploreSectionControllerV2（猜你想搜），
//     TrendingModel/TrendingLoadingModel →
//     TrendingSectionController（大家都在搜），
//     TrendingErrorModel 无 cast 落兜底、同属热搜槽错
//     误态。本版过滤改按 NSStringFromClass 全名精确
//     匹配滤 6 个 Model 类（ExploreModelV2/
//     ExploreLoadingModelV2/ExploreErrorModelV2/
//     TrendingModel/TrendingLoadingModel/
//     TrendingErrorModel），HistoryModelV2/
//     PresetModelV1 及其余一切对象保留；旧 Content
//     三名（死条目）删除。滤除时被滤类名记信号日志
//     （按类名去重），诊断「滤除段」计数即本名单实
//     际滤除数；钩子调用计数与返回元素类名记录保留
//     不动。
//     修复二（AI 胶囊改挂自身落地摘除）：v4.23 容器层
//     影子四次全记「胶囊不在场」——真机时序钉死：每
//     次进搜索页头部新建，AISearchContainerView 先
//     落位、胶囊后出生，容器落地那一刻胶囊还不在它
//     的 subviews 里，容器层触发已被证伪。本版删容
//     器层影子及未命中日志（死代码），改仿语音入口
//     的成功模式：对胶囊本体 AISearchSwitchView 落
//     didMoveToSuperview 类影子（安装时扫自有方法表
//     分路：无自有实现走 class_addMethod 新增、有则
//     ZHSwap 交换，super 起点用 UIView IMP 直调）；
//     胶囊落地且 superview 为 AISearchContainerView
//     时才执行清理（宿主不符跳过并记一条信号）：在
//     容器 subviews 中定位 AISearchTextView 兄弟
//     （未定位则跳过并记原因、不动胶囊）→ 失活容器
//     constraints 中涉胶囊的全部约束 → 胶囊
//     removeFromSuperview → 补 textView.bottom ==
//     容器.bottom − 13.5（常量口径与 v4.23 裁决一
//     致，全文恰 1 处；同参补偿约束已在场则不重复
//     加）→ 容器 setNeedsLayout；计数 +1、信号日志
//     记一行（含实例指针）。每实例防重入用关联标
//     记：落地置位、离树（superview=nil）清位——宿
//     主日后重加胶囊会再次触发影子、再次摘除（与语
//     音否决同理，无需 setHidden 否决）。诊断「AI
//     搜索胶囊」段改报新机制：开关类/容器类/文本类
//     命中 + 影子状态 + 已摘除计数。
//     其余与 v4.24 逐字一致（红点逐 tab 日志与
//     ident==4 屏蔽行、语音入口双影子、在树补帧、
//     换装、横幅·气泡各段、纯黑、设置全未动）。
//     回滚 = v4.24。
//
//   v4.26（2026-12-26，闪退修复版：v4.25 基线 + AI 胶囊
//     改常量手术，撤销摘除）：起因：v4.25 真机进入搜索
//     页闪退，.ips 定案——EXC_CRASH/SIGABRT，未捕获
//     NSException 抛自 CoreAutoLayout
//     -[NSLayoutConstraint
//     _setActive:mutuallyExclusiveConstraints:]（经
//     +[NSLayoutConstraint
//     _addOrRemoveConstraints:activate:]），调用方为知
//     乎主程序自身帧（搜索 VC viewDidLoad/布局链），
//     zhplugin 帧不在栈上。机制：v4.25 在胶囊落地时
//     removeFromSuperview + 失活其约束，知乎随后激活
//     胶囊的 SnapKit 约束时该视图已脱离层级 →「no
//     common ancestor」类异常。对宿主视图做摘除/约束
//     增删与宿主自身的约束管理冲突，此路封死。
//     新机制「原地压瘪」：删摘除式清理整段（失活约
//     束/removeFromSuperview/新增补偿约束/
//     kZPAISearchCompConstant 全删），不摘除、不增
//     删、不激活/失活任何约束，只改宿主自有约束的
//     constant + 隐藏：触发仍用 AISearchSwitchView
//     的 didMoveToSuperview 影子（宿主须为
//     AISearchContainerView，不符跳过记原因），触发
//     时在容器 constraints + 胶囊自身 constraints 两
//     处找——高度约束（firstItem==胶囊、
//     firstAttribute==Height、secondItem==nil，解码
//     行 208、期望 constant=26）与底距约束
//     （firstItem==胶囊、firstAttribute==Bottom、
//     secondItem==容器、secondAttribute==Bottom，
//     解码行 207、期望 constant=−14）→ 两条各自
//     constant 置 0。两条都定位并改成才算成功（计数
//     +1、信号日志记一行）；任一未定位记未命中原因
//     （高度未定位/底距未定位 + 实读到的相关
//     constant 值），不动任何东西。期望值 26/−14
//     只作定位旁证（对不上也照改、日志注明实值），
//     定位判据是 item/attribute 结构。几何自证：
//     text.bottom = 胶囊.top − 13.5（解码行 196）为
//     文本唯一底锚，高度 0 + 底距 0 后胶囊.top 与容
//     器.bottom 重合，text.bottom 自动落到容器
//     .bottom − 13.5，即原补偿目标，无需新增约束。
//     改后容器 setNeedsLayout、胶囊 hidden=YES；另
//     给 AISearchSwitchView 加 setHidden: 否决影子
//     （该类无自有 setHidden:，class_addMethod 模
//     式同语音入口否决影子，与 didMove 影子同批在
//     +load 安装段装好、清理触发前已在岗）：任何
//     setHidden:NO 改 YES 并计「胶囊复活否决」，
//     setHidden:YES 放行。防重入：同一实例已手术关
//     联标记，重复落地不重复计数（constant 已为 0
//     时幂等跳过）。诊断段改标 v4.26，改报手术成功
//     次数/未命中原因计数/复活否决次数/类命中（开
//     关类/容器类）。
//     其余与 v4.25 逐字一致（滤段六真名名单、红点
//     逐 tab 日志与 ident==4 屏蔽行、语音入口双影
//     子、在树补帧、换装、横幅·气泡各段、纯黑、设
//     置全未动）。
//     回滚 = v4.23（v4.25 已证闪退、勿用；v4.24 纯诊
//     断增量亦可）。
//// 纯黑背景口径（本轮静态定案，详见 PATCH_NOTES v3 段）：
//   知乎颜色总发色点是 ZHThemeManage（ZHCoreTheme）：
//     +colorWithName:ignoreNight: 先把名字经 performSelector 解析成 ZHColorModel 单例
//     （+[ZHColorModel Map<Name>]），再统一走 +colorWithModel:ignoreNight:；
//     后者内部按 +[ZHThemeManage isNightMode]（读 NSUserDefaults NIGHT_MODE_KEY）
//     在 model.colorLight / model.colorNight 间二选一返回。
//   故只 swizzle +colorWithModel:ignoreNight: 一个点即覆盖全部原生取色路径。
//   画布 token（ZHColorModel 全部令牌逐个反汇编其 builder 提取 light/night
//   色值；setter 桩经 selref 核实为 setColorLight:/setColorNight:，以 99A 已知
//   值校验通过）：夜值命中 #191B1F / #212429 的令牌全集（身份制命中集，9 个）：
//     MapUIFrame99A = #FFFFFF / #191B1F（主画布，与主文本 MapText02A 恰为反相，约 190 处引用）
//     GBK99A        = #FFFFFF / #191B1F（GB 新色板主画布孪生——feed 疑走此令牌）
//     MapUIFrame10A = #F8F8FA / #212429（二级/分组画布，约 150 处引用）
//     GBK10A        = #F8F8FA / #212429（10A 的 GB 孪生）
//     GBK09B = #EBECED / #212429、GBK12A = #F8F8FA / #212429、GBL10A = #F8F8FA / #212429
//     MapUIFrame08B = #C4C7CE / #212429、MapUIFrame09B = #EBECED / #212429
//       （08/09 边框族：旧版以「夜值同为 #212429、身份制避开误伤」为由排除；
//        本轮逐令牌反汇编核对后按夜值全集口径纳入，在此标注以便回溯）
//   命中规则（身份制，不是色值制）：夜间 && 开关开 && !ignoreNight && model 为
//     上述 9 令牌单例之一 → 返回纯黑。其余令牌一律不动（全表已枚举：卡片
//     MapUIFrame99C/GBK99C 夜 #282B30、MapUIFrame10C/GBK10C 夜 #000000、
//     文本/VIP/品牌色夜值均非此二值，不在集内）。旧版只认 99A/10A 时 feed 仍
//     #191B1F——feed 取色不走这两令牌，本轮扩集收口（GBK99A 为头号嫌疑）。
//   日间零改动：isNightMode 为假时原样透传（含 ignoreNight=YES 的强制日间取色）。
//   可逆：hook 每次取色实时判定，不改模型存量、不存档快照；关开关或切回日间，
//     后续取色立即恢复主题原色。开关切换时补发知乎自己的主题刷新通知
//     （kNSObjectUpdateThemeHighNotification / kNSObjectUpdateThemeNormalNotification /
//      kRNUpdateThemeNormalNotification，即 +setNightMode: 内部同款三连，不动 NIGHT_MODE_KEY、
//      不调 +changeTheme——那是带快照动画的日夜翻转，误调会把日夜模式翻过去），
//     让已在屏的页面按原渠道重新取色重绘。
//   安装时机（本轮定案改为源头提前）：主题发色点 hook 在 +load 即装——赶在任何页面
//     建成取色之前。内容区画布色是基类 ZHViewController 在 viewDidLoad 一次性取走
//     的存量，+1s 延迟装钩时首页早已建成、事后补救（主题通知/窗口清扫）都够不着它
//     （清扫还误伤过底栏附近的画布色容器，已整段删除）。+load 里只做发色点类方法
//     swizzle 这一件最小动作；画布模型保持懒解析（首次取色时 dispatch_once 解析，
//     +load 里绝不碰 ZHColorModel——首版闪退的嫌疑正是 +load 期急切解析）。
//     底栏/设置两段仍维持 didFinishLaunching + 1s 延迟安装，与本段无关。
//
// 开关与入口：
//   玻璃：NSUserDefaults 键 ZHPlugin.GlassBar（新键不存在时回读旧键 ZHGlassBar.Enabled 迁移），默认开。
//   纯黑：NSUserDefaults 键 ZHPlugin.BlackBG，默认开。
//   设置页入口：ZHCommonSettingViewController 里锚定 contactsCellInfo（「查看通讯录好友」行模型对象），
//     在其所在组数组内插到它正上方，连插三行（自上而下：玻璃底栏、纯黑背景、诊断信息），开关行用
//     ZHSettingCellInfo 官方工厂 +switchCellInfoForTitle:subTitle:action:on: 构造（原生 cell 渲染），
//     诊断行用 +normalCellInfoForTitle:subTitle:target:selector: 构造（点击复制诊断文本到剪贴板，纯读取）；
//     另留长按底栏 0.8s 切换玻璃作兜底入口。
// 纯运行时 swizzle + 类动态加方法，无 substrate 依赖；玻璃类全部动态解析。本文件按 MRC 编写：
//   凡赋给 associated/全局的对象一律 alloc/init 或 RETAIN 持有（WCBlack v3 首启闪退教训）。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <math.h>
#import <stdlib.h> // v4.3：GuideBubbleView 类表扫描用 malloc/free
#import <dlfcn.h>
#import <execinfo.h>
#import <unistd.h> // v4.10：会话标记用 getpid

static char kNavHostKey;   // 自建导航容器（透明 UIView，挂 keyWindow）
static char kNavGlassKey;  // 导航玻璃面（ZPGlassView，垫在容器内 index 0）
static char kNavSegKey;    // 透明分段控件（ZPGlassSegmentedControl N 段，借系统透镜，v4/v4.2）
static char kNavSegBarKey; // 分段控件回指原栏（ASSIGN，路由取 model 用，v4）
static char kNavBtnsKey;   // 显示按钮数组（NSMutableArray<ZPNavButton>，与恢复的 tab 一一对应，v4.2）
static char kNavModelsKey; // 上轮恢复的 model 数组（NSArray，占位宽度/诊断用，v4.2）
static char kNavMadeItemsKey; // 自建 item 视图缓存（NSMutableArray，离树持有读数据，v4.2）
static char kNavSelKey;    // 最近一次选中槽位（NSNumber，透镜落位兜底）
static char kNavRetryKey;     // 冷启直达重试计数（NSNumber，0.1s 一拍、上限 30 ≈ 3s）
static char kNavRetryPendKey; // 冷启直达重试在途标记（防并行重试链）
static char kNavOrigParentKey; // 被摘原栏的原父视图（RETAIN，v3.3：关玻璃时按记录放回）
static char kNavOrigIndexKey;  // 被摘原栏在原父视图中的子视图位次（NSNumber，v3.3）
static char kNavIdentifiedKey; // 槽位已确切识别（bar.items 全量读到，v4.2：此前分段控件禁用、胶囊占位）
static char kNavFollowKey;    // 跟随状态：知乎最近一次要求原栏隐藏与否（NSNumber BOOL，v3.9）
static char kNavFollowSrcKey; // 最近一次跟随信号来源（NSString，v3.9，诊断用）
static char kNavFollowCntKey; // 跟随信号计数（NSNumber，v3.9，诊断用）
static char kNavProbeKey;      // 换装原生栏（UITabBar，RETAIN，v4.6 探针键沿用）
static char kNavProbeStateKey; // 换装状态（NSNumber：0未试/1构建中/2当班/3已回滚，v4.6 键沿用、v4.7 语义）
static char kNavProbeReasonKey;// 最近一次兜底原因（NSString，RETAIN，v4.6，诊断用）
static char kNavProbeFailCntKey;// 兜底触发累计次数（NSNumber，v4.6，诊断用）
static char kNavProbeSigKey;   // 上轮换装 items 构建签名（NSString，RETAIN，v4.6 键沿用）
static char kNavSwapBackKey;   // 原生栏回指原栏（ASSIGN，挂原生栏上，delegate 路由用，v4.7）
static char kNavSwapDotsKey;   // 红点浮层数组（NSMutableArray<UIView>，与原生栏 items 一一对应，RETAIN，v4.7）
static char kNavSwapDotWantKey;// 单只红点的应显标记（NSNumber，挂红点自身，v4.7）
static char kNavSwapDidSelKey; // 原生栏 didSelectItem 回调计数（NSNumber，v4.7，诊断用）
static char kNavSwapRouteKey;  // 漏斗直调计数（NSNumber，v4.7，诊断用）
static char kNavSwapDotModeKey;// 红点锚定模式（NSString：实帧/分数回落，RETAIN，v4.7，诊断用）
static char kNavSwapDotDiagKey;// 红点逐下标诊断串（NSString，挂原生栏上，RETAIN，v4.24，诊断用）
static char kNavHideAtKey;     // 原栏最近一次 setHidden:YES 写入时刻（NSNumber/NSDate 参考时刻，v4.9 对账判据）
static char kNavShowAtKey;     // 原栏最近一次 setHidden:NO 写入时刻（NSNumber/NSDate 参考时刻，v4.9 对账判据）
static char kNavReconSchedKey; // 对账排队计数（NSNumber，v4.9，诊断用）
static char kNavReconActKey;   // 对账执行计数（NSNumber，v4.9，诊断用）
static char kNavReconSkipKey;  // 对账跳过计数（NSNumber，v4.9，诊断用）
static char kNavReconLastKey;  // 最近一次对账决定（NSString，RETAIN，v4.9，诊断用）
static NSTimeInterval gZP49FacadeHideAt = 0; // ZHAppModuleAPI 门面最近一次藏调用时刻（NSDate 参考时刻口径，v4.9 门面观察钩写、对账读）
static NSInteger gZP49FacadeHideCnt = 0;     // ZHAppModuleAPI 门面藏调用总计数（v4.9，诊断用）
static char kSchedKey;     // 已排队布局标记
static char kLayoutLockKey; // layoutSubviews 重入锁（per-instance）
static char kGestureKey;   // 长按兜底手势（RETAIN）

#pragma mark - 工具

static id ZHGetObj(id obj, NSString *selName) {
    SEL s = NSSelectorFromString(selName);
    if (!obj || ![obj respondsToSelector:s]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(obj, s);
}
static BOOL ZHGetBool(id obj, NSString *selName, BOOL dflt) {
    SEL s = NSSelectorFromString(selName);
    if (!obj || ![obj respondsToSelector:s]) return dflt;
    return ((BOOL (*)(id, SEL))objc_msgSend)(obj, s);
}
static void ZHSetBool(id obj, NSString *selName, BOOL v) {
    SEL s = NSSelectorFromString(selName);
    if (!obj || ![obj respondsToSelector:s]) return;
    ((void (*)(id, SEL, BOOL))objc_msgSend)(obj, s, v);
}

#pragma mark - 开关状态（集中读写，与入口解耦）

static NSString * const kZPGlassKey = @"ZHPlugin.GlassBar";
static NSString * const kZPGlassLegacyKey = @"ZHGlassBar.Enabled";
static NSString * const kZPBlackKey = @"ZHPlugin.BlackBG";
static NSString * const kZPSwapFuseOffKey = @"ZHPlugin.NativeSwapFuseOff"; // v4.7：换装保险丝落盘关态（触发置 YES，用户手动拨动玻璃开关才清）

static BOOL ZHGlassEnabled(void) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    if ([ud objectForKey:kZPGlassKey] == nil) {
        // 迁移：新键没写过时读一次旧键（旧 ZHGlassBar 时代的存档）
        if ([ud objectForKey:kZPGlassLegacyKey] != nil)
            return [ud boolForKey:kZPGlassLegacyKey];
        return YES; // 默认开
    }
    return [ud boolForKey:kZPGlassKey];
}

static BOOL ZPBlackEnabled(void) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    if ([ud objectForKey:kZPBlackKey] == nil) return YES; // 默认开
    return [ud boolForKey:kZPBlackKey];
}

// 换装保险丝落盘关态（v4.7）：保险丝触发时置 YES、本会话与跨
// 启动都不再重试换装（防数据条件恒定坏时每启横跳）；只在用户
// 手动拨动玻璃开关（ZHSetGlassEnabled 收到与现值不同的目标）
// 时清——那是用户明确的重试动作。
static BOOL ZPSwapFuseOffPersisted(void) {
    return [[NSUserDefaults standardUserDefaults] boolForKey:kZPSwapFuseOffKey];
}
static void ZPSwapSetFuseOffPersisted(BOOL off) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    if (off) [ud setBool:YES forKey:kZPSwapFuseOffKey];
    else [ud removeObjectForKey:kZPSwapFuseOffKey];
    [ud synchronize];
}

static NSHashTable *gLiveBars = nil; // weak 持有所有见过的 ZHTabBarNew（alloc/init 持有表本身）
static void ZHRegisterBar(UIView *bar) {
    if (!gLiveBars) gLiveBars = [[NSHashTable alloc] initWithOptions:NSPointerFunctionsWeakMemory capacity:0];
    if (bar) [gLiveBars addObject:bar];
}

static void ZHApplyBar(UIView *bar); // 前置声明，定义在布局节
static void ZHRequestApply(UIView *bar); // 前置声明，定义在布局节
static void ZHNavDetachBar(UIView *bar); // 前置声明，定义在布局节（出生钩摘除原栏用）
static BOOL ZHNavIsBuilt(UIView *bar); // 前置声明，定义在布局节（安装段启动清扫用）
static void ZHNavKickRetry(UIView *bar); // 前置声明，定义在布局节（安装段启动清扫用）
static NSInteger ZPSwapSync(UIView *bar); // 前置声明，定义在换装节（v4.7：返回 当班/未就绪/已回滚）
static void ZPAppendSwapDiag(NSMutableString *s, UIView *bar); // 前置声明，定义在换装节（v4.7）
static void ZPAppendSignalDiag(NSMutableString *s); // 前置声明，定义在跟随节（v4.8：信号链日志导出）
static void ZPSwapRemoveDots(UIView *bar); // 前置声明，定义在换装节（v4.7：红点浮层撤除，摘除节换保留时先用）
static void ZPSwapApplyDotVisibility(UIView *bar); // 前置声明，定义在换装节（v4.7：setHidden: 钩子同轮重算红点显隐）
static void ZPSwapScheduleReconcile(UIView *bar); // 前置声明，定义在换装节（v4.9：切页后对账排队，路由点先用）
static void ZPSignalLog(NSString *line); // 前置声明，定义在跟随节（v4.8 基础设施，v4.9 对账先用）
static UIWindow *ZPKeyWindow(void); // 前置声明，定义在布局节（导航落位用）
static NSString *ZPBuildDiagnostics(void); // 前置声明，定义在设置页节（诊断行）
static void ZPAppendBannerDiag(NSMutableString *s); // 前置声明，定义在横幅拦截节（v3.10）
static NSString *ZPColorDesc(UIColor *c); // 前置声明，定义在诊断行节（bg 侦测记录先用）
static BOOL gThemeHookInstalled = NO; // 主题段已装标记：+load 期即安装，诊断行也要读，故在此声明（安装节不再重复定义）

static void ZHSetGlassEnabled(BOOL on) {
    // v4.7：开关值真正变化 = 用户手动拨动（设置页/长按兜底都经
    // 此），清换装保险丝落盘关态，给换装一次重试机会；同值重
    // 入不清（apply 链不经此函数，无误清之虞）。
    if (on != ZHGlassEnabled()) ZPSwapSetFuseOffPersisted(NO);
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud setBool:on forKey:kZPGlassKey];
    [ud synchronize];
    for (UIView *bar in [gLiveBars allObjects]) ZHApplyBar(bar);
    NSLog(@"[zhplugin] glass switch -> %@", on ? @"ON" : @"OFF");
}

#pragma mark - 纯黑背景（主题发色点）

// 颜色系统的夜间权威：+[ZHThemeManage isNightMode]（与发色点内部判定同源）；
// 取不到时回落 ZHTabBarNewTheme.share.isDark，再回落 keyWindow 的 trait。
static BOOL ZPAppIsNight(void) {
    Class tmCls = NSClassFromString(@"ZHThemeManage");
    if (tmCls && [tmCls respondsToSelector:@selector(isNightMode)])
        return ((BOOL (*)(id, SEL))objc_msgSend)(tmCls, @selector(isNightMode));
    Class themeCls = NSClassFromString(@"ZHTabBarNewTheme");
    if (themeCls && [themeCls respondsToSelector:@selector(share)]) {
        id share = ((id (*)(id, SEL))objc_msgSend)(themeCls, @selector(share));
        if (share && [share respondsToSelector:@selector(isDark)])
            return ZHGetBool(share, @"isDark", NO);
    }
    UIWindow *win = nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w.isKeyWindow) { win = w; break; }
    }
    if (!win) win = [UIApplication sharedApplication].windows.firstObject;
    return win.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
}

// 画布令牌命中集（身份制）：夜值 == #191B1F / #212429 的 ZHColorModel 令牌
// 全集（逐个反汇编 builder 提取 light/night 定集，清单与色值见文件头纯黑段）。
// 懒解析 + 静态持有（MRC）：只在取色 hook 命中路径（ZPIsCanvasModel，且纯黑已开）
// 首次真正需要时经 dispatch_once 解析；安装路径绝不预先解析——安装期触发
// ZHColorModel 的 +initialize/单例构造曾疑致启动闪退（2026-11-26 对照实验定性）。
// 解析失败（类/方法不存在）则集合为空，纯黑静默不生效，不崩。
static NSMutableSet *gCanvasSet = nil; // 命中令牌单例集（alloc/init 静态持有）
static void ZPResolveCanvasModels(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Class cmCls = NSClassFromString(@"ZHColorModel");
        if (!cmCls) return;
        gCanvasSet = [[NSMutableSet alloc] init];
        NSArray *names = @[@"MapUIFrame99A", @"GBK99A",
                           @"MapUIFrame10A", @"GBK10A",
                           @"GBK09B", @"GBK12A", @"GBL10A",
                           @"MapUIFrame08B", @"MapUIFrame09B"];
        for (NSString *name in names) {
            SEL s = NSSelectorFromString(name);
            if ([cmCls respondsToSelector:s]) {
                id m = ((id (*)(id, SEL))objc_msgSend)(cmCls, s);
                if (m) [gCanvasSet addObject:m];
            }
        }
    });
}
static BOOL ZPIsCanvasModel(id model) {
    if (!model) return NO;
    ZPResolveCanvasModels();
    // 指针身份比对（不走 isEqual:，防令牌类重写相等语义时误判）
    for (id m in gCanvasSet) if (m == model) return YES;
    return NO;
}
// 诊断用：命中集已解析个数（未解析返回 -1；纯读取，不触发解析）
static NSInteger ZPCanvasResolvedCount(void) {
    return gCanvasSet ? (NSInteger)gCanvasSet.count : -1;
}

static IMP gOrigColorWithModel = NULL;
static id ZP_Theme_colorWithModel(id self, SEL _cmd, id model, BOOL ignoreNight) {
    id color = ((id (*)(id, SEL, id, BOOL))gOrigColorWithModel)(self, _cmd, model, ignoreNight);
    if (!ignoreNight && ZPBlackEnabled() && ZPAppIsNight() && ZPIsCanvasModel(model))
        return [UIColor blackColor];
    return color;
}

// 开关切换后让已在屏页面按知乎原渠道重新取色：补发 +setNightMode: 内部同款三条主题通知
// （只发通知，不动 NIGHT_MODE_KEY、不调 +changeTheme 的日夜翻转动画路径）。
static void ZPPostThemeRefresh(void) {
    BOOL night = ZPAppIsNight();
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc postNotificationName:@"kNSObjectUpdateThemeHighNotification" object:nil];
    [nc postNotificationName:@"kNSObjectUpdateThemeNormalNotification" object:nil];
    [nc postNotificationName:@"kRNUpdateThemeNormalNotification" object:nil
                    userInfo:@{ @"isNight": @(night) }];
}

static void ZPSetBlackEnabled(BOOL on) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud setBool:on forKey:kZPBlackKey];
    [ud synchronize];
    void (^apply)(void) = ^{
        // 主题钩已在 +load 源头装好：切换后补发主题通知，让已在屏页面按原渠道重取色
        ZPPostThemeRefresh();
        for (UIView *bar in [gLiveBars allObjects]) ZHApplyBar(bar);
    };
    if ([NSThread isMainThread]) apply();
    else dispatch_async(dispatch_get_main_queue(), apply);
    NSLog(@"[zhplugin] blackbg switch -> %@", on ? @"ON" : @"OFF");
}

#pragma mark - 玻璃构造（SJJ 全序列：旗标门控 + 公开通道自装 + host 层级内垫底）

// 按 SAMPLE41_ANALYSIS.md 的 SJJChatGlassStore 全序列构造（A/B 包
// 真机验真通过）：①安装路径——不用「吞噬 setEffect: + applyEffect:
// 绕行 super」，用 SJJ 的旗标门控：setEffect: 在旗标开时就是真通
// 道，安装统一经 zpUpdateMaterial:（置旗→公开通道自装→清旗）+ 变
// 更门控；②挂载形态——玻璃长在自建透明 host 内部 index 0（层级
// 内部，三家样本的共同形态），不直挂窗口当浮岛。外加 bg 写入方
// 身份捕获（ZPGlassView 覆写 setBackgroundColor: 记调用方，诊断
// 保留）。承载与落位在布局节。
//
// iOS 26 玻璃类全部运行时取类、无硬链接（构建 SDK 不含其头文件）：
// UIGlassEffect / UICornerConfiguration。
// 取类失败（<iOS 26）时工厂返回 nil，布局节据此静默不建导航。

static id ZHMakeGlassEffect(BOOL interactive) {
    Class cls = NSClassFromString(@"UIGlassEffect");
    if (!cls || ![cls respondsToSelector:@selector(effectWithStyle:)]) return nil;
    // UIGlassEffectStyle: Regular = 0（本轮只用 Regular，XHSNative/DYKiller 主口径）
    id fx = ((id (*)(id, SEL, long))objc_msgSend)(cls, @selector(effectWithStyle:), 0L);
    if (fx && interactive && [fx respondsToSelector:@selector(setInteractive:)])
        ((void (*)(id, SEL, BOOL))objc_msgSend)(fx, @selector(setInteractive:), YES);
    return fx; // 工厂方法返回值按惯例 autorelease，MRC 下调用方在池内即用，安全
}

static id ZHCapsuleCornerConfiguration(void) {
    Class cls = NSClassFromString(@"UICornerConfiguration");
    if (!cls || ![cls respondsToSelector:@selector(capsuleConfiguration)]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(cls, @selector(capsuleConfiguration));
}

// effect 通道计数（诊断取证）：
//   gSetEffectExtCount —— ZPGlassView 的 setEffect: 在旗标关时被外部调
//     用的次数（吞掉并计数；zpUpdateMaterial: 置旗后自装走放行支路、
//     不计入此数）。
//   gSetEffectLastClass —— 最近一次外部传入 effect 的类名（RETAIN；从
//     未发生时为 nil，诊断显示「-」）。
//   gZPInstallCount —— zpUpdateMaterial: 真正装入 effect 的次数（变更
//     门控跳过的调用不计）。
static NSUInteger gSetEffectExtCount = 0;
static NSString *gSetEffectLastClass = nil; // RETAIN
static NSUInteger gZPInstallCount = 0;

// bg 写入方捕获（诊断取证，本轮第二使命）：ZPGlassView 覆写
// setBackgroundColor: 时，除值外再记调用方——返回地址经 dladdr 解析
// 所属镜像名与镜像内偏移（主程序报 osee2unifiedRelease+0x…、系统库
// 报库名），至多留前 4 次详细记录。记录函数 ZPRecordBgWrite 定义在
// 本节下方（bg 捕获段），此处先声明。
static void ZPRecordBgWrite(UIColor *color, void *retAddr);

// 取一只 effect 的 style（UIGlassEffect 的 style 属性，运行时读；非
// 玻璃 effect 或读不到返回 -1）——zpUpdateMaterial: 变更门控用。
static long ZPEffectStyle(id fx) {
    if (!fx) return -1;
    Class glassCls = NSClassFromString(@"UIGlassEffect");
    if (!glassCls || ![fx isKindOfClass:glassCls]) return -1;
    if (![fx respondsToSelector:@selector(style)]) return -1;
    return ((long (*)(id, SEL))objc_msgSend)(fx, @selector(style));
}

// ZPGlassView（SJJ 的 SJJChatGlassView 同构）：setEffect: 旗标门控——
// 实例旗标 zpInstalling 为 NO 时，外部赋值一律吞掉并计数；为 YES 时
// 走 [super setEffect:] 放行。安装统一经 zpUpdateMaterial:（置旗→经
// 公开的 setEffect: 通道自装→清旗），与 DYKiller 的「吞噬 + 自有
// applyEffect: 绕行 super」是两条不同的安装路径，本轮换 SJJ 的。
// 另覆写 setBackgroundColor: 做 bg 写入方捕获（先记再放行，只记不钉）。
@interface ZPGlassView : UIVisualEffectView {
    BOOL _zpInstalling;
}
- (void)zpUpdateMaterial:(UIVisualEffect *)effect;
@end

@implementation ZPGlassView
- (void)setEffect:(UIVisualEffect *)effect {
    if (!_zpInstalling) {
        // 旗标关：外部调用——吞掉并计数，不调 super、不写任何状态。
        gSetEffectExtCount++;
        NSString *cls = effect ? NSStringFromClass(object_getClass(effect)) : @"nil";
        if (![cls isEqualToString:gSetEffectLastClass]) {
            [gSetEffectLastClass release];
            gSetEffectLastClass = [cls retain];
        }
        return;
    }
    // 旗标开：引擎自装（zpUpdateMaterial: 内），放行父类真装。
    [super setEffect:effect];
}
- (void)zpUpdateMaterial:(UIVisualEffect *)effect {
    // 变更门控（SJJ configureSlot 同款）：目标与现 effect 同为
    // UIGlassEffect 且 style 一致 → 不重装；两者皆 nil → 无事可做；
    // 现 effect 为 nil 而目标非 nil（或 style 真变）→ 真装并计数。
    UIVisualEffect *cur = self.effect;
    if (effect && cur) {
        long wantStyle = ZPEffectStyle(effect);
        long curStyle = ZPEffectStyle(cur);
        if (wantStyle >= 0 && wantStyle == curStyle) return;
    }
    if (!effect && !cur) return;
    _zpInstalling = YES;
    [self setEffect:effect];
    _zpInstalling = NO;
    gZPInstallCount++;
}
- (void)setBackgroundColor:(UIColor *)color {
    // 写入方捕获：先记（值 + 调用方返回地址），再放行写入本身
    // （只记不钉——不回写、不拦截，写入照常落到视图上）。
    ZPRecordBgWrite(color, __builtin_return_address(0));
    [super setBackgroundColor:color];
}
@end

// 玻璃视图工厂（导航玻璃面/透镜共用）：只负责「空身创建 + 一次性
// 塑形」，不入树、不装 effect（入树与后装在布局节按 SJJ 次序完
// 成）。空身：initWithFrame: 创建、出生无 effect。塑形仅此一次：
// 本体 capsule cornerConfiguration + contentView.layer
// masksToBounds + cornerRadius=高/2。无外壳、无 shadow、无任何装
// 饰层。UIGlassEffect 类取不到（<iOS 26）返回 nil，布局节据此静
// 默不建导航。
static ZPGlassView *ZHMakeNavGlassView(CGRect frame) {
    if (!NSClassFromString(@"UIGlassEffect")) return nil;
    ZPGlassView *v = [[ZPGlassView alloc] initWithFrame:frame];
    v.userInteractionEnabled = NO; // 玻璃层永不吃点击（点击归按钮）
    id cc = ZHCapsuleCornerConfiguration();
    if (cc && [v respondsToSelector:@selector(setCornerConfiguration:)])
        ((void (*)(id, SEL, id))objc_msgSend)(v, @selector(setCornerConfiguration:), cc);
    v.contentView.layer.masksToBounds = YES;
    v.contentView.layer.cornerRadius = frame.size.height / 2;
    return v; // +1，调用方转交 associated 持有后 release
}

// 点选弹跳门控（v3.1）：用户经自建按钮点选过至少一次才为 YES——
// 选中图标的 1.15 弹跳只跟用户点选驱动的切换，冷启首落位与程序
// 化切换保持安静。由 handler 的 zhPluginNavTapped: 在回链前置位。
static BOOL gNavUserTapped = NO;

#pragma mark - 自建导航按钮（数据从原栏 item 抄，几何自定）

// ZPNavButton：自建导航的单只按钮（UIControl）。内容只有图标在
// 上、标题在下，数据每轮维护时从原栏 item 视图同步（图标/头像
// 图、标题文、字体、色值——原栏选中/主题变化后图色随之变，两态
// 自动跟随）。点击经 handler 的 zhPluginNavTapped: 回原栏
// didClickTabBarItem:（原 item 的 itemControlClick 同一入口）。
@interface ZPNavButton : UIControl {
    UIImageView *_iconView;
    UILabel *_titleLabel;
    UILabel *_badgeLabel; // 未读角标（数字，v4.2 从原 item redDotLabel 同步）
    UIView *_dotView;     // 未读红点（无数字，v4.2 从 dotContainerView 同步）
    UIView *_bar;   // assign：原栏（按钮由 associated 挂在原栏上，生命周期从属原栏）
    id _model;      // RETAIN：原栏 item 的 model（点击回链用）
    BOOL _navSelected;
}
- (void)zpSetBar:(UIView *)bar model:(id)model;
- (UIView *)zpBar;
- (id)zpModel;
- (void)zpSyncIcon:(UIImage *)img avatar:(BOOL)avatar srcTint:(UIColor *)tint;
- (void)zpSyncTitle:(NSString *)title font:(UIFont *)font color:(UIColor *)color;
- (void)zpSyncBadgeText:(NSString *)text visible:(BOOL)visible
             dotVisible:(BOOL)dotVisible bgColor:(UIColor *)bg font:(UIFont *)font;
- (void)zpSetNavSelected:(BOOL)sel;
@end

@implementation ZPNavButton
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.userInteractionEnabled = NO; // v4：纯显示层（图标/文字），触摸全归分段控件
        _iconView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        [self addSubview:_iconView];
        _titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _titleLabel.textAlignment = NSTextAlignmentCenter;
        [self addSubview:_titleLabel];
        _badgeLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _badgeLabel.textAlignment = NSTextAlignmentCenter;
        _badgeLabel.textColor = [UIColor whiteColor];
        _badgeLabel.backgroundColor = [UIColor systemRedColor];
        _badgeLabel.font = [UIFont boldSystemFontOfSize:10];
        _badgeLabel.layer.cornerRadius = 8;
        _badgeLabel.layer.masksToBounds = YES;
        _badgeLabel.hidden = YES;
        [self addSubview:_badgeLabel];
        _dotView = [[UIView alloc] initWithFrame:CGRectZero];
        _dotView.backgroundColor = [UIColor systemRedColor];
        _dotView.layer.cornerRadius = 4;
        _dotView.layer.masksToBounds = YES;
        _dotView.hidden = YES;
        [self addSubview:_dotView];
    }
    return self;
}
- (void)dealloc {
    [_iconView release];
    [_titleLabel release];
    [_badgeLabel release];
    [_dotView release];
    [_model release];
    [super dealloc];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    _iconView.frame = CGRectMake((w - 28) / 2, 9, 28, 28);
    _titleLabel.frame = CGRectMake(0, 40, w, 13);
    // 角标贴图标右上角（原版 redDotLabel 同位）：高 16、宽随文字
    CGFloat bw = MAX(16, [_badgeLabel sizeThatFits:CGSizeMake(60, 16)].width + 8);
    _badgeLabel.frame = CGRectMake((w + 28) / 2 - 8, 3, bw, 16);
    _dotView.frame = CGRectMake((w + 28) / 2 - 6, 6, 8, 8);
}
- (void)zpSetBar:(UIView *)bar model:(id)model {
    _bar = bar;
    if (_model != model) { [_model release]; _model = [model retain]; }
}
- (UIView *)zpBar { return _bar; }
- (id)zpModel { return _model; }
- (void)zpSyncIcon:(UIImage *)img avatar:(BOOL)avatar srcTint:(UIColor *)tint {
    if (_iconView.image != img) _iconView.image = img;
    if (tint && _iconView.tintColor != tint) _iconView.tintColor = tint;
    // 头像圆形、图标方形：只在形态变化时写 layer（幂等）
    CGFloat want = avatar ? 14 : 0;
    if (_iconView.layer.cornerRadius != want) {
        _iconView.layer.cornerRadius = want;
        _iconView.layer.masksToBounds = avatar;
    }
}
- (void)zpSyncTitle:(NSString *)title font:(UIFont *)font color:(UIColor *)color {
    if (title && ![title isEqualToString:_titleLabel.text]) _titleLabel.text = title;
    if (font && _titleLabel.font != font) _titleLabel.font = font;
    if (color && _titleLabel.textColor != color) _titleLabel.textColor = color;
}
- (void)zpSyncBadgeText:(NSString *)text visible:(BOOL)visible
             dotVisible:(BOOL)dotVisible bgColor:(UIColor *)bg font:(UIFont *)font {
    if (text && ![text isEqualToString:_badgeLabel.text]) {
        _badgeLabel.text = text;
        [self setNeedsLayout]; // 宽度随文字，下一拍 layout 重排
    }
    if (bg && _badgeLabel.backgroundColor != bg) _badgeLabel.backgroundColor = bg;
    if (font && _badgeLabel.font != font) _badgeLabel.font = font;
    BOOL showBadge = visible && text.length > 0;
    if (_badgeLabel.hidden == showBadge) _badgeLabel.hidden = !showBadge;
    BOOL showDot = dotVisible && !showBadge;
    if (_dotView.hidden == showDot) _dotView.hidden = !showDot;
}
- (void)zpSetNavSelected:(BOOL)sel {
    BOOL was = _navSelected;
    _navSelected = sel;
    // 选中弹跳（v3.1）：NO→YES 且由用户点选驱动（gNavUserTapped）
    // 时，图标先撑到 1.15 再以低阻尼弹簧回弹归位（过冲即弹跳感）；
    // 冷启首落位/程序化切换不弹。
    if (sel && !was && gNavUserTapped) {
        _iconView.transform = CGAffineTransformMakeScale(1.15, 1.15);
        [UIView animateWithDuration:0.5 delay:0 usingSpringWithDamping:0.45
             initialSpringVelocity:0
                            options:UIViewAnimationOptionBeginFromCurrentState
                         animations:^{ _iconView.transform = CGAffineTransformIdentity; }
                         completion:nil];
    }
}
- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    CGFloat a = highlighted ? 0.55 : 1.0;
    _iconView.alpha = a;
    _titleLabel.alpha = a;
    // 按压反馈（v3.1）：按下图标缩到 0.9（快、硬），松开弹簧回弹
    // （慢、软）；与选中弹跳共用 _iconView.transform，均以
    // BeginFromCurrentState 衔接，前后动画不打架。
    [UIView animateWithDuration:(highlighted ? 0.18 : 0.45) delay:0
         usingSpringWithDamping:(highlighted ? 0.85 : 0.5)
          initialSpringVelocity:0
                        options:UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
        _iconView.transform = highlighted ? CGAffineTransformMakeScale(0.9, 0.9)
                                          : CGAffineTransformIdentity;
    } completion:nil];
}
@end

#pragma mark - 原栏 item 数据读取（按钮数据来源）

// 原栏可见 item 视图列表：stackView 的 arrangedSubviews 中未隐藏
// 者（ZHGlassBar 时代定案口径：item = ZHTabBarItemNormalView，父
// 链 item → stackView → ZHTabBarNew）。
static NSArray *ZHVisibleItems(UIView *bar) {
    UIView *stack = ZHGetObj(bar, @"stackView");
    NSArray *arranged = ZHGetObj(stack, @"arrangedSubviews");
    if (![arranged isKindOfClass:[NSArray class]]) return nil;
    NSMutableArray *vis = [NSMutableArray array];
    for (id v in arranged) {
        if (![v isKindOfClass:[UIView class]]) continue;
        UIView *uv = (UIView *)v;
        if (uv.hidden || uv.alpha < 0.01) continue;
        [vis addObject:uv];
    }
    return vis;
}

// item 的 model 与 identifier（枚举：Feed=0、Video=2、
// Notifications=4、More=5、Creation=8——v1 静态定案；
// didClickTabBarItem: 内部以整数比较 identifier）
static id ZHItemModel(UIView *item) { return ZHGetObj(item, @"model"); }
static NSInteger ZHModelIdentifier(id model) {
    if (!model || ![model respondsToSelector:@selector(identifier)]) return -1;
    return ((NSInteger (*)(id, SEL))objc_msgSend)(model, @selector(identifier));
}
static NSInteger ZHItemIdentifier(UIView *item) {
    return ZHModelIdentifier(ZHItemModel(item));
}

// 恢复的 tab 模型（v4.2）：动态读 bar.items 全量、排除中间 +
// （identifier==8）、其余按原序。现装底包两 tab 补丁只删了
// item 视图与 tabs 数组成员，bar.items 模型全量仍在（selectItem:
// 枚举 items 实证）；云配置换 tab（直答占看山位、Shop 出现）时
// 自动跟随。items 读不到时回落可见 item 的 model。
static NSArray *ZHNavModels(UIView *bar) {
    id items = ZHGetObj(bar, @"items");
    NSMutableArray *out = [NSMutableArray array];
    if ([items isKindOfClass:[NSArray class]]) {
        for (id m in (NSArray *)items) {
            NSInteger ident = ZHModelIdentifier(m);
            if (ident < 0 || ident == 8) continue;
            [out addObject:m];
        }
    }
    if (out.count >= 2) return out;
    [out removeAllObjects];
    for (UIView *it in ZHVisibleItems(bar)) {
        id m = ZHItemModel(it);
        NSInteger ident = ZHModelIdentifier(m);
        if (m && ident >= 0 && ident != 8) [out addObject:m];
    }
    return out.count ? out : nil;
}

// model 对应的 item 视图：先找原栏已有视图（stack arrangedSubviews
// / itemViews，0/5 两只），找不到就自建 ZHTabBarItemNormalView
// initWithModel: 离树持有（v4.2：底包补丁没建看山/消息视图）。
// 自建视图不入 stack、不改原栏还原形态；bind 的 KVO
// （badgeText/redDotShown/selected/avatarImage）照常喂数据，每轮
// 维护再对齐 themeDark/themeSelected 并 switchItemTheme 换两态。
static UIView *ZHNavItemViewForModel(UIView *bar, id model) {
    for (UIView *it in ZHVisibleItems(bar))
        if (ZHItemModel(it) == model) return it;
    id ivs = ZHGetObj(bar, @"itemViews");
    if ([ivs isKindOfClass:[NSArray class]])
        for (id v in (NSArray *)ivs)
            if ([v isKindOfClass:[UIView class]] && ZHItemModel((UIView *)v) == model)
                return (UIView *)v;
    NSMutableArray *made = objc_getAssociatedObject(bar, &kNavMadeItemsKey);
    if (!made) {
        made = [[NSMutableArray alloc] init];
        objc_setAssociatedObject(bar, &kNavMadeItemsKey, made,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [made release];
    }
    for (UIView *v in made)
        if (ZHItemModel(v) == model) return v;
    Class cls = NSClassFromString(@"ZHTabBarItemNormalView");
    if (!cls) return nil;
    UIView *v = nil;
    if (![cls instancesRespondToSelector:@selector(initWithModel:)]) return nil;
    @try {
        v = ((id (*)(id, SEL, id))objc_msgSend)([cls alloc],
                @selector(initWithModel:), model);
    } @catch (NSException *e) { [v release]; return nil; }
    if (!v) return nil;
    if ([v respondsToSelector:@selector(setDelegate:)])
        ((void (*)(id, SEL, id))objc_msgSend)(v, @selector(setDelegate:), bar);
    [made addObject:v];
    [v release]; // 数组持有
    return v;
}
// 自建视图每轮对齐主题/选中（已有视图由知乎自己维护，不碰）
static void ZHNavSyncMadeItem(UIView *bar, UIView *item) {
    NSMutableArray *made = objc_getAssociatedObject(bar, &kNavMadeItemsKey);
    if (!made || ![made containsObject:item]) return;
    BOOL dark = ZHGetBool(bar, @"themeDark", ZPAppIsNight());
    BOOL sel = ZHGetBool(ZHItemModel(item), @"selected", NO);
    BOOL dirty = NO;
    if (ZHGetBool(item, @"themeDark", !dark) != dark) {
        ZHSetBool(item, @"setThemeDark:", dark); dirty = YES;
    }
    if (ZHGetBool(item, @"themeSelected", !sel) != sel) {
        ZHSetBool(item, @"setThemeSelected:", sel); dirty = YES;
    }
    if (dirty && [item respondsToSelector:@selector(switchItemTheme)])
        ((void (*)(id, SEL))objc_msgSend)(item, @selector(switchItemTheme));
}

// 取图来源记录（v4.18，诊断用）：换装主循环每轮按过滤序下标
// 记本轮抓图来源（1=字形 iconImageView、2=头像
// avatarImageView、0=未记录），诊断换装块「取图来源」行读它。
static NSInteger gSwapIconSrc[16];

// 在树补帧计数（v4.19，诊断用）：ZPSwapFlipCapture 走在树
// 放行路（非 made + 原栏不上屏硬门）实际翻态的次数，本进
// 程累计；诊断换装块「在树补帧」行读它。
static NSInteger gSwapInTreeFlipCnt;

// item 的有效图标（v4.18 改三段式：字形优先、头像兜底）：
// 第一段 iconImageView 可见且有图先行（字形来源）；第二段
// avatarImageView 可见且有图才走（头像来源）；第三段回落
// iconImageView 的当前图（不论隐藏、可为 nil，与旧回落一
// 致）。顺序的由来：v4.14 及以前是头像优先，而只有「我的」
// 带头像视图，喂进原生栏的便恒是头像管线位图——透镜滑过
// 时的选中态重染只认字形来源，头像图只有放大/折射、没有
// 变色（冷启拖透镜到「我的」不变色、点一次才正常，其余三
// 格无头像视图、走字形路冷启即变色）。字形优先后「我的」
// 与其余三格同待遇；真人照片情形不受影响——照片在时
// iconImageView 为空/隐藏，第一段不成立、自动落回头像路。
// srcTint 只在字形路带回 iconImageView 的 tintColor（模板图
// 标靠它上色，复制时一并带走）；选中/主题态由知乎自己换
// 图，维护每轮同步即跟随。
static UIImage *ZHItemIcon(UIView *item, BOOL *isAvatar, UIColor **srcTint) {
    *isAvatar = NO;
    if (srcTint) *srcTint = nil;
    UIView *iv = ZHGetObj(item, @"iconImageView");
    if ([iv isKindOfClass:[UIImageView class]] && !iv.hidden && ((UIImageView *)iv).image) {
        if (srcTint) *srcTint = iv.tintColor;
        return ((UIImageView *)iv).image;
    }
    UIView *av = ZHGetObj(item, @"avatarImageView");
    if ([av isKindOfClass:[UIImageView class]] && !av.hidden && ((UIImageView *)av).image) {
        *isAvatar = YES;
        return ((UIImageView *)av).image;
    }
    if ([iv isKindOfClass:[UIImageView class]]) {
        if (srcTint) *srcTint = iv.tintColor;
        return ((UIImageView *)iv).image;
    }
    return nil;
}

// 风格钉住：overrideUserInterfaceStyle 钉知乎主题（ZPAppIsNight 口径——优先
// ZHThemeManage isNightMode，与发色点同源）。知乎主题与系统外观不一致时，
// 玻璃的明暗必须跟知乎走（SJJ configureSlot 样式先行同款动作）。
// ZHLayoutGlassNav 每轮都会调用，主题切换经既有 apply 路径自动同步；
// 先比对现值再写，保持幂等。
static void ZHGlassApplyTheme(UIView *v) {
    if (!v) return;
    UIUserInterfaceStyle want = ZPAppIsNight() ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
    if (v.overrideUserInterfaceStyle != want) v.overrideUserInterfaceStyle = want;
}

// bg 写入方捕获（本轮第二使命）：历代探针实证胶囊的 backgroundColor
// 被外部写入（首白末黑、共 2 次）而同窗材质胶囊 0 次，本插件源码无
// 任何对胶囊 bg 的赋值——写入方身份至今未定。本轮由 ZPGlassView 覆
// 写 setBackgroundColor: 在写入发生的当场捕获：值 + 调用方（返回地
// 址经 dladdr 解析为 <镜像名>+0x<镜像内偏移>；主程序即
// osee2unifiedRelease+0x…、系统库报库名）。至多留前 4 次详细记录
// （gBgRecords），总次数另计 gBgWriteTotal；首次/末次值保留
// gBgCapFirst/gBgCapLast 供诊断速览。只记不钉：覆写记录完即放行
// super，插件绝不回写胶囊 bg（两家样本对玻璃视图本体 bg 一指不碰
// 的纪律不变）。
static NSString *gBgCapFirst = nil, *gBgCapLast = nil; // 胶囊被写入值记录（RETAIN）
static NSUInteger gBgWriteTotal = 0;
static NSMutableArray *gBgRecords = nil; // 前 4 次详细记录（alloc/init 持有）
// 本镜像基址（dladdr 自身函数求得，捕获时用来跳过自家栈帧）
static void *ZPSelfImageBase(void) {
    static void *base = NULL;
    if (!base) {
        Dl_info info;
        if (dladdr((void *)ZPSelfImageBase, &info)) base = info.dli_fbase;
    }
    return base;
}
// 返回地址 → 「<镜像名>+0x<偏移>」；解析失败报「未知」
static NSString *ZPCallerDesc(void *ra) {
    if (!ra) return @"未知";
    Dl_info info;
    if (!dladdr(ra, &info) || !info.dli_fbase) return @"未知";
    const char *path = info.dli_fname ? info.dli_fname : "";
    const char *slash = strrchr(path, '/');
    const char *name = slash ? slash + 1 : path;
    return [NSString stringWithFormat:@"%s+0x%lx", name,
            (unsigned long)((uintptr_t)ra - (uintptr_t)info.dli_fbase)];
}
static void ZPRecordBgWrite(UIColor *color, void *retAddr) {
    // retAddr 是覆写方法的直接返回地址（objc_msgSend 尾调 IMP，指向发
    // 送方代码内紧挨着消息发送的下一条指令）；若它落在本镜像内（自家
    // 代码触发的写入），再用 backtrace 往外找第一帧非本镜像的地址作
    // 调用方，避免把自家帧误报成写入方。
    void *caller = retAddr;
    Dl_info probe;
    if (caller && dladdr(caller, &probe) && probe.dli_fbase == ZPSelfImageBase()) {
        void *frames[10];
        int n = backtrace(frames, 10);
        for (int i = 1; i < n; i++) {
            Dl_info fi;
            if (dladdr(frames[i], &fi) && fi.dli_fbase != ZPSelfImageBase()) {
                caller = frames[i];
                break;
            }
        }
    }
    NSString *d = ZPColorDesc(color);
    if (!gBgCapFirst) gBgCapFirst = [d retain];
    [gBgCapLast release];
    gBgCapLast = [d retain];
    gBgWriteTotal++;
    if (!gBgRecords) gBgRecords = [[NSMutableArray alloc] init];
    if (gBgRecords.count < 4)
        [gBgRecords addObject:[NSString stringWithFormat:@"%@ ← %@", d, ZPCallerDesc(caller)]];
}

#pragma mark - 开关回调（单例 handler，静态 RETAIN）

@interface ZHPluginHandler : NSObject <UITabBarDelegate>
- (void)zhPluginGlassSwitchChanged:(id)sender;
- (void)zhPluginBlackSwitchChanged:(id)sender;
- (void)zhPluginLongPress:(UILongPressGestureRecognizer *)g;
- (void)zhPluginNavTapped:(id)sender;
- (void)zpSegChanged:(UISegmentedControl *)seg;
- (void)zpRouteSegment:(NSInteger)idx seg:(UISegmentedControl *)seg;
- (void)zhPluginDiagTapped:(id)sender;
@end

static ZHPluginHandler *gHandler = nil;
static ZHPluginHandler *ZPHandler(void) {
    if (!gHandler) gHandler = [[ZHPluginHandler alloc] init];
    return gHandler;
}

static id gGlassCellInfo = nil;  // 设置页「玻璃底栏」行模型（静态 RETAIN，全程一份）
static id gBlackCellInfo = nil;  // 设置页「纯黑背景」行模型（静态 RETAIN，全程一份）
static id gDiagCellInfo = nil;   // 设置页「诊断信息」行模型（静态 RETAIN，全程一份）
static id gGlassBlock = nil;     // 玻璃行模型的 action block（copy 后静态持有，MRC 防悬空）
static id gBlackBlock = nil;     // 纯黑行模型的 action block（同上）

@implementation ZHPluginHandler
// sender 为 UISwitch 时以其 isOn 为准；为 cellInfo 时读其 isSwitchOn 并与当前状态比对取反兜底
- (void)zpHandleSwitch:(id)sender isGlass:(BOOL)isGlass {
    BOOL cur = isGlass ? ZHGlassEnabled() : ZPBlackEnabled();
    BOOL target;
    if ([sender isKindOfClass:[UISwitch class]]) {
        target = [(UISwitch *)sender isOn];
    } else if (sender && [sender respondsToSelector:@selector(isSwitchOn)]) {
        BOOL modelOn = ZHGetBool(sender, @"isSwitchOn", cur);
        target = (modelOn != cur) ? modelOn : !cur;
    } else {
        target = !cur;
    }
    id info = isGlass ? gGlassCellInfo : gBlackCellInfo;
    if (info) ZHSetBool(info, @"setSwitchOn:", target);
    if (isGlass) ZHSetGlassEnabled(target);
    else ZPSetBlackEnabled(target);
}
- (void)zhPluginGlassSwitchChanged:(id)sender { [self zpHandleSwitch:sender isGlass:YES]; }
- (void)zhPluginBlackSwitchChanged:(id)sender { [self zpHandleSwitch:sender isGlass:NO]; }
- (void)zhPluginLongPress:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    BOOL target = !ZHGlassEnabled();
    if (gGlassCellInfo) ZHSetBool(gGlassCellInfo, @"setSwitchOn:", target);
    ZHSetGlassEnabled(target);
}


// 分段控件路由（v4，照虎扑 v62 选中单源）：valueChanged（点击/拖动
// 落位）与同槽重点击（touchesBegan 补路由）都汇到这里——按段号取
// 对应显示按钮上存的原 model，回原栏真实点选链
// [bar didClickTabBarItem:model]。路由记录（段号+时刻）供维护轮次
// 在 1 秒内优先采信，防知乎换图/themeSelected 滞后把选中打回去。
static NSInteger gNavLastRouted = -1;
static NSTimeInterval gNavLastRouteAt = 0;
- (void)zpRouteSegment:(NSInteger)idx seg:(UISegmentedControl *)seg {
    UIView *bar = objc_getAssociatedObject(seg, &kNavSegBarKey);
    NSArray *btns = bar ? objc_getAssociatedObject(bar, &kNavBtnsKey) : nil;
    if (!bar || idx < 0 || idx >= (NSInteger)btns.count) return;
    ZPNavButton *btn = btns[idx];
    id model = [btn zpModel];
    if (!model) return;
    gNavLastRouted = idx;
    gNavLastRouteAt = [NSDate timeIntervalSinceReferenceDate];
    gNavUserTapped = YES; // 本次切换由用户点选驱动：选中图标可弹跳（v3.1）
    objc_setAssociatedObject(bar, &kNavSelKey, @(idx), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    for (NSInteger i = 0; i < (NSInteger)btns.count; i++)
        [btns[i] zpSetNavSelected:(i == idx)];
    if ([bar respondsToSelector:@selector(didClickTabBarItem:)])
        ((void (*)(id, SEL, id))objc_msgSend)(bar, @selector(didClickTabBarItem:), model);
    ZHRequestApply(bar); // 点选后排一轮维护，选中态即时跟上
}
- (void)zpSegChanged:(UISegmentedControl *)seg {
    [self zpRouteSegment:seg.selectedSegmentIndex seg:seg];
}

// 原生栏路由（v4.7 换装，UITabBarDelegate）：用户点原生栏的
// item（含重按已选项——UITabBar 对已选项照样回调，重按的回
// 顶/刷新语义由漏斗内部处理，本插件不设 shouldSelect 类闸
// 门、不拦截）→ 按下标经 kNavModelsKey 取回原 model 对象 →
// 直调原栏漏斗 [bar didClickTabBarItem:model]（登录拦截、
// delegate 切换、model selected 更新全在漏斗内）。下标是过
// 滤后序（原生栏 items 由同步回路按 models 同序直建），回漏
// 斗只经 model 对象、绝不按原始下标猜 identifier。路由记录
// 与计数供维护轮次（1 秒优先）与诊断判读。
- (void)tabBar:(UITabBar *)tabBar didSelectItem:(UITabBarItem *)item {
    UIView *bar = objc_getAssociatedObject(tabBar, &kNavSwapBackKey);
    if (!bar) return;
    NSNumber *dc = objc_getAssociatedObject(bar, &kNavSwapDidSelKey);
    objc_setAssociatedObject(bar, &kNavSwapDidSelKey,
                             @((dc ? dc.unsignedLongValue : 0) + 1),
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSInteger idx = (NSInteger)[tabBar.items indexOfObjectIdenticalTo:item];
    NSArray *models = objc_getAssociatedObject(bar, &kNavModelsKey);
    if (idx < 0 || idx >= (NSInteger)models.count) return;
    id model = models[idx];
    if (!model) return;
    gNavLastRouted = idx;
    gNavLastRouteAt = [NSDate timeIntervalSinceReferenceDate];
    gNavUserTapped = YES; // 本次切换由用户点选驱动（与自建按钮/分段控件路由同口径）
    objc_setAssociatedObject(bar, &kNavSelKey, @(idx), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSNumber *rc = objc_getAssociatedObject(bar, &kNavSwapRouteKey);
    objc_setAssociatedObject(bar, &kNavSwapRouteKey,
                             @((rc ? rc.unsignedLongValue : 0) + 1),
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if ([bar respondsToSelector:@selector(didClickTabBarItem:)])
        ((void (*)(id, SEL, id))objc_msgSend)(bar, @selector(didClickTabBarItem:), model);
    ZHRequestApply(bar); // 路由后排一轮维护，选中态/角标即时跟上
    ZPSwapScheduleReconcile(bar); // v4.9：切页后对账排队（+0.45s 复查，条件全满足才走控制器自家漏斗补显）
}

// 自建导航按钮点击：回原栏真实点选链 [bar didClickTabBarItem:model]
// （与原 item 的 itemControlClick 同一入口——静态实证其链为
// [item.delegate didClickTabBarItem:item.model]、delegate 即原栏
// 本人；登录拦截、delegate tabBarNew:didSelect: 切换、model
// setSelected: 更新全在原链内，本插件不另造切换逻辑）。
- (void)zhPluginNavTapped:(id)sender {
    if (![sender isKindOfClass:[ZPNavButton class]]) return;
    ZPNavButton *btn = (ZPNavButton *)sender;
    UIView *bar = [btn zpBar];
    id model = [btn zpModel];
    if (!bar || !model) return;
    gNavUserTapped = YES; // 本次切换由用户点选驱动：选中图标可弹跳（v3.1）
    if ([bar respondsToSelector:@selector(didClickTabBarItem:)])
        ((void (*)(id, SEL, id))objc_msgSend)(bar, @selector(didClickTabBarItem:), model);
    ZHRequestApply(bar); // 点选后排一轮维护，透镜/选中态即时跟上
}

// 诊断行点击：纯读取拼诊断文本 → 复制到剪贴板 → 行副标题改「已复制」并 best-effort 刷新该表。
// sender 可能是行模型/cell/无参，方法本体不依赖它（数据从 gDiagCellInfo 与 gLiveBars 取）。
- (void)zhPluginDiagTapped:(id)sender {
    (void)sender;
    NSString *text = ZPBuildDiagnostics();
    [UIPasteboard generalPasteboard].string = text;
    NSLog(@"[zhplugin] diagnostics copied (%lu chars)", (unsigned long)text.length);
    if (gDiagCellInfo && [gDiagCellInfo respondsToSelector:@selector(setSubTitle:)]) {
        ((void (*)(id, SEL, id))objc_msgSend)(gDiagCellInfo, @selector(setSubTitle:), @"已复制");
        @try {
            id cell = ZHGetObj(gDiagCellInfo, @"cell");
            UIView *v = [cell isKindOfClass:[UIView class]] ? (UIView *)cell : nil;
            while (v && ![v isKindOfClass:[UITableView class]]) v = v.superview;
            if (v) [(UITableView *)v reloadData];
        } @catch (NSException *e) { /* 副标题刷新失败无碍，剪贴板已写入 */ }
    }
}
@end


#pragma mark - 透明分段控件（v4：借系统透镜，照虎扑 v62 已验证写法）

// 量产口径（UnionTabView TracklessSegmentedControl，虎扑 v62 真机
// 验证）：在控件自己的 layoutSubviews 里藏 track 图片层，透镜（最
// 后一只子视图）保留；不在底栏布局钩子里遍历清内部子视图（虎扑
// v40 黑屏教训）。alpha 只在非 0 时写，保持幂等不 churn。
@interface ZPGlassSegmentedControl : UISegmentedControl
@end
@implementation ZPGlassSegmentedControl
// iOS 27 玻璃按压手势会抢快速点击，touch-up 选中来不及跑
// （UnionTabView 实测坑，虎扑 v62 同款）：touchesBegan 立即提交选
// 中并发 valueChanged；同槽重点击 valueChanged 不会发，直接补路由
// （重复点击当前 tab 回原链，刷新/回顶语义不丢）。拖动仍归系统：
// super touchesBegan 后系统接管透镜拖动放大与弹簧落位，落位段号
// 变化时系统发 valueChanged 走同一路由。
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UITouch *touch = touches.anyObject;
    if (touch && self.numberOfSegments > 0 && self.bounds.size.width > 0) {
        CGFloat x = [touch locationInView:self].x;
        NSInteger idx = (NSInteger)(x / (self.bounds.size.width / self.numberOfSegments));
        if (idx < 0) idx = 0;
        if (idx >= self.numberOfSegments) idx = self.numberOfSegments - 1;
        if (idx != self.selectedSegmentIndex) {
            self.selectedSegmentIndex = idx;
            [self sendActionsForControlEvents:UIControlEventValueChanged];
        } else {
            [ZPHandler() zpRouteSegment:idx seg:self];
        }
    }
    [super touchesBegan:touches withEvent:event];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    UIView *indicator = self.subviews.lastObject;
    for (UIView *v in self.subviews)
        if ([v isKindOfClass:[UIImageView class]] && v != indicator && v.alpha != 0)
            v.alpha = 0;
}
@end

// 分段控件工厂：N 段空标题（图标/文字由上层显示按钮画），本体透
// 明；选中槽底色照虎扑 v62 / DDTabBar 量产口径（浅 黑8%灰 / 深
// 黑20%，透镜形变与弹簧由系统画）。创建即按上轮槽位落位（冷启首
// 帧焦点就在正确槽位，不等维护轮次）。target 用 handler 单例（静
// 态持有、不悬空）；回指原栏 ASSIGN（栏由 gDetachedBar 强引用保
// 留、控件挂在栏的 associated 上，生命周期从属原栏）。
static UISegmentedControl *ZHNavSegForBar(UIView *bar) {
    UISegmentedControl *seg = objc_getAssociatedObject(bar, &kNavSegKey);
    if (seg) return seg;
    seg = [[ZPGlassSegmentedControl alloc] initWithItems:@[@"", @"", @"", @""]]; // 占位四段，维护轮次按 tab 数增删（v4.2）
    seg.momentary = NO;
    seg.backgroundColor = [UIColor clearColor];
    seg.selectedSegmentTintColor = [UIColor colorWithDynamicProvider:^UIColor * _Nonnull(UITraitCollection * _Nonnull traits) {
        return traits.userInterfaceStyle == UIUserInterfaceStyleDark
            ? [UIColor colorWithWhite:0.0 alpha:0.20]
            : [UIColor colorWithWhite:0.5 alpha:0.08];
    }];
    NSNumber *lastSel = objc_getAssociatedObject(bar, &kNavSelKey);
    NSInteger park = lastSel ? lastSel.integerValue : 0;
    if (park < 0 || park >= seg.numberOfSegments) park = 0;
    seg.selectedSegmentIndex = park;
    [seg addTarget:ZPHandler() action:@selector(zpSegChanged:)
        forControlEvents:UIControlEventValueChanged];
    objc_setAssociatedObject(seg, &kNavSegBarKey, bar, OBJC_ASSOCIATION_ASSIGN);
    objc_setAssociatedObject(bar, &kNavSegKey, seg, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [seg release];
    return seg;
}

#pragma mark - 布局（正式版：apply 幂等：开 -> 自建导航落位+隐藏原栏；关 -> 还原原栏+移除自建栏）

// 导航几何（N 槽，v4.2）：槽宽 86、栏高 62、两侧内边距 10，
// 四 tab 总宽 364；底部居中，胶囊底边距屏幕底部 23pt。
static const CGFloat kNavSlotW = 86, kNavBarH = 62, kNavPadX = 10;

// keyWindow 选取（与 ZPAppIsNight 同口径：windows 里找 isKeyWindow，回落第一只）
static UIWindow *ZPKeyWindow(void) {
    for (UIWindow *w in [UIApplication sharedApplication].windows)
        if (w.isKeyWindow) return w;
    return [UIApplication sharedApplication].windows.firstObject;
}

// 导航容器工厂：自建透明 UIView——bg 在创建时显式置 clearColor 且
// 此后永不写色（SJJ 宿主清场纪律的形式保留：本 host 无可清场，纪
// 律以「恒 clear」落地）。容器要吃点击（按钮在内）。
static UIView *ZHNavHostForBar(UIView *bar) {
    UIView *host = objc_getAssociatedObject(bar, &kNavHostKey);
    if (host) return host;
    host = [[UIView alloc] initWithFrame:CGRectZero];
    host.backgroundColor = [UIColor clearColor]; // 显式清场，此后永不写色
    objc_setAssociatedObject(bar, &kNavHostKey, host, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [host release];
    return host;
}

// 玻璃面（index 0 垫底）/ 透镜：取或建，塑形在工厂内一次完成；入
// 树与 effect 后装在 ZHLayoutGlassNav 按 SJJ 次序完成。玻璃面须在
// host.frame 定型后创建（塑形圆角按创建时高/2，host 尺寸恒定）。
static ZPGlassView *ZHNavGlassForBar(UIView *bar, UIView *host) {
    ZPGlassView *v = objc_getAssociatedObject(bar, &kNavGlassKey);
    if (v) return v;
    v = ZHMakeNavGlassView(host.bounds);
    if (!v) return nil;
    objc_setAssociatedObject(bar, &kNavGlassKey, v, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [v release];
    return v;
}
// 显示按钮数组：按 tab 数增删（多退少补，退的移出 host；数组由
// associated RETAIN 持有，按钮生命周期从属原栏）。
static NSMutableArray *ZHNavButtonsForBar(UIView *bar, NSInteger count) {
    NSMutableArray *btns = objc_getAssociatedObject(bar, &kNavBtnsKey);
    if (!btns) {
        btns = [[NSMutableArray alloc] init];
        objc_setAssociatedObject(bar, &kNavBtnsKey, btns,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [btns release];
    }
    while ((NSInteger)btns.count > count) {
        ZPNavButton *b = btns.lastObject;
        [b removeFromSuperview];
        [btns removeLastObject];
    }
    while ((NSInteger)btns.count < count) {
        ZPNavButton *b = [[ZPNavButton alloc] initWithFrame:CGRectZero];
        [b addTarget:ZPHandler() action:@selector(zhPluginNavTapped:)
            forControlEvents:UIControlEventTouchUpInside];
        [btns addObject:b];
        [b release];
    }
    return btns;
}

// 把一只原栏 item 的数据同步进自建按钮（图标/头像、标题文/字体/
// 色、点击回链用的 bar+model）。
static void ZPSyncNavButton(ZPNavButton *btn, UIView *bar, UIView *item) {
    [btn zpSetBar:bar model:ZHItemModel(item)];
    BOOL avatar = NO; UIColor *tint = nil;
    UIImage *img = ZHItemIcon(item, &avatar, &tint);
    [btn zpSyncIcon:img avatar:avatar srcTint:tint];
    UILabel *lab = (UILabel *)ZHGetObj(item, @"titleLable");
    if ([lab isKindOfClass:[UILabel class]])
        [btn zpSyncTitle:lab.text font:lab.font color:lab.textColor];
    // 红点/角标（v4.2）：原 item 的 redDotLabel（数字）与
    // dotContainerView（纯红点）显隐/文字/底色/字体照抄同步；
    // 数据由模型 badgeText/redDotShown 经 bind KVO 喂给 item。
    UILabel *badge = (UILabel *)ZHGetObj(item, @"redDotLabel");
    UIView *dot = ZHGetObj(item, @"dotContainerView");
    BOOL badgeVis = [badge isKindOfClass:[UILabel class]] && !badge.hidden && badge.alpha > 0.01;
    BOOL dotVis = [dot isKindOfClass:[UIView class]] && !dot.hidden && dot.alpha > 0.01;
    [btn zpSyncBadgeText:badgeVis ? badge.text : nil visible:badgeVis
              dotVisible:dotVis
                 bgColor:badgeVis ? badge.backgroundColor : nil
                    font:badgeVis ? badge.font : nil];
}

// 换装状态机（v4.7，前身是 v4.6 探针状态机）：状态存原栏自
// 己的 associated（0未试 / 1构建中 / 2当班 / 3已回滚）。语义
// 总纲：玻璃开时每轮 apply 先走换装同步——当班则原生栏是唯
// 一显示物；数据未就绪（取数未到）回落 v4.4 占位路径（不算
// 判决、不动状态机）；保险丝判据命中（数据已到但坏/构建失
// 败/异常）置已回滚态 + 落盘关态、本会话不再重试。摘除守
// 卫（ZHNavDetachBar 内）只认「换装停用」（已回滚或落盘关
// 态）：停用时原栏必须留在树内当班，一律不摘——保险丝放回
// 原栏会经出生钩同步再入摘除，此守卫压住死循环。保险丝次
// 数只在进入已回滚态的边沿计（连续轮次不重复计），原因留
// 最近一次供诊断判读。
enum { ZPSwapNone = 0, ZPSwapBuilding = 1, ZPSwapLive = 2, ZPSwapRolledBack = 3 };
static NSInteger ZPSwapState(UIView *bar) {
    NSNumber *n = objc_getAssociatedObject(bar, &kNavProbeStateKey);
    return n ? n.integerValue : ZPSwapNone;
}
static void ZPSwapSetState(UIView *bar, NSInteger st) {
    objc_setAssociatedObject(bar, &kNavProbeStateKey, @(st),
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void ZPSwapMarkRolledBack(UIView *bar, NSString *reason) {
    if (ZPSwapState(bar) != ZPSwapRolledBack) {
        NSNumber *c = objc_getAssociatedObject(bar, &kNavProbeFailCntKey);
        objc_setAssociatedObject(bar, &kNavProbeFailCntKey,
                                 @((c ? c.unsignedLongValue : 0) + 1),
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    ZPSwapSetState(bar, ZPSwapRolledBack);
    if (reason)
        objc_setAssociatedObject(bar, &kNavProbeReasonKey, reason,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
// 换装停用判定：本会话已回滚，或落盘关态还在（跨启动延续，
// 用户手动拨动玻璃开关才清，见 ZHSetGlassEnabled）。
static BOOL ZPSwapDisabled(UIView *bar) {
    return ZPSwapState(bar) == ZPSwapRolledBack || ZPSwapFuseOffPersisted();
}

// 原栏摘除与保留（v3.3 修 A，用户拍板方向修正：不藏、直接摘）：
// 玻璃开时，栏一入窗（出生钩在同一轮、首帧绘制前调用）或被
// apply/启动清扫首触时，直接 removeFromSuperview 摘出层级，并
// 由插件强引用保留（gDetachedBar）——它仍是图标/标题/头像的数
// 据源，每轮同步照旧从它身上读（item 视图不在层级内也持有数
// 据，控制器对栏对象的方法调用不因摘除而停）。摘除前把它的原
// 父视图与子视图位次记在它自己的 associated 上（父视图以
// RETAIN 存，根视图长命、无悬垂之虞），供玻璃关时原样放回。
// 知乎若重建出新的原栏实例（登录态变化等），出生钩对新实例同
// 口径摘除并换保留引用，旧的随之释放。不再有任何「未建成自动
// 把原栏放回来」的兜底：胶囊建不起来就留空槽胶囊在位（修 B），
// 原栏只在用户关玻璃开关时才放回。
// v4.7 补：换装保险丝跳闸是第二个放回口（数据判据命中/构建异
// 常时由 ZPSwapTripFuse 放回并停用换装）——那是「原生栏不可
// 信、原栏当班」的收敛态，不是未建成就绪兜底，与修 B 不冲突。
static UIView *gDetachedBar = nil; // RETAIN：当前被摘除的原栏（数据源 + 放回用）
static void ZHNavDetachBar(UIView *bar) {
    if (!bar || !ZHGlassEnabled()) return;
    // v4.7 换装守卫：换装停用（本会话已回滚 / 落盘关态）时原
    // 栏必须留在树内当班，一律不摘——保险丝放回原栏经出生钩
    // 同步再入此处，此守卫压住「放回即被摘」的死循环；玻璃关
    // 由上面的开关检查先行拦下。其余情形（换装当班/构建中/
    // 未就绪回落胶囊）摘除都是正道：原栏退居数据源、原生栏
    // 或胶囊进它的原槽位。出生钩/启动清扫的直接调用同受守卫。
    if (ZPSwapDisabled(bar)) return;
    if (gDetachedBar == bar && !bar.superview) return; // 已摘除且就是保留的那只
    UIView *parent = bar.superview;
    if (parent) {
        objc_setAssociatedObject(bar, &kNavOrigParentKey, parent, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(bar, &kNavOrigIndexKey,
                                 @([parent.subviews indexOfObjectIdenticalTo:bar]),
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (gDetachedBar != bar) { // 新实例换保留：旧的释放（其放回记录随之作废）
        // 旧栏的原生栏/红点若还挂在旧父视图里先撤下，防容器重
        // 建的极端情形下两只原生栏同屏（新实例随后重跑换装）。
        for (UIView *ob in [gLiveBars allObjects]) {
            if (ob == bar) continue;
            UITabBar *oldNative = objc_getAssociatedObject(ob, &kNavProbeKey);
            if (oldNative && oldNative.superview) [oldNative removeFromSuperview];
            ZPSwapRemoveDots(ob);
        }
        [gDetachedBar release];
        gDetachedBar = [bar retain];
    }
    if (parent) [bar removeFromSuperview]; // 摘除会以 window=nil 再入出生钩，钩内守卫天然跳过
}
static BOOL ZHNavSlotsIdentified(UIView *bar) {
    return objc_getAssociatedObject(bar, &kNavIdentifiedKey) != nil;
}

// 冷启直达（v3.1 建链，v3.3 改判停）：建成判定 + 快重试链。胶囊
// 先到位（修 B）后「建成」来得很早，本链的实际职责是等槽位识别
// ——建成且已识别才停并清计数；每 0.1s 一拍重排 apply，计数上限
// 30（≈3s），到顶只是停链（空槽胶囊留在位、原栏不复活，v3.3 口
// 径），后续知乎事件（setItems/select/主题钩子）仍可把识别补完。
// 在途标记保证全程只有一条链（各处重复呼叫都被它合并）。
static BOOL ZHNavIsBuilt(UIView *bar) {
    if (ZPSwapState(bar) == ZPSwapLive) return YES; // v4.7：换装当班即视为建成（清扫/重试链据此收工）
    UIView *host = objc_getAssociatedObject(bar, &kNavHostKey);
    return host && host.superview && objc_getAssociatedObject(bar, &kNavGlassKey) &&
           gDetachedBar == bar;
}
static void ZHNavKickRetry(UIView *bar) {
    if (!bar || !ZHGlassEnabled()) return;
    if (ZHNavIsBuilt(bar) && ZHNavSlotsIdentified(bar)) { // 建成且识别：清计数收工
        objc_setAssociatedObject(bar, &kNavRetryKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (objc_getAssociatedObject(bar, &kNavRetryPendKey)) return; // 已有在途一拍
    NSInteger cnt = [objc_getAssociatedObject(bar, &kNavRetryKey) integerValue];
    if (cnt >= 30) return; // ≈3s 上限：停链，不复活原栏（v3.3）
    objc_setAssociatedObject(bar, &kNavRetryKey, @(cnt + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(bar, &kNavRetryPendKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        objc_setAssociatedObject(bar, &kNavRetryPendKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!ZHGlassEnabled()) return;
        ZHRequestApply(bar); // 下一拍施工（识别与否由施工结果决定）
        ZHNavKickRetry(bar); // 未识别则续排下一拍（在途标记防叠链）
    });
}

// 跟随原栏显隐（v3.9）：知乎的显隐总漏斗是控制器
// -[ZHInitialTabBarController showTabBar:animated:] 内的
// [tabBar setHidden:!show]（静态实证见文件头 v3.9 段）。本插件
// 在 ZHTabBarNew 上加的 setHidden: 覆盖负责把每次信号记下来
// （值/来源/计数，供诊断判读），并同轮对齐自建 host；布局节
// 每轮再以原栏当前 hidden 实值对账（实值即知乎意图、为最终
// 准绳，钩子漏记也能自愈）。原栏被摘除不在层级内不影响这套
// 信号：控制器持有栏对象，setHidden: 是方法调用、照常到达。
static void ZHNavNoteFollow(UIView *bar, BOOL hidden, NSString *src) {
    NSNumber *old = objc_getAssociatedObject(bar, &kNavFollowKey);
    if (old && old.boolValue == hidden &&
        [objc_getAssociatedObject(bar, &kNavFollowSrcKey) isEqualToString:src])
        return; // 值与来源都没变：不重复计数（布局对账每轮都会走一遍）
    objc_setAssociatedObject(bar, &kNavFollowKey, @(hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(bar, &kNavFollowSrcKey, src, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSNumber *c = objc_getAssociatedObject(bar, &kNavFollowCntKey);
    objc_setAssociatedObject(bar, &kNavFollowCntKey,
                             @((c ? c.unsignedLongValue : 0) + 1),
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// 玻璃开落位（每轮 apply 走一遍，全程幂等；次序照 SJJ：建槽入树
// → 钉风格 → 装 effect）：
//   胶囊先到位（v3.3 修 B）——host/玻璃面/分段控件/显示按钮先按
//   预计 tab 数几何建好并显示，不等 item 数据；槽位识别——
//   bar.items 全量读到（排除中间 + 后 ≥2）才算识别，未识别先
//   占位、分段控件禁用，识别完成即启用，数据后续每轮同步补
//   齐/纠正；未识别时另排冷启快重试链等数据（v4.2）。
//   host——不在当前 keyWindow 才重挂；frame 变更才写；hidden 同步。
//   层级（v4）——玻璃面 host index 0 垫底 → 透明分段控件（触摸+
//   系统透镜）→ 显示按钮（不拦截触摸）；已在位不重排。
//   风格——玻璃面与分段控件每轮 ZHGlassApplyTheme 钉知乎主题。
//   effect——为 nil 才建 fx 经 zpUpdateMaterial: 装入，已装永不重赋。
//   选中——识别后读各 item 的 themeSelected（用户刚路由 1 秒内优
//   先路由记录，都读不到回落上轮槽位）；同步 seg.selectedSegment-
//   Index（编程式赋值不回环、拖动中不抢），按钮选中态同步。
//   原栏——摘除/放回由出生钩与开关路径负责，布局节不碰。
static void ZHLayoutGlassNav(UIView *bar) {
    ZHRegisterBar(bar);
    UIWindow *win = ZPKeyWindow();
    if (!win || win.bounds.size.width < 100) { ZHNavKickRetry(bar); return; }

    // 恢复的 tab（v4.2）：bar.items 全量排除中间 +；未读到时用上
    // 轮数量（无记录按四 tab）占位建胶囊，宽度先到位不跳动。
    NSArray *models = ZHNavModels(bar);
    BOOL identified = models.count >= 2;
    NSArray *lastModels = objc_getAssociatedObject(bar, &kNavModelsKey);
    NSInteger n = identified ? (NSInteger)models.count
                             : (lastModels.count >= 2 ? (NSInteger)lastModels.count : 4);
    if (identified)
        objc_setAssociatedObject(bar, &kNavModelsKey, models,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    // 槽宽：86 定档（四 tab 总宽 364）；tab 多/屏窄时自适应，
    // 两侧至少留 16 边距，不超屏宽。
    CGFloat slotW = kNavSlotW;
    CGFloat maxSlot = (win.bounds.size.width - 32 - kNavPadX * 2) / n;
    if (slotW > maxSlot) slotW = MAX(56, maxSlot);

    UIView *host = ZHNavHostForBar(bar);
    if (host.superview != win) [win addSubview:host]; // 只挂一次、不重排
    CGFloat W = slotW * n + kNavPadX * 2;
    CGRect hf = CGRectMake((win.bounds.size.width - W) / 2,
                           win.bounds.size.height - 23 - kNavBarH,
                           W, kNavBarH);
    if (!CGRectEqualToRect(host.frame, hf)) host.frame = hf;
    // 跟随原栏显隐（v3.9）：原栏当前 hidden 实值即知乎的显隐意
    // 图（二级页经 showTabBar: 置 YES、一级页恢复 NO）——host
    // 与之对齐：隐藏时不显形也不吃触摸，不再压答案页自带底
    // 栏；与记录值不符时补记一次「layout对账」（钩子漏记的自
    // 愈路径，正常情况两者恒一致）。
    {
        BOOL followHidden = bar.hidden;
        NSNumber *rec = objc_getAssociatedObject(bar, &kNavFollowKey);
        if (!rec || rec.boolValue != followHidden)
            ZHNavNoteFollow(bar, followHidden, @"layout对账");
        if (host.hidden != followHidden) host.hidden = followHidden;
    }

    ZPGlassView *glass = ZHNavGlassForBar(bar, host);
    if (!glass) { // 玻璃类不可用：静默不建导航，空 host 摘掉免吃点击，原栏保持原样
        if (host.superview) [host removeFromSuperview];
        return;
    }
    NSMutableArray *btns = ZHNavButtonsForBar(bar, n);
    UISegmentedControl *seg = ZHNavSegForBar(bar);
    // 分段数随 tab 数增删（增删可能重置选中，尾部统一恢复）
    while (seg.numberOfSegments < n)
        [seg insertSegmentWithTitle:@"" atIndex:seg.numberOfSegments animated:NO];
    while (seg.numberOfSegments > n)
        [seg removeSegmentAtIndex:seg.numberOfSegments - 1 animated:NO];
    // 层级（v4）：玻璃面 host index 0 垫底 → 分段控件（触摸+系统
    // 透镜）→ 显示按钮（不拦截触摸）叠最上。已在位不重排。
    if (glass.superview != host) [host insertSubview:glass atIndex:0]; // 玻璃面恒垫底
    if (!CGRectEqualToRect(glass.frame, host.bounds)) glass.frame = host.bounds;
    if (glass.hidden) glass.hidden = NO;
    if (seg.superview != host) [host addSubview:seg];
    // 分段控件与槽同格：段中心与图标中心对齐，纵向内缩 6
    CGRect segF = CGRectMake(kNavPadX, 6, slotW * n, kNavBarH - 12);
    if (!CGRectEqualToRect(seg.frame, segF)) seg.frame = segF;
    for (NSInteger i = 0; i < n; i++) [seg setWidth:slotW forSegmentAtIndex:i];
    for (NSInteger i = 0; i < n; i++) {
        ZPNavButton *btn = btns[i];
        if (btn.superview != host) [host addSubview:btn];
        CGRect bf = CGRectMake(kNavPadX + slotW * i, 0, slotW, kNavBarH);
        if (!CGRectEqualToRect(btn.frame, bf)) btn.frame = bf;
    }

    ZHGlassApplyTheme(glass);
    ZHGlassApplyTheme(seg); // 透镜/槽底色明暗跟知乎主题，不跟系统外观
    if (!glass.effect) {
        id fx = ZHMakeGlassEffect(YES);
        if (fx) [glass zpUpdateMaterial:fx];
    }

    if (!identified) {
        // 占位态：分段控件禁用、焦点停在上轮槽位（无记录则首
        // 槽，冷启首帧即在位）；继续排快重试等模型，绝不复活原栏。
        if (seg.userInteractionEnabled) seg.userInteractionEnabled = NO;
        NSNumber *lastSelP = objc_getAssociatedObject(bar, &kNavSelKey);
        NSInteger parkSel = lastSelP ? lastSelP.integerValue : 0;
        if (parkSel < 0 || parkSel >= n) parkSel = 0;
        if (!seg.tracking && seg.selectedSegmentIndex != parkSel)
            seg.selectedSegmentIndex = parkSel;
        ZHNavKickRetry(bar);
        return;
    }
    if (!seg.userInteractionEnabled) seg.userInteractionEnabled = YES;
    if (!ZHNavSlotsIdentified(bar))
        objc_setAssociatedObject(bar, &kNavIdentifiedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    // 每槽同步：已有 item 视图照旧抄；缺视图的自建离树视图读
    // （图标/标题/头像/红点角标全走同一抄数据管线）。
    NSInteger sel = -1;
    for (NSInteger i = 0; i < n; i++) {
        UIView *item = ZHNavItemViewForModel(bar, models[i]);
        if (!item) continue;
        ZHNavSyncMadeItem(bar, item);
        ZPSyncNavButton(btns[i], bar, item);
        if (sel < 0 && (ZHGetBool(item, @"themeSelected", NO) ||
                        ZHGetBool(models[i], @"selected", NO)))
            sel = i;
    }
    // 用户刚路由后 1 秒内优先采信路由记录（虎扑 v28-v30 教训：
    // App 换图/themeSelected 滞后会把选中打回去）；其余时候以
    // themeSelected 为准（程序切页靠既有 select/unselect 钩子触
    // 发本轮维护同步到此）。
    if (gNavLastRouted >= 0 && gNavLastRouted < n &&
        [NSDate timeIntervalSinceReferenceDate] - gNavLastRouteAt < 1.0)
        sel = gNavLastRouted;
    NSNumber *lastSel = objc_getAssociatedObject(bar, &kNavSelKey);
    if (sel < 0) sel = lastSel ? lastSel.integerValue : 0;
    if (sel < 0 || sel >= n) sel = 0;
    objc_setAssociatedObject(bar, &kNavSelKey, @(sel), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    for (NSInteger i = 0; i < n; i++)
        [btns[i] zpSetNavSelected:(i == sel)];
    // 同步系统透镜焦点：编程式赋值不发 valueChanged、天然不回环
    // 路由；触摸拖动中（tracking）不抢，落位由系统+valueChanged
    // 收口。布局写 frame/setWidth 可能重置选中索引，每轮在此恢
    // 复（虎扑 v62 同款收口）。
    if (!seg.tracking && seg.selectedSegmentIndex != sel)
        seg.selectedSegmentIndex = sel;

    // 原栏的摘除/放回不在此处理（出生钩摘、关开关放回，v3.3）
}

// 玻璃关：把保留的原栏按摘除时记录的原父视图/位次放回并确保
// hidden=NO + 自建栏移出窗口（host 对象仍由 associated 持有，
// 下次开直接复用；透镜落位标记不清——重开时槽位未变不滑动、变
// 了走滑动，正是想要的）。只有当前保留的那只栏有东西可放（旧
// 实例在换保留时已释放，不在此列）。放回触发的 didMoveToWindow
// 时玻璃已关，出生钩不会再摘。
static void ZHRestoreOriginalBar(UIView *bar) {
    UIView *host = objc_getAssociatedObject(bar, &kNavHostKey);
    if (host && host.superview) [host removeFromSuperview];
    if (gDetachedBar == bar) {
        UIView *parent = objc_getAssociatedObject(bar, &kNavOrigParentKey);
        NSNumber *idx = objc_getAssociatedObject(bar, &kNavOrigIndexKey);
        if (parent) {
            NSUInteger at = idx ? idx.unsignedIntegerValue : parent.subviews.count;
            if (at > parent.subviews.count) at = parent.subviews.count;
            [parent insertSubview:bar atIndex:at];
        }
        if (bar.hidden) bar.hidden = NO;
        objc_setAssociatedObject(bar, &kNavOrigParentKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(bar, &kNavOrigIndexKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [gDetachedBar release];
        gDetachedBar = nil;
    }
}

#pragma mark - 换装原生栏（v4.7 第 1 期：独立 UITabBar 正式换装）

// 探针（v4.6）已证形态，本节把那只独立 UITabBar 转正：原栏
// 摘除作数据源（v4.4 口径），原生栏进原栏归档的原父视图原
// 槽位当唯一显示物并接管点击（delegate 路由回原漏斗）；
// controller 的 tabBar 属性零写操作（原生栏只是多加的一只
// 子视图，硬约束见文件头 v4.6/v4.7 段）。同步全部复用现行
// 维护轮次（ZHApplyBar），不新造定时器。数据判据见保险丝
// （ZPSwapSync 入口 + ZPSwapTripFuse）。
static void ZPDiagWalk(UIView *v, NSMutableString *out, int depth); // 前置声明，定义在诊断行节

// 两态帧缓存（identifier → {imgN, imgS, avatar}）：已有
// item 视图的两态图只能随知乎自己的选中/主
// 题变化逐轮读到当前帧，跨轮按态存档补齐另一帧；alloc/init
// 静态持有，字典对键值均 RETAIN（MRC）。
static NSMutableDictionary *gSwapFrameCache = nil;
static NSMutableDictionary *ZPSwapFrameCacheEntry(NSInteger ident) {
    if (!gSwapFrameCache) gSwapFrameCache = [[NSMutableDictionary alloc] init];
    NSMutableDictionary *e = gSwapFrameCache[@(ident)];
    if (!e) {
        e = [NSMutableDictionary dictionary];
        gSwapFrameCache[@(ident)] = e;
    }
    return e;
}

// 换装图标规格化：24×24pt（模型 appearance.imageSize 24 口
// 径，不沿用自建按钮的 28）。两态图一律 AlwaysOriginal 直
// 用原图（v4.14 颜色口径，同 v4.12 修法①：原版两态差异由
// 图片本体携带、全模块不写 tint，v4.11 的 AlwaysTemplate
// + iconColor 染色会把选中染蓝）；头像同为
// AlwaysOriginal + 圆形裁剪（补回原图层圆角观感）。尺寸
// 已合且非头像时零拷贝、只改渲染模式。画布尺寸与 fit 缩
// 放链为 v4.11 逐字口径（大小不变，本函数本体仅渲染模式
// 一处与 v4.11 不同）。
static UIImage *ZPSwapNormImage(UIImage *img, BOOL avatar) {
    if (!img) return nil;
    UIImageRenderingMode mode = avatar ? UIImageRenderingModeAlwaysOriginal
                                       : UIImageRenderingModeAlwaysOriginal;
    if (CGSizeEqualToSize(img.size, CGSizeMake(24, 24)) && !avatar)
        return [img imageWithRenderingMode:mode];
    UIGraphicsImageRenderer *renderer =
        [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(24, 24)];
    UIImage *out = [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        (void)ctx;
        if (avatar) [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(0, 0, 24, 24)] addClip];
        CGSize sz = img.size;
        CGFloat scale = (sz.width > 0 && sz.height > 0)
            ? MIN(24.0 / sz.width, 24.0 / sz.height) : 1.0;
        CGSize ds = CGSizeMake(sz.width * scale, sz.height * scale);
        [img drawInRect:CGRectMake((24 - ds.width) / 2, (24 - ds.height) / 2, ds.width, ds.height)];
    }];
    [renderer release];
    return [out imageWithRenderingMode:mode];
}

// 翻态补帧：临时翻 themeSelected + switchItemTheme 读另一
// 态的图，读完按 model.selected 权威态还原（与
// ZHNavSyncMadeItem 同源）。老规矩（v4.18 及以前）：已有
// item 视图（知乎自家在树视图）绝不翻——其主题态归知乎自
// 己管、怕在屏时扰动它，另一帧靠跨轮缓存补齐；只有自建
// 离树视图（made）才翻。v4.19 放行一格：换装架构下原栏
// 已被摘除、hidden=1 只作数据源，其在树视图同样不在屏
// ——非 made 视图仅当原栏不上屏（bar.window == nil 硬
// 门）时才翻，原栏在屏则维持老规矩直接返回。起因：「我
// 的」（在树视图）的选中帧冷启抓不到、selectedImage 回
// 落未选描边图、透镜滑过不变色（详见文件头 v4.19 段）。
// 本改动只影响「缺帧 && 非 made && 原栏不上屏」一格，
// 其余组合与旧版逐项等价；翻态/读图/还原三段两路共用、
// 还原块在两条路上都完整执行（日志与计数在还原之后）。
static void ZPSwapFlipCapture(UIView *bar, UIView *item, NSMutableDictionary *fc) {
    NSMutableArray *made = objc_getAssociatedObject(bar, &kNavMadeItemsKey);
    BOOL inMade = made && [made containsObject:item];
    BOOL inTreeFlip = NO;
    if (!inMade) {
        if (bar.window != nil) return; // 原栏在屏：在树视图维持绝不翻
        inTreeFlip = YES;
    }
    BOOL curSel = ZHGetBool(item, @"themeSelected", NO);
    ZHSetBool(item, @"setThemeSelected:", !curSel);
    if ([item respondsToSelector:@selector(switchItemTheme)])
        ((void (*)(id, SEL))objc_msgSend)(item, @selector(switchItemTheme));
    BOOL av2 = NO;
    UIImage *img2 = ZHItemIcon(item, &av2, NULL); // v4.14：换装不再回读 srcTint（同 v4.12 颜色修）
    if (img2) fc[curSel ? @"imgN" : @"imgS"] = img2;
    BOOL wantSel = ZHGetBool(ZHItemModel(item), @"selected", NO);
    if (ZHGetBool(item, @"themeSelected", !wantSel) != wantSel) {
        ZHSetBool(item, @"setThemeSelected:", wantSel);
        if ([item respondsToSelector:@selector(switchItemTheme)])
            ((void (*)(id, SEL))objc_msgSend)(item, @selector(switchItemTheme));
    }
    if (inTreeFlip) {
        gSwapInTreeFlipCnt++;
        ZPSignalLog([NSString stringWithFormat:
            @"在树补帧: ident=%ld 补=%@ 图=%@",
            (long)ZHItemIdentifier(item),
            curSel ? @"imgN" : @"imgS", img2 ? @"非空" : @"空"]);
    }
}

// 属主控制器类名（诊断判读 ZHInitial / ZHExploreA）：沿
// nextResponder 链找第一只 UIViewController。
static NSString *ZPSwapOwnerClassName(UIView *bar) {
    id r = bar;
    for (int i = 0; i < 32 && r; i++) {
        if ([r isKindOfClass:[UIViewController class]])
            return NSStringFromClass(object_getClass(r));
        r = [r nextResponder];
    }
    return @"-";
}

// 换装同步结果（入口 ZPSwapSync 与 ZHApplyBar 共用口径）：
// 未就绪 = 取数/槽位未到（不作判决、回落占位路径）；当班 =
// 原生栏已接管；已回滚 = 保险丝本轮跳闸（收敛已在跳闸内完
// 成）；硬失败只在同步主体内部用（回入口跳保险丝）。
enum { ZPResNotReady = 0, ZPResLive = 1, ZPResRolled = 2, ZPResHardFail = -1 };
static void ZPSwapNoteFailReason(UIView *bar, NSString *reason) {
    if (reason)
        objc_setAssociatedObject(bar, &kNavProbeReasonKey, reason,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

// 红点浮层（v4.7 补回）：与原生栏 items 一一对应的小圆点数
// 组（associated RETAIN 持有数组、数组持有圆点）。圆点是纯
// 显示物：userInteractionEnabled=NO 是铁律（审计项），挂在
// 原生栏的同一父视图里、层级恒在原生栏之上，位置/显隐每轮
// 对齐；颜色抄原 item 的 dotContainerView（取不到 systemRed）。
static NSMutableArray *ZPSwapDotsForBar(UIView *bar, NSInteger count) {
    NSMutableArray *dots = objc_getAssociatedObject(bar, &kNavSwapDotsKey);
    if (!dots) {
        dots = [[NSMutableArray alloc] init];
        objc_setAssociatedObject(bar, &kNavSwapDotsKey, dots,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [dots release];
    }
    while ((NSInteger)dots.count > count) {
        UIView *d = dots.lastObject;
        [d removeFromSuperview];
        [dots removeLastObject];
    }
    while ((NSInteger)dots.count < count) {
        UIView *d = [[UIView alloc] initWithFrame:CGRectZero];
        d.backgroundColor = [UIColor systemRedColor];
        d.layer.cornerRadius = 4;
        d.layer.masksToBounds = YES;
        d.userInteractionEnabled = NO; // 红点铁律：纯显示、绝不吃点击（审计项）
        d.hidden = YES;
        [dots addObject:d];
        [d release];
    }
    return dots;
}
static void ZPSwapRemoveDots(UIView *bar) {
    NSArray *dots = objc_getAssociatedObject(bar, &kNavSwapDotsKey);
    for (UIView *d in dots) if (d.superview) [d removeFromSuperview];
}
// 红点实际显隐 = 应显（同步回路按数据写入 kNavSwapDotWantKey）
// && 原栏未被知乎藏 && 原生栏在位未藏。setHidden: 钩子在原栏
// 显隐信号到达的同轮调本函数重算（不等维护轮次）。
static void ZPSwapApplyDotVisibility(UIView *bar) {
    UITabBar *nb = objc_getAssociatedObject(bar, &kNavProbeKey);
    NSArray *dots = objc_getAssociatedObject(bar, &kNavSwapDotsKey);
    BOOL master = bar.hidden || !nb || !nb.superview || nb.hidden;
    for (UIView *d in dots) {
        NSNumber *want = objc_getAssociatedObject(d, &kNavSwapDotWantKey);
        BOOL eff = master || !(want && want.boolValue);
        if (d.hidden != eff) d.hidden = eff;
    }
}
// 原生栏 item 视图收集（红点实帧锚定用）：子树里类名含
// TabBarItem 者——排除选中药丸（Platter）与透镜（Lens），
// 宽>0 才算数；采信与否由调用方按只数判定。
static void ZPSwapCollectItemViews(UIView *v, NSMutableArray *out, int depth) {
    if (!v || depth > 8) return;
    NSString *cn = NSStringFromClass(object_getClass(v));
    if ([cn containsString:@"TabBarItem"] &&
        ![cn containsString:@"Platter"] && ![cn containsString:@"Lens"] &&
        v.bounds.size.width > 0)
        [out addObject:v];
    for (UIView *s in v.subviews) ZPSwapCollectItemViews(s, out, depth + 1);
}
// 红点每轮对齐：锚定优先 item 视图实帧（按原生栏内 x 排序
// 与 items 对位，圆点落在图标右上角：横心 = item 横心 + 图
// 标半宽 12 - 6、纵位 = item 顶 + 6）；只数对不上回落槽位
// 分数定位（槽宽 = 栏宽/tab 数，同一几何口径）。
static void ZPSwapSyncDots(UIView *bar, UITabBar *nativeBar,
                           NSArray *dotStates, NSArray *dotColors) {
    NSInteger n = (NSInteger)dotStates.count;
    NSMutableArray *dots = ZPSwapDotsForBar(bar, n);
    UIView *parent = nativeBar.superview;
    NSMutableArray *ivs = [NSMutableArray array];
    if (parent) ZPSwapCollectItemViews(nativeBar, ivs, 0);
    [ivs sortUsingComparator:^NSComparisonResult(UIView *a, UIView *b) {
        CGFloat xa = [a convertRect:a.bounds toView:nativeBar].origin.x;
        CGFloat xb = [b convertRect:b.bounds toView:nativeBar].origin.x;
        if (xa < xb) return NSOrderedAscending;
        if (xa > xb) return NSOrderedDescending;
        return NSOrderedSame;
    }];
    BOOL realFrame = parent && ivs.count == (NSUInteger)n;
    for (NSInteger i = 0; i < n; i++) {
        UIView *dot = dots[i];
        objc_setAssociatedObject(dot, &kNavSwapDotWantKey, dotStates[i],
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        UIColor *wantColor = [dotColors[i] isKindOfClass:[UIColor class]]
            ? (UIColor *)dotColors[i] : [UIColor systemRedColor];
        if (dot.backgroundColor != wantColor) dot.backgroundColor = wantColor;
        if (!parent) continue;
        if (dot.superview != parent) {
            [parent insertSubview:dot aboveSubview:nativeBar];
        } else {
            NSArray *subs = parent.subviews;
            NSUInteger di = [subs indexOfObjectIdenticalTo:dot];
            NSUInteger ni = [subs indexOfObjectIdenticalTo:nativeBar];
            if (di != NSNotFound && ni != NSNotFound && di < ni)
                [parent insertSubview:dot aboveSubview:nativeBar];
        }
        CGRect f;
        if (realFrame) {
            CGRect r = [(UIView *)ivs[i] convertRect:((UIView *)ivs[i]).bounds
                                               toView:parent];
            f = CGRectMake(CGRectGetMidX(r) + 12 - 6, r.origin.y + 6, 8, 8);
        } else {
            CGFloat slotW = n > 0 ? nativeBar.bounds.size.width / n : 0;
            CGFloat midX = nativeBar.frame.origin.x + slotW * (i + 0.5);
            f = CGRectMake(midX + 12 - 6, nativeBar.frame.origin.y + 6, 8, 8);
        }
        if (!CGRectEqualToRect(dot.frame, f)) dot.frame = f;
    }
    objc_setAssociatedObject(bar, &kNavSwapDotModeKey,
                             realFrame ? @"实帧" : (parent ? @"分数回落" : @"未定位"),
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    ZPSwapApplyDotVisibility(bar);
    // v4.24：每点置后 hidden 实值并入诊断串尾部（h=[…]，
    // 与下标同序），闭环 want→hidden；基串本轮已由
    // ZPSwapSyncInner 存入原生栏，整串与现存不同才更新。
    {
        NSString *cur = objc_getAssociatedObject(nativeBar, &kNavSwapDotDiagKey);
        if (cur) {
            NSString *base = cur;
            NSRange hR = [cur rangeOfString:@" h=["];
            if (hR.location != NSNotFound)
                base = [cur substringToIndex:hR.location];
            NSMutableString *full = [NSMutableString stringWithString:base];
            [full appendString:@" h=["];
            BOOL first = YES;
            for (UIView *d in dots) {
                if (!first) [full appendString:@","];
                first = NO;
                [full appendFormat:@"%d", d.hidden ? 1 : 0];
            }
            [full appendString:@"]"];
            if (![full isEqualToString:cur])
                objc_setAssociatedObject(nativeBar, &kNavSwapDotDiagKey, full,
                                         OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
}

// 换装同步主体（状态已置构建中后调用）。失败分两级：槽位未
// 记录（冷启竞态）回未就绪、不作判决；数据已到却建不起来
// （item 视图取不到 / 重建后 items 数不符）回硬失败、入口跳
// 保险丝。全程不碰 controller 的 tabBar 属性（硬约束）。
static NSInteger ZPSwapSyncInner(UIView *bar, NSArray *models) {
    // 原栏退居数据源：在树则摘除（出生钩/清扫通常已摘，此处
    // 是 apply 首触的补摘）；原生栏的槽位以摘除记录为准。
    if (bar.superview) ZHNavDetachBar(bar);
    UIView *parent = objc_getAssociatedObject(bar, &kNavOrigParentKey);
    NSNumber *idxN = objc_getAssociatedObject(bar, &kNavOrigIndexKey);
    if (!parent) { ZPSwapNoteFailReason(bar, @"原栏槽位未记录"); return ZPResNotReady; }
    NSInteger n = (NSInteger)models.count;
    BOOL dark = ZHGetBool(bar, @"themeDark", ZPAppIsNight());

    // 逐 model 取数：当前帧入两态缓存、自建视图翻态补帧、
    // 已有视图跨轮补帧；标题/字体/两态色现抄；角标只认数字
    // 型；红点以原 item 的 dotContainerView 显隐为判（取不
    // 到回落 model.redDotShown）、数字角标在位时不叠红点
    // （原按钮 zpSyncBadgeText 同口径）。
    NSMutableArray *titles = [NSMutableArray array];
    NSMutableArray *imgNs = [NSMutableArray array];
    NSMutableArray *imgSs = [NSMutableArray array];
    NSMutableArray *badges = [NSMutableArray array];
    NSMutableArray *dotStates = [NSMutableArray array];
    NSMutableArray *dotColors = [NSMutableArray array];
    NSMutableString *dotLog = [NSMutableString string]; // v4.24：红点逐下标诊断基串（尾段 h= 由 ZPSwapSyncDots 续写）
    UIFont *fontN = nil, *fontS = nil;
    UIColor *colN = nil, *colS = nil;
    NSInteger sel = -1;
    NSMutableString *sig = [NSMutableString stringWithFormat:@"dark=%d|", dark ? 1 : 0];
    for (NSInteger i = 0; i < n; i++) {
        id model = models[i];
        NSInteger ident = ZHModelIdentifier(model);
        UIView *item = ZHNavItemViewForModel(bar, model);
        if (!item) { ZPSwapNoteFailReason(bar, @"item 视图取不到"); return ZPResHardFail; }
        ZHNavSyncMadeItem(bar, item);
        BOOL isSel = ZHGetBool(item, @"themeSelected", NO) ||
                     ZHGetBool(model, @"selected", NO);
        if (isSel && sel < 0) sel = i;
        UILabel *lab = (UILabel *)ZHGetObj(item, @"titleLable");
        NSString *title = [lab isKindOfClass:[UILabel class]] ? lab.text : nil;
        if (isSel) { if (!fontS) { fontS = lab.font; colS = lab.textColor; } }
        else       { if (!fontN) { fontN = lab.font; colN = lab.textColor; } }
        BOOL avatar = NO;
        UIImage *cur = ZHItemIcon(item, &avatar, NULL); // v4.14：换装不再回读 srcTint（同 v4.12 颜色修）
        if (i < 16) gSwapIconSrc[i] = avatar ? 2 : 1; // v4.18：取图来源记录（诊断「取图来源」行读它）
        NSMutableDictionary *fc = ZPSwapFrameCacheEntry(ident);
        if (cur) fc[isSel ? @"imgS" : @"imgN"] = cur;
        fc[@"avatar"] = @(avatar);
        if (!fc[@"imgN"] || !fc[@"imgS"]) ZPSwapFlipCapture(bar, item, fc);
        BOOL isAvatar = [fc[@"avatar"] boolValue];
        UIImage *imgN = ZPSwapNormImage(fc[@"imgN"] ?: cur, isAvatar);
        UIImage *imgS = ZPSwapNormImage(fc[@"imgS"] ?: cur, isAvatar);
        NSString *badgeText = ZHGetObj(model, @"badgeText");
        NSString *badge = nil;
        if ([badgeText isKindOfClass:[NSString class]] && badgeText.length > 0) {
            NSCharacterSet *digits =
                [NSCharacterSet characterSetWithCharactersInString:@"0123456789+"];
            if ([badgeText rangeOfCharacterFromSet:[digits invertedSet]].location == NSNotFound)
                badge = badgeText;
        }
        BOOL dotShown = NO; UIColor *dotColor = nil;
        UIView *dotV = ZHGetObj(item, @"dotContainerView");
        if ([dotV isKindOfClass:[UIView class]]) {
            dotShown = !dotV.hidden && dotV.alpha > 0.01;
            dotColor = dotV.backgroundColor;
            if (!dotColor || CGColorGetAlpha(dotColor.CGColor) < 0.05) {
                dotColor = nil;
                for (UIView *sub in dotV.subviews)
                    if (sub.backgroundColor) { dotColor = sub.backgroundColor; break; }
            }
        } else {
            dotShown = ZHGetBool(model, @"redDotShown", NO);
        }
        BOOL dotRaw = dotShown; // v4.24 诊断：回落后的原始点状态（badge/ident 两道抑制之前）
        BOOL dotBadgeFlag = [badgeText isKindOfClass:[NSString class]] && badgeText.length > 0; // v4.24 诊断：badgeText 是否非空
        if (badge) dotShown = NO;
        // v4.20：消息 tab（ident 4）红点源头屏蔽（用户要
        // 求，硬屏蔽、无开关）——在此强制 NO、dotStates
        // 记录即为 NO，覆盖点应显/在屏对账天然收敛为不
        // 显示；其余 ident 的红点与数字角标不受影响。
        if (ident == 4) dotShown = NO;
        [titles addObject:title ?: @""];
        [imgNs addObject:imgN ?: [NSNull null]];
        [imgSs addObject:imgS ?: [NSNull null]];
        [badges addObject:badge ?: [NSNull null]];
        [dotStates addObject:@(dotShown)];
        [dotLog appendFormat:@"[%ld:ident=%ld raw=%d badge=%d fin=%d]",
         (long)i, (long)ident, dotRaw ? 1 : 0, dotBadgeFlag ? 1 : 0, dotShown ? 1 : 0]; // v4.24 诊断（纯旁路，不参与任何判定）
        [dotColors addObject:dotColor ?: [NSNull null]];
        [sig appendFormat:@"%ld:%p:%@:%@;", (long)ident, (void *)cur,
         title ?: @"", badge ?: @""];
    }
    if (!colN) colN = colS;
    if (!colS) colS = colN;
    if (!fontN) fontN = fontS;
    if (!fontS) fontS = fontN;
    [sig appendFormat:@"|%p|%p|%p|%p",
     (void *)fontN, (void *)colN, (void *)fontS, (void *)colS];

    // 取/建原生栏：只建一次、associated RETAIN 持有；转正口
    // 径与探针正相反——可交互（不写 userInteractionEnabled，
    // 默认 YES）+ 设 delegate（路由在 handler 的
    // tabBar:didSelectItem:，回指原栏 ASSIGN）。
    UITabBar *nb = objc_getAssociatedObject(bar, &kNavProbeKey);
    if (!nb) {
        nb = [[UITabBar alloc] initWithFrame:bar.frame];
        nb.delegate = ZPHandler();
        objc_setAssociatedObject(nb, &kNavSwapBackKey, bar,
                                 OBJC_ASSOCIATION_ASSIGN);
        objc_setAssociatedObject(bar, &kNavProbeKey, nb,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [nb release];
    }
    // v4.24：红点逐下标诊断基串存原生栏——与上轮所存的基
    // 串（剥掉 ZPSwapSyncDots 续写的 h= 尾段）比对、不同
    // 才更新，避免无谓写入；尾段每轮由 ZPSwapSyncDots 在
    // 置 hidden 后续写（基串本轮先行存入、时序在其之前）。
    {
        NSString *oldDotLog = objc_getAssociatedObject(nb, &kNavSwapDotDiagKey);
        NSString *oldBase = oldDotLog;
        if (oldDotLog) {
            NSRange hR = [oldDotLog rangeOfString:@" h=["];
            if (hR.location != NSNotFound)
                oldBase = [oldDotLog substringToIndex:hR.location];
        }
        if (![dotLog isEqualToString:oldBase])
            objc_setAssociatedObject(nb, &kNavSwapDotDiagKey, dotLog,
                                     OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (nb.superview != parent) { // 入树/被外部移除后重挂：回原槽位
        NSUInteger at = idxN ? idxN.unsignedIntegerValue : parent.subviews.count;
        if (at > parent.subviews.count) at = parent.subviews.count;
        [parent insertSubview:nb atIndex:at];
    }
    // v4.11 层级维护（定因见文件头 v4.11 段）：知乎切页把
    // 新子页视图追加到控制器 view 顶层后、本应由
    // bringSubviewToFront:[self tabBar] 把栏提回最前，但
    // 原栏已被摘除、该提层是 no-op，原生栏按原索引入树后
    // 会被后入的子页视图压住（hidden=0 也看不见）。每轮
    // 检查：原生栏其上若有非我方红点的兄弟视图，即把它
    // 提回最前并记一行落盘（压住者类名）；红点不算压住
    // 者——它们本就该在原生栏之上，且本函数后段
    // ZPSwapSyncDots 会再把它们钉回原生栏之上。只动原生
    // 栏自身位次，不碰知乎任何视图与信号。
    if (nb.superview == parent) {
        NSArray *subs = parent.subviews;
        NSUInteger ni = [subs indexOfObjectIdenticalTo:nb];
        if (ni != NSNotFound && ni + 1 < subs.count) {
            NSArray *dotsNow = ZPSwapDotsForBar(bar,
                                 (NSInteger)dotStates.count);
            UIView *cover = nil;
            for (NSUInteger i = subs.count; i-- > ni + 1;) {
                UIView *v = subs[i];
                if (![dotsNow containsObject:v]) { cover = v; break; }
            }
            if (cover) {
                [parent bringSubviewToFront:nb];
                ZPSignalLog([NSString stringWithFormat:
                    @"提层: 原生栏被 %@ 压住，已提至最前",
                    NSStringFromClass(object_getClass(cover))]);
            }
        }
    }

    // items / appearance 重建只在签名变化时（模型集、主题、
    // 当前图、标题、角标、两态字体色任一变）；无变化零重建，
    // 不扰动透镜。items 数对不上（外部清过）强制重建。items
    // 一律直建在原生栏身上（虎扑 v0.9 教训：不靠任何控制器
    // 侧同步）。
    NSString *lastSig = objc_getAssociatedObject(bar, &kNavProbeSigKey);
    if (![sig isEqualToString:lastSig] || nb.items.count != (NSUInteger)n) {
        NSMutableArray *items = [NSMutableArray array];
        for (NSInteger i = 0; i < n; i++) {
            UITabBarItem *ti = [[UITabBarItem alloc] initWithTitle:titles[i]
                image:([imgNs[i] isKindOfClass:[UIImage class]] ? imgNs[i] : nil)
                selectedImage:([imgSs[i] isKindOfClass:[UIImage class]] ? imgSs[i] : nil)];
            ti.badgeValue = [badges[i] isKindOfClass:[NSString class]] ? badges[i] : nil;
            [items addObject:ti];
            [ti release];
        }
        [nb setItems:items animated:NO];
        UITabBarAppearance *ap = [[UITabBarAppearance alloc] init];
        [ap configureWithDefaultBackground];
        for (UITabBarItemAppearance *ia in @[ap.stackedLayoutAppearance,
                                             ap.inlineLayoutAppearance,
                                             ap.compactInlineLayoutAppearance]) {
            if (fontN && colN)
                ia.normal.titleTextAttributes =
                    @{ NSFontAttributeName: fontN, NSForegroundColorAttributeName: colN };
            if (fontS && colS)
                ia.selected.titleTextAttributes =
                    @{ NSFontAttributeName: fontS, NSForegroundColorAttributeName: colS };
        }
        nb.standardAppearance = ap;
        if ([nb respondsToSelector:@selector(setScrollEdgeAppearance:)])
            nb.scrollEdgeAppearance = ap;
        [ap release];
        objc_setAssociatedObject(bar, &kNavProbeSigKey, sig,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    // 保险丝数据判据：整表重建后原生 items 数必须与 models
    // 一致（只认数据、不看 frame/形态）。
    if ((NSInteger)nb.items.count != n) {
        ZPSwapNoteFailReason(bar, @"重建后 items 数与 models 不符");
        return ZPResHardFail;
    }

    // 每轮同步（便宜、幂等）：frame（x/宽/高照原栏；纵向
    // v4.9 改按父视图底边推导，见下）/ hidden（原栏实值 =
    // 知乎显隐意图）/ 深浅钉住 / selectedItem（程序化切页经
    // 原栏 select/unselect 钩子触发本轮至此；编程式赋值不回
    // delegate、无回环）。
    CGRect bf = bar.frame;
    if (CGRectIsEmpty(bf) || bf.size.width < 50) {
        CGSize ps = parent.bounds.size;
        bf = CGRectMake(0, ps.height - 84, ps.width, 84);
    }
    // v4.9 位置修正：纵向不再照抄 bf.origin.y。原栏摘除瞬间
    // 冻结的出生帧是布局未定型时的值（实测 {{0,906},{440,
    // 84}}——父视图高 990 时代的底边），父视图定型后高 956，
    // 照抄即整栏下沉 34pt：胶囊（栏内 {{21,1},{398,62}}、
    // 底内边距 21）底边落到 969pt、屏外 13pt、标签下沿被切
    // （v4.7 首页截图实测：栏顶阴影带 906pt、标签切在字形
    // 中段；对照 v4.6 探针跟随在树原栏定型帧 {{0,872},
    // {440,84}} 时胶囊底边距实测 21pt、标签完整，为用户认
    // 可形态）。改法：底边恒贴父视图底边——y = 父高 − 栏
    // 高；父高每轮现读，定型后自动归位（906→872），红点实
    // 帧锚定/分数回落都读 nb 实帧、自动跟随，无别处引用旧 y。
    CGFloat parentH = parent.bounds.size.height;
    if (parentH > bf.size.height + 10) bf.origin.y = parentH - bf.size.height;
    if (!CGRectEqualToRect(nb.frame, bf)) nb.frame = bf;
    if (nb.hidden != bar.hidden) nb.hidden = bar.hidden;
    UIUserInterfaceStyle wantStyle = dark ? UIUserInterfaceStyleDark
                                           : UIUserInterfaceStyleLight;
    if (nb.overrideUserInterfaceStyle != wantStyle)
        nb.overrideUserInterfaceStyle = wantStyle;
    if (gNavLastRouted >= 0 && gNavLastRouted < n &&
        [NSDate timeIntervalSinceReferenceDate] - gNavLastRouteAt < 1.0)
        sel = gNavLastRouted; // 用户刚路由 1 秒内优先（防换图/themeSelected 滞后打回，自建胶囊口径平移）
    if (sel < 0) {
        NSNumber *ls = objc_getAssociatedObject(bar, &kNavSelKey);
        sel = ls ? ls.integerValue : 0;
    }
    if (sel < 0 || sel >= n) sel = 0;
    objc_setAssociatedObject(bar, &kNavSelKey, @(sel),
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (nb.items.count == (NSUInteger)n &&
        nb.selectedItem != nb.items[sel])
        nb.selectedItem = nb.items[sel];
    objc_setAssociatedObject(bar, &kNavModelsKey, models,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!ZHNavSlotsIdentified(bar))
        objc_setAssociatedObject(bar, &kNavIdentifiedKey, @YES,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    ZPSwapSyncDots(bar, nb, dotStates, dotColors);
    ZPSwapSetState(bar, ZPSwapLive);
    return ZPResLive;
}

// 保险丝跳闸（只认数据判据，触发点在 ZPSwapSync 入口与主体
// 硬失败）：撤原生栏与红点 → 落盘关态 → 按归档放回原栏
// （ZHRestoreOriginalBar 顺带清胶囊 host）→ 按跟随记录恢复
// 知乎最近一次显隐意图（二级页跳闸别把原栏放到台前）。置
// 已回滚态在放回之前完成：放回经出生钩同步再入摘除时，守
// 卫（ZPSwapDisabled）已生效，不会被摘走、无死循环。
static void ZPSwapTripFuse(UIView *bar, NSString *reason) {
    ZPSwapMarkRolledBack(bar, reason);
    ZPSwapSetFuseOffPersisted(YES);
    UITabBar *nb = objc_getAssociatedObject(bar, &kNavProbeKey);
    if (nb && nb.superview) [nb removeFromSuperview];
    ZPSwapRemoveDots(bar);
    ZHRestoreOriginalBar(bar);
    NSNumber *follow = objc_getAssociatedObject(bar, &kNavFollowKey);
    if (follow && bar.hidden != follow.boolValue) bar.hidden = follow.boolValue;
    NSLog(@"[zhplugin] native swap fuse tripped: %@", reason ?: @"-");
}

// 换装同步入口（ZHApplyBar 玻璃开分支每轮先走这里）：先分
// 「未就绪」与「数据判决」——items 未读到/models 为空是冷启
// 未到、不算坏；数据已到（bar.items 非空）却 models<2 或锚
// 点 identifier 0/5 缺失，才是保险丝判据。构建整体 @try 包
// 裹，异常即跳闸，绝不把半成品留在屏上。
static NSInteger ZPSwapSync(UIView *bar) {
    if (!bar) return ZPResNotReady;
    if (!NSClassFromString(@"UITabBar")) {
        ZPSwapTripFuse(bar, @"UITabBar 类缺失");
        return ZPResRolled;
    }
    NSArray *rawItems = ZHGetObj(bar, @"items");
    BOOL dataPresent = [rawItems isKindOfClass:[NSArray class]] && rawItems.count > 0;
    NSArray *models = ZHNavModels(bar);
    if (!models || models.count == 0) return ZPResNotReady; // 取数未到
    if (models.count < 2) {
        if (!dataPresent) return ZPResNotReady;
        ZPSwapTripFuse(bar, @"models<2（items 已到、过滤后不足）");
        return ZPResRolled;
    }
    BOOL has0 = NO, has5 = NO;
    for (id m in models) {
        NSInteger idf = ZHModelIdentifier(m);
        if (idf == 0) has0 = YES;
        if (idf == 5) has5 = YES;
    }
    if (!has0 || !has5) {
        if (!dataPresent) return ZPResNotReady; // 回落视图拼的临时 models 不作判决
        ZPSwapTripFuse(bar, [NSString stringWithFormat:
            @"锚点 tab 缺失（0=%@ 5=%@）", has0 ? @"在" : @"缺", has5 ? @"在" : @"缺"]);
        return ZPResRolled;
    }
    ZPSwapSetState(bar, ZPSwapBuilding);
    @try {
        NSInteger r = ZPSwapSyncInner(bar, models);
        if (r == ZPResHardFail) {
            NSString *reason = objc_getAssociatedObject(bar, &kNavProbeReasonKey);
            ZPSwapTripFuse(bar, reason ?: @"构建失败");
            return ZPResRolled;
        }
        return r;
    } @catch (NSException *e) {
        UITabBar *nb = objc_getAssociatedObject(bar, &kNavProbeKey);
        if (nb && nb.superview) [nb removeFromSuperview];
        ZPSwapRemoveDots(bar);
        ZPSwapTripFuse(bar, [NSString stringWithFormat:@"构建异常 %@",
                              e.name ?: @"unknown"]);
        return ZPResRolled;
    }
}

// 透镜合成扫描：子树类名里找 _UITabBarItemPlatterView /
// _UILiquidLensView（形态判读的核心数据，静态不可判、真机
// 诊断一眼见分晓）。
static void ZPSwapScanLens(UIView *v, BOOL *hasPlatter, BOOL *hasLens, int depth) {
    if (!v || depth > 8) return;
    NSString *cn = NSStringFromClass(object_getClass(v));
    if ([cn isEqualToString:@"_UITabBarItemPlatterView"]) *hasPlatter = YES;
    if ([cn isEqualToString:@"_UILiquidLensView"]) *hasLens = YES;
    for (UIView *s in v.subviews) ZPSwapScanLens(s, hasPlatter, hasLens, depth + 1);
}
// item 视图帧：子树里类名含 TabBarItem 的视图逐个报 frame
// （原生栏 item 的内部视图类名以运行时为准，含此子串即列）。
static void ZPSwapDumpItemViews(UIView *v, NSMutableString *out, int depth) {
    if (!v || depth > 8) return;
    NSString *cn = NSStringFromClass(object_getClass(v));
    if ([cn containsString:@"TabBarItem"]) {
        NSMutableString *indent = [NSMutableString string];
        for (int i = 0; i < depth; i++) [indent appendString:@"  "];
        [out appendFormat:@"%@%@ frame=%@\n", indent, cn, NSStringFromCGRect(v.frame)];
    }
    for (UIView *s in v.subviews) ZPSwapDumpItemViews(s, out, depth + 1);
}

// ---------- v4.9 切页后对账 ----------
// 定因（静态已验证，详 PATCH_NOTES v4.9 条）：Explore 的
// baseShowTabBar: 有 isTabBarShown 账本去重（账本已等于目
// 标值即整段跳过、连 setHidden: 都不写）；hide 的
// setHidden:YES 推迟到动画 completion 落地、落地时只看
// block 自带 isShow 与 isFinished、不复查账本。于是「藏动
// 画未完、显已处理」的时序下 completion 会把栏再写藏、账
// 本停在 YES——此后每次正规 show 都被去重吞掉，栏一直藏
// 到下一个完整藏/显周期（v4.7 实测：切一次后各 tab 全无
// 栏）。对账只在我方路由的 didSelectItem 发出切页后 +0.45s
// 做一次性复查，触发/不触发条件逐条见 PATCH_NOTES：全满
// 足才动手，且只走控制器自家漏斗（账本脱钩先修账本再
// show）；任一不满足只记日志、绝不插手。原生栏的显隐由
// 现行 setHidden: 影子镜像在 show 落地同轮跟随，本节不直
// 写原生栏。
static void ZPSwapReconRecord(UIView *bar, NSString *decision, BOOL acted) {
    char *key = acted ? &kNavReconActKey : &kNavReconSkipKey;
    NSNumber *c = objc_getAssociatedObject(bar, key);
    objc_setAssociatedObject(bar, key, @((c ? c.unsignedLongValue : 0) + 1),
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(bar, &kNavReconLastKey, decision,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    ZPSignalLog([NSString stringWithFormat:@"对账 %@: %@",
                    acted ? @"执行" : @"跳过", decision]);
}

static void ZPSwapReconcileCheck(UIView *bar, NSTimeInterval routeAt) {
    NSString *skip = nil;
    id ctl = nil, top = nil;
    if (!ZHGlassEnabled() || ZPSwapState(bar) != ZPSwapLive)
        skip = @"换装未当班";
    UITabBar *nb = (UITabBar *)objc_getAssociatedObject(bar, &kNavProbeKey);
    if (!skip && (!nb || !nb.superview)) skip = @"原生栏不在位";
    if (!skip && !bar.hidden) skip = @"原栏已显（知乎已处理）";
    if (!skip && gZP49FacadeHideAt > routeAt)
        skip = @"切页后有模块门面藏调用（侧边栏等模块级藏栏，不动）";
    if (!skip) {
        NSNumber *showAt = objc_getAssociatedObject(bar, &kNavShowAtKey);
        if (showAt && showAt.doubleValue > routeAt)
            skip = @"切页后已有显写入（知乎已处理）";
    }
    if (!skip) {
        ctl = ZHGetObj(bar, @"delegate");
        if (!ctl || ![ctl respondsToSelector:@selector(needHideTabBar:)] ||
            ![ctl respondsToSelector:@selector(showTabBar:animated:)] ||
            ![ctl respondsToSelector:@selector(isTabBarShown)])
            skip = @"控制器/漏斗取不到";
    }
    if (!skip) {
        id tab = ZHGetObj(ctl, @"currentTab");
        id nav = tab ? ZHGetObj(tab, @"navigationController") : nil;
        if ([nav isKindOfClass:[UINavigationController class]])
            top = [(UINavigationController *)nav topViewController];
        if (!top && tab) top = ZHGetObj(tab, @"viewController");
        if (!top) skip = @"当前顶层 VC 取不到";
    }
    BOOL needHide = NO;
    if (!skip) {
        // 类型编码按二进制核：needHideTabBar: B24@0:8@16
        needHide = ((BOOL (*)(id, SEL, id))objc_msgSend)(ctl,
                        @selector(needHideTabBar:), top);
        if (needHide) skip = @"needHide=YES（知乎口径应藏）";
    }
    if (skip) { ZPSwapReconRecord(bar, skip, NO); return; }
    // 类型编码按二进制核：isTabBarShown B16@0:8、
    // setIsTabBarShown: v20@0:8B16、showTabBar:animated:
    // v24@0:8B16B20。账本已是 YES 而栏实藏 = 脱钩态：直接
    // show 会被账本去重当场吞掉，必须先修账本再走漏斗。
    BOOL ledger = ((BOOL (*)(id, SEL))objc_msgSend)(ctl,
                        @selector(isTabBarShown));
    if (ledger && [ctl respondsToSelector:@selector(setIsTabBarShown:)])
        ((void (*)(id, SEL, BOOL))objc_msgSend)(ctl,
            @selector(setIsTabBarShown:), NO);
    ((void (*)(id, SEL, BOOL, BOOL))objc_msgSend)(ctl,
        @selector(showTabBar:animated:), YES, YES);
    ZPSwapReconRecord(bar, [NSString stringWithFormat:
        @"showTabBar:YES（账本脱钩=%d 顶层=%@）", (int)ledger,
        NSStringFromClass(object_getClass(top))], YES);
}

static void ZPSwapScheduleReconcile(UIView *bar) {
    if (!bar || !ZHGlassEnabled()) return;
    if (ZPSwapState(bar) != ZPSwapLive) return;
    NSNumber *c = objc_getAssociatedObject(bar, &kNavReconSchedKey);
    objc_setAssociatedObject(bar, &kNavReconSchedKey,
                             @((c ? c.unsignedLongValue : 0) + 1),
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSTimeInterval routeAt = [[NSDate date] timeIntervalSinceReferenceDate];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
                       (int64_t)(0.45 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        @try { ZPSwapReconcileCheck(bar, routeAt); }
        @catch (__unused NSException *e) {}
    });
}

static void ZPAppendSwapDiag(NSMutableString *s, UIView *bar) {
    [s appendString:@"换装原生栏（v4.7 第1期·独立 UITabBar 正式换装）:\n"];
    NSInteger st = ZPSwapState(bar);
    NSString *stName = st == ZPSwapLive ? @"当班" :
                       st == ZPSwapRolledBack ? @"已回滚（保险丝停用）" :
                       st == ZPSwapBuilding ? @"构建中" : @"未试";
    NSNumber *fc = objc_getAssociatedObject(bar, &kNavProbeFailCntKey);
    NSString *reason = objc_getAssociatedObject(bar, &kNavProbeReasonKey);
    [s appendFormat:@"  状态=%@ 保险丝触发次数=%lu 最近原因=%@ 落盘关态=%@\n",
         stName, fc ? (unsigned long)fc.unsignedLongValue : 0UL, reason ?: @"-",
         ZPSwapFuseOffPersisted() ? @"ON" : @"OFF"];
    UITabBar *nb = objc_getAssociatedObject(bar, &kNavProbeKey);
    if (!nb) { [s appendString:@"  原生栏: 未创建\n"]; return; }
    [s appendFormat:@"  原生栏 在树=%@ frame=%@ hidden=%d 可交互=%@（应 YES） delegate=%@ 属主控制器=%@\n",
         nb.superview ? @"是" : @"否", NSStringFromCGRect(nb.frame),
         (int)nb.hidden, nb.userInteractionEnabled ? @"YES" : @"NO",
         nb.delegate ? @"已设" : @"未设",
         ZPSwapOwnerClassName(bar)];
    if (nb.superview) {
        // v4.9 位置判读：胶囊在栏内 {{21,1},{398,62}}（v4.7
        // 诊断实测几何）→ 胶囊底边 = 栏顶（窗口坐标）+ 63，
        // 底边距 = 窗高 − 该值，目标 ≈21pt。
        CGRect winF = [nb convertRect:nb.bounds toView:nil];
        NSString *capMargin = @"-";
        if (nb.window)
            capMargin = [NSString stringWithFormat:@"%.0fpt",
                nb.window.bounds.size.height - (winF.origin.y + 63)];
        [s appendFormat:@"  位置（v4.9） 父视图bounds=%@ 原生栏窗口frame=%@ 胶囊估算底边距=%@ 原栏frame=%@\n",
             NSStringFromCGRect(nb.superview.bounds),
             NSStringFromCGRect(winF), capMargin,
             NSStringFromCGRect(bar.frame)];
    }
    BOOL hasPlatter = NO, hasLens = NO;
    ZPSwapScanLens(nb, &hasPlatter, &hasLens, 0);
    [s appendFormat:@"  透镜合成 _UITabBarItemPlatterView=%@ _UILiquidLensView=%@\n",
         hasPlatter ? @"在" : @"不在", hasLens ? @"在" : @"不在"];
    NSInteger selIdx = nb.selectedItem ? (NSInteger)[nb.items indexOfObjectIdenticalTo:nb.selectedItem] : -1;
    [s appendFormat:@"  items=%lu selected下标=%ld selected标题=%@\n",
         (unsigned long)nb.items.count, (long)selIdx,
         nb.selectedItem ? (nb.selectedItem.title ?: @"-") : @"-"];
    // v4.18 取图来源：换装主循环每轮记录的逐槽来源（字形/头像）
    [s appendString:@"  取图来源:"];
    for (NSUInteger i = 0; i < nb.items.count && i < 16; i++) {
        NSString *t = nb.items[i].title;
        [s appendFormat:@" %@=%@", t ?: @"-",
             gSwapIconSrc[i] == 2 ? @"头像" : gSwapIconSrc[i] == 1 ? @"字形" : @"未记录"];
    }
    [s appendString:@"\n"];
    // v4.19 在树补帧：本进程在树翻态抓帧累计次数（明细看信号链日志）
    [s appendFormat:@"  在树补帧: 次数=%ld\n", (long)gSwapInTreeFlipCnt];
    NSNumber *dc = objc_getAssociatedObject(bar, &kNavSwapDidSelKey);
    NSNumber *rc = objc_getAssociatedObject(bar, &kNavSwapRouteKey);
    [s appendFormat:@"  路由 didSelectItem回调=%lu 漏斗直调=%lu\n",
         dc ? (unsigned long)dc.unsignedLongValue : 0UL,
         rc ? (unsigned long)rc.unsignedLongValue : 0UL];
    NSNumber *rs = objc_getAssociatedObject(bar, &kNavReconSchedKey);
    NSNumber *ra = objc_getAssociatedObject(bar, &kNavReconActKey);
    NSNumber *rk = objc_getAssociatedObject(bar, &kNavReconSkipKey);
    NSString *rl = objc_getAssociatedObject(bar, &kNavReconLastKey);
    [s appendFormat:@"  对账（v4.9） 排队=%lu 执行=%lu 跳过=%lu 最近决定=%@ 门面藏调用=%ld\n",
         rs ? (unsigned long)rs.unsignedLongValue : 0UL,
         ra ? (unsigned long)ra.unsignedLongValue : 0UL,
         rk ? (unsigned long)rk.unsignedLongValue : 0UL,
         rl ?: @"-", (long)gZP49FacadeHideCnt];
    NSString *dotMode = objc_getAssociatedObject(bar, &kNavSwapDotModeKey);
    NSArray *dots = objc_getAssociatedObject(bar, &kNavSwapDotsKey);
    NSInteger wantN = 0, visN = 0;
    for (UIView *d in dots) {
        NSNumber *w = objc_getAssociatedObject(d, &kNavSwapDotWantKey);
        if (w && w.boolValue) wantN++;
        if (!d.hidden && d.superview) visN++;
    }
    // v4.24：红点行改逐下标输出诊断串（ident/raw/badge/
    // fin + h= 尾段）；读不到回落旧格式一行。锚定/应显/
    // 在屏/总数统计口径不变、同行保留。
    NSString *dotDiag = nb ? objc_getAssociatedObject(nb, &kNavSwapDotDiagKey) : nil;
    if (dotDiag) {
        [s appendFormat:@"  红点 %@ 锚定=%@ 应显=%ld 在屏=%ld 总数=%lu\n",
             dotDiag, dotMode ?: @"-", (long)wantN, (long)visN, (unsigned long)dots.count];
    } else {
        [s appendFormat:@"  红点 锚定=%@ 应显=%ld 在屏=%ld 总数=%lu\n",
             dotMode ?: @"-", (long)wantN, (long)visN, (unsigned long)dots.count];
    }
    [s appendString:@"  item 视图帧（类名含 TabBarItem）:\n"];
    ZPSwapDumpItemViews(nb, s, 2);
    [s appendString:@"  原生栏子树:\n"];
    ZPDiagWalk(nb, s, 1);
}

static void ZHApplyBar(UIView *bar) {
    ZHRegisterBar(bar);
    // 长按兜底手势只装一次（开关与玻璃盘无关，关着时也要能长按打开）
    if (!objc_getAssociatedObject(bar, &kGestureKey)) {
        UILongPressGestureRecognizer *lp =
            [[UILongPressGestureRecognizer alloc] initWithTarget:ZPHandler()
                                                          action:@selector(zhPluginLongPress:)];
        lp.minimumPressDuration = 0.8;
        lp.cancelsTouchesInView = NO;
        [bar addGestureRecognizer:lp];
        objc_setAssociatedObject(bar, &kGestureKey, lp, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [lp release];
    }
    if (ZHGlassEnabled()) {
        if (ZPSwapDisabled(bar)) {
            // v4.7 保险丝关态：换装停用、原栏在位当班——本分支
            // 只做巡检收敛（原生栏/红点不得在场；原栏万一还被
            // 摘着则放回），不施工。跳闸当轮的收敛已在
            // ZPSwapTripFuse 内完成，此处是跨轮/跨启动的常态。
            UITabBar *nb = objc_getAssociatedObject(bar, &kNavProbeKey);
            if (nb && nb.superview) [nb removeFromSuperview];
            ZPSwapRemoveDots(bar);
            if (gDetachedBar == bar) ZHRestoreOriginalBar(bar);
            return;
        }
        // v4.7 换装优先：当班则原生栏是唯一显示物——自建胶囊
        // host 不得在场（未就绪期占位建过时清场）；未就绪（取
        // 数未到）回落 v4.4 占位路径（摘栏+空槽胶囊+快重试），
        // 数据齐后换装自动接管；保险丝本轮跳闸（已回滚）时收
        // 敛已在跳闸内完成、本轮不再施工。
        NSInteger res = ZPSwapSync(bar);
        if (res == ZPResLive) {
            UIView *host = objc_getAssociatedObject(bar, &kNavHostKey);
            if (host && host.superview) [host removeFromSuperview];
        } else if (res == ZPResNotReady) {
            ZHNavDetachBar(bar);
            ZHLayoutGlassNav(bar);
            ZHNavKickRetry(bar); // 冷启直达（v3.1）：未建成则续排快重试，建成自动停
        }
    }
    else {
        // 玻璃关：原生栏与红点先撤、换装状态清零（重开时干净
        // 重建），再走 v4.4 原样还原。落盘关态不在此清——只
        // 认 ZHSetGlassEnabled 的手动拨动（本分支是其下游，
        // 拨动时已先清过）。
        UITabBar *nb = objc_getAssociatedObject(bar, &kNavProbeKey);
        if (nb && nb.superview) [nb removeFromSuperview];
        ZPSwapRemoveDots(bar);
        ZPSwapSetState(bar, ZPSwapNone);
        objc_setAssociatedObject(bar, &kNavProbeSigKey, nil,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        ZHRestoreOriginalBar(bar);
    }
}

static void ZHRequestApply(UIView *bar) {
    if (objc_getAssociatedObject(bar, &kSchedKey)) return;
    objc_setAssociatedObject(bar, &kSchedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    dispatch_async(dispatch_get_main_queue(), ^{
        objc_setAssociatedObject(bar, &kSchedKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if ([bar isKindOfClass:NSClassFromString(@"ZHTabBarNew")]) ZHApplyBar(bar);
    });
}

// 触发链统一走 ZHRequestApply 的下一拍 apply：底栏各 hook（setupUI/
// layoutItems/setItems/select/unselect/主题/layout/didMoveToWindow）只排队不
// 施工；每轮 apply 按幂等清单维护导航（host/玻璃/透镜/按钮位置核
// 查、按钮数据同步、frame/风格变更才写、effect 为 nil 才装）——页
// 面切换/主题切换/选中变化都会带来新一轮维护。

#pragma mark - 设置页插行（锚点：contactsCellInfo 行模型对象本身，连插三行）

// 在 owner 对象的全部 object 型属性/ivar 里找「装着 anchor 的数组」，返回定位信息
// 结果字典：owner / key（属性名或 ivar 名）/ array / index / viaIvar(BOOL)
static NSDictionary *ZHFindContainer(id root, id anchor, int depth) {
    if (!root || !anchor || depth < 0) return nil;
    NSMutableArray *names = [NSMutableArray array];
    NSMutableArray *viaIvarFlags = [NSMutableArray array];
    Class cls = object_getClass(root);
    for (Class c = cls; c && c != [NSObject class]; c = class_getSuperclass(c)) {
        unsigned int pn = 0;
        objc_property_t *plist = class_copyPropertyList(c, &pn);
        for (unsigned int i = 0; i < pn; i++) {
            const char *n = property_getName(plist[i]);
            if (n) { [names addObject:[NSString stringWithUTF8String:n]]; [viaIvarFlags addObject:@NO]; }
        }
        if (plist) free(plist);
        unsigned int in = 0;
        Ivar *ilist = class_copyIvarList(c, &in);
        for (unsigned int i = 0; i < in; i++) {
            const char *n = ivar_getName(ilist[i]);
            const char *t = ivar_getTypeEncoding(ilist[i]);
            if (n && t && t[0] == '@') { [names addObject:[NSString stringWithUTF8String:n]]; [viaIvarFlags addObject:@YES]; }
        }
        if (ilist) free(ilist);
    }

    for (NSUInteger i = 0; i < names.count; i++) {
        NSString *name = names[i];
        BOOL viaIvar = [viaIvarFlags[i] boolValue];
        id val = nil;
        @try {
            val = viaIvar ? object_getIvar(root, class_getInstanceVariable(cls, [name UTF8String]))
                          : [root valueForKey:name];
        } @catch (NSException *e) { val = nil; }
        if (!val) continue;
        if ([val isKindOfClass:[NSArray class]]) {
            NSUInteger idx = [(NSArray *)val indexOfObjectIdenticalTo:anchor];
            if (idx != NSNotFound)
                return @{ @"owner": root, @"key": name, @"array": val,
                          @"index": @(idx), @"viaIvar": @(viaIvar) };
            if (depth > 0) { // 数组里装的是 section 对象时，逐个下钻一层
                for (id el in (NSArray *)val) {
                    if ([el isKindOfClass:[NSArray class]] || [el isKindOfClass:[NSDictionary class]]) continue;
                    NSDictionary *hit = ZHFindContainer(el, anchor, depth - 1);
                    if (hit) return hit;
                }
            }
        }
    }
    return nil;
}

static void ZHSetContainerValue(NSDictionary *hit, NSArray *newArr) {
    id owner = hit[@"owner"];
    NSString *key = hit[@"key"];
    BOOL viaIvar = [hit[@"viaIvar"] boolValue];
    @try {
        if (viaIvar) {
            Ivar iv = class_getInstanceVariable(object_getClass(owner), [key UTF8String]);
            if (iv) object_setIvar(owner, iv, newArr);
        } else {
            [owner setValue:newArr forKey:key];
        }
    } @catch (NSException *e) {
        NSLog(@"[zhplugin] settings container set failed: %@", e);
    }
}

static UISwitch *ZHFindSwitch(UIView *v) {
    if ([v isKindOfClass:[UISwitch class]]) return (UISwitch *)v;
    for (UIView *s in v.subviews) {
        UISwitch *r = ZHFindSwitch(s);
        if (r) return r;
    }
    return nil;
}

static UITableView *ZHFindTable(UIView *v) {
    if ([v isKindOfClass:[UITableView class]]) return (UITableView *)v;
    for (UIView *s in v.subviews) {
        UITableView *r = ZHFindTable(s);
        if (r) return r;
    }
    return nil;
}

// 用官方工厂造一行开关行模型；blockStorage 静态持有 block（MRC 防悬空）
static id ZPMakeSwitchInfo(Class infoCls, NSString *title, NSString *sub,
                           BOOL on, BOOL isGlass, id *blockStorage, id *infoStorage) {
    if (*infoStorage) return *infoStorage;
    __block id capturedInfo = nil;
    void (^action)(id) = ^(id senderInfo) {
        (void)senderInfo;
        id info = capturedInfo ?: *infoStorage;
        if (isGlass) [ZPHandler() zhPluginGlassSwitchChanged:info];
        else [ZPHandler() zhPluginBlackSwitchChanged:info];
    };
    *blockStorage = [action copy];
    id info = ((id (*)(id, SEL, id, id, id, BOOL))objc_msgSend)(
        infoCls, @selector(switchCellInfoForTitle:subTitle:action:on:),
        title, sub, *blockStorage, on);
    if (!info) return nil;
    *infoStorage = [info retain];
    capturedInfo = *infoStorage;
    return *infoStorage;
}

// 双保险：直接给某行 cell 里的 UISwitch 挂回调并同步状态（不依赖框架对 action 的调用约定）
static void ZPAttachSwitch(id cellInfo, SEL action, BOOL on) {
    id cell = ZHGetObj(cellInfo, @"cell");
    UISwitch *sw = cell ? ZHFindSwitch(cell) : nil;
    if (!sw) return;
    [sw removeTarget:ZPHandler() action:action forControlEvents:UIControlEventValueChanged];
    [sw addTarget:ZPHandler() action:action forControlEvents:UIControlEventValueChanged];
    [sw setOn:on animated:NO];
}

#pragma mark - 诊断行（纯读取取证，点一次复制到剪贴板，避免再靠截图猜）

// 颜色读数格式化（诊断专用；读不出分量时回落 description）
static NSString *ZPColorDesc(UIColor *c) {
    if (!c) return @"nil";
    CGFloat r, g, b, a;
    if ([c getRed:&r green:&g blue:&b alpha:&a])
        return [NSString stringWithFormat:@"rgba(%.0f,%.0f,%.0f,%.2f)", r * 255, g * 255, b * 255, a];
    CGFloat w;
    if ([c getWhite:&w alpha:&a])
        return [NSString stringWithFormat:@"white(%.0f,%.2f)", w * 255, a];
    return [c description];
}

// 子树全量遍历：列出 v 的全部子视图（含系统内部子视图，如材质/玻璃的
// 背板 _UIVisualEffectBackdropView——不只 contentView 分支），并附每视图
// 的 layer 类（背板视图的 layer 应为 CABackdropLayer，是「背板在不在」的
// 关键数据）。深度上限 8（自承载起算）。
static void ZPDiagWalk(UIView *v, NSMutableString *out, int depth) {
    if (depth > 8) return; // 玻璃改容器结构后子树变深（容器→contentView→盘→contentView），上限提到 8
    NSMutableString *indent = [NSMutableString string];
    for (int i = 0; i < depth; i++) [indent appendString:@"  "];
    [out appendFormat:@"%@%@ frame=%@ bg=%@ hidden=%d alpha=%.2f style=%ld layer=%@\n",
         indent, NSStringFromClass(object_getClass(v)), NSStringFromCGRect(v.frame),
         ZPColorDesc(v.backgroundColor), (int)v.hidden, v.alpha,
         (long)v.overrideUserInterfaceStyle, NSStringFromClass(object_getClass(v.layer))];
    for (UIView *s in v.subviews) ZPDiagWalk(s, out, depth + 1);
}

// effect 对象类名（运行时读 UIVisualEffectView.effect 的真实类；effect 为
// nil 时 effect view 全透明——v1 诊断缺此项，本轮列为决战项之一）
static NSString *ZPEffectClassName(UIVisualEffectView *v) {
    if (!v) return @"(无视图)";
    UIVisualEffect *fx = v.effect;
    if (!fx) return @"nil";
    return NSStringFromClass(object_getClass(fx));
}

// superview 类名链（自 v 起向上 3 级，近→远；不足 3 级有几级报几级）
static NSString *ZPSuperviewChain(UIView *v) {
    NSMutableArray *parts = [NSMutableArray array];
    UIView *cur = v ? v.superview : nil;
    for (int i = 0; i < 3 && cur; i++) {
        [parts addObject:NSStringFromClass(object_getClass(cur))];
        cur = cur.superview;
    }
    return parts.count ? [parts componentsJoinedByString:@" < "] : @"(无父视图)";
}

// 玻璃导航的诊断块：自建栏 host 本值 frame + 窗口 frame 实测
// （convertRect:toView:nil）、superview 类名链、window 是否非空；
// 容器 effect 类名 + 玻璃面 frame（host 内坐标）+ 在其父视图中的
// 位次、effect 对象类名；透镜 frame/hidden/effect 类名；当前选中项（槽位序号 +
// 槽位/identifiers）；按钮 frame；effect 通道计数（setEffect: 外部调
// 用次数 + 最近传入类名 / zpUpdateMaterial: 安装次数）、bg 写入
// 记录（总次数 + 前 4 次详细：值 ← 调用方镜像+偏移，只记不
// 钉）、完整子树——从 host 起打印（玻璃面与透镜各自的背板
// _UIVisualEffectBackdropView 在不在一眼可见，见 ZPDiagWalk）。
static void ZPAppendNavDiag(NSMutableString *s, UIView *bar) {
    UIView *host = objc_getAssociatedObject(bar, &kNavHostKey);
    ZPGlassView *glass = objc_getAssociatedObject(bar, &kNavGlassKey);
    UISegmentedControl *seg = objc_getAssociatedObject(bar, &kNavSegKey);
    NSArray *btns = objc_getAssociatedObject(bar, &kNavBtnsKey);
    NSArray *models = objc_getAssociatedObject(bar, &kNavModelsKey);
    [s appendString:@"玻璃导航（自建栏·玻璃面+透明分段控件借系统透镜·N 显示按钮）:\n"];
    if (!host || !glass) {
        [s appendString:@"  自建栏: 未创建（玻璃类不可用或窗口尚未就绪）\n"];
        return;
    }
    [s appendFormat:@"  自建栏 frame(本值)=%@ 窗口frame(实测)=%@ hidden=%d superview链=%@ window=%@\n",
         NSStringFromCGRect(host.frame),
         NSStringFromCGRect([host convertRect:host.bounds toView:nil]),
         (int)host.hidden, ZPSuperviewChain(host), host.window ? @"非空" : @"nil"];
    [s appendFormat:@"  玻璃面 frame(host内)=%@ hidden=%d 父视图内子视图位=%ld effect类名=%@\n",
         NSStringFromCGRect(glass.frame), (int)glass.hidden,
         (long)[glass.superview.subviews indexOfObjectIdenticalTo:glass],
         ZPEffectClassName(glass)];
    [s appendFormat:@"  分段控件 frame(host内)=%@ 选中段=%ld 段数=%ld 可点=%@ 最近路由段=%ld\n",
         seg ? NSStringFromCGRect(seg.frame) : @"-",
         seg ? (long)seg.selectedSegmentIndex : -1L,
         seg ? (long)seg.numberOfSegments : -1L,
         (seg && seg.userInteractionEnabled) ? @"YES" : @"NO",
         (long)gNavLastRouted];
    NSNumber *sel = objc_getAssociatedObject(bar, &kNavSelKey);
    NSMutableArray *idents = [NSMutableArray array];
    for (id m in models) [idents addObject:@(ZHModelIdentifier(m))];
    [s appendFormat:@"  当前选中槽位=%@ 恢复tab数=%lu identifiers=%@\n",
         sel ? [sel stringValue] : @"-",
         (unsigned long)models.count,
         idents.count ? [idents componentsJoinedByString:@","] : @"-"];
    [s appendFormat:@"  显示按钮数=%lu 首按钮 frame=%@ 末按钮 frame=%@\n",
         (unsigned long)btns.count,
         btns.firstObject ? NSStringFromCGRect(((UIView *)btns.firstObject).frame) : @"-",
         btns.lastObject ? NSStringFromCGRect(((UIView *)btns.lastObject).frame) : @"-"];
    [s appendFormat:@"  槽位识别=%@ 分段控件可点=%@ 原栏保留中=%@\n",
         ZHNavSlotsIdentified(bar) ? @"已识别" : @"未识别（占位）",
         (seg && seg.userInteractionEnabled) ? @"YES" : @"NO",
         (gDetachedBar == bar) ? @"YES" : @"NO"];
    // 跟随显隐（v3.9）：跟随状态以 host.hidden 为准（显示/随原栏
    // 隐藏），对照原栏 hidden 实值与最近信号来源/计数判读——二
    // 级页里应见「随原栏隐藏 + 原栏hidden=1 + 来源 setHidden:」。
    NSNumber *fcnt = objc_getAssociatedObject(bar, &kNavFollowCntKey);
    NSString *fsrc = objc_getAssociatedObject(bar, &kNavFollowSrcKey);
    [s appendFormat:@"  自建栏跟随 跟随状态=%@ 原栏hidden=%d host.hidden=%d 最近信号=%@ 信号计数=%lu\n",
         host.hidden ? @"随原栏隐藏" : @"显示",
         (int)bar.hidden, (int)host.hidden,
         fsrc ?: @"-", fcnt ? (unsigned long)fcnt.unsignedLongValue : 0UL];
    [s appendFormat:@"  effect通道计数 setEffect外部调用=%lu 最近传入=%@ zpUpdateMaterial安装=%lu\n",
         (unsigned long)gSetEffectExtCount, gSetEffectLastClass ?: @"-",
         (unsigned long)gZPInstallCount];
    [s appendFormat:@"  bg 写入记录 玻璃视图: 总次数=%lu 首次=%@ 末次=%@（只记不钉）\n",
         (unsigned long)gBgWriteTotal, gBgCapFirst ?: @"-", gBgCapLast ?: @"-"];
    for (NSString *rec in gBgRecords)
        [s appendFormat:@"    写入: %@\n", rec];
    [s appendString:@"  玻璃导航子树（host 起）:\n"];
    ZPDiagWalk(host, s, 1);
}

// 诊断文本（正式版）：知乎主题值 / 系统 trait / 颜色钩已装 / 纯黑命中集
// 解析数 / 原栏 hidden 状态（玻璃开时由本插件管理）/ 三玻璃类
// NSClassFromString 命中布尔 / UIAccessibility 三开关运行时实读 /
// 玻璃导航块（见 ZPAppendNavDiag，含自建栏 frame、当前选中项、
// effect 通道计数、bg 写入记录与 host 起完整子树）。
// 全程只读，不改任何状态；临时对象均为 autorelease，MRC 安全。
static NSString *ZPBuildDiagnostics(void) {
    NSMutableString *s = [NSMutableString stringWithString:@"[zhplugin 诊断]\n"];
    Class tmCls = NSClassFromString(@"ZHThemeManage");
    NSString *tmVal = @"n/a";
    if (tmCls && [tmCls respondsToSelector:@selector(isNightMode)])
        tmVal = ((BOOL (*)(id, SEL))objc_msgSend)(tmCls, @selector(isNightMode)) ? @"YES" : @"NO";
    [s appendFormat:@"知乎主题 isNightMode=%@ / ZPAppIsNight=%@\n",
         tmVal, ZPAppIsNight() ? @"YES" : @"NO"];
    UIWindow *win = nil;
    for (UIWindow *w in [UIApplication sharedApplication].windows) {
        if (w.isKeyWindow) { win = w; break; }
    }
    if (!win) win = [UIApplication sharedApplication].windows.firstObject;
    [s appendFormat:@"系统 trait=%ld (0未定/1浅/2深)\n", (long)win.traitCollection.userInterfaceStyle];
    [s appendFormat:@"颜色钩已装=%@ / 纯黑开关=%@ / 玻璃开关=%@\n",
         gThemeHookInstalled ? @"YES" : @"NO",
         ZPBlackEnabled() ? @"ON" : @"OFF", ZHGlassEnabled() ? @"ON" : @"OFF"];
    UIView *bar = [gLiveBars allObjects].firstObject;
    if (!bar) { [s appendString:@"底栏: 尚无实例\n"]; ZPAppendSignalDiag(s); ZPAppendBannerDiag(s); return s; }
    [s appendFormat:@"底栏 %@ bounds=%@ frame=%@ bg=%@\n",
         NSStringFromClass(object_getClass(bar)), NSStringFromCGRect(bar.bounds),
         NSStringFromCGRect(bar.frame), ZPColorDesc(bar.backgroundColor)];
    [s appendFormat:@"纯黑命中集: 已解析 %ld 个令牌（静态枚举全集 9）\n",
         (long)ZPCanvasResolvedCount()];
    [s appendFormat:@"原栏 在树=%@ hidden=%d（玻璃开时由本插件摘除并保留为数据源，关时按原父视图/位次放回）\n",
         bar.superview ? @"是" : @"否", (int)bar.hidden];
    [s appendFormat:@"玻璃类命中 UIGlassEffect=%@ UIGlassContainerEffect=%@ UICornerConfiguration=%@\n",
         NSClassFromString(@"UIGlassEffect") ? @"YES" : @"NO",
         NSClassFromString(@"UIGlassContainerEffect") ? @"YES" : @"NO",
         NSClassFromString(@"UICornerConfiguration") ? @"YES" : @"NO"];
    // 辅助功能三开关运行时实读（UIAccessibility 公开 API）：任一为 YES 都会在
    // 系统层改写玻璃/材质的渲染（降低透明度让玻璃变厚重不透明、增强对比把
    // 元素推向黑白、色彩反转翻转合成结果），判读玻璃/换装显形前必须先看这一行。
    [s appendFormat:@"辅助功能实读 降低透明度=%@ 增强对比=%@ 色彩反转=%@\n",
         UIAccessibilityIsReduceTransparencyEnabled() ? @"YES" : @"NO",
         UIAccessibilityDarkerSystemColorsEnabled() ? @"YES" : @"NO",
         UIAccessibilityIsInvertColorsEnabled() ? @"YES" : @"NO"];
    ZPAppendNavDiag(s, bar);
    ZPAppendSwapDiag(s, bar);
    ZPAppendSignalDiag(s);
    ZPAppendBannerDiag(s);

    return s;
}

// 诊断行模型：官方普通行工厂（target/selector 式）。工厂签名已在二进制核实：
// ZHSettingCellInfo +normalCellInfoForTitle:subTitle:target:selector:
// 类型编码 @48@0:8@16@24@32:40（title, subTitle, target, SEL）。
static id ZPMakeDiagInfo(Class infoCls) {
    if (gDiagCellInfo) return gDiagCellInfo;
    SEL fac = @selector(normalCellInfoForTitle:subTitle:target:selector:);
    if (![infoCls respondsToSelector:fac]) return nil;
    id info = ((id (*)(id, SEL, id, id, id, SEL))objc_msgSend)(
        infoCls, fac, @"诊断信息", @"点击复制诊断信息", ZPHandler(), @selector(zhPluginDiagTapped:));
    if (!info) return nil;
    gDiagCellInfo = [info retain];
    return gDiagCellInfo;
}

static BOOL gSettingsDone = NO;
static void ZHSettingsEnsureRows(id vc) {
    if (gSettingsDone) return;
    Class infoCls = NSClassFromString(@"ZHSettingCellInfo");
    if (!infoCls) return;
    id anchor = ZHGetObj(vc, @"contactsCellInfo");
    if (!anchor) return;

    // 定位锚点所在组数组：先走 anchor 自己的 section，再走 adapter，最后 VC 本人
    NSDictionary *hit = nil;
    id section = ZHGetObj(anchor, @"section");
    if (section) hit = ZHFindContainer(section, anchor, 0);
    if (!hit) {
        id adapter = ZHGetObj(vc, @"adapter");
        if (adapter) hit = ZHFindContainer(adapter, anchor, 1);
    }
    if (!hit) hit = ZHFindContainer(vc, anchor, 1);
    if (!hit) { NSLog(@"[zhplugin] settings: container for contactsCellInfo not found"); return; }

    NSArray *arr = hit[@"array"];
    NSUInteger anchorIdx = [hit[@"index"] unsignedIntegerValue];
    // 幂等：按标题逐行核对，缺哪行补哪行
    NSUInteger glassIdx = NSNotFound, blackIdx = NSNotFound, diagIdx = NSNotFound;
    for (NSUInteger i = 0; i < arr.count; i++) {
        id el = arr[i];
        if (![el respondsToSelector:@selector(title)]) continue;
        NSString *t = [el title];
        if ([t isEqualToString:@"玻璃底栏"]) glassIdx = i;
        else if ([t isEqualToString:@"纯黑背景"]) blackIdx = i;
        else if ([t isEqualToString:@"诊断信息"]) diagIdx = i;
    }
    if (glassIdx != NSNotFound && blackIdx != NSNotFound && diagIdx != NSNotFound) {
        gSettingsDone = YES;
        return;
    }

    id glassInfo = ZPMakeSwitchInfo(infoCls, @"玻璃底栏", @"开启后，使用液态玻璃底部导航（仅首页/我的）",
                                    ZHGlassEnabled(), YES, &gGlassBlock, &gGlassCellInfo);
    id blackInfo = ZPMakeSwitchInfo(infoCls, @"纯黑背景", @"开启后，夜间模式下背景使用纯黑",
                                    ZPBlackEnabled(), NO, &gBlackBlock, &gBlackCellInfo);
    if (!glassInfo || !blackInfo) { NSLog(@"[zhplugin] settings: factory returned nil"); return; }
    id diagInfo = ZPMakeDiagInfo(infoCls);
    if (!diagInfo) NSLog(@"[zhplugin] settings: diag factory unavailable, switches still inserted");
    // 与锚点同 section 登记（照原生行的簿记方式）
    for (id info in @[glassInfo, blackInfo]) {
        if (section && [info respondsToSelector:@selector(addWeakSection:)])
            ((void (*)(id, SEL, id))objc_msgSend)(info, @selector(addWeakSection:), section);
    }
    if (diagInfo && section && [diagInfo respondsToSelector:@selector(addWeakSection:)])
        ((void (*)(id, SEL, id))objc_msgSend)(diagInfo, @selector(addWeakSection:), section);

    // 目标顺序：[.., 玻璃底栏, 纯黑背景, 诊断信息, contactsCellInfo(锚点), ..]
    // 收敛式插入：先把已在数组里的我方行（就是上面三个单例本人）摘下，
    // 再在锚点正上方按序整组插入——无论此前插到哪一步，本轮都收敛到同一形态。
    NSMutableArray *work = [arr mutableCopy];
    NSMutableArray *ours = [NSMutableArray arrayWithObjects:glassInfo, blackInfo, nil];
    if (diagInfo) [ours addObject:diagInfo];
    for (id info in ours) [work removeObjectIdenticalTo:info];
    NSUInteger ai = [work indexOfObjectIdenticalTo:anchor];
    if (ai == NSNotFound) { [work release]; return; }
    for (NSUInteger k = 0; k < ours.count; k++)
        [work insertObject:ours[k] atIndex:ai + k];
    if ([arr isKindOfClass:[NSMutableArray class]]) {
        [(NSMutableArray *)arr removeAllObjects];
        [(NSMutableArray *)arr addObjectsFromArray:work];
    } else {
        ZHSetContainerValue(hit, work);
    }
    [work release];
    // 诊断行没插成时不置 done：下次进设置页（loadData/viewDidAppear）再补一次
    gSettingsDone = (diagInfo != nil);
    NSLog(@"[zhplugin] settings: rows inserted above contacts at index %lu (diag=%@)",
          (unsigned long)anchorIdx, diagInfo ? @"YES" : @"NO");

    dispatch_async(dispatch_get_main_queue(), ^{
        UITableView *tv = ZHFindTable([vc view]);
        [tv reloadData];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            UITableView *tv2 = ZHFindTable([vc view]);
            [tv2 reloadData];
            ZPAttachSwitch(gGlassCellInfo, @selector(zhPluginGlassSwitchChanged:), ZHGlassEnabled());
            ZPAttachSwitch(gBlackCellInfo, @selector(zhPluginBlackSwitchChanged:), ZPBlackEnabled());
        });
    });
}

#pragma mark - Hook（底栏）

static IMP gOrigSetupUI, gOrigLayoutItems, gOrigSetItems, gOrigSelect, gOrigUnselect;
static IMP gOrigNotifyTheme, gOrigUpdateTheme;

static void ZH_Bar_setupUI(UIView *self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigSetupUI)(self, _cmd);
    ZHRequestApply(self);
}
static void ZH_Bar_layoutItems(UIView *self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigLayoutItems)(self, _cmd);
    ZHRequestApply(self);
}
static void ZH_Bar_setItems(UIView *self, SEL _cmd, id items) {
    ((void (*)(id, SEL, id))gOrigSetItems)(self, _cmd, items);
    ZHRequestApply(self);
}
static void ZH_Bar_selectItem(UIView *self, SEL _cmd, id item) {
    ((void (*)(id, SEL, id))gOrigSelect)(self, _cmd, item);
    ZHRequestApply(self);
}
static void ZH_Bar_unselectItem(UIView *self, SEL _cmd, id item) {
    ((void (*)(id, SEL, id))gOrigUnselect)(self, _cmd, item);
    ZHRequestApply(self);
}
static void ZH_Bar_notifyThemeSwitch(UIView *self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigNotifyTheme)(self, _cmd);
    ZHRequestApply(self);
}
static void ZH_Bar_updateTheme(UIView *self, SEL _cmd, BOOL dark, id appearance) {
    ((void (*)(id, SEL, BOOL, id))gOrigUpdateTheme)(self, _cmd, dark, appearance);
    ZHRequestApply(self);
}

// ZHTabBarNew 自身方法表里没有 layoutSubviews / traitCollectionDidChange:，
// 用 class_addMethod 给它加子类级覆盖，不污染 UIView 全局。
// super 起点必须钉死在 ZHTabBarNew 的父类链上（安装时解析 IMP），绝不能在调用时用
// class_getSuperclass(object_getClass(self)) 现算：真机日志定案（osee…-144302.ips）——
// 底栏实例的动态类是 ZHTabBarNew 的子类（或 KVO 动态子类）时，现算出的 superclass 恰好
// 等于 ZHTabBarNew，objc_msgSendSuper 的查找起点落回我们 class_addMethod 加的方法本身，
// ZH_Bar_layoutSubviews 在同一调用栈内无条件自调用，栈溢出 EXC_BAD_ACCESS（点 tab 即崩）。
static IMP gOrigLayoutSubviews = NULL;
static Class gBarClass = nil;              // 安装时的 ZHTabBarNew 本尊
static IMP gSuperLayoutSubviews = NULL;    // ZHTabBarNew 父类链真正的 layoutSubviews IMP（安装时解析）
static void ZH_Bar_layoutSubviews(UIView *self, SEL _cmd) {
    BOOL reentered = (objc_getAssociatedObject(self, &kLayoutLockKey) != nil);
    if (!reentered)
        objc_setAssociatedObject(self, &kLayoutLockKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    // super：三个来源都保证是父类链的真 IMP，不存在回到自身 IMP 的路径
    if (gOrigLayoutSubviews) {
        ((void (*)(id, SEL))gOrigLayoutSubviews)(self, _cmd);
    } else if (gSuperLayoutSubviews) {
        ((void (*)(id, SEL))gSuperLayoutSubviews)(self, _cmd);
    } else {
        struct objc_super sup = { self, gBarClass ? class_getSuperclass(gBarClass)
                                                  : class_getSuperclass(object_getClass(self)) };
        ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
    }
    if (reentered) return; // 重入：只走 super，不再登记、不施工
    // 布局内不施工：只登记一次，ZHApplyBar 由 ZHRequestApply（kSchedKey 合并）
    // 经 dispatch_async 在主队列下一拍执行，彻底脱离当前 layout 调用栈
    ZHRequestApply(self);
    objc_setAssociatedObject(self, &kLayoutLockKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void ZH_Bar_traitChanged(UIView *self, SEL _cmd, UITraitCollection *prev) {
    // super 起点同 layoutSubviews：钉死 ZHTabBarNew 的父类，不用实例动态类现算
    struct objc_super sup = { self, gBarClass ? class_getSuperclass(gBarClass)
                                              : class_getSuperclass(object_getClass(self)) };
    ((void (*)(struct objc_super *, SEL, id))objc_msgSendSuper)(&sup, _cmd, prev);
    ZHRequestApply(self);
}

// didMoveToWindow：页面切换/栏重新入窗是 layout 之外最可靠的补触发——旧版在某些页面
// 状态下 apply 从未跑到、盘整场缺席（真机图2）。super 同 layoutSubviews 铁律：
// 安装时解析父类链 IMP 直调（gOrigDidMoveToWindow 存的就是可直调的真 IMP：
// 类自有实现被 swizzle 时存原 IMP，class_addMethod 成功时存父类链 IMP）。
static IMP gOrigDidMoveToWindow = NULL;
static void ZH_Bar_didMoveToWindow(UIView *self, SEL _cmd) {
    if (gOrigDidMoveToWindow) {
        ((void (*)(id, SEL))gOrigDidMoveToWindow)(self, _cmd);
    } else {
        struct objc_super sup = { self, gBarClass ? class_getSuperclass(gBarClass)
                                                  : class_getSuperclass(object_getClass(self)) };
        ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
    }
    if (self.window) {
        // 出生即摘（v3.3 修 A）：原实现跑完、入窗同一轮内同步摘除
        // 原栏并由插件保留（赶在首帧绘制前），它继续当数据源；玻
        // 璃关时由 ZHRestoreOriginalBar 按记录的原父视图/位次放回。
        // 摘除本身会以 window=nil 再入本钩子，上面的守卫天然跳过。
        ZHRegisterBar(self);
        if (ZHGlassEnabled()) {
            ZHNavDetachBar(self);
            ZHRequestApply(self);
            ZHNavKickRetry(self);
        }
    }
}

// setHidden:（v3.9，跟随原栏显隐）：知乎显隐的总漏斗是控制器
// -[ZHInitialTabBarController showTabBar:animated:] 内的
// [tabBar setHidden:!show]（反汇编实证见文件头 v3.9 段；约束切
// 换只管内容区，栏本体显隐就是这一个 flag）。原栏被摘除不在
// 层级内，控制器对它的这次方法调用照常到达。本覆盖只做三件
// 事：原样放行 super → 记跟随状态 → 玻璃开时同轮把自建 host
// 的 hidden 对齐并排一轮 apply 对账。host 隐藏后不显形也不吃
// 触摸，二级页不再与答案页自带底栏重叠；返回一级页知乎发
// setHidden:NO，host 同轮恢复。super 起点同 layoutSubviews
// 铁律：安装时解析父类链 IMP 直调（gSuperSetHidden），类自有
// 实现被 swizzle 时用原 IMP（gOrigSetHidden）——ZHTabBarNew 静
// 态无自有 setHidden:，预期走 class_addMethod + 父类链 IMP。
// 本插件自己对原栏的 hidden 写入只有 ZHRestoreOriginalBar 的
// hidden=NO（玻璃关路径调用，此时 ZHGlassEnabled() 已为 NO，
// 本钩子的对齐分支天然不触发，只留一条跟随记录，无副作用）。

static IMP ZHSwap(Class cls, SEL sel, IMP newImp); // 前置声明（定义在安装节），v4.8 信号钩安装先用
// ── v4.8 信号链日志（诊断专用：只记不改）──────────────────
// 环形缓冲（最近 400 条，进程内、随诊断导出），每条带进程启
// 动后秒数。记录点：原栏 setHidden: 每次调用（新值+调用方返
// 回地址符号化）、两个容器的 showTabBar: 家族与 needHideTabBar:
// （参数+返回值+调用前后实值）、Explore 的 shouldHandle 门。
// 钩子全部纯透传：原 IMP 直调、返回值原样返回，日志写入只发
// 生在调用前后，不改任何参数与时序语义。符号化用 dladdr（近
// 符号名+偏移），取不到符号时记原始地址+按主程序基址重基的
// VM 地址（基址口径 0x100000000，与反汇编地址可直接对照）。
static NSMutableArray *gSignalLog = nil;
static NSObject *gSignalLock = nil;
// ── v4.10 信号日志落盘（跨进程留存）────────────────────
// 动机（见文件头 v4.10 段）：进程内环形缓冲随进程清零，困
// 在无栏页杀 App 后证据丢失。本节只做一件事：ZPSignalLog
// 的每一行在进环形缓冲的同时，经一条串行队列逐行追加到知
// 乎容器内固定文件 zhplugin-signals.log；进程启动时先整
// 理文件（超上限保留尾部约 60%）并写一行会话分隔标记，诊
// 断导出据标记切出「上一进程」段。写盘全程 @try、失败静
// 默，绝不冒泡到业务线程；日志内容与本进程段口径不变。
static dispatch_queue_t gSignalFileQueue = nil;
static NSString *gSignalFilePath = nil;    // 落盘文件绝对路径（init 时定，全程持有）
static NSString *gSignalSessionMark = nil; // 本进程会话标记行全文（导出切分用，全程持有）
static const unsigned long long kZPSignalFileCap = 512ULL * 1024ULL; // 落盘上限 512 KB
static NSString *ZPSignalFilePathMake(void) {
    NSArray *dirs = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES);
    NSString *dir = dirs.firstObject;
    if (!dir.length) {
        dirs = NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES);
        dir = dirs.firstObject;
    }
    if (!dir.length) dir = NSTemporaryDirectory();
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
        withIntermediateDirectories:YES attributes:nil error:nil];
    return [dir stringByAppendingPathComponent:@"zhplugin-signals.log"];
}
// 落盘原语：只许在 gSignalFileQueue 上跑。open-append-
// write-close 逐行；文件不存在先建。任何异常就地吞掉。
static void ZPSignalFileAppendRaw(NSString *text) {
    if (!gSignalFilePath.length || !text.length) return;
    @try {
        NSData *data = [text dataUsingEncoding:NSUTF8StringEncoding];
        if (!data.length) return;
        NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:gSignalFilePath];
        if (!fh) {
            [[NSFileManager defaultManager] createFileAtPath:gSignalFilePath contents:nil attributes:nil];
            fh = [NSFileHandle fileHandleForWritingAtPath:gSignalFilePath];
        }
        if (!fh) return;
        [fh seekToEndOfFile];
        [fh writeData:data];
        [fh closeFile];
    } @catch (id e) { /* 静默：日志落盘失败不影响主逻辑 */ }
}
// 进程启动一次性整理（串行队列首跑，先于任何日志行落盘）：
// 超上限则保留尾部约 60%（切点进到下一行行首对齐，避免半
// 行残片），随后写入本进程会话标记。只在启动做一次。
static void ZPSignalFileBoot(void) {
    @try {
        NSDictionary *attrs = [[NSFileManager defaultManager]
            attributesOfItemAtPath:gSignalFilePath error:nil];
        unsigned long long size = [attrs fileSize];
        if (size > kZPSignalFileCap) {
            NSData *data = [NSData dataWithContentsOfFile:gSignalFilePath];
            if (data && data.length == size && size > 0) {
                NSUInteger cut = (NSUInteger)size - (NSUInteger)(size * 3 / 5);
                const unsigned char *p = (const unsigned char *)data.bytes;
                while (cut < (NSUInteger)size && p[cut] != '\n') cut++;
                if (cut < (NSUInteger)size) cut++; // 吃掉行首换行本身
                if (cut > 0 && cut < (NSUInteger)size) {
                    [[data subdataWithRange:NSMakeRange(cut, (NSUInteger)size - cut)]
                        writeToFile:gSignalFilePath atomically:NO];
                }
            }
        }
    } @catch (id e) { /* 静默 */ }
    if (gSignalSessionMark.length)
        ZPSignalFileAppendRaw([gSignalSessionMark stringByAppendingString:@"\n"]);
}
static void ZPSignalInitOnce(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        gSignalLog = [[NSMutableArray alloc] init];
        gSignalLock = [[NSObject alloc] init];
        // v4.10：落盘基础设施（队列/路径/会话标记只在此定一次；
        // 整理 + 写标记排在串行队列最前，后续日志行依次跟进）
        gSignalFileQueue = dispatch_queue_create("com.zhihu.zhplugin.signallog", DISPATCH_QUEUE_SERIAL);
        gSignalFilePath = [ZPSignalFilePathMake() retain];
        NSDateFormatter *fmt = [[NSDateFormatter alloc] init];
        fmt.dateFormat = @"yyyy-MM-dd HH:mm:ss";
        gSignalSessionMark = [[NSString alloc] initWithFormat:
            @"===== zhplugin v4.26 进程启动 %@ pid=%d =====",
            [fmt stringFromDate:[NSDate date]], (int)getpid()];
        [fmt release];
        dispatch_async(gSignalFileQueue, ^{ ZPSignalFileBoot(); });
    });
}
static void ZPSignalLog(NSString *line) {
    ZPSignalInitOnce();
    NSString *stamped = [NSString stringWithFormat:@"[%8.3fs] %@",
        [NSProcessInfo processInfo].systemUptime, line];
    @synchronized (gSignalLock) {
        [gSignalLog addObject:stamped];
        while (gSignalLog.count > 400) [gSignalLog removeObjectAtIndex:0];
    }
    // v4.10：同一行落盘（串行队列逐行追加，与启动整理/标记
    // 严格同序；写盘在队列线程做，不占调用方线程）
    NSString *diskLine = [stamped stringByAppendingString:@"\n"];
    dispatch_async(gSignalFileQueue, ^{ ZPSignalFileAppendRaw(diskLine); });
}
static NSString *ZPSignalSym(void *addr) {
    if (!addr) return @"?";
    Dl_info info;
    if (dladdr(addr, &info) && info.dli_fbase) {
        unsigned long vm = (unsigned long)((char *)addr - (char *)info.dli_fbase)
                         + 0x100000000UL;
        if (info.dli_sname) {
            return [NSString stringWithFormat:@"%s+0x%lx vm=0x%lx",
                info.dli_sname,
                (unsigned long)((char *)addr - (char *)info.dli_saddr), vm];
        }
        NSString *img = info.dli_fname ? [@(info.dli_fname) lastPathComponent] : @"?";
        return [NSString stringWithFormat:@"%@ vm=0x%lx", img, vm];
    }
    return [NSString stringWithFormat:@"%p", addr];
}
// v4.10：上一进程段导出——读落盘文件（在落盘串行队列上同
// 步读，与逐行追加不交错），以本进程会话标记行为界：标记
// 之前若还有更早的标记行，上一段会话从那行起；没有更早标
// 记则从文件头起（尾部截断可能吃掉旧标记，残段仍是上一会
// 话的尾）。取该段尾部至多 200 行。文件缺失/读不到/本进
// 程标记不在文件内/上一段为空，一律明写「无上一进程记录」。
static void ZPAppendPrevSignalDiag(NSMutableString *s) {
    [s appendString:@"信号链日志（上一进程）:\n"];
    ZPSignalInitOnce();
    __block NSString *content = nil;
    dispatch_sync(gSignalFileQueue, ^{
        content = [[NSString alloc] initWithContentsOfFile:gSignalFilePath
            encoding:NSUTF8StringEncoding error:nil];
    });
    if (!content.length) { [content release]; [s appendString:@"  （无上一进程记录）\n"]; return; }
    NSArray *lines = [content componentsSeparatedByString:@"\n"];
    [content release];
    NSInteger cur = -1; // 本进程标记行下标（自尾向前找第一个全等行）
    for (NSInteger i = (NSInteger)lines.count - 1; i >= 0; i--) {
        if ([lines[i] isEqualToString:gSignalSessionMark]) { cur = i; break; }
    }
    if (cur <= 0) { [s appendString:@"  （无上一进程记录）\n"]; return; }
    NSInteger start = 0; // 上一段会话起点：cur 之前最后一个标记行
    for (NSInteger i = cur - 1; i >= 0; i--) {
        NSString *l = lines[i];
        if ([l hasPrefix:@"===== zhplugin "] && [l hasSuffix:@"====="]) { start = i; break; }
    }
    NSArray *seg = [lines subarrayWithRange:NSMakeRange((NSUInteger)start, (NSUInteger)(cur - start))];
    while (seg.count && ![seg.lastObject length])
        seg = [seg subarrayWithRange:NSMakeRange(0, seg.count - 1)];
    if (!seg.count) { [s appendString:@"  （无上一进程记录）\n"]; return; }
    if (seg.count > 200) seg = [seg subarrayWithRange:NSMakeRange(seg.count - 200, 200)];
    for (NSString *l in seg) [s appendFormat:@"  %@\n", l];
}
static void ZPAppendSignalDiag(NSMutableString *s) {
    ZPSignalInitOnce();
    [s appendString:@"信号链日志（v4.8 诊断版：原栏显隐信号全记录，只记不改）:\n"];
    NSArray *lines = nil;
    @synchronized (gSignalLock) { lines = [[gSignalLog copy] autorelease]; }
    if (!lines.count) { [s appendString:@"  （无记录）\n"]; }
    else { for (NSString *l in lines) [s appendFormat:@"  %@\n", l]; }
    ZPAppendPrevSignalDiag(s); // v4.10：上一进程段紧随本进程段之后
}
// 容器钩子的实值小读：isTabBarShown 与 tabBar.hidden 都是纯
// getter（静态已核为属性存取），日志前后各读一次对照去重。
static BOOL ZPSignalIsShown(id ctl) {
    return ((BOOL (*)(id, SEL))objc_msgSend)(ctl, @selector(isTabBarShown));
}
static int ZPSignalBarHidden(id ctl) {
    UIView *b = ((id (*)(id, SEL))objc_msgSend)(ctl, @selector(tabBar));
    return b ? (int)b.hidden : -1;
}
static IMP gOrigSetHidden = NULL;
static IMP gSuperSetHidden = NULL;
static void ZH_Bar_setHidden(UIView *self, SEL _cmd, BOOL hidden) {
    void *sigCaller = __builtin_return_address(0); // v4.8：进门先存调用方返回地址（符号化在放行后做，不扰动原链）
    if (gOrigSetHidden) {
        ((void (*)(id, SEL, BOOL))gOrigSetHidden)(self, _cmd, hidden);
    } else if (gSuperSetHidden) {
        ((void (*)(id, SEL, BOOL))gSuperSetHidden)(self, _cmd, hidden);
    } else {
        struct objc_super sup = { self, gBarClass ? class_getSuperclass(gBarClass)
                                                  : class_getSuperclass(object_getClass(self)) };
        ((void (*)(struct objc_super *, SEL, BOOL))objc_msgSendSuper)(&sup, _cmd, hidden);
    }
    ZHNavNoteFollow(self, hidden, @"setHidden:");
    // v4.9：记最近一次藏/显写入时刻（NSDate 参考时刻口
    // 径），切页后对账的时间判据；只记时刻、不改任何值。
    objc_setAssociatedObject(self, hidden ? &kNavHideAtKey : &kNavShowAtKey,
                             @([[NSDate date] timeIntervalSinceReferenceDate]),
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (ZHGlassEnabled()) {
        UIView *host = objc_getAssociatedObject(self, &kNavHostKey);
        if (host && host.hidden != hidden) host.hidden = hidden; // 同轮对齐，不等下一拍
        // v4.7：换装原生栏 + 红点浮层同轮对齐（二级页原栏藏、
        // 原生栏必须同藏，绝不能浮在二级页上）；同步回路每轮
        // 再以原栏实值对账。
        UITabBar *nb = objc_getAssociatedObject(self, &kNavProbeKey);
        if (nb && nb.hidden != hidden) nb.hidden = hidden;
        ZPSwapApplyDotVisibility(self);
        ZHRequestApply(self); // 补一轮维护对账（幂等）
    }
    // v4.8：放行与对齐全部做完才记日志（只记不改）。
    ZPSignalLog([NSString stringWithFormat:@"原栏 setHidden:%d 调用方=%@",
        (int)hidden, ZPSignalSym(sigCaller)]);
}

// ── v4.8 容器信号钩（纯透传 + 日志）───────────────────────
// ZHExploreATabBarController（现行容器，静态已证）：showTabBar:
// animated: / showTabBar:animated:mode: / baseShowTabBar:
// animated: 记参数 + 调用前后 isTabBarShown 与原栏 hidden 实
// 值；needHideTabBar: 记目标 VC 类名 + 返回值；shouldHandle 门
// 记 nav 类名 + callback + 返回值。ZHInitialTabBarController
// （另一容器）：showTabBar:animated: 与 needHideTabBar: 同记
// （保险，两容器哪只在场都覆盖）。全部原 IMP 直调、返回值原
// 样，签名逐个按二进制类型编码核过（见 findimps 输出）。
static IMP gOrigExpShow = NULL, gOrigExpShowMode = NULL, gOrigExpBaseShow = NULL;
static IMP gOrigExpNeedHide = NULL, gOrigExpGate = NULL;
static IMP gOrigInitShow = NULL, gOrigInitNeedHide = NULL;
static void ZH_Exp_showTabBar(id self, SEL _cmd, BOOL show, BOOL animated) {
    void *caller = __builtin_return_address(0);
    BOOL before = ZPSignalIsShown(self);
    ((void (*)(id, SEL, BOOL, BOOL))gOrigExpShow)(self, _cmd, show, animated);
    ZPSignalLog([NSString stringWithFormat:
        @"Explore showTabBar:%d animated:%d isShown %d→%d 原栏hidden=%d 调用方=%@",
        (int)show, (int)animated, (int)before, (int)ZPSignalIsShown(self),
        ZPSignalBarHidden(self), ZPSignalSym(caller)]);
}
static void ZH_Exp_showTabBarMode(id self, SEL _cmd, BOOL show, BOOL animated, long mode) {
    void *caller = __builtin_return_address(0);
    BOOL before = ZPSignalIsShown(self);
    ((void (*)(id, SEL, BOOL, BOOL, long))gOrigExpShowMode)(self, _cmd, show, animated, mode);
    ZPSignalLog([NSString stringWithFormat:
        @"Explore showTabBar:%d animated:%d mode:%ld isShown %d→%d 原栏hidden=%d 调用方=%@",
        (int)show, (int)animated, mode, (int)before, (int)ZPSignalIsShown(self),
        ZPSignalBarHidden(self), ZPSignalSym(caller)]);
}
static void ZH_Exp_baseShowTabBar(id self, SEL _cmd, BOOL show, BOOL animated) {
    void *caller = __builtin_return_address(0);
    BOOL before = ZPSignalIsShown(self);
    int barBefore = ZPSignalBarHidden(self);
    ((void (*)(id, SEL, BOOL, BOOL))gOrigExpBaseShow)(self, _cmd, show, animated);
    ZPSignalLog([NSString stringWithFormat:
        @"Explore baseShowTabBar:%d animated:%d isShown %d→%d 原栏hidden %d→%d 调用方=%@",
        (int)show, (int)animated, (int)before, (int)ZPSignalIsShown(self),
        barBefore, ZPSignalBarHidden(self), ZPSignalSym(caller)]);
}
static BOOL ZH_Exp_needHide(id self, SEL _cmd, id vc) {
    void *caller = __builtin_return_address(0);
    BOOL r = ((BOOL (*)(id, SEL, id))gOrigExpNeedHide)(self, _cmd, vc);
    ZPSignalLog([NSString stringWithFormat:
        @"Explore needHideTabBar: vc=%@ → %d 调用方=%@",
        vc ? NSStringFromClass(object_getClass(vc)) : @"nil", (int)r,
        ZPSignalSym(caller)]);
    return r;
}
static BOOL ZH_Exp_gate(id self, SEL _cmd, id nav, SEL callback) {
    void *caller = __builtin_return_address(0);
    BOOL r = ((BOOL (*)(id, SEL, id, SEL))gOrigExpGate)(self, _cmd, nav, callback);
    ZPSignalLog([NSString stringWithFormat:
        @"Explore shouldHandle nav=%@ callback=%@ → %d 调用方=%@",
        nav ? NSStringFromClass(object_getClass(nav)) : @"nil",
        callback ? NSStringFromSelector(callback) : @"?", (int)r,
        ZPSignalSym(caller)]);
    return r;
}
static void ZH_Init_showTabBar(id self, SEL _cmd, BOOL show, BOOL animated) {
    void *caller = __builtin_return_address(0);
    BOOL before = ZPSignalIsShown(self);
    ((void (*)(id, SEL, BOOL, BOOL))gOrigInitShow)(self, _cmd, show, animated);
    ZPSignalLog([NSString stringWithFormat:
        @"Initial showTabBar:%d animated:%d isShown %d→%d 原栏hidden=%d 调用方=%@",
        (int)show, (int)animated, (int)before, (int)ZPSignalIsShown(self),
        ZPSignalBarHidden(self), ZPSignalSym(caller)]);
}
static BOOL ZH_Init_needHide(id self, SEL _cmd, id vc) {
    void *caller = __builtin_return_address(0);
    BOOL r = ((BOOL (*)(id, SEL, id))gOrigInitNeedHide)(self, _cmd, vc);
    ZPSignalLog([NSString stringWithFormat:
        @"Initial needHideTabBar: vc=%@ → %d 调用方=%@",
        vc ? NSStringFromClass(object_getClass(vc)) : @"nil", (int)r,
        ZPSignalSym(caller)]);
    return r;
}
// ── v4.9 模块门面观察钩（纯透传 + 记录）──────────────────
// ZHAppModuleAPI 的 showTabBar:animated:（实例方法，IMP
// 0x104c8d4b8，类型编码 v24@0:8B16B20，findsel 实证）：模
// 块级藏/显都经此门面转发到当前 tab 容器（「我的」新版侧
// 边栏 hide/restore 已定案走这里）。本钩只记最近一次藏调
// 用的时刻与计数（切页后对账的判据③：切页后知乎自己又经
// 门面藏了 = 模块级决定，不插手），原 IMP 直调、时序不变。
static IMP gOrigFacadeShow = NULL;
static void ZH_Facade_showTabBar(id self, SEL _cmd, BOOL show, BOOL animated) {
    void *caller = __builtin_return_address(0);
    if (!show) {
        gZP49FacadeHideAt = [[NSDate date] timeIntervalSinceReferenceDate];
        gZP49FacadeHideCnt++;
    }
    ZPSignalLog([NSString stringWithFormat:
        @"门面 ZHAppModuleAPI showTabBar:%d animated:%d 调用方=%@",
        (int)show, (int)animated, ZPSignalSym(caller)]);
    if (gOrigFacadeShow)
        ((void (*)(id, SEL, BOOL, BOOL))gOrigFacadeShow)(self, _cmd, show, animated);
}
static BOOL gSignalHooksInstalled = NO;
static void ZPInstallSignalHooks(void) {
    if (gSignalHooksInstalled) return;
    Class expCls = NSClassFromString(@"ZHExploreATabBarController");
    Class iniCls = NSClassFromString(@"ZHInitialTabBarController");
    Class facadeCls = NSClassFromString(@"ZHAppModuleAPI");
    if (facadeCls)
        gOrigFacadeShow = ZHSwap(facadeCls, @selector(showTabBar:animated:), (IMP)ZH_Facade_showTabBar);
    if (expCls) {
        gOrigExpShow = ZHSwap(expCls, @selector(showTabBar:animated:), (IMP)ZH_Exp_showTabBar);
        gOrigExpShowMode = ZHSwap(expCls, @selector(showTabBar:animated:mode:), (IMP)ZH_Exp_showTabBarMode);
        gOrigExpBaseShow = ZHSwap(expCls, @selector(baseShowTabBar:animated:), (IMP)ZH_Exp_baseShowTabBar);
        gOrigExpNeedHide = ZHSwap(expCls, @selector(needHideTabBar:), (IMP)ZH_Exp_needHide);
        gOrigExpGate = ZHSwap(expCls, @selector(shouldHandleTabBarCallbackFromNavigationController:callback:), (IMP)ZH_Exp_gate);
    }
    if (iniCls) {
        gOrigInitShow = ZHSwap(iniCls, @selector(showTabBar:animated:), (IMP)ZH_Init_showTabBar);
        gOrigInitNeedHide = ZHSwap(iniCls, @selector(needHideTabBar:), (IMP)ZH_Init_needHide);
    }
    gSignalHooksInstalled = (gOrigExpShow != NULL && gOrigExpBaseShow != NULL);
    NSLog(@"[zhplugin] install segment signal(v4.8): expShow=%p expMode=%p expBase=%p expNeed=%p expGate=%p initShow=%p initNeed=%p facade=%p installed=%d",
          gOrigExpShow, gOrigExpShowMode, gOrigExpBaseShow, gOrigExpNeedHide, gOrigExpGate,
          gOrigInitShow, gOrigInitNeedHide, gOrigFacadeShow, gSignalHooksInstalled);
}

#pragma mark - Hook（设置页）

static IMP gOrigSetLoadData, gOrigSetDidAppear;
static void ZH_Set_loadData(id self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigSetLoadData)(self, _cmd);
    ZHSettingsEnsureRows(self);
}
static void ZH_Set_viewDidAppear(id self, SEL _cmd, BOOL animated) {
    ((void (*)(id, SEL, BOOL))gOrigSetDidAppear)(self, _cmd, animated);
    ZHSettingsEnsureRows(self);
}

#pragma mark - 安装

static IMP ZHSwap(Class cls, SEL sel, IMP newImp) {
    if (!cls) return NULL;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) { NSLog(@"[zhplugin] missing %@ on %@", NSStringFromSelector(sel), NSStringFromClass(cls)); return NULL; }
    return method_setImplementation(m, newImp);
}

static IMP ZHSwapClassMethod(Class cls, SEL sel, IMP newImp) {
    if (!cls) return NULL;
    Method m = class_getClassMethod(cls, sel);
    if (!m) { NSLog(@"[zhplugin] missing class method %@ on %@", NSStringFromSelector(sel), NSStringFromClass(cls)); return NULL; }
    return method_setImplementation(m, newImp);
}

static BOOL gInstalled = NO;
static BOOL gBirthHookInstalled = NO;
static BOOL gSettingsHookInstalled = NO;

#pragma mark - Hook（横幅拦截，v3.10 段4）

// 普查定案见文件头 v3.10 段：应用内推广通知（FloatNotice）一家的
// 请求漏斗 + 模块漏斗 + 展示漏斗。拦截计数（MRC：静态字典
// alloc/init 全程持有）：键 =「类 选择器」，值 = NSNumber 次数；
// 诊断尾部整表打印核对覆盖面。计数只在主线程的展示路径上写（知
// 乎的请求/展示都走主线程），不另加锁——与本文件既有计数风格一致。
static NSMutableDictionary *gBannerBlockCounts = nil;
static BOOL gBannerHookInstalled = NO;
static void ZPCountBannerBlock(id self, SEL _cmd) {
    if (!gBannerBlockCounts) gBannerBlockCounts = [[NSMutableDictionary alloc] init];
    NSString *key = [NSString stringWithFormat:@"%@ %@",
                     NSStringFromClass(object_getClass(self)), NSStringFromSelector(_cmd)];
    NSNumber *n = gBannerBlockCounts[key];
    gBannerBlockCounts[key] = @(n ? n.unsignedLongValue + 1 : 1);
}

// 请求/模块漏斗的空转实现：统一返回 0（真实方法均为请求式/void，
// 期望指针或布尔的调用方拿到 0 即「无通知」的正确语义）；绝不调
// 原实现、绝不触发完成回调——回调不来即无物可展示、无状态待清理。
static NSInteger ZP_Banner_req1(id self, SEL _cmd, id a1) {
    ZPCountBannerBlock(self, _cmd); return 0;
}
static NSInteger ZP_Banner_req4(id self, SEL _cmd, id a1, id a2, BOOL b, id a3) {
    ZPCountBannerBlock(self, _cmd); return 0;
}
static NSInteger ZP_Banner_req5(id self, SEL _cmd, id a1, id a2, BOOL b, id a3, id a4) {
    ZPCountBannerBlock(self, _cmd); return 0;
}
static NSInteger ZP_Banner_apiShow(id self, SEL _cmd, id a1, id a2, id a3, id a4, id a5, id a6, id a7) {
    ZPCountBannerBlock(self, _cmd); return 0;
}
// 展示漏斗的空转实现（三只通知窗口的 show/makeKeyAndVisible/
// makeVisible）：不调原实现，顺手把窗口 hidden 钉 YES——即便某条
// 未知路径已把它建成，show 被拦下时它也保持不可见、不吃触摸。
static void ZP_Banner_winShow(id self, SEL _cmd) {
    ZPCountBannerBlock(self, _cmd);
    ((void (*)(id, SEL, BOOL))objc_msgSend)(self, @selector(setHidden:), YES);
}

// ---- v3.11 新增点（与 v3.10 的 13 点分开计数，便于判读）----
// 背景见文件头 v3.11 段：真身展示链已定案、13 点全落空是安装
// 时序问题（段4 原 +1s 装、链在启动 1 秒内跑完）。本版除把段4
// 整体提前到 +load 外，再给三只通知窗加 setHidden: 影子兜底：
// 窗口显形的最终共同漏斗就是 setHidden:NO——show 被空转拦下
// 之外，任何未知路径（直接 setHidden:NO、经 ZHPromoWindow 的
// visible、UIWindow 的 makeKeyAndVisible 内部 unhide 等）要让
// 窗出屏都必须过这一关，一律改钉 YES。影子用 class_addMethod
// 只落在三只子类上（静态已核三类均无自有 setHidden:），不碰
// UIWindow/UIView/ZHPromoWindow 基类，LevelGuideAlertView 等
// 同父类者不受影响。super 起点：安装时解析 UIView 的
// setHidden: IMP（三类的继承链上最近的自有实现就是它——
// ZHPromoWindow 未覆写 setHidden:，静态已核），钩子内直调。
static NSMutableDictionary *gBannerBlockCounts311 = nil;
static BOOL gBannerInstallAtLoad = NO;
static int gBanner311Ok = 0, gBanner311Total = 0;
static IMP gSuperWinSetHidden = NULL;
static void ZPCountBannerBlock311(id self, SEL _cmd) {
    if (!gBannerBlockCounts311) gBannerBlockCounts311 = [[NSMutableDictionary alloc] init];
    NSString *key = [NSString stringWithFormat:@"%@ %@",
                     NSStringFromClass(object_getClass(self)), NSStringFromSelector(_cmd)];
    NSNumber *n = gBannerBlockCounts311[key];
    gBannerBlockCounts311[key] = @(n ? n.unsignedLongValue + 1 : 1);
}
static void ZP_Banner_winSetHidden(id self, SEL _cmd, BOOL hidden) {
    if (!hidden) ZPCountBannerBlock311(self, _cmd); // 只记「要显形」的拦截
    if (gSuperWinSetHidden) {
        ((void (*)(id, SEL, BOOL))gSuperWinSetHidden)(self, _cmd, YES);
    } else {
        struct objc_super sup = { self, class_getSuperclass(object_getClass(self)) };
        ((void (*)(struct objc_super *, SEL, BOOL))objc_msgSendSuper)(&sup, _cmd, YES);
    }
}
// showUpAnimation 的空转（v3.11 计数）：不调原实现，同轮钉隐藏。
static void ZP_Banner_winShow311(id self, SEL _cmd) {
    ZPCountBannerBlock311(self, _cmd);
    ((void (*)(id, SEL, BOOL))objc_msgSend)(self, @selector(setHidden:), YES);
}

// ---- v3.12 新增点（真身：直答 tab 冷启气泡，与 FloatNotice 分开计数）----
// 背景见文件头 v3.12 段：截图蓝条的真身是 ZHZhidaTab（直答/AI
// tab）的冷启气泡——入口 homeFeedDidFinishLoading: →
// tryShowColdStartBubble 是整条链的唯一入口（状态请求、定时
// 器、ZHEasyTipView 出屏都在其下游）。把该方法换空转即整链
// 断掉：不调原实现即不发状态请求、不挂定时器、不建气泡。
// 该方法是 ZHZhidaTab 自有实现（IMP 0x104d62298，静态已核在
// 类自身方法表内），ZHSwap 只改自有实现、不污染父类。
static NSMutableDictionary *gBannerBlockCounts312 = nil;
static BOOL gBanner312Installed = NO;
static void ZPCountBannerBlock312(id self, SEL _cmd) {
    if (!gBannerBlockCounts312) gBannerBlockCounts312 = [[NSMutableDictionary alloc] init];
    NSString *key = [NSString stringWithFormat:@"%@ %@",
                     NSStringFromClass(object_getClass(self)), NSStringFromSelector(_cmd)];
    NSNumber *n = gBannerBlockCounts312[key];
    gBannerBlockCounts312[key] = @(n ? n.unsignedLongValue + 1 : 1);
}
static void ZP_Banner_zhidaTryShow(id self, SEL _cmd) {
    ZPCountBannerBlock312(self, _cmd);
}

// ---- v4.3 新增点（创作 tab 引导气泡 GuideBubbleView，与上三家分开计数）----
// 背景见文件头 v4.3 段。两条漏斗：
//   A 请求：GuideManager 经 ZHHTTPClient 的 ZHGET 取
//     /content-distribution-core/bubble/common/show（全二进制该
//     接口串唯一 xref 就在 GuideManager 取数函数内）。ZHSwap 该
//     方法并保存原 IMP：命中 path 计数后直接 return nil、不调原
//     实现、不调任何回调（无数据即无气泡、无频控状态待清理）；
//     其余请求原样调原 IMP 透传——这是全局 HTTP 客户端，参数/
//     返回值/block 必须逐一原样转发，path 非 NSString 也透传。
//   B 展示：GuideBubbleView 若已被建出（服务端换接口/已有数据
//     直显），给它加 setHidden:/didMoveToSuperview 两只影子钉死
//     并摘除（影子细则见文件头 v4.3 段与安装函数注释）。
static NSUInteger gGuideReqBlockCount = 0;   // A：请求拦截数
static NSUInteger gGuideShowBlockCount = 0;  // B：展示拦截数（钉隐藏+摘除合并计次事件）
static BOOL gGuideClassFound = NO;
static BOOL gGuideReqHookInstalled = NO;
static int gGuideShadowOk = 0;               // 应 2/2（类缺失/自有实现冲突时可为 0）
static IMP gOrigGuideZHGET = NULL;
static IMP gSuperGuideSetHidden = NULL;
static IMP gSuperGuideDidMove = NULL;

typedef id (*ZPGuideZHGET_t)(id, SEL, id, id, id, id);
static id ZP_Guide_ZHGET(id self, SEL _cmd, id path, id params, id success, id failure) {
    if ([path isKindOfClass:[NSString class]] &&
        [(NSString *)path containsString:@"/content-distribution-core/bubble/common/show"]) {
        gGuideReqBlockCount++;
        return nil;
    }
    if (gOrigGuideZHGET)
        return ((ZPGuideZHGET_t)gOrigGuideZHGET)(self, _cmd, path, params, success, failure);
    return nil; // 原 IMP 缺失（安装失败）时不冒充成功：返回 nil 与拦下同形
}

// B 影子一：setHidden:——要显形（NO）时计数、一律改钉 YES；
// super 起点用安装时解析的 UIView setHidden: IMP 直调（照
// v3.11 ZP_Banner_winSetHidden 写法），解析不到退 objc_msgSendSuper。
static void ZP_Guide_setHidden(id self, SEL _cmd, BOOL hidden) {
    if (!hidden) gGuideShowBlockCount++;
    if (gSuperGuideSetHidden) {
        ((void (*)(id, SEL, BOOL))gSuperGuideSetHidden)(self, _cmd, YES);
    } else {
        struct objc_super sup = { self, class_getSuperclass(object_getClass(self)) };
        ((void (*)(struct objc_super *, SEL, BOOL))objc_msgSendSuper)(&sup, _cmd, YES);
    }
}
// B 影子二：didMoveToSuperview——先调 super（UIView IMP 直调），
// 再在「已入父视图」时计数 + 钉 hidden=YES + 主队列异步摘除。
// 异步摘除是为避开 addSubview 调用栈重入（GuideManager 是
// addSubview 后 bringSubviewToFront 同步展示，在其调用栈内同步
// removeFromSuperview 会改动父视图子视图数组、与调用方后续遍历
// 冲突）；摘除后本视图 superview=nil，再触发本钩子即 no-op，
// 不会循环。钉隐藏走 super IMP 直调、不经自身 setHidden: 影子，
// 避免同一次展示被两只影子重复计数。
static void ZP_Guide_didMoveToSuperview(id self, SEL _cmd) {
    if (gSuperGuideDidMove) {
        ((void (*)(id, SEL))gSuperGuideDidMove)(self, _cmd);
    } else {
        struct objc_super sup = { self, class_getSuperclass(object_getClass(self)) };
        ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
    }
    UIView *v = (UIView *)self; // GuideBubbleView 为 UIView 子类（本体挂 ZHImageView/UIStackView 子视图，静态已核）
    if (v.superview == nil) return;
    gGuideShowBlockCount++;
    if (gSuperGuideSetHidden) {
        ((void (*)(id, SEL, BOOL))gSuperGuideSetHidden)(self, @selector(setHidden:), YES);
    } else {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(self, @selector(setHidden:), YES);
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [v removeFromSuperview];
    });
}

// GuideBubbleView 类定位：候选名直取 → 全类表一次性扫描。
// 扫描判据：NSStringFromClass 后缀 GuideBubbleView 且含
// CreationTab——同名类另有 ZHModuleTopic.GuideBubbleView 与
// ZHModuleComments.CommentEditorGuideBubbleView，靠 CreationTab
// 限定只命中 ZHApp 这一家（其 NSStringFromClass 为
// ZHApp.CreationTab.GuideBubbleView）。26k 类一次性扫描在
// +load 期可接受（仅安装时跑一次）。
static Class ZPFindGuideBubbleClass(void) {
    Class c = NSClassFromString(@"ZHApp.CreationTab.GuideBubbleView");
    if (c) return c;
    c = NSClassFromString(@"_TtCC5ZHApp11CreationTab15GuideBubbleView");
    if (c) return c;
    unsigned int total = (unsigned int)objc_getClassList(NULL, 0);
    if (total == 0) return nil;
    Class *list = (Class *)malloc(sizeof(Class) * total);
    if (!list) return nil;
    unsigned int filled = (unsigned int)objc_getClassList(list, (int)total);
    unsigned int scan = filled < total ? filled : total; // 两次调用间类数若有变化，只扫已填充段
    Class found = nil;
    for (unsigned int i = 0; i < scan; i++) {
        NSString *name = NSStringFromClass(list[i]);
        if (name && [name hasSuffix:@"GuideBubbleView"] && [name containsString:@"CreationTab"]) {
            found = list[i];
            break;
        }
    }
    free(list);
    return found;
}

// v4.3 安装（由 ZPInstallBannerHooks 在 v3.12 点之后调用，随段4
// 在 +load 安装）：A/B 两漏斗逐个独立装，一处缺失/失败只跳过该
// 处、记日志，不拖累其余段。
static void ZPInstallGuideBubbleHooks(void) {
    // A 请求漏斗：ZHHTTPClient 自有 ZHGET（侦察已核类型
    // @48@0:8@16@24@?32@?40、第一参为 path NSString），ZHSwap
    // 只改该类自有实现；保存原 IMP 供透传。
    Class httpCls = NSClassFromString(@"ZHHTTPClient");
    if (httpCls) {
        gOrigGuideZHGET = ZHSwap(httpCls, @selector(ZHGET:parameters:success:failure:),
                                 (IMP)ZP_Guide_ZHGET);
        gGuideReqHookInstalled = (gOrigGuideZHGET != NULL);
        if (!gGuideReqHookInstalled)
            NSLog(@"[zhplugin] install segment banner(v4.3): ZHGET swap failed");
    } else NSLog(@"[zhplugin] install segment banner(v4.3): ZHHTTPClient missing, skip req funnel");
    // B 展示漏斗：先备 super 起点（UIView 两方法的 IMP），再给
    // GuideBubbleView 加两只影子。注意：绝不用 ZHSwap 改
    // setHidden:/didMoveToSuperview——GuideBubbleView 未必有自有
    // 实现，ZHSwap 会落到 UIView 的实现上、污染全 App 所有视图。
    // 若该类已有自有实现致 class_addMethod 失败，只跳过该影子。
    Class gbCls = ZPFindGuideBubbleClass();
    if (!gbCls) {
        NSLog(@"[zhplugin] install segment banner(v4.3): GuideBubbleView class not found, skip show funnel (req funnel still on)");
        return;
    }
    gGuideClassFound = YES;
    Method mHidden = class_getInstanceMethod([UIView class], @selector(setHidden:));
    gSuperGuideSetHidden = mHidden ? method_getImplementation(mHidden) : NULL;
    Method mMove = class_getInstanceMethod([UIView class], @selector(didMoveToSuperview));
    gSuperGuideDidMove = mMove ? method_getImplementation(mMove) : NULL;
    if (class_addMethod(gbCls, @selector(setHidden:), (IMP)ZP_Guide_setHidden, "v20@0:8B16"))
        gGuideShadowOk++;
    else
        NSLog(@"[zhplugin] install segment banner(v4.3): setHidden: shadow failed on GuideBubbleView (own impl exists?), skip");
    if (class_addMethod(gbCls, @selector(didMoveToSuperview), (IMP)ZP_Guide_didMoveToSuperview, "v16@0:8"))
        gGuideShadowOk++;
    else
        NSLog(@"[zhplugin] install segment banner(v4.3): didMoveToSuperview shadow failed on GuideBubbleView (own impl exists?), skip");
    NSLog(@"[zhplugin] install segment banner(v4.3): req=%d class=1 shadows=%d/2",
          gGuideReqHookInstalled, gGuideShadowOk);
}

// ---- v4.4 新增点（回答页搜索胶囊 SCFFloatingSearchWord，与上四家分开计数）----
// 背景见文件头 v4.4 段。两条漏斗：
//   A 入口：SCFFloatingSearchWordController 的
//     -notifyContentRenderCompleted 是宿主解压的唯一 ObjC 入
//     口（自有实现 0x1034b4334，类型 v16@0:8，静态已核在类自
//     身方法表内）——ZHSwap 换计数空转：原实现先清
//     isSuppressedUntilRenderCompleted 再调状态应用函数，空转
//     后两者都不发生，controller 终生停在 suppressed 态。
//     ZHSwap 只改该类自有实现、不污染父类。
//   B 展示：SCFFloatingSearchWordView 若已被建出并入树（宿主
//     改走 Swift 内部路径直调展示分支等），给它加 setHidden:/
//     didMoveToSuperview 两只影子钉死并摘除（细则同 v4.3 B：
//     class_addMethod 只落该类、super 起点用 UIView IMP 直调、
//     异步摘除防重入/防循环）。
static NSUInteger gSearchPillEntryBlockCount = 0; // A：入口拦截数
static NSUInteger gSearchPillShowBlockCount = 0;  // B：展示拦截数
static BOOL gSearchPillClassFound = NO;           // 指 view 类（诊断「类已找到」口径与 v4.3 对齐）
static BOOL gSearchPillEntryHookInstalled = NO;
static int gSearchPillShadowOk = 0;               // 应 2/2
static IMP gSuperPillSetHidden = NULL;
static IMP gSuperPillDidMove = NULL;

static void ZP_Pill_notifyRenderDone(id self, SEL _cmd) {
    gSearchPillEntryBlockCount++;
}

// B 影子一：setHidden:——要显形（NO）时计数、一律改钉 YES
// （super 起点写法同 ZP_Guide_setHidden）。
static void ZP_Pill_setHidden(id self, SEL _cmd, BOOL hidden) {
    if (!hidden) gSearchPillShowBlockCount++;
    if (gSuperPillSetHidden) {
        ((void (*)(id, SEL, BOOL))gSuperPillSetHidden)(self, _cmd, YES);
    } else {
        struct objc_super sup = { self, class_getSuperclass(object_getClass(self)) };
        ((void (*)(struct objc_super *, SEL, BOOL))objc_msgSendSuper)(&sup, _cmd, YES);
    }
}
// B 影子二：didMoveToSuperview——先调 super，再在「已入父视
// 图」时计数 + 钉 hidden=YES + 主队列异步摘除（理由同
// ZP_Guide_didMoveToSuperview：避 addSubview 调用栈重入；
// 摘除后再触发时 superview=nil 即 no-op；钉隐藏走 super IMP
// 直调、不经自身 setHidden: 影子，避免同一次展示重复计数）。
static void ZP_Pill_didMoveToSuperview(id self, SEL _cmd) {
    if (gSuperPillDidMove) {
        ((void (*)(id, SEL))gSuperPillDidMove)(self, _cmd);
    } else {
        struct objc_super sup = { self, class_getSuperclass(object_getClass(self)) };
        ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
    }
    UIView *v = (UIView *)self; // SCFFloatingSearchWordView 为 UIView 子类（本体挂 iconImageView/titleLabel，静态已核）
    if (v.superview == nil) return;
    gSearchPillShowBlockCount++;
    if (gSuperPillSetHidden) {
        ((void (*)(id, SEL, BOOL))gSuperPillSetHidden)(self, @selector(setHidden:), YES);
    } else {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(self, @selector(setHidden:), YES);
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [v removeFromSuperview];
    });
}

// SCFFloatingSearchWordView 类定位：候选名直取 → 全类表一次
// 性扫描。后缀 SCFFloatingSearchWordView 在全二进制类名中唯
// 一（侦察时类表扫描只此一家命中），无需再加模块限定。
static Class ZPFindSearchPillClass(void) {
    Class c = NSClassFromString(@"ShortContainerFeature.SCFFloatingSearchWordView");
    if (c) return c;
    c = NSClassFromString(@"_TtC21ShortContainerFeature25SCFFloatingSearchWordView");
    if (c) return c;
    unsigned int total = (unsigned int)objc_getClassList(NULL, 0);
    if (total == 0) return nil;
    Class *list = (Class *)malloc(sizeof(Class) * total);
    if (!list) return nil;
    unsigned int filled = (unsigned int)objc_getClassList(list, (int)total);
    unsigned int scan = filled < total ? filled : total; // 两次调用间类数若有变化，只扫已填充段
    Class found = nil;
    for (unsigned int i = 0; i < scan; i++) {
        NSString *name = NSStringFromClass(list[i]);
        if (name && [name hasSuffix:@"SCFFloatingSearchWordView"]) {
            found = list[i];
            break;
        }
    }
    free(list);
    return found;
}

// v4.4 安装（由 ZPInstallBannerHooks 在 v4.3 点之后调用，随段4
// 在 +load 安装）：A/B 两漏斗逐个独立装，一处缺失/失败只跳过
// 该处、记日志，不拖累其余段。
static void ZPInstallSearchPillHooks(void) {
    // A 入口漏斗：controller 类以 mangled 名注册（Swift 内部
    // 类、无 ObjC 限定名），NSClassFromString 直取 mangled 名。
    Class ctlCls = NSClassFromString(@"_TtC21ShortContainerFeature31SCFFloatingSearchWordController");
    if (!ctlCls) ctlCls = NSClassFromString(@"ShortContainerFeature.SCFFloatingSearchWordController");
    if (ctlCls) {
        gSearchPillEntryHookInstalled = (ZHSwap(ctlCls, @selector(notifyContentRenderCompleted),
                                                (IMP)ZP_Pill_notifyRenderDone) != NULL);
        if (!gSearchPillEntryHookInstalled)
            NSLog(@"[zhplugin] install segment banner(v4.4): notifyContentRenderCompleted swap failed");
    } else NSLog(@"[zhplugin] install segment banner(v4.4): SCFFloatingSearchWordController missing, skip entry funnel");
    // B 展示漏斗：先备 super 起点（UIView 两方法的 IMP），再给
    // view 类加两只影子。绝不用 ZHSwap 改 setHidden:/
    // didMoveToSuperview——该类无自有实现（静态已核），ZHSwap
    // 会落到 UIView 实现上污染全家；若类已有自有实现致
    // class_addMethod 失败，只跳过该影子。
    Class pillCls = ZPFindSearchPillClass();
    if (!pillCls) {
        NSLog(@"[zhplugin] install segment banner(v4.4): SCFFloatingSearchWordView class not found, skip show funnel (entry funnel still on)");
        return;
    }
    gSearchPillClassFound = YES;
    Method mHidden = class_getInstanceMethod([UIView class], @selector(setHidden:));
    gSuperPillSetHidden = mHidden ? method_getImplementation(mHidden) : NULL;
    Method mMove = class_getInstanceMethod([UIView class], @selector(didMoveToSuperview));
    gSuperPillDidMove = mMove ? method_getImplementation(mMove) : NULL;
    if (class_addMethod(pillCls, @selector(setHidden:), (IMP)ZP_Pill_setHidden, "v20@0:8B16"))
        gSearchPillShadowOk++;
    else
        NSLog(@"[zhplugin] install segment banner(v4.4): setHidden: shadow failed on SCFFloatingSearchWordView (own impl exists?), skip");
    if (class_addMethod(pillCls, @selector(didMoveToSuperview), (IMP)ZP_Pill_didMoveToSuperview, "v16@0:8"))
        gSearchPillShadowOk++;
    else
        NSLog(@"[zhplugin] install segment banner(v4.4): didMoveToSuperview shadow failed on SCFFloatingSearchWordView (own impl exists?), skip");
    NSLog(@"[zhplugin] install segment banner(v4.4): entry=%d class=1 shadows=%d/2",
          gSearchPillEntryHookInstalled, gSearchPillShadowOk);
}

// ---- v4.21 新增点（搜索落地页删段，与上五家分开计数）----
// 背景见文件头 v4.21 段。两条漏斗：
//   A 数据源：AlphaSearchViewControllerV1 的
//     -objectsForListAdapter: 是 IGListKit 数据源的唯一
//     出口（该类自有实现，IMP 0x1091da338、类型
//     @24@0:8@16，静态已核在类自身方法表内）——ZHSwap
//     挂过滤：调 orig 后按类滤掉三段再返回，段从组装
//     层消失、无空白占位。IGListAdapter 每次 reload/更
//     新都经此出口取全量段数组、再按 IGListDiffable 做
//     diff，过滤确定性恒定（同三类恒滤），其内部缓存/
//     差分无不一致面。
//   B 浮层：ZHVoiceSearchEntryView（ObjC 类，自有方法
//     表无 didMoveToSuperview，静态已核）——类影子
//     didMoveToSuperview 钉 hidden + 异步摘除（细则同
//     v4.4 B：class_addMethod 只落该类、super 起点用
//     UIView IMP 直调、异步摘除防重入/防循环）。
static NSUInteger gSearchSegFilterCount = 0;   // A：滤除段数（逐段计）
static NSUInteger gVoiceEntryBlockCount = 0;   // B：展示拦截数
// v4.23 追加（只记不改，见文件头 v4.23 段③）：数据源钩
// 子调用计数与最近一次返回数组的元素类名清单（RETAIN）。
static NSUInteger gSearchSegHookCallCount = 0;
static NSString *gSearchSegLastElems = nil;    // RETAIN
// v4.23 追加（语音入口加固，见文件头 v4.23 段②）：复活
// 否决计数、命中实例指针去重集、setHidden: 影子状态与
// （运行时竟有自有实现时的）交换 orig。
static NSUInteger gVoiceEntryReviveVetoCount = 0;
static NSMutableSet *gVoiceEntryHitInstances = nil; // NSValue(指针) 集，ALLOC 持有
static int gVoiceEntrySetHiddenShadowOk = 0;        // 应 1/1
static IMP gOrigVoiceSetHidden = NULL;
static BOOL gSearchSegHookInstalled = NO;
static BOOL gVoiceEntryClassFound = NO;
static int gVoiceEntryShadowOk = 0;            // 应 1/1
static BOOL gSearchCleanupInstalled = NO;      // 本段自有一次守卫（防 ZHSwap 自换）
static IMP gOrigObjectsForListAdapter = NULL;
static IMP gSuperVoiceSetHidden = NULL;
static IMP gSuperVoiceDidMove = NULL;
// v4.25：滤段名单改按类名全名匹配（见 ZPSearchSegDropNames），
// 旧 Content 三个 Class 静态量（错层死条目）已删；被滤类名
// 信号日志去重集（ALLOC 持有，进程级）。
static NSMutableSet *gSearchSegDroppedLogged = nil;

// 类定位（本段共用）：限定名/mangled 名直取 → 全类表一
// 次性扫描。扫描按「点分末组件精确比对」，防
// AISearchSwitch 被 AISearchSwitchView 的后缀包含关系
// 误配；同名多模块时优先 ZHModuleSearch 限定名。
static Class ZPFindModuleClass(NSArray *names, NSString *shortName) {
    for (NSString *n in names) {
        Class c = NSClassFromString(n);
        if (c) return c;
    }
    if (!shortName) return nil;
    unsigned int total = (unsigned int)objc_getClassList(NULL, 0);
    if (total == 0) return nil;
    Class *list = (Class *)malloc(sizeof(Class) * total);
    if (!list) return nil;
    unsigned int filled = (unsigned int)objc_getClassList(list, (int)total);
    unsigned int scan = filled < total ? filled : total; // 两次调用间类数若有变化，只扫已填充段
    Class found = nil, fallback = nil;
    for (unsigned int i = 0; i < scan; i++) {
        NSString *name = NSStringFromClass(list[i]);
        if (!name) continue;
        NSString *last = [name componentsSeparatedByString:@"."].lastObject;
        if (![last isEqualToString:shortName]) continue;
        if ([name hasPrefix:@"ZHModuleSearch."]) { found = list[i]; break; }
        if (!fallback) fallback = list[i];
    }
    free(list);
    return found ? found : fallback;
}

// v4.25 滤段名单（类名全名精确匹配，NSStringFromClass
// 口径与真机日志一致）：真机已证钩子返回的是 Model 层
// 对象，旧 Content 类名（SectionDataContent 层）是错层
// 死条目、已删。名单依据：工厂
// listAdapter:sectionControllerForObject:（0x1091da3f0）
// branch 3 = Explore 三态 → ExploreSectionControllerV2
// （猜你想搜），branch 4 = TrendingModel/
// TrendingLoadingModel → TrendingSectionController
// （大家都在搜），TrendingErrorModel 无 cast 落兜底、
// 同属热搜槽错误态照滤。HistoryModelV2、PresetModelV1
// 及其余一切对象不在名单内、原样保留。名单静态一次建
// 成（进程级常量，ALLOC 持有不释放，口径同本文件其他
// 静态集）。
static NSSet *ZPSearchSegDropNames(void) {
    static NSSet *names = nil;
    if (!names) {
        names = [[NSSet alloc] initWithObjects:
                 @"ZHModuleSearch.ExploreModelV2",
                 @"ZHModuleSearch.ExploreLoadingModelV2",
                 @"ZHModuleSearch.ExploreErrorModelV2",
                 @"ZHModuleSearch.TrendingModel",
                 @"ZHModuleSearch.TrendingLoadingModel",
                 @"ZHModuleSearch.TrendingErrorModel",
                 nil];
    }
    return names;
}

// A 漏斗：orig 全量段数组 → 按 v4.25 类名名单滤段 →
// 返回。名单外对象（含 HistoryModelV2 历史搜索、
// PresetModelV1 及其余一切）原样透传、保序；无命中时
// 原数组直返、不做拷贝。返回值口径与
// IGListAdapterDataSource 契约一致（非持有型返回，
// kept 走 autorelease 容器）。
static NSArray *ZP_Search_objectsForListAdapter(id self, SEL _cmd, id adapter) {
    NSArray *orig = gOrigObjectsForListAdapter
        ? ((NSArray *(*)(id, SEL, id))gOrigObjectsForListAdapter)(self, _cmd, adapter)
        : nil;
    // 先算出返回值 result，再做 v4.23 的记录，最后原样
    // 返回 result——记录代码对过滤行为与返回值零影响
    // （见文件头 v4.23 段③）。v4.25 过滤判定改按类名全
    // 名等值匹配（不用 isKindOfClass 对 Content 类——
    // 已证错层）；滤除计数与被滤类名信号日志（按类名
    // 去重）均为旁路。
    NSArray *result = orig;
    if ([orig isKindOfClass:[NSArray class]] && orig.count > 0) {
        NSSet *dropNames = ZPSearchSegDropNames();
        NSMutableArray *kept = [NSMutableArray arrayWithCapacity:orig.count];
        NSUInteger dropped = 0;
        for (id obj in orig) {
            NSString *cn = NSStringFromClass([obj class]);
            if (cn && [dropNames containsObject:cn]) {
                dropped++;
                if (!gSearchSegDroppedLogged)
                    gSearchSegDroppedLogged = [[NSMutableSet alloc] init];
                if (![gSearchSegDroppedLogged containsObject:cn]) {
                    [gSearchSegDroppedLogged addObject:cn];
                    ZPSignalLog([NSString stringWithFormat:@"滤除段: 已滤 %@（本类首次）", cn]);
                }
                continue;
            }
            [kept addObject:obj];
        }
        if (dropped > 0) {
            gSearchSegFilterCount += dropped;
            result = kept;
        }
    }
    // ---- v4.23 决定性诊断（只记不改）：每次调用计数
    // +1；本次返回数组的全部元素类名存最近清单，并仅在
    // 前 20 次调用时写一条信号日志（行首带 self 类名，
    // 空数组记「空」），防刷屏。----
    gSearchSegHookCallCount++;
    NSMutableArray *elemNames = [NSMutableArray array];
    if ([result isKindOfClass:[NSArray class]]) {
        for (id obj in result)
            [elemNames addObject:NSStringFromClass([obj class]) ?: @"(nil)"];
    }
    NSString *elemList = elemNames.count
        ? [elemNames componentsJoinedByString:@","]
        : @"空";
    [gSearchSegLastElems release];
    gSearchSegLastElems = [elemList retain];
    if (gSearchSegHookCallCount <= 20)
        ZPSignalLog([NSString stringWithFormat:@"数据源钩子: self=%@ 元素=%@",
                     NSStringFromClass([self class]) ?: @"(nil)", elemList]);
    return result;
}

// v4.23 补强：superview 向上 3 级类名链（近→远，缺位记
// 「(无)」），供命中/复活否决两条信号日志区分 6 条创建
// 路的实例归属。
static NSString *ZPViewSuperChain(UIView *v) {
    NSMutableArray *parts = [NSMutableArray arrayWithCapacity:3];
    UIView *cur = v.superview;
    for (int i = 0; i < 3; i++) {
        [parts addObject:cur ? (NSStringFromClass([cur class]) ?: @"(无)") : @"(无)"];
        cur = cur.superview;
    }
    return [parts componentsJoinedByString:@"/"];
}

// B 影子：didMoveToSuperview——先调 super，再在「已入父
// 视图」时计数 + 钉 hidden=YES + 主队列异步摘除（理由
// 同 ZP_Pill_didMoveToSuperview：避 addSubview 调用栈
// 重入；摘除后再触发时 superview=nil 即 no-op；钉隐藏
// 走 super IMP 直调、不经任何影子）。
// v4.23 补强：命中即记实例指针去重集 + 一条信号日志
// （指针 + superview 向上 3 级类名链）。
static void ZP_Voice_didMoveToSuperview(id self, SEL _cmd) {
    if (gSuperVoiceDidMove) {
        ((void (*)(id, SEL))gSuperVoiceDidMove)(self, _cmd);
    } else {
        struct objc_super sup = { self, class_getSuperclass(object_getClass(self)) };
        ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
    }
    UIView *v = (UIView *)self; // ZHVoiceSearchEntryView 为 UIView 子类（ObjC 类，静态已核）
    if (v.superview == nil) return;
    gVoiceEntryBlockCount++;
    if (!gVoiceEntryHitInstances) gVoiceEntryHitInstances = [[NSMutableSet alloc] init];
    [gVoiceEntryHitInstances addObject:[NSValue valueWithPointer:(const void *)v]];
    ZPSignalLog([NSString stringWithFormat:@"语音入口命中: 实例 %p 链 %@",
                 v, ZPViewSuperChain(v)]);
    if (gSuperVoiceSetHidden) {
        ((void (*)(id, SEL, BOOL))gSuperVoiceSetHidden)(self, @selector(setHidden:), YES);
    } else {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(self, @selector(setHidden:), YES);
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [v removeFromSuperview];
    });
}

// B2 影子（v4.23 新增）：setHidden: 否决——宿主
// ZHOmniSearchViewController 对入口有主动显隐管理
// （setupVoiceSearchIfNeeded 本体 0x1092fd5b4 内含
// setHidden: 调用），钉 hidden 后可能被 setHidden:NO
// 重新亮出（与异步摘除竞态）。本影子无论入参真假一律
// 按 hidden=YES 落地：交换路径（类竟有自有实现）调
// orig 传 YES、新增路径调 UIView 的 super IMP 传
// YES，绝不把 NO 透传下去。入参为 NO（试图复活）时
// 计「复活否决」并记一条信号日志（实例指针 +
// superview 向上 3 级类名链）。本影子只落
// ZHVoiceSearchEntryView 类，不影响任何其他类；钉隐
// 藏的既有路径走 super IMP 直调、不经本影子，无自递
// 归。
static void ZP_Voice_setHidden(id self, SEL _cmd, BOOL hidden) {
    UIView *v = (UIView *)self;
    if (!hidden) {
        gVoiceEntryReviveVetoCount++;
        ZPSignalLog([NSString stringWithFormat:@"语音入口复活否决: 实例 %p 链 %@",
                     v, ZPViewSuperChain(v)]);
    }
    if (gOrigVoiceSetHidden) {
        ((void (*)(id, SEL, BOOL))gOrigVoiceSetHidden)(self, _cmd, YES);
    } else if (gSuperVoiceSetHidden) {
        ((void (*)(id, SEL, BOOL))gSuperVoiceSetHidden)(self, @selector(setHidden:), YES);
    } else {
        struct objc_super sup = { self, class_getSuperclass(object_getClass(self)) };
        ((void (*)(struct objc_super *, SEL, BOOL))objc_msgSendSuper)(&sup, @selector(setHidden:), YES);
    }
}

// v4.21 安装（由 ZPInstallBannerHooks 在 v4.4 点之后调
// 用，随段4 在 +load 安装）：A/B 两漏斗逐个独立装，一
// 处缺失/失败只跳过该处、记日志，不拖累其余段；本段自
// 带一次守卫，防 ZPInstallBannerHooks 异常重入时
// ZHSwap 把本段钩子自换成 orig（IMP 去重）。
static void ZPInstallSearchCleanupHooks(void) {
    if (gSearchCleanupInstalled) return;
    gSearchCleanupInstalled = YES;
    // A 数据源漏斗：VC 为 Swift 类（ZHModuleSearch），
    // 限定名/mangled 名直取、取不到再全类表扫描。
    Class vcCls = ZPFindModuleClass(@[@"ZHModuleSearch.AlphaSearchViewControllerV1",
                                      @"_TtC14ZHModuleSearch27AlphaSearchViewControllerV1"],
                                    @"AlphaSearchViewControllerV1");
    if (vcCls) {
        gOrigObjectsForListAdapter = ZHSwap(vcCls, @selector(objectsForListAdapter:),
                                            (IMP)ZP_Search_objectsForListAdapter);
        gSearchSegHookInstalled = (gOrigObjectsForListAdapter != NULL);
        if (!gSearchSegHookInstalled)
            NSLog(@"[zhplugin] install segment search(v4.21): objectsForListAdapter: swap failed");
    } else NSLog(@"[zhplugin] install segment search(v4.21): AlphaSearchViewControllerV1 missing, skip data funnel");
    // v4.25：滤段名单为静态类名集、无类解析步骤（旧
    // ZPResolveSearchSegClasses 已删）。
    // B 浮层漏斗：先备 super 起点（UIView 两方法的
    // IMP），再给 ZHVoiceSearchEntryView 加
    // didMoveToSuperview 影子。绝不用 ZHSwap 改它——该
    // 类无自有实现（静态已核），ZHSwap 会落到 UIView
    // 实现上污染全家；若类已有自有实现致
    // class_addMethod 失败，只跳过该影子。
    Class voiceCls = NSClassFromString(@"ZHVoiceSearchEntryView");
    if (!voiceCls) {
        NSLog(@"[zhplugin] install segment search(v4.21): ZHVoiceSearchEntryView not found, skip voice funnel");
        NSLog(@"[zhplugin] install segment search(v4.21): data=%d voiceClass=0 shadow=0/1",
              gSearchSegHookInstalled);
        return;
    }
    gVoiceEntryClassFound = YES;
    Method mHidden = class_getInstanceMethod([UIView class], @selector(setHidden:));
    gSuperVoiceSetHidden = mHidden ? method_getImplementation(mHidden) : NULL;
    Method mMove = class_getInstanceMethod([UIView class], @selector(didMoveToSuperview));
    gSuperVoiceDidMove = mMove ? method_getImplementation(mMove) : NULL;
    if (class_addMethod(voiceCls, @selector(didMoveToSuperview), (IMP)ZP_Voice_didMoveToSuperview, "v16@0:8"))
        gVoiceEntryShadowOk++;
    else
        NSLog(@"[zhplugin] install segment search(v4.21): didMoveToSuperview shadow failed on ZHVoiceSearchEntryView (own impl exists?), skip");
    // v4.23 追加：setHidden: 否决影子。先查该类自有方法
    // 表（本轮二进制复核：自有方法仅 6 项、无
    // setHidden:）——有自有实现则 ZHSwap 交换（影子内
    // 调 orig 传 YES），无则 class_addMethod 新增
    // （super 起点用已备好的 UIView IMP 直调）。绝不
    // 在无自有实现时用 ZHSwap（会落到 UIView 实现上污
    // 染全家）。
    {
        BOOL ownSetHidden = NO;
        unsigned int mcount = 0;
        Method *mlist = class_copyMethodList(voiceCls, &mcount);
        for (unsigned int i = 0; i < mcount; i++) {
            if (method_getName(mlist[i]) == @selector(setHidden:)) { ownSetHidden = YES; break; }
        }
        if (mlist) free(mlist);
        if (ownSetHidden) {
            gOrigVoiceSetHidden = ZHSwap(voiceCls, @selector(setHidden:), (IMP)ZP_Voice_setHidden);
            gVoiceEntrySetHiddenShadowOk = (gOrigVoiceSetHidden != NULL) ? 1 : 0;
            if (!gVoiceEntrySetHiddenShadowOk)
                NSLog(@"[zhplugin] install segment search(v4.23): setHidden: swap failed on ZHVoiceSearchEntryView, skip veto shadow");
        } else if (class_addMethod(voiceCls, @selector(setHidden:), (IMP)ZP_Voice_setHidden, "v20@0:8B16")) {
            gVoiceEntrySetHiddenShadowOk = 1;
        } else {
            NSLog(@"[zhplugin] install segment search(v4.23): setHidden: shadow failed on ZHVoiceSearchEntryView, skip veto shadow");
        }
    }
    NSLog(@"[zhplugin] install segment search(v4.21): data=%d voiceClass=1 shadow=%d/1 setHiddenShadow=%d/1",
          gSearchSegHookInstalled, gVoiceEntryShadowOk, gVoiceEntrySetHiddenShadowOk);
}

// ---- v4.22 新增点 / v4.23 改落点 / v4.25 改挂摘除
// （已证闪退）/ v4.26 改常量手术（「AI 搜索」胶囊原
// 地压瘪，与上各家分开计数）----
// 背景见文件头 v4.22/v4.23/v4.25/v4.26 段。结构事实
// 不变：AISearchView init 的 setup A（0x1091d6020）
// 第一笔 addSubview 挂的是内层容器
// AISearchContainerView（类表 0x10f6386f0），其后六
// 笔 addSubview 的接收者全是该容器，胶囊
// （AISearchSwitchView）与文本视图
// （AISearchTextView）都是容器的直接子视图；纵向约
// 束链（v4.22 已解码）：text.top = 容器.top + 13.5
// （行 195）、text.bottom = 胶囊.top − 13.5（行
// 196，文本唯一底锚）、胶囊.bottom = 容器.bottom −
// 14（行 207，容器唯一下锚）、胶囊.height = 26（行
// 208）。
// v4.25 的摘除式清理（失活涉胶囊约束 → 摘除视图
// → 补补偿约束）真机闪退已定案
// （.ips 已证）：EXC_CRASH/SIGABRT，未捕获
// NSException 抛自 CoreAutoLayout
// -[NSLayoutConstraint
// _setActive:mutuallyExclusiveConstraints:]（经
// +[NSLayoutConstraint
// _addOrRemoveConstraints:activate:]），调用方为知
// 乎主程序自身帧（搜索 VC viewDidLoad/布局链），
// zhplugin 帧不在栈上——胶囊落地摘除 + 失活约束
// 后，知乎随后激活胶囊的 SnapKit 约束时该视图已脱
// 离层级，「no common ancestor」类异常。对宿主视
// 图做摘除/约束增删与宿主自身的约束管理冲突，此
// 路封死。
// v4.26 新机制「原地压瘪」：不摘除、不增删、不激
// 活/失活任何约束，只改宿主自有约束对象的
// constant + 隐藏。触发仍用胶囊本体
// AISearchSwitchView 的 didMoveToSuperview 影子
// （落法同 v4.25：安装时扫自有方法表分路，无自有
// 实现走 class_addMethod 新增、有则 ZHSwap 交换，
// super 起点用 UIView IMP 直调）；触发时在容器
// constraints + 胶囊自身 constraints 两处定位两
// 条目标约束（判据为 item/attribute 结构，见手
// 术函数注释），各自 constant 置 0。几何自证：
// text.bottom = 胶囊.top − 13.5 为文本唯一底锚；
// 高度 0 + 底距 0 后胶囊.top 与容器.bottom 重合，
// text.bottom 自动落到容器.bottom − 13.5，即
// v4.22–v4.25 补偿约束的目标，无需新增约束。
// 隐藏防复活：另给 AISearchSwitchView 加
// setHidden: 否决影子（该类自有方法表无
// setHidden:，class_addMethod 新增、运行时扫描分
// 路，模式同语音入口 ZHVoiceSearchEntryView 的否
// 决影子），与 didMove 影子同批在 +load 安装段装
// 好、清理触发前已在岗：任何 setHidden:NO 一律改
// YES 并计「胶囊复活否决」，setHidden:YES 放行。
static NSUInteger gAISearchCapsuleSquashCount = 0;     // 手术成功次数（逐实例计）
static NSUInteger gAISearchCapsuleMissHeightCount = 0; // 未命中计数：高度约束未定位
static NSUInteger gAISearchCapsuleMissBottomCount = 0; // 未命中计数：底距约束未定位
static NSUInteger gAISearchCapsuleReviveVetoCount = 0; // setHidden:NO 复活否决次数
static BOOL gAISearchContainerClassFound = NO;
static BOOL gAISearchSwitchClassFound = NO;
static int gAISearchCapsuleShadowOk = 0;            // didMoveToSuperview 影子，应 1/1
static int gAISearchSetHiddenShadowOk = 0;          // setHidden: 否决影子，应 1/1
static BOOL gAISearchCapsuleInstalled = NO;         // 本段自有一次守卫（防重入自换）
static IMP gSuperAISwitchDidMove = NULL;
static IMP gOrigAISwitchDidMove = NULL;             // 交换路径才有值（类竟有自有实现时）
static IMP gSuperAISwitchSetHidden = NULL;
static IMP gOrigAISwitchSetHidden = NULL;           // 交换路径才有值（类竟有自有实现时）
static Class gAISearchContainerCls = nil;
static Class gAISearchSwitchViewCls = nil;
static char kZPAISearchSquashedKey; // 每实例已手术关联标记（成功置位、离树清位，见影子注释）

// 两类懒解析（安装时先解一次、手术时未齐再补解）：
// 口径同 v4.21 段类定位——限定名/mangled 名直取、
// 取不到全类表扫描末组件精确比对；类缺失即保持
// nil，对应步骤自动 no-op。压瘪机制不再需要文本
// 视图，v4.25 的文本类解析随摘除段一并删除。
static void ZPResolveAISearchClasses(void) {
    if (!gAISearchContainerCls)
        gAISearchContainerCls = ZPFindModuleClass(@[@"ZHModuleSearch.AISearchContainerView",
                                                    @"_TtC14ZHModuleSearch21AISearchContainerView"],
                                                  @"AISearchContainerView");
    if (!gAISearchSwitchViewCls)
        gAISearchSwitchViewCls = ZPFindModuleClass(@[@"ZHModuleSearch.AISearchSwitchView",
                                                     @"_TtC14ZHModuleSearch18AISearchSwitchView"],
                                                   @"AISearchSwitchView");
    gAISearchContainerClassFound = (gAISearchContainerCls != nil);
    gAISearchSwitchClassFound = (gAISearchSwitchViewCls != nil);
}

// 约束扫描（一处列表）：在 list 内找两条目标约束并
// 经出参带回（先到为准、已定位不覆盖）；涉胶囊但
// 两条都不匹配的约束，把结构读数（一/二属性、一/
// 二项类名、constant）拼进 seen，供未命中日志旁
// 证。定位判据只有 item/attribute 结构：
//   高度：firstItem==胶囊、firstAttribute==Height、
//         secondItem==nil；
//   底距：firstItem==胶囊、firstAttribute==Bottom、
//         secondItem==容器、secondAttribute==
//         Bottom。
static void ZPScanCapsuleConstraints(NSArray *list, UIView *capsule, UIView *container,
                                     NSLayoutConstraint **heightOut, NSLayoutConstraint **bottomOut,
                                     NSMutableString *seen) {
    for (NSLayoutConstraint *c in list) {
        BOOL isHeight = (c.firstItem == (id)capsule &&
                         c.firstAttribute == NSLayoutAttributeHeight &&
                         c.secondItem == nil);
        BOOL isBottom = (c.firstItem == (id)capsule &&
                         c.firstAttribute == NSLayoutAttributeBottom &&
                         c.secondItem == (id)container &&
                         c.secondAttribute == NSLayoutAttributeBottom);
        if (isHeight) { if (!*heightOut) *heightOut = c; continue; }
        if (isBottom) { if (!*bottomOut) *bottomOut = c; continue; }
        if (c.firstItem == (id)capsule || c.secondItem == (id)capsule) {
            [seen appendFormat:@" [一属性=%ld 二属性=%ld 一项=%@ 二项=%@ 常量=%.1f]",
             (long)c.firstAttribute, (long)c.secondAttribute,
             c.firstItem ? NSStringFromClass([c.firstItem class]) : @"nil",
             c.secondItem ? NSStringFromClass([c.secondItem class]) : @"nil",
             c.constant];
        }
    }
}

// 原地压瘪手术（由胶囊自身 didMoveToSuperview 影
// 子在落地时调用，capsule 为 AISearchSwitchView 实
// 例自身、superview 已由影子确认非空）：
//   0) 宿主校验：superview 须为 AISearchContainerView
//      实例，不符则跳过并记一条信号（含实类名）；
//   1) 在容器 constraints 与胶囊自身 constraints
//      两处找两条目标约束（判据见扫描函数注释；高
//      度约束期望 constant=26、底距期望 −14，出自
//      已解码行 208/207，只作旁证记录）；
//   2) 两条都定位到才动手：各自 constant 置 0（与
//      期望值不符照改、日志注明实值）；任一未定位
//      则整体不动、记未命中原因（高度未定位/底距
//      未定位计数分开 + 已定位那条的实读 constant
//      + 涉胶囊其余约束的结构读数）；两条已同为 0
//      则幂等跳过（只补标记与钉隐藏、不重复计
//      数）；
//   3) 置已手术关联标记 → 容器 setNeedsLayout →
//      胶囊 hidden=YES（走 UIView super IMP 直调、
//      不经否决影子）→ 成功计数 +1、信号日志记一
//      行（含实例指针与改前实值）。
// 全程不摘除、不增删、不激活/失活任何约束：约束
// 对象始终有效、视图始终在树，与宿主后续的约束
// 激活无冲突面（v4.25 闪退根源即在于此）。
static void ZPSquashAISearchCapsule(UIView *capsule) {
    ZPResolveAISearchClasses();
    if (!gAISearchContainerCls) {
        ZPSignalLog(@"AI胶囊压瘪: 跳过（容器类未解析）");
        return;
    }
    UIView *container = capsule.superview;
    if (![container isKindOfClass:gAISearchContainerCls]) {
        ZPSignalLog([NSString stringWithFormat:@"AI胶囊压瘪: 跳过（宿主非 AISearchContainerView，实为 %@）",
                     NSStringFromClass([container class]) ?: @"(nil)"]);
        return;
    }
    NSLayoutConstraint *heightC = nil, *bottomC = nil;
    NSMutableString *seen = [NSMutableString string];
    ZPScanCapsuleConstraints(container.constraints, capsule, container, &heightC, &bottomC, seen);
    ZPScanCapsuleConstraints(capsule.constraints, capsule, container, &heightC, &bottomC, seen);
    if (!heightC || !bottomC) {
        if (!heightC) gAISearchCapsuleMissHeightCount++;
        if (!bottomC) gAISearchCapsuleMissBottomCount++;
        ZPSignalLog([NSString stringWithFormat:@"AI胶囊压瘪: 未命中（%@；高度=%@ 底距=%@；涉胶囊其余约束:%@）",
                     (!heightC && !bottomC) ? @"高度+底距未定位" : (!heightC ? @"高度未定位" : @"底距未定位"),
                     heightC ? [NSString stringWithFormat:@"%.1f", heightC.constant] : @"未定位",
                     bottomC ? [NSString stringWithFormat:@"%.1f", bottomC.constant] : @"未定位",
                     seen.length ? (NSString *)seen : @" 无"]);
        return;
    }
    if (heightC.constant == 0 && bottomC.constant == 0) {
        // 幂等：两条已同为 0（同实例离树重加、约束未被
        // 宿主重建的情形）——只补标记与钉隐藏，不重复
        // 计数。
        objc_setAssociatedObject(capsule, &kZPAISearchSquashedKey, @YES,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (gSuperAISwitchSetHidden) {
            ((void (*)(id, SEL, BOOL))gSuperAISwitchSetHidden)(capsule, @selector(setHidden:), YES);
        } else {
            ((void (*)(id, SEL, BOOL))objc_msgSend)(capsule, @selector(setHidden:), YES);
        }
        return;
    }
    CGFloat oldH = heightC.constant, oldB = bottomC.constant;
    heightC.constant = 0;
    bottomC.constant = 0;
    objc_setAssociatedObject(capsule, &kZPAISearchSquashedKey, @YES,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [container setNeedsLayout];
    if (gSuperAISwitchSetHidden) {
        ((void (*)(id, SEL, BOOL))gSuperAISwitchSetHidden)(capsule, @selector(setHidden:), YES);
    } else {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(capsule, @selector(setHidden:), YES);
    }
    gAISearchCapsuleSquashCount++;
    ZPSignalLog([NSString stringWithFormat:@"AI胶囊压瘪: 已瘪（实例 %p，高度 %.1f→0 底距 %.1f→0，累计 %lu 次）%@",
                 capsule, oldH, oldB, (unsigned long)gAISearchCapsuleSquashCount,
                 (oldH != 26.0 || oldB != -14.0) ? @"（实值与期望 26/-14 不符，已照改）" : @""]);
}

// 影子：didMoveToSuperview（落胶囊本体
// AISearchSwitchView）——先调 orig/super（交换路径调
// 被换下的自有 orig、新增路径调 UIView IMP 直调），
// 再分两路：
//   · 离树（superview=nil）：清已手术关联标记后返
//     回——宿主日后重加同一实例时重新触发手术；约
//     束若未被宿主重建（constant 仍同为 0），手术
//     内幂等跳过、不重复计数；
//   · 落地（superview 非空）：标记已置位则跳过（同
//     一落地内的重复触发防重入），否则调压瘪手
//     术；手术跳过（宿主不符/类未解析）或未命中
//     时不置标记，下次落地可重试。
static void ZP_AISwitch_didMoveToSuperview(id self, SEL _cmd) {
    if (gOrigAISwitchDidMove) {
        ((void (*)(id, SEL))gOrigAISwitchDidMove)(self, _cmd);
    } else if (gSuperAISwitchDidMove) {
        ((void (*)(id, SEL))gSuperAISwitchDidMove)(self, _cmd);
    } else {
        struct objc_super sup = { self, class_getSuperclass(object_getClass(self)) };
        ((void (*)(struct objc_super *, SEL))objc_msgSendSuper)(&sup, _cmd);
    }
    UIView *v = (UIView *)self; // AISearchSwitchView 为 UIView 子类（Swift 类，静态已核）
    if (v.superview == nil) {
        objc_setAssociatedObject(v, &kZPAISearchSquashedKey, nil,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    if (objc_getAssociatedObject(v, &kZPAISearchSquashedKey)) return;
    ZPSquashAISearchCapsule(v);
}

// 影子：setHidden: 否决（落胶囊本体
// AISearchSwitchView，与 didMoveToSuperview 影子同
// 批安装、压瘪触发前已在岗）——宿主对胶囊有主动显
// 隐管理（AISearchView 的状态刷新会按开关态
// setHidden:），压瘪后钉 hidden=YES 可能被
// setHidden:NO 重新亮出（亮出也是 0 高、只余防复
// 活口径）。本影子：入参 NO（试图复活）一律改 YES
// 落地并计「胶囊复活否决」+ 记一条信号日志；入参
// YES 放行。落地走交换路径调 orig、新增路径调
// UIView 的 super IMP 直调，绝不把 NO 透传下去；
// 插件自身的钉隐藏走 super IMP 直调、不经本影
// 子，无自递归。模式与语音入口
// ZHVoiceSearchEntryView 的否决影子（v4.23）同
// 型；本影子只落 AISearchSwitchView 类，不影响任
// 何其他类。
static void ZP_AISwitch_setHidden(id self, SEL _cmd, BOOL hidden) {
    if (!hidden) {
        gAISearchCapsuleReviveVetoCount++;
        ZPSignalLog([NSString stringWithFormat:@"AI胶囊复活否决: 实例 %p（累计 %lu 次）",
                     self, (unsigned long)gAISearchCapsuleReviveVetoCount]);
    }
    if (gOrigAISwitchSetHidden) {
        ((void (*)(id, SEL, BOOL))gOrigAISwitchSetHidden)(self, _cmd, YES);
    } else if (gSuperAISwitchSetHidden) {
        ((void (*)(id, SEL, BOOL))gSuperAISwitchSetHidden)(self, @selector(setHidden:), YES);
    } else {
        struct objc_super sup = { self, class_getSuperclass(object_getClass(self)) };
        ((void (*)(struct objc_super *, SEL, BOOL))objc_msgSendSuper)(&sup, @selector(setHidden:), YES);
    }
}

// v4.26 安装（由 ZPInstallBannerHooks 在 v4.21 点之后
// 调用，随段4 在 +load 安装）：两影子同批装——先备
// UIView 两方法的 super IMP，再查 AISearchSwitchView
// 自有方法表一次扫描分路两影子（本轮二进制复核：
// 其自有方法仅 delegate/setDelegate:/initWithCoder:/
// containerTapped/aiSwitchToggled/initWithFrame:/
// .cxx_destruct，didMoveToSuperview 与 setHidden:
// 均无自有实现 → 均走 class_addMethod 新增；运行时
// 竟有自有实现则各自改 ZHSwap 交换、影子内调
// orig）。绝不在无自有实现时用 ZHSwap 改它们（会落
// 到 UIView 实现上污染全家）。本段自带一次守卫，防
// ZPInstallBannerHooks 异常重入时重复装钩。
static void ZPInstallAISearchCapsuleHooks(void) {
    if (gAISearchCapsuleInstalled) return;
    gAISearchCapsuleInstalled = YES;
    ZPResolveAISearchClasses();
    if (!gAISearchSwitchViewCls) {
        NSLog(@"[zhplugin] install segment aisearch(v4.26): AISearchSwitchView missing, skip");
        return;
    }
    Method mMove = class_getInstanceMethod([UIView class], @selector(didMoveToSuperview));
    gSuperAISwitchDidMove = mMove ? method_getImplementation(mMove) : NULL;
    Method mHidden = class_getInstanceMethod([UIView class], @selector(setHidden:));
    gSuperAISwitchSetHidden = mHidden ? method_getImplementation(mHidden) : NULL;
    BOOL ownDidMove = NO, ownSetHidden = NO;
    unsigned int mcount = 0;
    Method *mlist = class_copyMethodList(gAISearchSwitchViewCls, &mcount);
    for (unsigned int i = 0; i < mcount; i++) {
        SEL name = method_getName(mlist[i]);
        if (name == @selector(didMoveToSuperview)) ownDidMove = YES;
        else if (name == @selector(setHidden:)) ownSetHidden = YES;
    }
    if (mlist) free(mlist);
    if (ownDidMove) {
        gOrigAISwitchDidMove = ZHSwap(gAISearchSwitchViewCls, @selector(didMoveToSuperview),
                                      (IMP)ZP_AISwitch_didMoveToSuperview);
        gAISearchCapsuleShadowOk = (gOrigAISwitchDidMove != NULL) ? 1 : 0;
        if (!gAISearchCapsuleShadowOk)
            NSLog(@"[zhplugin] install segment aisearch(v4.26): didMoveToSuperview swap failed on AISearchSwitchView, skip");
    } else if (class_addMethod(gAISearchSwitchViewCls, @selector(didMoveToSuperview),
                               (IMP)ZP_AISwitch_didMoveToSuperview, "v16@0:8")) {
        gAISearchCapsuleShadowOk = 1;
    } else {
        NSLog(@"[zhplugin] install segment aisearch(v4.26): didMoveToSuperview shadow failed on AISearchSwitchView (own impl exists?), skip");
    }
    if (ownSetHidden) {
        gOrigAISwitchSetHidden = ZHSwap(gAISearchSwitchViewCls, @selector(setHidden:),
                                        (IMP)ZP_AISwitch_setHidden);
        gAISearchSetHiddenShadowOk = (gOrigAISwitchSetHidden != NULL) ? 1 : 0;
        if (!gAISearchSetHiddenShadowOk)
            NSLog(@"[zhplugin] install segment aisearch(v4.26): setHidden: swap failed on AISearchSwitchView, skip veto shadow");
    } else if (class_addMethod(gAISearchSwitchViewCls, @selector(setHidden:),
                               (IMP)ZP_AISwitch_setHidden, "v20@0:8B16")) {
        gAISearchSetHiddenShadowOk = 1;
    } else {
        NSLog(@"[zhplugin] install segment aisearch(v4.26): setHidden: shadow failed on AISearchSwitchView, skip veto shadow");
    }
    NSLog(@"[zhplugin] install segment aisearch(v4.26): switchClass=1 ownDidMove=%d ownSetHidden=%d shadow=%d/1 vetoShadow=%d/1 containerClass=%d",
          ownDidMove, ownSetHidden, gAISearchCapsuleShadowOk, gAISearchSetHiddenShadowOk,
          gAISearchContainerClassFound);
}


static void ZPAppendBannerDiag(NSMutableString *s) {
    [s appendFormat:@"横幅拦截（v3.10）: 已装=%@\n", gBannerHookInstalled ? @"YES" : @"NO"];
    if (!gBannerBlockCounts || gBannerBlockCounts.count == 0) {
        [s appendString:@"  本进程尚无拦截记录\n"];
    } else {
        NSUInteger total = 0;
        for (NSString *k in [[gBannerBlockCounts allKeys] sortedArrayUsingSelector:@selector(compare:)]) {
            NSNumber *num = gBannerBlockCounts[k];
            NSUInteger c = num ? num.unsignedLongValue : 0;
            total += c;
            [s appendFormat:@"  %@ = %lu\n", k, (unsigned long)c];
        }
        [s appendFormat:@"  合计 = %lu\n", (unsigned long)total];
    }
    // v3.11 子块：安装时机 + 新增点（三窗 setHidden: 影子 +
    // showUpAnimation）单独计数，与上面 13 点分开判读。
    [s appendFormat:@"横幅拦截（v3.11 新增）: 安装时机=%@ 新增点=%d/%d\n",
     gBannerInstallAtLoad ? @"+load" : @"+1s", gBanner311Ok, gBanner311Total];
    if (!gBannerBlockCounts311 || gBannerBlockCounts311.count == 0) {
        [s appendString:@"  本进程尚无 v3.11 拦截记录\n"];
    } else {
        NSUInteger total311 = 0;
        for (NSString *k in [[gBannerBlockCounts311 allKeys] sortedArrayUsingSelector:@selector(compare:)]) {
            NSNumber *num = gBannerBlockCounts311[k];
            NSUInteger c = num ? num.unsignedLongValue : 0;
            total311 += c;
            [s appendFormat:@"  %@ = %lu\n", k, (unsigned long)c];
        }
        [s appendFormat:@"  合计 = %lu\n", (unsigned long)total311];
    }
    // v4.3 子块：创作引导气泡（GuideBubbleView）——类/请求点/
    // 影子安装状态 + 请求/展示两漏斗分开计数。本块放在 v3.12
    // 子块之前：v3.12 子块在无记录时会直接 return，若把 v4.3
    // 块放它后面会被截断（v3.12 自身的 return 保持不动，仅调
    // 整两块的拼接顺序）。
    [s appendFormat:@"横幅拦截（v4.3 创作引导气泡）: 类已找到=%@ 请求点已装=%@ 影子=%d/2\n",
     gGuideClassFound ? @"YES" : @"NO", gGuideReqHookInstalled ? @"YES" : @"NO", gGuideShadowOk];
    [s appendFormat:@"  请求拦截（bubble/common/show） = %lu\n", (unsigned long)gGuideReqBlockCount];
    [s appendFormat:@"  展示拦截（GuideBubbleView 钉隐藏/摘除） = %lu\n", (unsigned long)gGuideShowBlockCount];
    // v4.4 子块：回答页搜索胶囊（SCFFloatingSearchWord）——
    // 类/入口点/影子安装状态 + 入口/展示两漏斗分开计数。位置
    // 同 v4.3 子块的理由：在 v3.12 子块之前，避其无记录
    // return 截断（v3.12 的 return 本身保持不动）。
    [s appendFormat:@"横幅拦截（v4.4 搜索胶囊浮窗）: 类已找到=%@ 入口点已装=%@ 影子=%d/2\n",
     gSearchPillClassFound ? @"YES" : @"NO", gSearchPillEntryHookInstalled ? @"YES" : @"NO", gSearchPillShadowOk];
    [s appendFormat:@"  入口拦截（notifyContentRenderCompleted） = %lu\n", (unsigned long)gSearchPillEntryBlockCount];
    [s appendFormat:@"  展示拦截（SCFFloatingSearchWordView 钉隐藏/摘除） = %lu\n", (unsigned long)gSearchPillShowBlockCount];
    // v4.21 子块：搜索落地页删段（数据源滤段 + 按住提问
    // 浮层）——钩子/类/影子安装状态 + 两漏斗分开计数。位
    // 置同 v4.4 子块的理由：在 v3.12 子块之前，避其无记
    // 录 return 截断（v3.12 的 return 本身保持不动）。
    [s appendFormat:@"横幅拦截（v4.21 搜索落地页删段）: 数据点已装=%@ 浮层类已找到=%@ 影子=%d/1\n",
     gSearchSegHookInstalled ? @"YES" : @"NO", gVoiceEntryClassFound ? @"YES" : @"NO", gVoiceEntryShadowOk];
    [s appendFormat:@"  滤除段（猜你想搜/大家都在搜·v4.25 Model 名单） = %lu\n", (unsigned long)gSearchSegFilterCount];
    [s appendFormat:@"  展示拦截（ZHVoiceSearchEntryView 钉隐藏/摘除） = %lu\n", (unsigned long)gVoiceEntryBlockCount];
    // v4.23 追加行（同属 v4.21 子块）：语音入口加固两计
    // 数 + 滤段决定性诊断两行（钩子调用次数与最近一次
    // 返回数组的元素类名清单，清单过长截断到 600 字
    // 符）。
    [s appendFormat:@"  语音入口 复活否决=%lu 次\n", (unsigned long)gVoiceEntryReviveVetoCount];
    [s appendFormat:@"  语音入口 命中实例=%lu 个\n",
     (unsigned long)(gVoiceEntryHitInstances ? gVoiceEntryHitInstances.count : 0)];
    [s appendFormat:@"  数据源钩子调用=%lu 次\n", (unsigned long)gSearchSegHookCallCount];
    {
        NSString *lastElems = gSearchSegLastElems ?: @"（尚无调用）";
        if (lastElems.length > 600) lastElems = [lastElems substringToIndex:600];
        [s appendFormat:@"  最近段数组元素: %@\n", lastElems];
    }
    // v4.22 子块 / v4.23 改落点 / v4.25 改挂摘除 /
    // v4.26 改常量手术：「AI 搜索」胶囊原地压瘪——类命
    // 中/双影子安装状态 + 手术/未命中/复活否决三计数
    // （v4.26 新机制：改常量不摘除）。位置同 v4.21 子
    // 块的理由：在 v3.12 子块之前，避其无记录 return
    // 截断（v3.12 的 return 本身保持不动）。
    [s appendFormat:@"横幅拦截（v4.26 AI 搜索胶囊）: 开关类已找到=%@ 容器类=%@ 影子=%d/1 否决影子=%d/1\n",
     gAISearchSwitchClassFound ? @"YES" : @"NO", gAISearchContainerClassFound ? @"YES" : @"NO",
     gAISearchCapsuleShadowOk, gAISearchSetHiddenShadowOk];
    [s appendFormat:@"  AI 搜索胶囊: 已压瘪=%lu 次 未命中（高度未定位=%lu 底距未定位=%lu） 复活否决=%lu 次\n",
     (unsigned long)gAISearchCapsuleSquashCount,
     (unsigned long)gAISearchCapsuleMissHeightCount, (unsigned long)gAISearchCapsuleMissBottomCount,
     (unsigned long)gAISearchCapsuleReviveVetoCount];
    // v3.12 子块：直答冷启气泡入口（ZHZhidaTab
    // tryShowColdStartBubble）单独计数，与 FloatNotice 两表分开。
    [s appendFormat:@"横幅拦截（v3.12 直答冷启气泡）: 已装=%@\n", gBanner312Installed ? @"YES" : @"NO"];
    if (!gBannerBlockCounts312 || gBannerBlockCounts312.count == 0) {
        [s appendString:@"  本进程尚无 v3.12 拦截记录\n"];
        return;
    }
    NSUInteger total312 = 0;
    for (NSString *k in [[gBannerBlockCounts312 allKeys] sortedArrayUsingSelector:@selector(compare:)]) {
        NSNumber *num = gBannerBlockCounts312[k];
        NSUInteger c = num ? num.unsignedLongValue : 0;
        total312 += c;
        [s appendFormat:@"  %@ = %lu\n", k, (unsigned long)c];
    }
    [s appendFormat:@"  合计 = %lu\n", (unsigned long)total312];
}

// 段4：横幅拦截（FloatNotice 一家；与玻璃开关无关、常开）。
// 目标方法均已静态核实在各目标类自身方法表内（ZHSwap 改的是类
// 自有实现，不会污染父类）。逐类独立装：一类缺失/失败只跳过该类。
// 安装时机：v3.11 起由 +load 调用（见 ZHPluginLoader），ZPInstall
// 的 +1s 调用为未装成时的补装（gBannerHookInstalled 守卫）。
static void ZPInstallBannerHooks(void) {
    if (gBannerHookInstalled) return;
    int ok = 0, total = 0;
    Class mgCls = NSClassFromString(@"ZHFloatNoticeManager");
    if (mgCls) {
        total += 4;
        if (ZHSwap(mgCls, @selector(getFloatNoticeIfNeed:), (IMP)ZP_Banner_req1)) ok++;
        if (ZHSwap(mgCls, @selector(getFloatNoticeIfNeedSource:contentToken:needFringe:CallBack:), (IMP)ZP_Banner_req4)) ok++;
        if (ZHSwap(mgCls, @selector(getFloatNoticeIfNeedSource:contentToken:needFringe:CompletionView:CompletionWindow:), (IMP)ZP_Banner_req5)) ok++;
        if (ZHSwap(mgCls, @selector(getFloatNoticeSource:contentToken:needFringe:CompletionView:CompletionWindow:), (IMP)ZP_Banner_req5)) ok++;
    } else NSLog(@"[zhplugin] install segment banner: ZHFloatNoticeManager missing, skip");
    Class apiCls = NSClassFromString(@"ZHInAppNotificationModuleAPI");
    if (apiCls) {
        total += 4;
        if (ZHSwap(apiCls, @selector(getFloatNoticeViewWithCompletion:), (IMP)ZP_Banner_req1)) ok++;
        if (ZHSwap(apiCls, @selector(getFloatNoticeViewWithSource:contentToken:needFringe:Completion:), (IMP)ZP_Banner_req4)) ok++;
        if (ZHSwap(apiCls, @selector(getFloatNoticeViewWithSource:contentToken:needFringe:CompletionView:CompletionWindow:), (IMP)ZP_Banner_req5)) ok++;
        if (ZHSwap(apiCls, @selector(showFloatNoticeViewWithTitle:icon:nightIcon:content:buttonText:delegate:context:), (IMP)ZP_Banner_apiShow)) ok++;
    } else NSLog(@"[zhplugin] install segment banner: ZHInAppNotificationModuleAPI missing, skip");
    Class nvCls = NSClassFromString(@"ZHFloatNoticeView");
    if (nvCls) {
        total += 3;
        if (ZHSwap(nvCls, @selector(show), (IMP)ZP_Banner_winShow)) ok++;
        if (ZHSwap(nvCls, @selector(makeKeyAndVisible), (IMP)ZP_Banner_winShow)) ok++;
        if (ZHSwap(nvCls, @selector(makeVisible), (IMP)ZP_Banner_winShow)) ok++;
    } else NSLog(@"[zhplugin] install segment banner: ZHFloatNoticeView missing, skip");
    for (NSString *cn in @[@"FloatNoticeView", @"FloatNewNoticeView"]) {
        Class c = NSClassFromString(cn);
        if (!c) { NSLog(@"[zhplugin] install segment banner: %@ missing, skip", cn); continue; }
        total += 1;
        if (ZHSwap(c, @selector(show), (IMP)ZP_Banner_winShow)) ok++;
    }
    // ---- v3.11 新增点（单独计数 gBanner311Ok/gBanner311Total）----
    // 三窗 setHidden: 影子：先解析 UIView 的 setHidden: IMP 备直调
    // super（三类继承链上最近的自有实现均为它）；class_addMethod
    // 只落子类。若某类已有自有 setHidden:（静态已核三类均无）导致
    // addMethod 失败，只跳过该类——绝不用 ZHSwap 改它（会落到父类
    // 实现上、污染全家）。ZHFloatNoticeView 另加 showUpAnimation
    // 空转（防外部直调绕开 show）。
    {
        Method mWinHidden = class_getInstanceMethod([UIView class], @selector(setHidden:));
        gSuperWinSetHidden = mWinHidden ? method_getImplementation(mWinHidden) : NULL;
        for (NSString *cn in @[@"ZHFloatNoticeView", @"FloatNoticeView", @"FloatNewNoticeView"]) {
            Class c = NSClassFromString(cn);
            if (!c) { NSLog(@"[zhplugin] install segment banner(v3.11): %@ missing, skip shadow", cn); continue; }
            gBanner311Total += 1;
            if (class_addMethod(c, @selector(setHidden:), (IMP)ZP_Banner_winSetHidden, "v20@0:8B16"))
                gBanner311Ok++;
            else
                NSLog(@"[zhplugin] install segment banner(v3.11): setHidden: shadow failed on %@ (own impl exists?), skip", cn);
        }
        if (nvCls) {
            gBanner311Total += 1;
            if (ZHSwap(nvCls, @selector(showUpAnimation), (IMP)ZP_Banner_winShow311)) gBanner311Ok++;
        }
    }
    // ---- v3.12 新增点：直答 tab 冷启气泡唯一入口 ----
    // -[ZHZhidaTab tryShowColdStartBubble] 换空转（自有实现，
    // 静态已核）：整条冷启气泡链（状态请求→定时器→EasyTip
    // 出屏）在入口断掉。与玻璃开关无关、常开；随段4 在
    // +load 安装，赶在 homeFeedDidFinishLoading: 之前。
    {
        Class zdCls = NSClassFromString(@"ZHZhidaTab");
        if (zdCls) {
            gBanner312Installed = (ZHSwap(zdCls, @selector(tryShowColdStartBubble),
                                          (IMP)ZP_Banner_zhidaTryShow) != NULL);
            if (!gBanner312Installed)
                NSLog(@"[zhplugin] install segment banner(v3.12): tryShowColdStartBubble swap failed");
        } else NSLog(@"[zhplugin] install segment banner(v3.12): ZHZhidaTab missing, skip");
    }
    // ---- v4.3 新增点：创作引导气泡（独立安装函数，状态自记，
    // 不并入上面 ok/total 口径；与玻璃开关无关、常开）----
    ZPInstallGuideBubbleHooks();
    // ---- v4.4 新增点：回答页搜索胶囊（独立安装函数，状态自
    // 记，不并入上面 ok/total 口径；与玻璃开关无关、常开）----
    ZPInstallSearchPillHooks();
    // ---- v4.21 新增点：搜索落地页删段（独立安装函数，状态
    // 自记，不并入上面 ok/total 口径；与玻璃开关无关、常开）----
    ZPInstallSearchCleanupHooks();
    // ---- v4.22 新增点 / v4.23 改落点 / v4.25 改挂自
    // 身 / v4.26 改常量手术：「AI 搜索」胶囊压瘪（独立
    // 安装函数，状态自记，不并入上面 ok/total 口径；与
    // 玻璃开关无关、常开）----
    ZPInstallAISearchCapsuleHooks();
    gBannerHookInstalled = (ok > 0);
    NSLog(@"[zhplugin] install segment banner: swapped %d/%d installed=%d v311 %d/%d v312=%d",
          ok, total, gBannerHookInstalled, gBanner311Ok, gBanner311Total, gBanner312Installed);
}

// 段1：纯黑——主题发色点 hook（与底栏/设置两段解耦，互不拖累）
static void ZPInstallThemeHook(void) {
    if (gThemeHookInstalled) return;
    Class tmCls = NSClassFromString(@"ZHThemeManage");
    if (!tmCls) { NSLog(@"[zhplugin] install segment theme: ZHThemeManage missing, skip"); return; }
    gOrigColorWithModel = ZHSwapClassMethod(tmCls, @selector(colorWithModel:ignoreNight:),
                                            (IMP)ZP_Theme_colorWithModel);
    gThemeHookInstalled = (gOrigColorWithModel != NULL);
    // 注意：这里绝不预先解析画布模型；改由取色 hook 首次命中时懒解析（见 ZPResolveCanvasModels）。
    NSLog(@"[zhplugin] install segment theme: colorHook=%p installed=%d", gOrigColorWithModel, gThemeHookInstalled);
    // 本段由 +load 调用（见 ZHPluginLoader）：赶在任何页面建成取色之前装好，
    // 首页等启动即建的页面在 viewDidLoad 取画布色时就走钩子，内容区直接纯黑，
    // 不再需要事后补救（+1s 延迟装钩 + 窗口清扫的老路已废弃删除）。
    // 装后补发一次知乎自家主题通知三连保留：+load 时刻尚无观察者时为空转，无害。
    if (gThemeHookInstalled && ZPBlackEnabled()) {
        ZPPostThemeRefresh();
        NSLog(@"[zhplugin] install segment theme: posted theme refresh after install");
    }
}

// 段2a：出生钩提前装（v3.3 修 A）——只装 didMoveToWindow 这一只
// 钩子，由 +load 期随主题钩一起调用：原栏在启动早期就出生，等
// +1s 延迟段再装钩时它早已入窗、出生钩扑空，摘除只能靠清扫事
// 后补、中间露脸。本函数只做父类链 IMP 解析 + class_addMethod
// （类自有实现时退 swizzle）这类最小动作，与 +load 装主题钩同
// 级——不给知乎的类发消息、不触发其 +initialize 链（v7.2 式
// +load 闪退的动作不在此列）。其余底栏钩子仍在 ZPInstallBarHooks
// 延迟装。已装守卫：+load 与 ZPInstall 两处调用只生效一次。
static void ZPInstallBarBirthHook(void) {
    if (gBirthHookInstalled) return;
    Class cls = NSClassFromString(@"ZHTabBarNew");
    if (!cls) { NSLog(@"[zhplugin] install segment birth: ZHTabBarNew missing, skip"); return; }
    gBarClass = cls;
    // 先备好父类链 IMP（addMethod 成功时钩子靠它调 super），再挂钩
    Method superMove = class_getInstanceMethod(class_getSuperclass(cls), @selector(didMoveToWindow));
    gOrigDidMoveToWindow = superMove ? method_getImplementation(superMove) : NULL;
    BOOL addedMove = class_addMethod(cls, @selector(didMoveToWindow),
                                     (IMP)ZH_Bar_didMoveToWindow, "v16@0:8");
    if (!addedMove) // 类自有实现：swizzle，原 IMP 覆盖父类链 IMP（直调它即真 super 行为）
        gOrigDidMoveToWindow = ZHSwap(cls, @selector(didMoveToWindow), (IMP)ZH_Bar_didMoveToWindow);
    gBirthHookInstalled = YES;
    NSLog(@"[zhplugin] install segment birth: didMoveToWindow addMethod=%d orig=%p installed=1",
          addedMove, gOrigDidMoveToWindow);
}

// 段2：玻璃底栏 hook（ZHTabBarNew；出生钩已由段2a 提前装，此处只补装/无操作）
static void ZPInstallBarHooks(void) {
    if (gInstalled) return;
    Class cls = NSClassFromString(@"ZHTabBarNew");
    if (!cls) { NSLog(@"[zhplugin] install segment bar: ZHTabBarNew missing, skip"); return; }
    gBarClass = cls;
    // 安装时一次性解析父类链的 layoutSubviews IMP，供钩子直调真 super（见 ZH_Bar_layoutSubviews 注释）
    Method superLayout = class_getInstanceMethod(class_getSuperclass(cls), @selector(layoutSubviews));
    gSuperLayoutSubviews = superLayout ? method_getImplementation(superLayout) : NULL;
    gOrigSetupUI = ZHSwap(cls, @selector(setupUI), (IMP)ZH_Bar_setupUI);
    gOrigLayoutItems = ZHSwap(cls, @selector(layoutItems), (IMP)ZH_Bar_layoutItems);
    gOrigSetItems = ZHSwap(cls, @selector(setItems:), (IMP)ZH_Bar_setItems);
    gOrigSelect = ZHSwap(cls, @selector(selectItem:), (IMP)ZH_Bar_selectItem);
    gOrigUnselect = ZHSwap(cls, @selector(unselectItem:), (IMP)ZH_Bar_unselectItem);
    gOrigNotifyTheme = ZHSwap(cls, @selector(notifyThemeSwitch), (IMP)ZH_Bar_notifyThemeSwitch);
    gOrigUpdateTheme = ZHSwap(cls, @selector(updateTheme:tabBarAppearance:), (IMP)ZH_Bar_updateTheme);
    BOOL addedLayout = class_addMethod(cls, @selector(layoutSubviews),
                                       (IMP)ZH_Bar_layoutSubviews, "v16@0:8");
    BOOL addedTrait = class_addMethod(cls, @selector(traitCollectionDidChange:),
                                      (IMP)ZH_Bar_traitChanged, "v24@0:8@16");
    if (!addedLayout) // 类自己已有 layoutSubviews 时退回 swizzle，并保留原 IMP 由钩子转调
        gOrigLayoutSubviews = ZHSwap(cls, @selector(layoutSubviews), (IMP)ZH_Bar_layoutSubviews);
    // 跟随显隐（v3.9）：setHidden: 覆盖——先备父类链（UIView）的
    // setHidden: IMP 供钩子直调 super，再 class_addMethod；类自有
    // 实现时退 swizzle 存原 IMP（静态已核 ZHTabBarNew 无自有
    // setHidden:，预期走 addMethod 路）。
    Method superHidden = class_getInstanceMethod(class_getSuperclass(cls), @selector(setHidden:));
    gSuperSetHidden = superHidden ? method_getImplementation(superHidden) : NULL;
    BOOL addedHidden = class_addMethod(cls, @selector(setHidden:),
                                       (IMP)ZH_Bar_setHidden, "v20@0:8B16");
    if (!addedHidden)
        gOrigSetHidden = ZHSwap(cls, @selector(setHidden:), (IMP)ZH_Bar_setHidden);
    ZPInstallBarBirthHook(); // 出生钩：通常已在 +load 装好（守卫在内），此处为 +load 没装成时的补装
    gInstalled = (gOrigSetupUI != NULL && gOrigLayoutItems != NULL);
    NSLog(@"[zhplugin] install segment bar: setupUI=%p layoutItems=%p select=%p theme=%p addLayout=%d addTrait=%d addHidden=%d birth=%d installed=%d",
          gOrigSetupUI, gOrigLayoutItems, gOrigSelect, gOrigNotifyTheme, addedLayout, addedTrait, addedHidden, gBirthHookInstalled, gInstalled);
}

// 段3：设置页两行开关 hook（ZHCommonSettingViewController）
static void ZPInstallSettingsHooks(void) {
    if (gSettingsHookInstalled) return;
    Class setCls = NSClassFromString(@"ZHCommonSettingViewController");
    if (!setCls) { NSLog(@"[zhplugin] install segment settings: ZHCommonSettingViewController missing, skip"); return; }
    // loadData / viewDidAppear: 均在该类自身方法表内（静态已核），可安全 swizzle；
    // viewWillAppear: 它没自有实现，绝不能 swizzle（会改到 UIViewController 全局）。
    gOrigSetLoadData = ZHSwap(setCls, @selector(loadData), (IMP)ZH_Set_loadData);
    gOrigSetDidAppear = ZHSwap(setCls, @selector(viewDidAppear:), (IMP)ZH_Set_viewDidAppear);
    gSettingsHookInstalled = (gOrigSetLoadData != NULL && gOrigSetDidAppear != NULL);
    NSLog(@"[zhplugin] install segment settings: loadData=%p didAppear=%p installed=%d",
          gOrigSetLoadData, gOrigSetDidAppear, gSettingsHookInstalled);
}

// 启动清扫（v3.1，冷启直达的另一半）：若底栏在钩子装好前就已建
// 成、此后再无事件（冷启静态栏），gLiveBars 可能为空、任何 apply
// 都不会被触发——本链在安装后以 0.1s 一拍（上限 30 拍 ≈ 3s）在当
// 前 keyWindow 的视图树里找 ZHTabBarNew 实例，找到即登记并排
// apply + 快重试；导航建成或拍数耗尽即停。玻璃关时整链不起。
static UIView *ZHFindBarInView(UIView *v) {
    if (!v) return nil;
    if (gBarClass && [v isKindOfClass:gBarClass]) return v;
    for (UIView *s in v.subviews) {
        UIView *hit = ZHFindBarInView(s);
        if (hit) return hit;
    }
    return nil;
}
static NSInteger gLaunchSweepLeft = 0;
static void ZHLaunchSweepTick(void) {
    if (gLaunchSweepLeft <= 0) return;
    gLaunchSweepLeft--;
    if (!ZHGlassEnabled()) { gLaunchSweepLeft = 0; return; }
    UIView *bar = [gLiveBars allObjects].firstObject;
    if (!bar) {
        bar = ZHFindBarInView(ZPKeyWindow());
        if (bar) ZHRegisterBar(bar);
    }
    if (bar) {
        if (ZHNavIsBuilt(bar)) { gLaunchSweepLeft = 0; return; }
        ZHNavDetachBar(bar); // 首触补摘（v3.3）：出生钩装好前出生的栏，清扫一找到先摘再建
        ZHRequestApply(bar);
        ZHNavKickRetry(bar);
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ ZHLaunchSweepTick(); });
}
static void ZHLaunchSweepStart(void) {
    if (!ZHGlassEnabled() || gLaunchSweepLeft > 0) return;
    gLaunchSweepLeft = 30;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.1 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ ZHLaunchSweepTick(); });
}

// 四段独立安装：一段抛异常不许拖累其它段（WCBlack v4.7 教训）。
// 主题段通常已在 +load 装好，这里的调用是未装成时的补装/无操作（函数内有已装守卫）。
static void ZPInstall(void) {
    @try {
        ZPInstallThemeHook();
        NSLog(@"[zhplugin] install segment theme: OK");
    } @catch (NSException *e) {
        NSLog(@"[zhplugin] install segment theme: FAILED: %@", e);
    }
    @try {
        ZPInstallBarHooks();
        NSLog(@"[zhplugin] install segment bar: OK");
    } @catch (NSException *e) {
        NSLog(@"[zhplugin] install segment bar: FAILED: %@", e);
    }
    @try {
        ZPInstallSettingsHooks();
        NSLog(@"[zhplugin] install segment settings: OK");
    } @catch (NSException *e) {
        NSLog(@"[zhplugin] install segment settings: FAILED: %@", e);
    }
    @try {
        ZPInstallBannerHooks();
        NSLog(@"[zhplugin] install segment banner: OK");
    } @catch (NSException *e) {
        NSLog(@"[zhplugin] install segment banner: FAILED: %@", e);
    }
    @try {
        ZPInstallSignalHooks();
        NSLog(@"[zhplugin] install segment signal(v4.8): OK");
    } @catch (NSException *e) {
        NSLog(@"[zhplugin] install segment signal(v4.8): FAILED: %@", e);
    }
    ZHLaunchSweepStart(); // 冷启直达清扫（v3.1）：找栏 + 排 apply/重试，玻璃关时自跳过
}

@interface ZHPluginLoader : NSObject
@end
@implementation ZHPluginLoader
// +load 分工（本轮定案）：主题段在此即装，底栏/设置两段仍延迟到启动后 +1s；
// 例外（v3.11）：横幅段（段4）也提前到 +load 装——其拦截链由首页
// 容器首次 viewDidAppear: 在启动期触发、整链在 1 秒内跑完，+1s
// 装等于永远迟到（v3.10 实测 13 点全零的根因，详见文件头 v3.11
// 段）。段4 在 +load 只做 IMP 交换与 addMethod，与主题段同级最小
// 动作；+1s 的 ZPInstall 仍会再调一次（已装守卫使其为空转）。
// 例外（v3.3）：底栏段的 didMoveToWindow 出生钩单只提前到 +load 装（段2a），
// 否则赶不上原栏的首次入窗——它负责的只是摘除+保留，不施工。
// 为什么主题段必须提前：内容区画布色是页面在 viewDidLoad 建成时一次性取走的存量，
// 钩子若等 +1s 再装，首页早已建成、取色已过，事后通知/清扫都够不着（上一版实测
// 顶部黑了、feed 仍灰，清扫还误伤底栏附近容器）。赶在 +load 装好，任何页面建成
// 取色时都走钩子，源头即纯黑。
// 安全边界（与首版闪退教训的区分）：首版嫌疑动作是 +load 期「急切解析画布模型」
// （触发 ZHColorModel +initialize/单例构造）外加整段全量安装；本轮 +load 只做
// 一件最小动作——对 ZHThemeManage 的 +colorWithModel:ignoreNight: 做类方法
// swizzle，不碰 ZHColorModel、画布模型保持首次取色时 dispatch_once 懒解析，
// 底栏段的其余布局钩子（递归修复所在段）与设置段一律不动、维持 +1s 延迟；
// 出生钩的提前只做 IMP 解析 + addMethod，与主题钩同级最小动作（段2a）。
// 若 +load 期解析不到 ZHThemeManage（理论兜底），gThemeHookInstalled 保持 NO，
// +1s 的 ZPInstall 会再调一次 ZPInstallThemeHook 补装。
+ (void)load {
    @try {
        ZPInstallThemeHook();
        NSLog(@"[zhplugin] load: theme segment installed at +load (hook=%d)", gThemeHookInstalled);
    } @catch (NSException *e) {
        NSLog(@"[zhplugin] load: theme segment at +load FAILED (will retry at +1s): %@", e);
    }
    @try {
        // 出生钩（v3.3 修 A）：与主题段同级提前——原栏启动早期即出生，
        // 钩子必须赶在它第一次入窗前装好，才能在同一轮把它摘掉。
        // 只做 IMP 解析 + addMethod，不给知乎类发消息（见段2a 注释）。
        ZPInstallBarBirthHook();
        NSLog(@"[zhplugin] load: birth hook installed at +load (installed=%d)", gBirthHookInstalled);
    } @catch (NSException *e) {
        NSLog(@"[zhplugin] load: birth hook at +load FAILED (will retry at +1s): %@", e);
    }
    @try {
        // 横幅段（v3.11 提前）：拦截链由首页首次 viewDidAppear: 在
        // 启动期触发，+1s 装永远迟到（见文件头 v3.11 段）。此处只
        // 做 IMP 交换与 addMethod，不向知乎对象发消息。
        ZPInstallBannerHooks();
        if (gBannerHookInstalled) gBannerInstallAtLoad = YES;
        NSLog(@"[zhplugin] load: banner segment installed at +load (hook=%d)", gBannerHookInstalled);
    } @catch (NSException *e) {
        NSLog(@"[zhplugin] load: banner segment at +load FAILED (will retry at +1s): %@", e);
    }
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(zp_didFinishLaunching:)
                                                 name:UIApplicationDidFinishLaunchingNotification
                                               object:nil];
    NSLog(@"[zhplugin] load: observer registered, bar/settings install deferred to didFinishLaunching + 1s");
}

+ (void)zp_didFinishLaunching:(NSNotification *)note {
    [[NSNotificationCenter defaultCenter] removeObserver:self
                                                    name:UIApplicationDidFinishLaunchingNotification
                                                  object:nil];
    // 启动已完成、宿主类与 UIApplication 均就绪，再延迟约 1 秒分四段独立安装。
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ ZPInstall(); });
}
@end
