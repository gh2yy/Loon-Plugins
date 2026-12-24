// HPGlassBar v40 (2026-12-24) — 虎扑 8.1.9 液态玻璃悬浮底栏，分段控件借透镜路线。
// 基线：v69 包（v12.1 栏内逻辑 + HPSceneBridge + SDK27.2 戳），只换本 dylib。
// 与 v12 的区别：删自绘透镜闪现与自建按钮触摸；触摸全归透明 UISegmentedControl，
// 选中透镜/拖动放大/弹簧全是系统的，栏内只有一个焦点。图标/文字/红点沿用原按钮
// 两态原图画在分段控件上层且不拦截触摸（去白底管线沿 v29）。
// 选中单源：分段控件 valueChanged -> 原栏 didClickedWithButton:(原按钮) 走原路由；
// 程序切页靠原按钮当前图与选中图指针比对检出，同步 selectedSegmentIndex 且不回环路由；
// 用户刚路由后 1 秒内不采检出值，防 App 换图滞后把选中打回去（v28-v30 多源打架教训）。
// 重复点击当前 tab：valueChanged 不响应时由 touchUpInside 比对补路由。
// 系统 _UITabBarItemPlatterView（栏直接子视图）隐藏——v49-v54 已证藏它不伤点击，
// 只藏直接子视图、不全树扫（v64 全藏弄死点击教训）。原栏不摘除（v13.1 拉锯教训）。
// 场景桥接/状态栏修正/安全区补差沿 v14-v22 原样（改戳包必需，删之黑屏/深链失效）。
// 纯运行时 swizzle + +load 安装，无 substrate 依赖；玻璃类动态解析。本文件按 MRC 编写。

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

static char kCapsuleKey;
static char kSegKey;
static char kSegHandlerKey;
static char kBtnsKey;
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
static CGRect HPRectInBar(UIView *bar, UIView *v) {
    return [bar convertRect:v.bounds fromView:v];
}
static BOOL HPIsAncestorOfAny(UIView *v, NSArray *btns) {
    for (UIView *b in btns) if ([b isDescendantOfView:v]) return YES;
    return NO;
}

#pragma mark - 玻璃胶囊（v12 构造 + interactive）

static UIView *HPMakeCapsule(void) {
    UIVisualEffect *fx = nil;
    Class glassCls = NSClassFromString(@"UIGlassEffect");
    if (glassCls && [glassCls respondsToSelector:@selector(effectWithStyle:)]) {
        fx = ((id (*)(id, SEL, NSInteger))objc_msgSend)(glassCls, @selector(effectWithStyle:), 1); // Clear
        if (fx && [fx respondsToSelector:@selector(setInteractive:)])
            ((void (*)(id, SEL, BOOL))objc_msgSend)(fx, @selector(setInteractive:), YES);
    }
    if (!fx) fx = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial];
    UIVisualEffectView *v = [[UIVisualEffectView alloc] initWithEffect:fx];
    v.userInteractionEnabled = NO;
    v.layer.masksToBounds = YES;
    UIView *shell = [[UIView alloc] initWithFrame:CGRectZero];
    shell.backgroundColor = [UIColor clearColor];
    shell.userInteractionEnabled = NO;
    shell.tag = 1001;
    [shell addSubview:v];
    [v release];
    return shell;
}
static void HPSetCapsuleFrame(UIView *plate, CGRect f) {
    plate.frame = f;
    UIView *fx = plate.subviews.firstObject;
    fx.frame = plate.bounds;
    fx.layer.cornerRadius = f.size.height / 2;
    BOOL dark = plate.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    fx.layer.borderWidth = dark ? 0.5 : 0.0; // v12 夜间亮边
    fx.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.18].CGColor;
    CALayer *l = plate.layer;
    l.shadowColor = [UIColor blackColor].CGColor;
    l.shadowOpacity = 0.22;
    l.shadowRadius = 14;
    l.shadowOffset = CGSizeMake(0, 5);
    l.shadowPath = [UIBezierPath bezierPathWithRoundedRect:plate.bounds
                                              cornerRadius:plate.bounds.size.height / 2].CGPath;
}

#pragma mark - 显示层（图标/文字/红点，不接触摸）

@interface HPGlassButton : UIView
@property (nonatomic, retain) UIImageView *iconView;
@property (nonatomic, retain) UILabel *textLabel;
@property (nonatomic, retain) UIView *badgeDot;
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
        self.userInteractionEnabled = NO;
        _iconView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        [self addSubview:_iconView];
        _textLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _textLabel.textAlignment = NSTextAlignmentCenter;
        [self addSubview:_textLabel];
        _badgeDot = [[UIView alloc] initWithFrame:CGRectZero];
        _badgeDot.hidden = YES;
        [self addSubview:_badgeDot];
    }
    return self;
}
- (void)dealloc {
    [_iconView release]; [_textLabel release]; [_badgeDot release];
    [_normalImage release]; [_selectedImage release];
    [_normalColor release]; [_selectedColor release]; [_title release];
    [super dealloc];
}
- (void)refreshAppearance {
    self.iconView.image = self.hpSelected ? (self.selectedImage ?: self.normalImage) : self.normalImage;
    self.textLabel.text = self.title;
    self.textLabel.textColor = self.hpSelected ? (self.selectedColor ?: self.normalColor) : self.normalColor;
}
@end

static UIImage *HPDeWhiteImage(UIImage *img) {
    if (!img) return nil;
    static NSMutableDictionary *cache = nil;
    if (!cache) cache = [[NSMutableDictionary alloc] init];
    NSValue *key = [NSValue valueWithPointer:(const void *)img];
    UIImage *hit = [cache objectForKey:key];
    if (hit) return hit;
    UIImage *result = img;
    CGImageRef cg = img.CGImage;
    if (cg) {
        size_t w = CGImageGetWidth(cg), h = CGImageGetHeight(cg);
        if (w >= 8 && h >= 8 && w <= 240 && h <= 240) {
            NSMutableData *px = [NSMutableData dataWithLength:w * h * 4];
            CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
            CGContextRef ctx = CGBitmapContextCreate([px mutableBytes], w, h, 8, w * 4, cs,
                                                     kCGImageAlphaPremultipliedLast);
            CGColorSpaceRelease(cs);
            if (ctx) {
                CGContextDrawImage(ctx, CGRectMake(0, 0, (CGFloat)w, (CGFloat)h), cg);
                unsigned char *p = (unsigned char *)[px mutableBytes];
                BOOL whiteBacked = YES;
                const size_t cxs[4] = {0, w - 3, 0, w - 3};
                const size_t cys[4] = {0, 0, h - 3, h - 3};
                for (int c = 0; c < 4 && whiteBacked; c++) {
                    int sr = 0, sg = 0, sb = 0, sa = 0;
                    for (size_t yy = 0; yy < 3; yy++) for (size_t xx = 0; xx < 3; xx++) {
                        size_t o = ((cys[c] + yy) * w + (cxs[c] + xx)) * 4;
                        sr += p[o]; sg += p[o + 1]; sb += p[o + 2]; sa += p[o + 3];
                    }
                    if (sa / 9 < 250 || sr / 9 < 235 || sg / 9 < 235 || sb / 9 < 235) whiteBacked = NO;
                }
                if (whiteBacked) {
                    for (size_t i = 0; i < w * h; i++) {
                        size_t o = i * 4;
                        int lum = (p[o] * 299 + p[o + 1] * 587 + p[o + 2] * 114) / 1000;
                        int a = 255 - lum; if (a < 0) a = 0;
                        p[o]     = (unsigned char)(p[o]     * a / 255);
                        p[o + 1] = (unsigned char)(p[o + 1] * a / 255);
                        p[o + 2] = (unsigned char)(p[o + 2] * a / 255);
                        p[o + 3] = (unsigned char)a;
                    }
                    CGImageRef outCG = CGBitmapContextCreateImage(ctx);
                    if (outCG) {
                        result = [UIImage imageWithCGImage:outCG scale:img.scale
                                               orientation:img.imageOrientation];
                        CGImageRelease(outCG);
                    }
                }
                CGContextRelease(ctx);
            }
        }
    }
    [cache setObject:result forKey:key];
    return result;
}



static void HPSyncGlassButton(HPGlassButton *gb, UIView *bar, UIView *orig) {
    gb.normalImage = HPDeWhiteImage(HPGetObj(orig, @"normalImage"));
    gb.selectedImage = HPDeWhiteImage(HPGetObj(orig, @"hightlightImage"));
    gb.normalColor = HPGetObj(orig, @"normalTitleColor");
    gb.selectedColor = HPGetObj(orig, @"highlightTitleColor");
    gb.title = HPGetObj(orig, @"title");
    CGFloat W = gb.bounds.size.width;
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
    gb.badgeDot.hidden = YES;
    UIView *oBorder = HPGetObj(orig, @"tabImageBorderView");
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

#pragma mark - 分段控件事件（选中单源）

@interface HPSegHandler : NSObject
@property (nonatomic, assign) UIView *bar;
@property (nonatomic, assign) NSInteger lastRouted;
@property (nonatomic, assign) BOOL firedThisTouch;
@property (nonatomic, assign) NSTimeInterval lastUserRoute;
@end

static void HPApplySelectionToRow(UIView *bar, NSInteger sel) {
    NSArray *row = objc_getAssociatedObject(bar, &kRowKey);
    for (NSUInteger i = 0; i < row.count; i++) {
        HPGlassButton *gb = row[i];
        BOOL s = ((NSInteger)i == sel);
        if (gb.hpSelected != s) { gb.hpSelected = s; [gb refreshAppearance]; }
    }
}

@implementation HPSegHandler
- (void)hpRouteIndex:(NSInteger)idx {
    UIView *bar = self.bar;
    NSArray *btns = objc_getAssociatedObject(bar, &kBtnsKey);
    if (!bar || idx < 0 || idx >= (NSInteger)btns.count) return;
    self.lastRouted = idx;
    self.lastUserRoute = [NSDate timeIntervalSinceReferenceDate];
    HPApplySelectionToRow(bar, idx);
    UIView *orig = btns[idx];
    if ([bar respondsToSelector:@selector(didClickedWithButton:)])
        ((void (*)(id, SEL, id))objc_msgSend)(bar, @selector(didClickedWithButton:), orig);
}
- (void)segChanged:(UISegmentedControl *)seg {
    self.firedThisTouch = YES;
    [self hpRouteIndex:seg.selectedSegmentIndex];
}
- (void)segDown:(UISegmentedControl *)seg { self.firedThisTouch = NO; }
- (void)segUp:(UISegmentedControl *)seg withEvent:(UIEvent *)event {
    if (self.firedThisTouch) return; // 已由 valueChanged 路由
    UITouch *t = [event touchesForView:seg].anyObject;
    if (!t || seg.numberOfSegments == 0) return;
    CGFloat x = [t locationInView:seg].x;
    NSInteger idx = (NSInteger)(x / (seg.bounds.size.width / seg.numberOfSegments));
    if (idx < 0) idx = 0;
    if (idx >= (NSInteger)seg.numberOfSegments) idx = seg.numberOfSegments - 1;
    // 只补「重复点击当前 tab」：valueChanged 对同值不响应，原行为（重选刷新）靠这次补路由
    if (idx == seg.selectedSegmentIndex) [self hpRouteIndex:idx];
}
@end

static UIImage *HPClearImage(void) {
    static UIImage *img = nil;
    if (!img) {
        UIGraphicsBeginImageContextWithOptions(CGSizeMake(1, 1), NO, 1);
        img = [UIGraphicsGetImageFromCurrentImageContext() retain];
        UIGraphicsEndImageContext();
    }
    return img;
}

// 去灰（v40）：分段控件内部 track/背景图层不清理会盖一层均匀灰（DDTabBar 量产
// 做法：内部 UIImageView 除最后一只（透镜）外 alpha 置 0；其余非透镜子视图清底色）。
// 内部层会在布局/状态变化时重建，故创建后异步清一次、每轮排版再清。
static void HPClearSegmentedTrack(UISegmentedControl *seg) {
    NSArray *subs = seg.subviews;
    UIView *last = subs.lastObject;
    for (UIView *v in subs) {
        if (v == last) continue;
        if ([v isKindOfClass:[UIImageView class]]) { v.alpha = 0.0; continue; }
        if ([NSStringFromClass([v class]) containsString:@"Lens"]) continue;
        v.backgroundColor = [UIColor clearColor];
    }
}

static UISegmentedControl *HPMakeSegmented(UIView *bar, NSUInteger count) {
    NSMutableArray *items = [NSMutableArray array];
    for (NSUInteger i = 0; i < count; i++) [items addObject:@""];
    UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:items];
    seg.momentary = NO;
    seg.backgroundColor = [UIColor clearColor];
    seg.tintColor = [UIColor clearColor];
    [seg setBackgroundImage:HPClearImage() forState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
    [seg setBackgroundImage:HPClearImage() forState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
    [seg setBackgroundImage:HPClearImage() forState:UIControlStateHighlighted barMetrics:UIBarMetricsDefault];
    [seg setBackgroundImage:HPClearImage() forState:UIControlStateSelected | UIControlStateHighlighted barMetrics:UIBarMetricsDefault];
    [seg setDividerImage:HPClearImage() forLeftSegmentState:UIControlStateNormal
       rightSegmentState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
    [seg setDividerImage:HPClearImage() forLeftSegmentState:UIControlStateSelected
       rightSegmentState:UIControlStateNormal barMetrics:UIBarMetricsDefault];
    [seg setDividerImage:HPClearImage() forLeftSegmentState:UIControlStateNormal
       rightSegmentState:UIControlStateSelected barMetrics:UIBarMetricsDefault];
    // 选中槽底色降到接近透明（v39 黑15% 叠 track 灰过重）：浅 黑7% / 深 白18%，
    // 让系统透镜靠折射与边缘自己显形，对齐点评清透观感
    seg.selectedSegmentTintColor = [UIColor colorWithDynamicProvider:^UIColor * _Nonnull(UITraitCollection * _Nonnull traits) {
        return traits.userInterfaceStyle == UIUserInterfaceStyleDark
            ? [UIColor colorWithWhite:1.0 alpha:0.18]
            : [UIColor colorWithWhite:0.0 alpha:0.07];
    }];
    dispatch_async(dispatch_get_main_queue(), ^{ HPClearSegmentedTrack(seg); });
    HPSegHandler *h = [[HPSegHandler alloc] init];
    h.bar = bar;
    h.lastRouted = -1;
    [seg addTarget:h action:@selector(segChanged:) forControlEvents:UIControlEventValueChanged];
    [seg addTarget:h action:@selector(segDown:) forControlEvents:UIControlEventTouchDown];
    [seg addTarget:h action:@selector(segUp:withEvent:) forControlEvents:UIControlEventTouchUpInside];
    objc_setAssociatedObject(bar, &kSegHandlerKey, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [h release];
    return seg;
}

// 程序切页检出：原按钮图标视图当前图 == 其选中图（指针比对）。恰一个命中才采信。
static NSInteger HPDetectSelected(NSArray *btns) {
    NSInteger found = -1, hits = 0;
    for (NSUInteger i = 0; i < btns.count; i++) {
        UIView *orig = btns[i];
        UIImage *selImg = HPGetObj(orig, @"hightlightImage");
        UIView *oIcon = HPGetObj(orig, @"tabImageView");
        if (!oIcon) oIcon = HPGetObj(orig, @"imageView");
        UIImage *cur = [oIcon isKindOfClass:[UIImageView class]] ? [(UIImageView *)oIcon image] : nil;
        if (selImg && cur == selImg) { found = (NSInteger)i; hits++; }
    }
    return hits == 1 ? found : -1;
}

#pragma mark - 布局

static void HPHideBarBackground(UIView *bar, NSArray *btns) {
    UIView *capsule = objc_getAssociatedObject(bar, &kCapsuleKey);
    UIView *seg = objc_getAssociatedObject(bar, &kSegKey);
    NSArray *mine = objc_getAssociatedObject(bar, &kRowKey);
    if ([bar respondsToSelector:@selector(backgroundView)]) {
        UIView *bg = ((id (*)(id, SEL))objc_msgSend)(bar, @selector(backgroundView));
        if (bg && !HPIsAncestorOfAny(bg, btns)) bg.hidden = YES;
    }
    CGRect bounds = bar.bounds;
    for (UIView *v in bar.subviews) {
        if (v == capsule || v == seg) continue;
        if ([mine containsObject:v]) continue;
        if (HPIsAncestorOfAny(v, btns)) continue;
        // 系统选择盘：只藏栏的直接子视图这一只（v49 已证不伤点击；全树扫藏 v64 弄死点击）
        if ([NSStringFromClass([v class]) containsString:@"PlatterView"]) { v.hidden = YES; continue; }
        CGRect f = v.frame;
        BOOL fullBg = f.size.width >= bounds.size.width * 0.9 && f.size.height >= bounds.size.height * 0.9;
        BOOL topLine = f.size.height <= 1.0 && f.size.width >= bounds.size.width * 0.9;
        if (fullBg || topLine) v.hidden = YES;
    }
    bar.backgroundColor = [UIColor clearColor];
}

static Class gSwiftBtnCls;
static void HPLayoutSwiftBar(UIView *bar, Class btnCls) {
    CGRect bounds = bar.bounds;
    if (bounds.size.width < 50 || bounds.size.height < 30) return;
    NSArray *btns = HPBarButtons(bar, btnCls);
    if (btns.count == 0) return;
    objc_setAssociatedObject(bar, &kBtnsKey, btns, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UIView *capsule = objc_getAssociatedObject(bar, &kCapsuleKey);
    if (!capsule) {
        capsule = HPMakeCapsule();
        [bar insertSubview:capsule atIndex:0];
        objc_setAssociatedObject(bar, &kCapsuleKey, capsule, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [capsule release];
    }
    HPHideBarBackground(bar, btns);

    NSMutableString *sig = [NSMutableString string];
    for (UIView *b in btns) [sig appendFormat:@"%p;", (void *)b];
    NSString *oldSig = objc_getAssociatedObject(bar, &kRowSigKey);
    NSMutableArray *row = objc_getAssociatedObject(bar, &kRowKey);
    UISegmentedControl *seg = objc_getAssociatedObject(bar, &kSegKey);
    if (!row || !seg || seg.numberOfSegments != btns.count || ![sig isEqualToString:oldSig]) {
        if (row) for (HPGlassButton *gb in row) [gb removeFromSuperview];
        if (seg) [seg removeFromSuperview];
        seg = HPMakeSegmented(bar, btns.count);
        [bar addSubview:seg];
        objc_setAssociatedObject(bar, &kSegKey, seg, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [seg release];
        row = [NSMutableArray array];
        for (UIView *orig in btns) {
            HPGlassButton *gb = [[HPGlassButton alloc] initWithFrame:CGRectZero];
            [bar addSubview:gb];
            [row addObject:gb];
            [gb release];
            objc_setAssociatedObject(orig, &kMyHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        objc_setAssociatedObject(bar, &kRowKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(bar, &kRowSigKey, [sig copy], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        NSInteger det = HPDetectSelected(btns);
        seg.selectedSegmentIndex = det >= 0 ? det : 0;
    }

    CGRect rowRect = CGRectNull;
    for (UIView *orig in btns) {
        CGRect f = HPRectInBar(bar, orig);
        rowRect = CGRectIsNull(rowRect) ? f : CGRectUnion(rowRect, f);
    }
    CGFloat slotW = 86.0, capH = 58.0;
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
    HPSetCapsuleFrame(capsule, capRect);
    // 分段控件与槽位同格：段中心与图标中心对齐，透镜纵向内缩 5
    seg.frame = CGRectMake(capX + 12, capY + 5, slotW * (CGFloat)btns.count, capH - 10);
    for (NSUInteger i = 0; i < btns.count; i++)
        [seg setWidth:slotW forSegmentAtIndex:i];
    HPClearSegmentedTrack(seg); // v40 去灰：内部层重建后每轮排版重清

    for (NSUInteger i = 0; i < btns.count; i++) {
        UIView *orig = btns[i];
        HPGlassButton *gb = row[i];
        gb.frame = CGRectMake(capX + 12 + (CGFloat)i * slotW, capY, slotW, capH);
        HPSyncGlassButton(gb, bar, orig);
        orig.hidden = YES;
    }

    // 程序切页同步（单源收口）：非触摸中、且距用户路由 >1s，才采检出值；
    // 编程式设 selectedSegmentIndex 不发 valueChanged，天然不回环。
    HPSegHandler *h = objc_getAssociatedObject(bar, &kSegHandlerKey);
    if (!seg.tracking &&
        [NSDate timeIntervalSinceReferenceDate] - h.lastUserRoute > 1.0) {
        NSInteger det = HPDetectSelected(btns);
        if (det >= 0 && det != seg.selectedSegmentIndex)
            seg.selectedSegmentIndex = det;
    }
    if (seg.selectedSegmentIndex < 0 || seg.selectedSegmentIndex >= (NSInteger)btns.count)
        seg.selectedSegmentIndex = 0;
    HPApplySelectionToRow(bar, seg.selectedSegmentIndex);

    [bar bringSubviewToFront:seg];
    for (HPGlassButton *gb in row) [bar bringSubviewToFront:gb];
}

// ObjC 旧栏（未被使用，仅兼容）：沿 v12 覆盖式，无分段控件
static void HPLayoutObjcBar(UIView *bar, Class btnCls) {
    CGRect bounds = bar.bounds;
    if (bounds.size.width < 50 || bounds.size.height < 30) return;
    NSArray *btns = HPBarButtons(bar, btnCls);
    if (btns.count == 0) return;
    UIView *capsule = objc_getAssociatedObject(bar, &kCapsuleKey);
    if (!capsule) {
        capsule = HPMakeCapsule();
        [bar insertSubview:capsule atIndex:0];
        objc_setAssociatedObject(bar, &kCapsuleKey, capsule, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [capsule release];
    }
    HPHideBarBackground(bar, btns);
    CGRect rowRect = CGRectNull;
    for (UIView *b in btns) {
        CGRect f = HPRectInBar(bar, b);
        rowRect = CGRectIsNull(rowRect) ? f : CGRectUnion(rowRect, f);
    }
    CGFloat capH = 58.0;
    CGFloat capX = MAX(10.0, rowRect.origin.x - 12);
    CGFloat capR = MIN(bounds.size.width - 10, CGRectGetMaxX(rowRect) + 12);
    CGFloat capY = CGRectGetMidY(rowRect) - capH / 2;
    if (capY < 2) capY = 2;
    if (capY + capH > bounds.size.height - 4) capY = bounds.size.height - 4 - capH;
    HPSetCapsuleFrame(capsule, CGRectMake(capX, capY, capR - capX, capH));
    for (UIView *b in btns) {
        UIView *top = b;
        while (top.superview && top.superview != bar) top = top.superview;
        if (top.superview == bar) [bar bringSubviewToFront:top];
    }
}

#pragma mark - Hook

static IMP gOrigSwiftLayout, gOrigSwiftUpdateBtn;
static IMP gOrigObjcLayout, gOrigObjcSetSel, gOrigObjcSetupSel, gOrigObjcReload;
static Class gSwiftBarCls, gObjcBarCls, gObjcBtnCls;

static void HP_SwiftBar_layoutSubviews(UIView *self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigSwiftLayout)(self, _cmd);
    HPLayoutSwiftBar(self, gSwiftBtnCls);
}
static void HP_SwiftBar_updateButton(UIView *self, SEL _cmd, UIView *btn, BOOL selected) {
    ((void (*)(id, SEL, id, BOOL))gOrigSwiftUpdateBtn)(self, _cmd, btn, selected);
    // 只催一次布局做程序切页同步，不再自记选中（单源在分段控件）
    if (selected) HPLayoutSwiftBar(self, gSwiftBtnCls);
}
static void HP_ObjcBar_layoutSubviews(UIView *self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigObjcLayout)(self, _cmd);
    HPLayoutObjcBar(self, gObjcBtnCls);
}
static void HP_ObjcBar_setSelectedIndex(UIView *self, SEL _cmd, NSInteger idx) {
    ((void (*)(id, SEL, NSInteger))gOrigObjcSetSel)(self, _cmd, idx);
    HPLayoutObjcBar(self, gObjcBtnCls);
}
static void HP_ObjcBar_setupSelectedIndex(UIView *self, SEL _cmd, NSInteger idx) {
    ((void (*)(id, SEL, NSInteger))gOrigObjcSetupSel)(self, _cmd, idx);
    HPLayoutObjcBar(self, gObjcBtnCls);
}
static void HP_ObjcBar_reload(UIView *self, SEL _cmd) {
    ((void (*)(id, SEL))gOrigObjcReload)(self, _cmd);
    HPLayoutObjcBar(self, gObjcBtnCls);
}

// 只换目标类自己覆写的方法：换继承来的 Method 等于全局替换父类实现（v48 didAddSubview 教训）
static IMP HPSwap(Class cls, SEL sel, IMP newImp) {
    if (!cls) return NULL;
    unsigned int n = 0;
    Method *list = class_copyMethodList(cls, &n);
    Method own = NULL;
    for (unsigned int i = 0; i < n; i++)
        if (method_getName(list[i]) == sel) { own = list[i]; break; }
    free(list);
    if (!own) { NSLog(@"[HPGlass] not-own %@ on %@, skip", NSStringFromSelector(sel), NSStringFromClass(cls)); return NULL; }
    return method_setImplementation(own, newImp);
}

static CGRect (*gOrigStatusBarFrame)(id, SEL) = NULL;
static CGRect HP_UIApp_statusBarFrame(id self, SEL _cmd) {
    UIApplication *app = (UIApplication *)self;
    for (UIScene *s in app.connectedScenes) {
        if ([s isKindOfClass:[UIWindowScene class]] &&
            s.activationState == UISceneActivationStateForegroundActive) {
            return ((UIWindowScene *)s).statusBarManager.statusBarFrame;
        }
    }
    CGRect orig = gOrigStatusBarFrame ? gOrigStatusBarFrame(self, _cmd) : CGRectZero;
    if (orig.size.height > 0) return orig;
    CGFloat h = (UIScreen.mainScreen.bounds.size.height >= 852) ? 59 : 44;
    return CGRectMake(0, 0, UIScreen.mainScreen.bounds.size.width, h);
}

static BOOL gInstalled = NO;
static void HPInstall(void) {
    if (!gOrigStatusBarFrame) {
        gOrigStatusBarFrame = (CGRect (*)(id, SEL))HPSwap([UIApplication class],
            @selector(statusBarFrame), (IMP)HP_UIApp_statusBarFrame);
    }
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
    NSLog(@"[HPGlass] v40 install: swiftBar=%@ swiftBtn=%@ objcBar=%@ installed=%d",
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
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ HPInstall(); });
}
@end
