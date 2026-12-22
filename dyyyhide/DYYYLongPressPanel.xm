#import "AwemeHeaders.h"

// Modern风格长按面板（新版UI）
%hook AWEModernLongPressPanelTableViewController
- (NSArray *)dataArray {
    // 检查是否开启精简模式
    BOOL simplifyPanel = DYYYGetBool(@"DYYYSimplifyLongPressPanel");

    NSArray *originalArray = %orig;
    if (!originalArray) {
        originalArray = @[];
    }

    // 如果开启精简模式，直接跳过原始面板处理，只返回自定义选项
    if (simplifyPanel) {
        originalArray = @[]; // 清空原始数组
    } else {
        // 获取需要隐藏的按钮设置（从文本输入框读取，逗号分隔）
        NSString *hidePanelItems = DYYYGetString(@"DYYYHidePanelItems");
        NSMutableSet<NSString *> *hideItemsLowerSet = [NSMutableSet set];

        if (hidePanelItems && hidePanelItems.length > 0) {
            // 支持中英文逗号分隔
            NSString *normalizedItems = [hidePanelItems stringByReplacingOccurrencesOfString:@"，" withString:@","];
            NSArray *items = [normalizedItems componentsSeparatedByString:@","];
            for (NSString *item in items) {
                NSString *trimmedItem = [item stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                if (trimmedItem.length > 0) {
                    [hideItemsLowerSet addObject:[trimmedItem lowercaseString]];
                }
            }
        }

        // 如果有需要隐藏的项目，才进行过滤
        if (hideItemsLowerSet.count > 0) {
            NSMutableArray *modifiedOriginalGroups = [NSMutableArray array];

            for (id group in originalArray) {
                if ([group isKindOfClass:%c(AWELongPressPanelViewGroupModel)]) {
                    AWELongPressPanelViewGroupModel *groupModel = (AWELongPressPanelViewGroupModel *)group;
                    NSMutableArray *filteredGroupArr = [NSMutableArray array];

                    for (id item in groupModel.groupArr) {
                        if ([item isKindOfClass:%c(AWELongPressPanelBaseViewModel)]) {
                            AWELongPressPanelBaseViewModel *viewModel = (AWELongPressPanelBaseViewModel *)item;
                            NSString *descString = viewModel.describeString;

                            BOOL shouldHide = NO;
                            if (descString && descString.length > 0) {
                                NSString *descLower = [descString lowercaseString];

                                // 精确匹配
                                if ([hideItemsLowerSet containsObject:descLower]) {
                                    shouldHide = YES;
                                } else {
                                    // 部分匹配
                                    for (NSString *hideItemLower in hideItemsLowerSet) {
                                        if ([descLower containsString:hideItemLower] || [hideItemLower containsString:descLower]) {
                                            shouldHide = YES;
                                            break;
                                        }
                                    }
                                }
                            }

                            if (!shouldHide) {
                                [filteredGroupArr addObject:item];
                            }
                        } else {
                            [filteredGroupArr addObject:item];
                        }
                    }

                    if (filteredGroupArr.count > 0) {
                        AWELongPressPanelViewGroupModel *filteredGroup = [[%c(AWELongPressPanelViewGroupModel) alloc] init];
                        filteredGroup.groupType = groupModel.groupType;
                        filteredGroup.isModern = groupModel.isModern;
                        filteredGroup.groupArr = filteredGroupArr;
                        [modifiedOriginalGroups addObject:filteredGroup];
                    }
                } else {
                    [modifiedOriginalGroups addObject:group];
                }
            }
            originalArray = modifiedOriginalGroups;
        }
    }
    return originalArray;
}
%end

// 经典风格长按面板
%hook AWELongPressPanelTableViewController
- (NSArray *)dataArray {
    NSArray *originalArray = %orig;
    if (!originalArray) {
        originalArray = @[];
    }
    if (!self.awemeModel.author.nickname) {
        return originalArray;
    }

    // 检查是否开启精简模式
    BOOL simplifyPanel = DYYYGetBool(@"DYYYSimplifyLongPressPanel");

    // 如果开启精简模式，直接跳过原始面板处理，只返回自定义选项
    if (simplifyPanel) {
        originalArray = @[]; // 清空原始数组
    } else {
        // 获取需要隐藏的按钮设置（从文本输入框读取，逗号分隔）
        NSString *hidePanelItems = DYYYGetString(@"DYYYHidePanelItems");
        NSMutableSet<NSString *> *hideItemsLowerSet = [NSMutableSet set];

        if (hidePanelItems && hidePanelItems.length > 0) {
            // 支持中英文逗号分隔
            NSString *normalizedItems = [hidePanelItems stringByReplacingOccurrencesOfString:@"，" withString:@","];
            NSArray *items = [normalizedItems componentsSeparatedByString:@","];
            for (NSString *item in items) {
                NSString *trimmedItem = [item stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                if (trimmedItem.length > 0) {
                    [hideItemsLowerSet addObject:[trimmedItem lowercaseString]];
                }
            }
        }

        // 如果有需要隐藏的项目，才进行过滤
        if (hideItemsLowerSet.count > 0) {
            NSMutableArray *modifiedOriginalGroups = [NSMutableArray array];

            for (id group in originalArray) {
                if ([group isKindOfClass:%c(AWELongPressPanelViewGroupModel)]) {
                    AWELongPressPanelViewGroupModel *groupModel = (AWELongPressPanelViewGroupModel *)group;
                    NSMutableArray *filteredGroupArr = [NSMutableArray array];

                    for (id item in groupModel.groupArr) {
                        if ([item isKindOfClass:%c(AWELongPressPanelBaseViewModel)]) {
                            AWELongPressPanelBaseViewModel *viewModel = (AWELongPressPanelBaseViewModel *)item;
                            NSString *descString = viewModel.describeString;

                            BOOL shouldHide = NO;
                            if (descString && descString.length > 0) {
                                NSString *descLower = [descString lowercaseString];

                                // 精确匹配
                                if ([hideItemsLowerSet containsObject:descLower]) {
                                    shouldHide = YES;
                                } else {
                                    // 部分匹配
                                    for (NSString *hideItemLower in hideItemsLowerSet) {
                                        if ([descLower containsString:hideItemLower] || [hideItemLower containsString:descLower]) {
                                            shouldHide = YES;
                                            break;
                                        }
                                    }
                                }
                            }

                            if (!shouldHide) {
                                [filteredGroupArr addObject:item];
                            }
                        } else {
                            [filteredGroupArr addObject:item];
                        }
                    }

                    if (filteredGroupArr.count > 0) {
                        AWELongPressPanelViewGroupModel *filteredGroup = [[%c(AWELongPressPanelViewGroupModel) alloc] init];
                        filteredGroup.groupType = groupModel.groupType;
                        filteredGroup.groupArr = filteredGroupArr;
                        [modifiedOriginalGroups addObject:filteredGroup];
                    }
                } else {
                    [modifiedOriginalGroups addObject:group];
                }
            }
            originalArray = modifiedOriginalGroups;
        }
    }
    return originalArray;
}
%end

// 隐藏评论分享功能（长按面板顶部"分享给朋友"横排）
// 旧版 AWEIMCommentShareUserHorizontal* 已移除，41.x 由 CommentLongPressPanelHorizonSectionController 承担（Swift 类，运行时绑定）。
%group DYYYHideShareToFriendsGroup
%hook DYYYLPShareHorizonSection

- (CGSize)sizeForItemAtIndex:(NSInteger)index model:(id)model collectionViewSize:(CGSize)size {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"DYYYHideCommentShareToFriends"]) {
        return CGSizeZero;
    }
    return %orig;
}

- (void)configCell:(id)cell index:(NSInteger)index model:(id)model {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"DYYYHideCommentShareToFriends"]) {
        return;
    }
    %orig;
}

%end
%end

%ctor {
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"DYYYUserAgreementAccepted"]) {
        %init;
    }
}

// 评论长按面板：逐 Element 命中 -elementShouldShow（数据层），

// 替代旧版对 CommentLongPressPanelNormalSectionViewModel 的 setModelsArray: 过滤（该类在 41.x 已改名/移除）。

%group DYYYHideLPForwardGroup
%hook DYYYLPForwardElement
- (BOOL)elementShouldShow {
    if (DYYYGetBool(@"DYYYHideCommentLongPressDaily")) {
        return NO;
    }
    return %orig;
}
%end
%end

%group DYYYHideLPCopyGroup
%hook DYYYLPCopyElement
- (BOOL)elementShouldShow {
    if (DYYYGetBool(@"DYYYHideCommentLongPressCopy")) {
        return NO;
    }
    return %orig;
}
%end
%end

%group DYYYHideLPSaveImageGroup
%hook DYYYLPSaveImageElement
- (BOOL)elementShouldShow {
    if (DYYYGetBool(@"DYYYHideCommentLongPressSaveImage")) {
        return NO;
    }
    return %orig;
}
%end
%end

%group DYYYHideLPReportGroup
%hook DYYYLPReportElement
- (BOOL)elementShouldShow {
    if (DYYYGetBool(@"DYYYHideCommentLongPressReport")) {
        return NO;
    }
    return %orig;
}
%end
%end

%group DYYYHideLPVideoReplyGroup
%hook DYYYLPVideoReplyElement
- (BOOL)elementShouldShow {
    if (DYYYGetBool(@"DYYYHideCommentLongPressVideoReply")) {
        return NO;
    }
    return %orig;
}
%end
%end

%group DYYYHideLPPictureSearchGroup
%hook DYYYLPPictureSearchElement
- (BOOL)elementShouldShow {
    if (DYYYGetBool(@"DYYYHideCommentLongPressPictureSearch")) {
        return NO;
    }
    return %orig;
}
%end
%end

%group DYYYHideLPSearchGroup
%hook DYYYLPSearchElement
- (BOOL)elementShouldShow {
    if (DYYYGetBool(@"DYYYHideCommentLongPressSearch")) {
        return NO;
    }
    return %orig;
}
%end
%end

%ctor {
    Class shareHorizon = objc_getClass("AWECommentLongPressPanelSwiftImpl.CommentLongPressPanelHorizonSectionController");
    if (shareHorizon) {
        %init(DYYYHideShareToFriendsGroup, DYYYLPShareHorizonSection = shareHorizon);
    }

    Class c;
    if ((c = objc_getClass("AWECommentIMSwiftImpl.CommentLongPressPanelForwardElement"))) {
        %init(DYYYHideLPForwardGroup, DYYYLPForwardElement = c);
    }
    if ((c = objc_getClass("AWECommentLongPressPanelSwiftImpl.CommentLongPressPanelCopyElement"))) {
        %init(DYYYHideLPCopyGroup, DYYYLPCopyElement = c);
    }
    if ((c = objc_getClass("AWECommentLongPressPanelSwiftImpl.CommentLongPressPanelSaveImageElement"))) {
        %init(DYYYHideLPSaveImageGroup, DYYYLPSaveImageElement = c);
    }
    if ((c = objc_getClass("AWECommentLongPressPanelSwiftImpl.CommentLongPressPanelReportElement"))) {
        %init(DYYYHideLPReportGroup, DYYYLPReportElement = c);
    }
    if ((c = objc_getClass("AWECommentStudioSwiftImpl.CommentLongPressPanelVideoReplyElement"))) {
        %init(DYYYHideLPVideoReplyGroup, DYYYLPVideoReplyElement = c);
    }
    if ((c = objc_getClass("AWECommentSearchSwiftImpl.CommentLongPressPanelPictureSearchElement"))) {
        %init(DYYYHideLPPictureSearchGroup, DYYYLPPictureSearchElement = c);
    }
    if ((c = objc_getClass("AWECommentSearchSwiftImpl.CommentLongPressPanelSearchElement"))) {
        %init(DYYYHideLPSearchGroup, DYYYLPSearchElement = c);
    }
}
