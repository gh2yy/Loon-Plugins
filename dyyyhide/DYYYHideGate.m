#import <Foundation/Foundation.h>
#import <objc/runtime.h>

// 隐藏设置版闸门：只允许读取「隐藏设置」模块的开关。
// 以前在完整版里开过的其他模块开关（基本/界面/顶栏移除/增强/悬浮等）
// 即使还留在 NSUserDefaults 里，读出来也一律是关/空，不再生效。
// 不拦写入（装回原版时旧设置还在），不影响抖音自身 key。
static NSSet<NSString *> *DYYYHideGateAllowedKeys(void) {
    static NSSet<NSString *> *allowed = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
      allowed = [NSSet setWithArray:@[
        @"DYYYHideAntiAddictedNotice",
        @"DYYYHideAvatarBubble",
        @"DYYYHideAvatarButton",
        @"DYYYHideAvatarList",
        @"DYYYHideAvatarLive",
        @"DYYYHideAvatarRing",
        @"DYYYHideBack",
        @"DYYYHideBottomBg",
        @"DYYYHideBottomDot",
        @"DYYYHideBottomInteraction",
        @"DYYYHideBottomRelated",
        @"DYYYHideButton",
        @"DYYYHideCameraLocation",
        @"DYYYHideCancelMute",
        @"DYYYHideCellularAlert",
        @"DYYYHideChallengeStickers",
        @"DYYYHideChapterProgress",
        @"DYYYHideCollectButton",
        @"DYYYHideCollectLabel",
        @"DYYYHideComment",
        @"DYYYHideCommentButton",
        @"DYYYHideCommentDiscover",
        @"DYYYHideCommentLabel",
        @"DYYYHideCommentLongPressCopy",
        @"DYYYHideCommentLongPressDaily",
        @"DYYYHideCommentLongPressPictureSearch",
        @"DYYYHideCommentLongPressReport",
        @"DYYYHideCommentLongPressSaveImage",
        @"DYYYHideCommentLongPressSearch",
        @"DYYYHideCommentLongPressVideoReply",
        @"DYYYHideCommentShareToFriends",
        @"DYYYHideCommentTips",
        @"DYYYHideCommentViews",
        @"DYYYHideConcernCapsuleView",
        @"DYYYHideDanmuButton",
        @"DYYYHideDiscover",
        @"DYYYHideDotsIndicator",
        @"DYYYHideDoubleColumnEntry",
        @"DYYYHideEditTag",
        @"DYYYHideEnterLive",
        @"DYYYHideEntry",
        @"DYYYHideFamiliar",
        @"DYYYHideFeedAnchorContainer",
        @"DYYYHideFollowPromptView",
        @"DYYYHideFriendRecommend",
        @"DYYYHideFriendsButton",
        @"DYYYHideGiftPavilion",
        @"DYYYHideGongChuang",
        @"DYYYHideGradient",
        @"DYYYHideGroupComponent",
        @"DYYYHideGroupInputActionBar",
        @"DYYYHideGroupLiveIndicator",
        @"DYYYHideGroupShop",
        @"DYYYHideHisShop",
        @"DYYYHideHotSearch",
        @"DYYYHideHotspot",
        @"DYYYHideInteractionSearch",
        @"DYYYHideItemTag",
        @"DYYYHideKTVSongIndicator",
        @"DYYYHideKeyboardAI",
        @"DYYYHideLOTAnimationView",
        @"DYYYHideLeftSideBar",
        @"DYYYHideLikeButton",
        @"DYYYHideLikeLabel",
        @"DYYYHideLiveCapsuleView",
        @"DYYYHideLiveDanmaku",
        @"DYYYHideLiveDetail",
        @"DYYYHideLiveDiscovery",
        @"DYYYHideLiveGIF",
        @"DYYYHideLiveGoodsMsg",
        @"DYYYHideLiveHotMessage",
        @"DYYYHideLiveLikeAnimation",
        @"DYYYHideLivePlayground",
        @"DYYYHideLivePopup",
        @"DYYYHideLiveRoomClear",
        @"DYYYHideLiveRoomClose",
        @"DYYYHideLiveRoomFullscreen",
        @"DYYYHideLiveRoomMirroring",
        @"DYYYHideLiveView",
        @"DYYYHideLocation",
        @"DYYYHideMenuView",
        @"DYYYHideMessageButton",
        @"DYYYHideMessageTabRedPacket",
        @"DYYYHideMusicButton",
        @"DYYYHideMyButton",
        @"DYYYHideNearbyCapsuleView",
        @"DYYYHidePadTabBarElements",
        @"DYYYHidePanelItems",
        @"DYYYHidePauseVideoRelatedWord",
        @"DYYYHidePendantGroup",
        @"DYYYHidePlusButton",
        @"DYYYHidePopover",
        @"DYYYHidePostView",
        @"DYYYHidePrivateMessages",
        @"DYYYHidePushBanner",
        @"DYYYHideQuqishuiting",
        @"DYYYHideRecommendTips",
        @"DYYYHideReply",
        @"DYYYHideRightLabel",
        @"DYYYHideScancode",
        @"DYYYHideSearchBubble",
        @"DYYYHideSearchEntrance",
        @"DYYYHideSearchEntranceIndicator",
        @"DYYYHideSearchSame",
        @"DYYYHideShareButton",
        @"DYYYHideShareContentView",
        @"DYYYHideShareLabel",
        @"DYYYHideShopButton",
        @"DYYYHideSidebarDot",
        @"DYYYHideSidebarRecentApps",
        @"DYYYHideSidebarRecentUsers",
        @"DYYYHideStickerView",
        @"DYYYHideStoryProgressSlide",
        @"DYYYHideTemplateLabel",
        @"DYYYHideTemplatePlaylet",
        @"DYYYHideTemplateTags",
        @"DYYYHideTemplateVideo",
        @"DYYYHideTopBarBadge",
        @"DYYYHideTopBarLine",
        @"DYYYHideTouchView",
        @"DYYYRemoveEntry",
        @"DYYYSimplifyLongPressPanel",
        @"DYYYUserAgreementAccepted",
        @"DYYYDisableSettingsGesture",
        @"DYYYHideSettings",
        @"DYYY"
      ]];
    });
    return allowed;
}

static BOOL DYYYHideGateBlocked(NSString *key) {
    if (![key isKindOfClass:[NSString class]] || ![key hasPrefix:@"DYYY"]) {
        return NO;
    }
    return ![DYYYHideGateAllowedKeys() containsObject:key];
}

static BOOL (*orig_boolForKey)(id, SEL, NSString *);
static id (*orig_objectForKey)(id, SEL, NSString *);
static NSString *(*orig_stringForKey)(id, SEL, NSString *);
static float (*orig_floatForKey)(id, SEL, NSString *);
static double (*orig_doubleForKey)(id, SEL, NSString *);
static NSInteger (*orig_integerForKey)(id, SEL, NSString *);
static NSArray *(*orig_arrayForKey)(id, SEL, NSString *);
static NSDictionary *(*orig_dictionaryForKey)(id, SEL, NSString *);
static NSData *(*orig_dataForKey)(id, SEL, NSString *);
static NSURL *(*orig_URLForKey)(id, SEL, NSString *);

static BOOL gate_boolForKey(id self, SEL _cmd, NSString *key) {
    if (DYYYHideGateBlocked(key)) return NO;
    return orig_boolForKey(self, _cmd, key);
}
static id gate_objectForKey(id self, SEL _cmd, NSString *key) {
    if (DYYYHideGateBlocked(key)) return nil;
    return orig_objectForKey(self, _cmd, key);
}
static NSString *gate_stringForKey(id self, SEL _cmd, NSString *key) {
    if (DYYYHideGateBlocked(key)) return nil;
    return orig_stringForKey(self, _cmd, key);
}
static float gate_floatForKey(id self, SEL _cmd, NSString *key) {
    if (DYYYHideGateBlocked(key)) return 0;
    return orig_floatForKey(self, _cmd, key);
}
static double gate_doubleForKey(id self, SEL _cmd, NSString *key) {
    if (DYYYHideGateBlocked(key)) return 0;
    return orig_doubleForKey(self, _cmd, key);
}
static NSInteger gate_integerForKey(id self, SEL _cmd, NSString *key) {
    if (DYYYHideGateBlocked(key)) return 0;
    return orig_integerForKey(self, _cmd, key);
}
static NSArray *gate_arrayForKey(id self, SEL _cmd, NSString *key) {
    if (DYYYHideGateBlocked(key)) return nil;
    return orig_arrayForKey(self, _cmd, key);
}
static NSDictionary *gate_dictionaryForKey(id self, SEL _cmd, NSString *key) {
    if (DYYYHideGateBlocked(key)) return nil;
    return orig_dictionaryForKey(self, _cmd, key);
}
static NSData *gate_dataForKey(id self, SEL _cmd, NSString *key) {
    if (DYYYHideGateBlocked(key)) return nil;
    return orig_dataForKey(self, _cmd, key);
}
static NSURL *gate_URLForKey(id self, SEL _cmd, NSString *key) {
    if (DYYYHideGateBlocked(key)) return nil;
    return orig_URLForKey(self, _cmd, key);
}

__attribute__((constructor)) static void DYYYHideGateInstall(void) {
    Class cls = [NSUserDefaults class];
    struct { SEL sel; IMP gate; IMP *orig; } entries[] = {
        {@selector(boolForKey:), (IMP)gate_boolForKey, (IMP *)&orig_boolForKey},
        {@selector(objectForKey:), (IMP)gate_objectForKey, (IMP *)&orig_objectForKey},
        {@selector(stringForKey:), (IMP)gate_stringForKey, (IMP *)&orig_stringForKey},
        {@selector(floatForKey:), (IMP)gate_floatForKey, (IMP *)&orig_floatForKey},
        {@selector(doubleForKey:), (IMP)gate_doubleForKey, (IMP *)&orig_doubleForKey},
        {@selector(integerForKey:), (IMP)gate_integerForKey, (IMP *)&orig_integerForKey},
        {@selector(arrayForKey:), (IMP)gate_arrayForKey, (IMP *)&orig_arrayForKey},
        {@selector(dictionaryForKey:), (IMP)gate_dictionaryForKey, (IMP *)&orig_dictionaryForKey},
        {@selector(dataForKey:), (IMP)gate_dataForKey, (IMP *)&orig_dataForKey},
        {@selector(URLForKey:), (IMP)gate_URLForKey, (IMP *)&orig_URLForKey},
    };
    for (NSUInteger i = 0; i < sizeof(entries) / sizeof(entries[0]); i++) {
        Method m = class_getInstanceMethod(cls, entries[i].sel);
        if (m) {
            *entries[i].orig = method_setImplementation(m, entries[i].gate);
        }
    }
}
