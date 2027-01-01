#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dispatch/dispatch.h>
#import <string.h>
#import <mach-o/dyld.h>


#define TK_NATIVE 0 // 1 = native tab bar test, 0 = custom capsule

static void TKLog(NSString *s) {
    static NSString *p; static int n;
    if (!p) p = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/tkglass.log"];
    if ((n++ & 31) == 0) {
        NSDictionary *at = [[NSFileManager defaultManager] attributesOfItemAtPath:p error:nil];
        if ([at[NSFileSize] unsignedLongLongValue] > 512 * 1024)
            [[NSFileManager defaultManager] removeItemAtPath:p error:nil];
    }
    NSFileHandle *h = [NSFileHandle fileHandleForWritingAtPath:p];
    if (!h) { [[NSFileManager defaultManager] createFileAtPath:p contents:nil attributes:nil];
              h = [NSFileHandle fileHandleForWritingAtPath:p]; }
    [h seekToEndOfFile];
    s = [NSString stringWithFormat:@"%.3f %@", NSProcessInfo.processInfo.systemUptime, s];
    [h writeData:[[s stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding]];
    [h closeFile];
}
#import <sqlite3.h>
size_t ZSTD_decompress(void *, size_t, const void *, size_t);
unsigned long long ZSTD_getFrameContentSize(const void *, size_t);
unsigned ZSTD_isError(size_t);
static BOOL yesIMP(id self, SEL sel) { return YES; }
// Compatibility: never method_setImplementation an inherited method (that
// rewrites the superclass for the whole app). Override on the subclass instead.
static BOOL TKOwnsMethod(Class cls, SEL sel) {
    unsigned int n = 0; Method *ms = class_copyMethodList(cls, &n); BOOL own = NO;
    for (unsigned int i = 0; i < n; i++) if (method_getName(ms[i]) == sel) { own = YES; break; }
    if (ms) free(ms); return own;
}
static BOOL TKHookMethod(Class cls, SEL sel, IMP imp, IMP *origOut) {
    if (!cls) return NO;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return NO;
    if (method_getImplementation(m) == imp) return YES; // already hooked via superclass
    if (origOut) *origOut = method_getImplementation(m);
    if (TKOwnsMethod(cls, sel)) { method_setImplementation(m, imp); return YES; }
    return class_addMethod(cls, sel, imp, method_getTypeEncoding(m));
}
static id TKMakeGlassEffect(void) {
    static Class gc; static SEL make, inter;
    if (!gc) { gc = NSClassFromString(@"UIGlassEffect"); make = NSSelectorFromString(@"effectWithStyle:"); inter = NSSelectorFromString(@"setInteractive:"); }
    if (!make) return nil;
    if (!gc || ![gc respondsToSelector:make]) return nil;
    id eff = nil;
    @try { eff = ((id (*)(id,SEL,NSInteger))objc_msgSend)(gc, make, 1); } @catch (__unused NSException *e) { return nil; }
    if (!eff) return nil;
    @try { if ([eff respondsToSelector:inter]) [eff setValue:@YES forKey:@"interactive"]; } @catch (__unused NSException *e) {}
    return eff;
}
// Bisect only. TKOffKey = one forced DB key to write as NO; @"" = all on.
static NSString * const TKOffKey = @"";
#define TK_TUX_OFF 1 // 1 = do not force TUXExperiments
static NSData *TKPatchBlock(NSData *data) {
    NSData *plist = data;
    if (data.length > 8 && memcmp(data.bytes, "ttzip", 5) == 0) {
        NSData *frame = [data subdataWithRange:NSMakeRange(6, data.length - 6)];
        unsigned long long size = ZSTD_getFrameContentSize(frame.bytes, frame.length);
        if (size <= 16 || size > 128*1024*1024) return nil;
        NSMutableData *out = [NSMutableData dataWithLength:(NSUInteger)size];
        size_t r = ZSTD_decompress(out.mutableBytes, out.length, frame.bytes, frame.length);
        if (ZSTD_isError(r) || r != size) return nil;
        plist = out;
    }
    id obj = nil;
    @try { obj = [NSKeyedUnarchiver unarchivedObjectOfClasses:[NSSet setWithObjects:NSDictionary.class, NSArray.class, NSString.class, NSNumber.class, NSData.class, NSDate.class, NSNull.class, nil] fromData:plist error:nil]; } @catch (__unused NSException *e) {}
    if (![obj isKindOfClass:NSDictionary.class]) return nil;
    NSMutableDictionary *m = [obj mutableCopy];
    for (NSString *k in @[@"ttk_tabbar_liquid_glass_enabled",
        @"ttk_tabbar_non_fullscreen_liquid_glass_enabled",
        @"ttk_tabbar_fold_screen_liquid_glass_enabled",
        @"ttk_tabbar_liquid_glass_deferred_page_switch_enabled",
        @"ttk_tabbar_liquid_glass_fix",
        @"ttk_tabbar_liquid_glass_plus_button_size_fix",
        @"ttk_tabbar_liquid_glass_launch_opt",
        @"uses_liquid_glass_tabbar",@"is_liquid_glass_tabbar",
        @"is_liquid_glass_tab_bar_allowed",@"tux_liquid_glass_enabled",
        @"enable_big_card_liquid_glass",@"feed_standard_button_enable_liquid_glass",
        @"feed_tag_liquid_glass_enabled",@"inbox_liquid_glass_loadmore_inset_fix",
        @"ec_mix_mall_liquid_glass_enabled",@"ec_pdp_store_v2_enable_liquid_glass",
        @"live_ec_prompt_card_liquid_glass",@"result_liquid_glass_enabled",
        @"social_iap_liquid_glass_enable",@"social_iap_liquid_glass_interactive_enable",
        @"story_fix_viewerlist_relation_button_liquid_glass",
        @"story_guide_card_like_liquid_glass",@"story_liquid_glass_image_bottom_blur",
        @"story_liquid_glass_video_bottom_placeholder",
        @"studio_music_detail_bottom_button_liquid_glass",
        @"studio_text_editor_adapt_liquid_glass",@"ug_feed_card_liquid_glass_enable",
        @"should_survey_use_liquid_glass",@"enable_liquid_glass_smaller_450",
        @"inbox_bubble_arrow_align_liquid_glass_slot_enable",@"is_liquid_glass_tabbar_equal"])
        m[k] = @YES;
    NSMutableDictionary *cfg = [@{
        @"ttk_tabbar_liquid_glass_enabled": @YES,
        @"ttk_tabbar_liquid_glass_regular_layout_enabled": @YES,
        @"ttk_tabbar_liquid_glass_show_titles": @YES,
        @"ttk_tabbar_liquid_glass_scale_on_scroll": @YES,
        @"ttk_tabbar_non_fullscreen_liquid_glass_enabled": @YES,
        @"ttk_tabbar_fold_screen_liquid_glass_enabled": @YES,
        @"ttk_tabbar_liquid_glass_full_bar_background_tabs": @[],
    } mutableCopy];
    if (TKOffKey.length) {
        if (m[TKOffKey]) m[TKOffKey] = @NO;
        if (cfg[TKOffKey]) cfg[TKOffKey] = @NO;
    }
    m[@"ttk_tabbar_liquid_glass_config"] = cfg;
    if ([m isEqualToDictionary:obj]) return [NSData data]; // unchanged: skip rewrite
    NSData *out = [NSKeyedArchiver archivedDataWithRootObject:[NSDictionary dictionaryWithDictionary:m]
                                        requiringSecureCoding:NO error:nil];
    return out.length > 16 ? out : nil;
}
static void TKPatchABDatabase(void) {
    // skip when already patched and db unchanged (cold-start cost)
    NSString *dbPath0 = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/AWEStorage/UnifyStorage.sqlite"];
    NSDictionary *attrs = [NSFileManager.defaultManager attributesOfItemAtPath:dbPath0 error:nil];
    NSString *stamp = [NSString stringWithFormat:@"%@-%@-%@", attrs[NSFileModificationDate], attrs[NSFileSize], TKOffKey];
    if ([[NSUserDefaults.standardUserDefaults stringForKey:@"TKGlassDBStamp"] isEqualToString:stamp]) return;
    NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/AWEStorage/UnifyStorage.sqlite"];
    sqlite3 *db = NULL;
    if (sqlite3_open_v2(path.UTF8String, &db, SQLITE_OPEN_READWRITE, NULL) != SQLITE_OK) {
        TKLog(@"db open fail"); if (db) sqlite3_close(db); return;
    }
    sqlite3_busy_timeout(db, 3000);
    NSArray *rows = @[@"com.aweme.abtestManager.persistDataKey",
        @"aweme.snssdk.com.v1.settings",
        @"com.aweme.TTKLibraCommonManager.groupData",
        @"com.aweme.abtestManager.persistDataKey.launcing"];
    char *err = NULL;
    BOOL triggersDropped = NO;
    int patched = 0;
    for (NSString *key in rows) {
        sqlite3_stmt *st = NULL;
        if (sqlite3_prepare_v2(db, "SELECT DATA FROM UNIFYTABLE WHERE DOMAIN=?1 AND KEY=?2", -1, &st, NULL) != SQLITE_OK) continue;
        sqlite3_bind_text(st, 1, "com.aweme.AWEStorage.foundation", -1, SQLITE_TRANSIENT);
        sqlite3_bind_text(st, 2, key.UTF8String, -1, SQLITE_TRANSIENT);
        NSData *data = nil;
        if (sqlite3_step(st) == SQLITE_ROW) {
            int n = sqlite3_column_bytes(st, 0);
            const void *blob = sqlite3_column_blob(st, 0);
            if (n > 0 && blob) data = [NSData dataWithBytes:blob length:n];
        }
        sqlite3_finalize(st);
        if (!data) { TKLog([NSString stringWithFormat:@"db row missing %@", key]); continue; }
        // already patched: skip rewrite (helper checks enabled state first)
        NSData *probe = TKPatchBlock(data);
        if (!probe) { TKLog([NSString stringWithFormat:@"db patch fail %@", key]); continue; }
        if (!probe.length) continue; // already patched: no rewrite, triggers stay up
        NSString *bdir = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/TKGlassBackup"];
        NSString *bpath = [bdir stringByAppendingPathComponent:[key stringByAppendingString:@".orig"]];
        if (![NSFileManager.defaultManager fileExistsAtPath:bpath]) {
            [NSFileManager.defaultManager createDirectoryAtPath:bdir withIntermediateDirectories:YES attributes:nil error:nil];
            [data writeToFile:bpath atomically:YES];
        }
        NSData *target = probe;
        if (!triggersDropped) {
            sqlite3_exec(db, "DROP TRIGGER IF EXISTS lg_lock_ins;DROP TRIGGER IF EXISTS lg_lock_upd;DROP TRIGGER IF EXISTS lg_lock_del;", NULL, NULL, &err);
            triggersDropped = YES;
        }
        sqlite3_stmt *up = NULL;
        if (sqlite3_prepare_v2(db, "UPDATE UNIFYTABLE SET DATA=?1 WHERE DOMAIN=?2 AND KEY=?3", -1, &up, NULL) != SQLITE_OK) continue;
        sqlite3_bind_blob(up, 1, target.bytes, (int)target.length, SQLITE_TRANSIENT);
        sqlite3_bind_text(up, 2, "com.aweme.AWEStorage.foundation", -1, SQLITE_TRANSIENT);
        sqlite3_bind_text(up, 3, key.UTF8String, -1, SQLITE_TRANSIENT);
        if (sqlite3_step(up) == SQLITE_DONE && sqlite3_changes(db) > 0) patched++;
        sqlite3_finalize(up);
    }
    NSString *keys = @"'com.aweme.abtestManager.persistDataKey','aweme.snssdk.com.v1.settings','com.aweme.TTKLibraCommonManager.groupData','com.aweme.abtestManager.persistDataKey.launcing'";
    NSString *sql = [NSString stringWithFormat:
        @"CREATE TRIGGER IF NOT EXISTS lg_lock_ins BEFORE INSERT ON UNIFYTABLE WHEN NEW.DOMAIN='com.aweme.AWEStorage.foundation' AND NEW.KEY IN (%@) BEGIN SELECT RAISE(IGNORE); END;"
        @"CREATE TRIGGER IF NOT EXISTS lg_lock_upd BEFORE UPDATE ON UNIFYTABLE WHEN OLD.DOMAIN='com.aweme.AWEStorage.foundation' AND OLD.KEY IN (%@) BEGIN SELECT RAISE(IGNORE); END;"
        @"CREATE TRIGGER IF NOT EXISTS lg_lock_del BEFORE DELETE ON UNIFYTABLE WHEN OLD.DOMAIN='com.aweme.AWEStorage.foundation' AND OLD.KEY IN (%@) BEGIN SELECT RAISE(IGNORE); END;",
        keys, keys, keys];
    if (triggersDropped) {
        sqlite3_exec(db, sql.UTF8String, NULL, NULL, &err);
        sqlite3_wal_checkpoint_v2(db, NULL, SQLITE_CHECKPOINT_TRUNCATE, NULL, NULL);
    }
    sqlite3_close(db);
    TKLog([NSString stringWithFormat:@"db patched %d", patched]);
    NSDictionary *a2 = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
    [NSUserDefaults.standardUserDefaults setObject:[NSString stringWithFormat:@"%@-%@-%@", a2[NSFileModificationDate], a2[NSFileSize], TKOffKey] forKey:@"TKGlassDBStamp"];
}

// Capsule host spans the full window width; its empty areas must not
// swallow touches meant for the video / description underneath.
@interface TKGlassHostView : UIView
@end
@implementation TKGlassHostView
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (self.hidden || self.alpha <= 0.01 || !self.userInteractionEnabled) return nil;
    for (UIView *sub in [self.subviews reverseObjectEnumerator]) {
        CGPoint p = [self convertPoint:point toView:sub];
        UIView *hit = [sub hitTest:p withEvent:event];
        if (hit) return hit;
    }
    return nil;
}
@end
static UIView *gOrigBar;
static UIView *gCapsule;
static UIView *gNativePlus;
static BOOL gBarWantsVisible = YES;
static CGFloat gBarWantsAlpha = 1;
static BOOL gPanelOpen, gPushed;
static BOOL gBarVisTrusted; // trust barVis=0 only after seeing barVis=1 (cold-start false 0) // TikTok's intent; the native bar itself stays at 0
static UITabBar *gOurTabBar;
static UIImageView *gPlusIcon;
static UIView *gPlusView;
static BOOL gInkLight = YES; // YES = white ink (dark page), NO = black ink (light page)
static BOOL gSampledLight = YES, gHasSample = NO; // captured before bar 1 is dismantled
static NSTimeInterval gSampleAt, gInkFlipAt;
static NSString *gSampledBadge;
static NSArray *gIconNames;
static void TKTabTap(UIButton *b) {
    TKLog([NSString stringWithFormat:@"tap %ld", (long)b.tag]);
    if (b.tag == 99) {
        // plus is an action, not a tab: forward to native AWETabBarPlusButton
        NSMutableArray *stack = [NSMutableArray array];
        if (gNativePlus) [stack addObject:gNativePlus];
        UIWindow *w0 = gCapsule.window;
        if (w0) [stack addObject:w0];
        while (stack.count) {
            UIView *v = stack.lastObject; [stack removeLastObject];
            if ([NSStringFromClass(v.class) containsString:@"PlusButton"]) {
                TKLog([NSString stringWithFormat:@"plus forward %@", v.class]);
                if ([v isKindOfClass:UIControl.class]) [(UIControl *)v sendActionsForControlEvents:UIControlEventTouchUpInside];
                for (UIGestureRecognizer *g in v.gestureRecognizers)
                    if ([g isKindOfClass:UITapGestureRecognizer.class]) {
                        NSArray *tgts = nil; @try { tgts = [g valueForKey:@"targets"]; } @catch (__unused NSException *e) {}
                        for (id target in tgts ?: @[]) {
                            id t = [target valueForKey:@"target"];
                            SEL a = NSSelectorFromString([target valueForKey:@"action"] ?: @"");
                            if (t && a && [t respondsToSelector:a]) ((void (*)(id,SEL,id))objc_msgSend)(t, a, g);
                        }
                    }
                return;
            }
            [stack addObjectsFromArray:v.subviews];
        }
        TKLog(@"plus button not found");
        return;
    }
    UIResponder *r = gOrigBar;
    while (r) {
        if ([r isKindOfClass:UITabBarController.class]) {
            ((UITabBarController *)r).selectedIndex = b.tag;
            TKLog([NSString stringWithFormat:@"tab via controller %ld", (long)b.tag]);
            return;
        }
        r = r.nextResponder;
    }
    // walk view controllers in window
    UIWindow *win = gCapsule.window;
    NSMutableArray *stack = [NSMutableArray array];
    if (win.rootViewController) [stack addObject:win.rootViewController];
    while (stack.count) {
        UIViewController *vc = stack.lastObject; [stack removeLastObject];
        if ([vc isKindOfClass:UITabBarController.class]) {
            ((UITabBarController *)vc).selectedIndex = b.tag;
            TKLog([NSString stringWithFormat:@"tab via vc walk %ld", (long)b.tag]);
            return;
        }
        [stack addObjectsFromArray:vc.childViewControllers];
        if (vc.presentedViewController) [stack addObject:vc.presentedViewController];
    }
    NSArray *items = nil;
    for (UIView *v in gOrigBar.subviews) {
        if (v.subviews.count >= 4) { items = v.subviews; break; }
    }
    if (!items) items = gOrigBar.subviews;
    NSMutableArray *tappable = [NSMutableArray array];
    for (UIView *v in items) if (v.bounds.size.width > 30) [tappable addObject:v];
    if (b.tag < (NSInteger)tappable.count) {
        UIView *item = tappable[b.tag];
        for (UIGestureRecognizer *g in item.gestureRecognizers)
            if ([g isKindOfClass:UITapGestureRecognizer.class]) {
                // trigger via target-action
                NSArray *tgts = nil; @try { tgts = [g valueForKey:@"targets"]; } @catch (__unused NSException *e) {}
                        for (id target in tgts ?: @[]) {
                    id t = [target valueForKey:@"target"];
                    SEL a = NSSelectorFromString([target valueForKey:@"action"] ?: @"");
                    if (t && a && [t respondsToSelector:a])
                        ((void (*)(id,SEL,id))objc_msgSend)(t, a, g);
                }
            }
        if ([item isKindOfClass:UIControl.class])
            [(UIControl *)item sendActionsForControlEvents:UIControlEventTouchUpInside];
        // fallback: simulate touch at item center via hit test on window
        CGPoint c = [item convertPoint:CGPointMake(item.bounds.size.width/2, item.bounds.size.height/2) toView:nil];
        TKLog([NSString stringWithFormat:@"tab tap %ld center %@", (long)b.tag, NSStringFromCGPoint(c)]);
    }
}
static UIView *TKFindTabBar(UIView *v, int depth) {
    NSString *cn = NSStringFromClass(v.class);
    if ([cn isEqualToString:@"TTKTabBar"] && v.bounds.size.width > 300)
        return v;
    if (depth <= 0) return nil;
    for (UIView *s in v.subviews) { UIView *r = TKFindTabBar(s, depth-1); if (r) return r; }
    return nil;
}

static BOOL gPlatterDirty;
static void TKApplyPlatterGlass(void) {
    BOOL dirty = gPlatterDirty;
    Class gc = NSClassFromString(@"UIGlassEffect");
    if (!gc || !gOurTabBar) return; // no glass class: leave system material
    gPlatterDirty = NO;
    NSMutableArray *stack = [NSMutableArray arrayWithObject:gOurTabBar];
    while (stack.count) {
        UIView *v = stack.lastObject; [stack removeLastObject];
        if (strstr(class_getName(v.class), "TabBarPlatterView")) { // runtime name is mangled, exact lookup misses
            // one glass layer like the plus circle: platter subtree effect
            // views get the same effect, backgrounds cleared; lens/selection/
            // badge subtrees pruned whole so push and badge keep system render
            NSMutableArray *sub = [NSMutableArray arrayWithObject:v];
            BOOL changed = NO;
            while (sub.count) {
                UIView *x = sub.lastObject; [sub removeLastObject];
                const char *cn = class_getName(x.class);
                if (x != v && (strstr(cn, "Lens") || strstr(cn, "Selection") ||
                               strstr(cn, "Selected") || strstr(cn, "Badge") ||
                               strstr(cn, "Indicator") || strstr(cn, "Highlight")))
                    continue; // prune: do not descend
                if (x.backgroundColor && ![x.backgroundColor isEqual:UIColor.clearColor]) {
                    x.backgroundColor = UIColor.clearColor; changed = YES;
                }
                if (x.layer.backgroundColor && !CGColorEqualToColor(x.layer.backgroundColor, UIColor.clearColor.CGColor)) { x.layer.backgroundColor = UIColor.clearColor.CGColor; changed = YES; }
                // system glass may be regular/dark; force clear style once per view
                static const void *kClearKey = &kClearKey;
                if (!objc_getAssociatedObject(x, kClearKey)) {
                    if ([x isKindOfClass:UIVisualEffectView.class]) {
                        id eff = TKMakeGlassEffect();
                        if (eff) @try { ((UIVisualEffectView *)x).effect = eff; changed = YES;
                            objc_setAssociatedObject(x, kClearKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); } @catch (__unused NSException *e) {}
                    } else if (x == v && [x respondsToSelector:NSSelectorFromString(@"setGlassEffect:")]) {
                        id eff = TKMakeGlassEffect();
                        if (eff) @try { [x setValue:eff forKey:@"glassEffect"]; changed = YES; } @catch (__unused NSException *e) {}
                        objc_setAssociatedObject(x, kClearKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC); // mark even on failure: no 10Hz retry
                    }
                }
                [sub addObjectsFromArray:x.subviews];
            }
            { static NSTimeInterval lastLog; NSTimeInterval nowL = CACurrentMediaTime();
              if ((changed || dirty) && nowL - lastLog > 5) { lastLog = nowL; TKLog([NSString stringWithFormat:@"platter glass clear changed=%d dirty=%d", changed, dirty]); } } // changes only, throttled
            continue; // platter subtree handled, do not rescan via outer stack
        }
        [stack addObjectsFromArray:v.subviews];
    }
}
// align plus center to the measured platter center, not assumed geometry
static void TKAlignPlus(void) {
    if (!gOurTabBar || !gPlusView || !gCapsule) return;
    NSMutableArray *stack = [NSMutableArray arrayWithObject:gOurTabBar];
    while (stack.count) {
        UIView *v = stack.lastObject; [stack removeLastObject];
        const char *cn = class_getName(v.class);
        if (strstr(cn, "TabBarPlatterView") && !strstr(cn, "Item") && v.bounds.size.height > 40) {
            CGRect r = [v convertRect:v.bounds toView:gCapsule];
            CGFloat cy = CGRectGetMidY(r);
            if (fabs(gPlusView.center.y - cy) > 0.5) {
                CGPoint c = gPlusView.center; c.y = cy; gPlusView.center = c;
                static int n; if (n++ < 6) TKLog([NSString stringWithFormat:@"plus align platter %@ cy=%.1f", NSStringFromCGRect(r), cy]);
            }
            return;
        }
        [stack addObjectsFromArray:v.subviews];
    }
}
static void TKStyleNativeBar(UIView *bar);
static void TKInstallCapsule(void);
static IMP gOrigBarLayoutIMP;
static BOOL gInInstall;
static void TKBarLayout(id self, SEL _cmd) {
    if (((UIView *)self).bounds.size.width <= 300) { ((void (*)(id,SEL))gOrigBarLayoutIMP)(self, _cmd); return; }
    TKStyleNativeBar(self); // dismantle bar 1 before it can render a frame
    ((void (*)(id,SEL))gOrigBarLayoutIMP)(self, _cmd);
    TKStyleNativeBar(self);
    if (gInInstall) return;
    gInInstall = YES;
    TKInstallCapsule();
    TKApplyPlatterGlass();
    gInInstall = NO;
}
static IMP gOrigDidMoveIMP;
static void TKBarDidMove(id self, SEL _cmd) {
    if (gOrigDidMoveIMP) ((void (*)(id,SEL))gOrigDidMoveIMP)(self, _cmd);
    // same width guard as layout/snapshot/setHidden: a narrow TTKTabBar
    // instance is not the main bar and must not be dismantled
    if (((UIView *)self).bounds.size.width > 300) TKStyleNativeBar(self);
}
static IMP gOrigSnapshotIMP;
static id TKBarSnapshot(id self, SEL _cmd, BOOL after) {
    if (((UIView *)self).bounds.size.width <= 300) return ((id (*)(id,SEL,BOOL))gOrigSnapshotIMP)(self, _cmd, after);
    // bar 1 snapshot always transparent: bar 2 itself stays on screen
    UIView *empty = [[UIView alloc] initWithFrame:((UIView *)self).frame];
    empty.backgroundColor = UIColor.clearColor;
    empty.opaque = NO;
    empty.userInteractionEnabled = NO;
    return empty;
}
static IMP gOrigResizableSnapshotIMP;
static id TKBarResizableSnapshot(id self, SEL _cmd, CGRect rect, BOOL after, UIEdgeInsets insets) {
    if (((UIView *)self).bounds.size.width <= 300)
        return ((id (*)(id,SEL,CGRect,BOOL,UIEdgeInsets))gOrigResizableSnapshotIMP)(self, _cmd, rect, after, insets);
    UIView *empty = [[UIView alloc] initWithFrame:rect];
    empty.backgroundColor = UIColor.clearColor;
    empty.opaque = NO;
    empty.userInteractionEnabled = NO;
    return empty;
}
// TikTok also snapshots the tab bar outside snapshotViewAfterScreenUpdates:
// (TTKTransitionTabBarSnapshotHelper / TTKCommentTarBarController, found in
// the 47.9.0 binary). A cached snapshot taken that way bypasses the hook
// above and flashes the labelled native bar on comment close. Neutralise
// those paths too, but always run the original first so visibility restore
// logic still happens; only the snapshot view itself is removed/replaced.
static void TKRemoveSnapshotViews(id owner) {
    for (NSString *key in @[@"tabbarSnapshot", @"snapshotTabbar", @"tabBarSnapshot",
                            @"tabBarSnapshotView", @"tabbarSnapShotView", @"storyTabbarSnapshotView"]) {
        id v = nil;
        @try { v = [owner valueForKey:key]; } @catch (__unused NSException *e) { continue; }
        if ([v isKindOfClass:UIView.class] && ((UIView *)v).tag != 777001) {
            ((UIView *)v).hidden = YES;
            ((UIView *)v).alpha = 0;
            [(UIView *)v removeFromSuperview];
        }
    }
}
static IMP gOrigShowSnapshotIMP;
static void TKShowTabBarSnapshot(id self, SEL _cmd) {
    ((void (*)(id,SEL))gOrigShowSnapshotIMP)(self, _cmd);
    TKRemoveSnapshotViews(self);
}
static IMP gOrigShowSnapshotDismissIMP;
static void TKShowTabBarSnapshotDismiss(id self, SEL _cmd) {
    ((void (*)(id,SEL))gOrigShowSnapshotDismissIMP)(self, _cmd);
    TKRemoveSnapshotViews(self);
}
static IMP gOrigSnapshotVisibleIMP;
static id TKSnapshotVisibleTabBar(id self, SEL _cmd, id arg) {
    id r = ((id (*)(id,SEL,id))gOrigSnapshotVisibleIMP)(self, _cmd, arg);
    if ([r isKindOfClass:UIView.class] && ((UIView *)r).tag != 777001) {
        UIView *empty = [[UIView alloc] initWithFrame:((UIView *)r).frame];
        empty.backgroundColor = UIColor.clearColor;
        empty.opaque = NO;
        empty.userInteractionEnabled = NO;
        return empty;
    }
    return r;
}
static void TKHookSnapshotHelpers(void) {
    if (TK_NATIVE) return;
    static BOOL doneController, doneHelper;
    if (!doneController) {
        Class c = objc_getClass("TTKCommentTarBarController");
        if (c) {
            BOOL ok = YES;
            if (class_getInstanceMethod(c, NSSelectorFromString(@"showTabBarSnapshot")))
                ok = TKHookMethod(c, NSSelectorFromString(@"showTabBarSnapshot"),
                                  (IMP)TKShowTabBarSnapshot, &gOrigShowSnapshotIMP) && ok;
            if (class_getInstanceMethod(c, NSSelectorFromString(@"showTabbarSnapshotBeforeDismiss")))
                ok = TKHookMethod(c, NSSelectorFromString(@"showTabbarSnapshotBeforeDismiss"),
                                  (IMP)TKShowTabBarSnapshotDismiss, &gOrigShowSnapshotDismissIMP) && ok;
            doneController = ok;
        }
    }
    if (!doneHelper) {
        Class c = objc_getClass("TTKTransitionTabBarSnapshotHelper");
        if (c) {
            SEL s = NSSelectorFromString(@"snapshotVisibleTabBarFor:");
            if (class_getInstanceMethod(c, s))
                doneHelper = TKHookMethod(c, s, (IMP)TKSnapshotVisibleTabBar, &gOrigSnapshotVisibleIMP);
            else if (class_getClassMethod(c, s))
                doneHelper = TKHookMethod(object_getClass(c), s, (IMP)TKSnapshotVisibleTabBar, &gOrigSnapshotVisibleIMP);
            else
                doneHelper = YES; // selector gone in this version; nothing to hook
        }
    }
}
static IMP gOrigSetHiddenIMP;
static void TKBarSetHidden(id self, SEL _cmd, BOOL hidden) {
    if (((UIView *)self).bounds.size.width > 300) {
        gBarWantsVisible = !hidden;
        if (hidden) gCapsule.hidden = YES; // hide at once; the poll restores it
        ((void (*)(id,SEL,BOOL))gOrigSetHiddenIMP)(self, _cmd, YES);
        return;
    }
    ((void (*)(id,SEL,BOOL))gOrigSetHiddenIMP)(self, _cmd, hidden);
}

static IMP gOrigSetAlphaIMP;
static void TKBarSetAlpha(id self, SEL _cmd, CGFloat alpha) {
    if (((UIView *)self).bounds.size.width > 300) {
        gBarWantsAlpha = alpha;
        if (alpha <= 0.01) gCapsule.hidden = YES;
        alpha = 0;
    }
    ((void (*)(id,SEL,CGFloat))gOrigSetAlphaIMP)(self, _cmd, alpha);
}

static void TKHookBarLayout(Class cls) {
    static Class hooked;
    if (TK_NATIVE || !cls || hooked == cls) return;
    hooked = cls;
    TKHookMethod(cls, @selector(setHidden:), (IMP)TKBarSetHidden, &gOrigSetHiddenIMP);
    TKHookMethod(cls, @selector(setAlpha:), (IMP)TKBarSetAlpha, &gOrigSetAlphaIMP);
    TKHookMethod(cls, @selector(snapshotViewAfterScreenUpdates:), (IMP)TKBarSnapshot, &gOrigSnapshotIMP);
    TKHookMethod(cls, @selector(resizableSnapshotViewFromRect:afterScreenUpdates:withCapInsets:),
                 (IMP)TKBarResizableSnapshot, &gOrigResizableSnapshotIMP);
    TKHookMethod(cls, @selector(didMoveToWindow), (IMP)TKBarDidMove, &gOrigDidMoveIMP);
    TKHookMethod(cls, @selector(layoutSubviews), (IMP)TKBarLayout, &gOrigBarLayoutIMP);

}
@interface TKGlassTabProxy : NSObject <UITabBarDelegate>
@end
@implementation TKGlassTabProxy
- (void)tabBar:(UITabBar *)tabBar didSelectItem:(UITabBarItem *)item {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.tag = item.tag;
    TKTabTap(b);
}
@end
static TKGlassTabProxy *gTabProxy;

static void TKStyleNativeBar(UIView *bar) {
    // Fast path: poll/layout call this constantly. Once bar 1 is dismantled
    // (no subviews but possibly host, no backdrop layers) there is nothing
    // to sample or strip until TikTok re-adds something, which re-enters
    // the full path below.
    if (!bar.layer.sublayers.count && bar.backgroundColor == UIColor.clearColor) {
        BOOL empty = YES;
        for (UIView *v in bar.subviews) if (v.tag != 777001) { empty = NO; break; }
        if (empty) return;
    }
    // Capture ink polarity + badge BEFORE dismantling; after removal there
    // are no native labels left to sample (that made the old sampler dead code).
    {
        BOOL sawLabel = NO, sawBadge = NO;
        NSMutableArray *stk = [NSMutableArray arrayWithArray:bar.subviews];
        while (stk.count) {
            UIView *v = stk.lastObject; [stk removeLastObject];
            if (v.tag == 777001) continue;
            if ([v isKindOfClass:UILabel.class]) {
                UILabel *l = (UILabel *)v;
                BOOL isBadge = NO;
                if (l.text.length && l.bounds.size.height <= 20 && l.bounds.size.width <= 40) {
                    isBadge = YES;
                    for (NSUInteger i = 0; i < l.text.length; i++)
                        if (!isdigit([l.text characterAtIndex:i]) && [l.text characterAtIndex:i] != '+') isBadge = NO;
                    if (isBadge) { gSampledBadge = l.text; sawBadge = YES; }
                }
                // badge text is white on red; sampling it would flip ink
                // to white even on light pages
                if (!isBadge && l.text.length) sawLabel = YES;
                if (!isBadge && l.text.length && l.bounds.size.height > 10 && l.textColor) {
                    CGFloat r=0,g=0,b=0,a=0;
                    if ([l.textColor getRed:&r green:&g blue:&b alpha:&a]) {
                        gSampledLight = (0.299*r + 0.587*g + 0.114*b) > 0.5;
                        gHasSample = YES; gSampleAt = CACurrentMediaTime();
                    }
                }
            }
            [stk addObjectsFromArray:v.subviews];
        }
        // badge gone on a real sample clears ours; no labels at all means
        // already dismantled, which must not clear a live badge
        if (sawLabel && !sawBadge) gSampledBadge = nil;
    }
    // dismantle bar 1 visual structure piece by piece; keep bar 2 (tag 777001)
    for (UIView *v in [bar.subviews copy]) if (v.tag != 777001) {
        // retain native plus button for forwarding, delete everything displayed
        NSMutableArray *stk = [NSMutableArray arrayWithObject:v];
        while (stk.count) {
            UIView *x = stk.lastObject; [stk removeLastObject];
            if ([NSStringFromClass(x.class) containsString:@"PlusButton"]) gNativePlus = x;
            [stk addObjectsFromArray:x.subviews];
        }
        [v removeFromSuperview];
    }
    if (bar.backgroundColor != UIColor.clearColor) bar.backgroundColor = UIColor.clearColor;
    // empty capsule = bar 1 group backdrop layer; strip its sublayers/effect
    for (CALayer *l in [bar.layer.sublayers copy]) {
        if (l == gCapsule.layer) continue;
        [l removeFromSuperlayer];
    }
}



// Each related-search class keeps its OWN original layoutSubviews IMP.
// Sharing one static across classes lets the last hooked class overwrite
// the others, so an earlier class would run a foreign class's layout.
static NSMutableDictionary *gRelOrigIMPs;
static NSMutableSet<NSString *> *gRelHooked;
static void TKRelLayout(id self, SEL _cmd) {
    IMP orig = NULL;
    for (Class c = [self class]; c && !orig; c = class_getSuperclass(c)) {
        NSValue *v = gRelOrigIMPs[[NSValue valueWithPointer:(void *)c]];
        if (v) orig = (IMP)v.pointerValue;
    }
    if (orig && orig != (IMP)TKRelLayout) ((void (*)(id,SEL))orig)(self, _cmd);
    UIView *v = self;
    if (v.backgroundColor != UIColor.clearColor) v.backgroundColor = UIColor.clearColor;
    for (UIView *s in v.subviews)
        if (s.backgroundColor != UIColor.clearColor) s.backgroundColor = UIColor.clearColor;
}
static void TKHookRelatedSearch(void) {
    if (!gRelOrigIMPs) { gRelOrigIMPs = [NSMutableDictionary dictionary]; gRelHooked = [NSMutableSet set]; }
    // No global done flag: a class that loads late (comment panel) must
    // still get hooked on a later poll, not be locked out by an early hit.
    if (gRelHooked.count == 5) return;
    static NSArray *names;
    if (!names) names = @[@"TTKCommentSuggestedSearchView", @"TTKECCommentSuggestedSearchView", @"SearchRelatedSearchView", @"TTKFeedDetailRelatedSearchComponent", @"TTKFeedBaseBottomBarView"];
    for (NSString *cn in names) {
        if ([gRelHooked containsObject:cn]) continue;
        Class c = objc_getClass(cn.UTF8String);
        if (!c) continue;
        IMP orig = NULL;
        if (TKHookMethod(c, @selector(layoutSubviews), (IMP)TKRelLayout, &orig)) {
            [gRelHooked addObject:cn];
            if (orig && orig != (IMP)TKRelLayout)
                gRelOrigIMPs[[NSValue valueWithPointer:(void *)c]] = [NSValue valueWithPointer:(void *)orig];
        }
    }
}


// Top bar: native writes hide it on the feed (log 367528.017); pin only there.
static NSMutableDictionary *gTopOrigIMPs;
static NSMutableSet *gTopHooked;
static NSHashTable *gTopViews;
static void TKTopRegister(UIView *v) {
    if (!gTopViews) gTopViews = [NSHashTable weakObjectsHashTable];
    [gTopViews addObject:v];
}
static IMP TKTopOrig(id self, SEL sel) {
    for (Class c = [self class]; c; c = class_getSuperclass(c)) {
        NSValue *v = gTopOrigIMPs[@(((uintptr_t)c) ^ ((uintptr_t)(void *)sel))];
        if (v) return (IMP)v.pointerValue;
    }
    return NULL;
}
static const void *kTopHKey = &kTopHKey, *kTopAKey = &kTopAKey, *kTopUKey = &kTopUKey;
static BOOL gPullRefreshing;
static BOOL gPullSpinning;   // released: refresh running
static BOOL TKTopFrontmost(UIView *v);
static BOOL TKTopShouldPin(UIView *v) {
    if (!v.window || !TKTopFrontmost(v) || gPanelOpen || gPushed || !gBarWantsVisible || gBarWantsAlpha <= 0.01) return NO;
    CGRect r = [v convertRect:v.bounds toView:nil];
    if (r.origin.y < 0 || r.origin.y > 160) return NO;
    if (r.size.height <= 0 || r.size.height > 60) return NO;
    for (UIView *a = v.superview; a; a = a.superview)
        if (a.hidden || a.alpha <= 0.01) return NO;
    return YES;
}
static void TKTopPinLog(UIView *v, SEL sel) {
    static int n;
    if (n++ < 20) TKLog([NSString stringWithFormat:@"top pin %@ %@", NSStringFromClass(v.class), NSStringFromSelector(sel)]);
}
// Pull drags the whole top row down natively; pin its Y to home while
// pulling. Home learned stable, never ratcheted.
static const void *kTopHomeKey = &kTopHomeKey, *kTopHomeSuperKey = &kTopHomeSuperKey, *kTopHomeWinKey = &kTopHomeWinKey;
static const void *kTopCandKey = &kTopCandKey, *kTopCandSinceKey = &kTopCandSinceKey;
static const void *kTopCandSuperKey = &kTopCandSuperKey, *kTopCandWinKey = &kTopCandWinKey;
static NSTimeInterval gPullPinUntil, gPullLastSeen, gPullCooldownUntil;
static CADisplayLink *gPinLink;
static __weak UIScrollView *gPullScroll;
static void TKPinLinkWake(void);
static BOOL TKTopPinActive(void) { return gPullRefreshing || CACurrentMediaTime() < gPullPinUntil; }
static BOOL TKTopHomeValid(UIView *v) {
    if (!objc_getAssociatedObject(v, kTopHomeKey) || !v.superview || !v.window) return NO;
    if ([objc_getAssociatedObject(v, kTopHomeSuperKey) pointerValue] != (__bridge void *)v.superview) return NO;
    return CGSizeEqualToSize([objc_getAssociatedObject(v, kTopHomeWinKey) CGSizeValue], v.window.bounds.size);
}
static BOOL TKTopRowPinEligible(UIView *v) {
    return TKTopPinActive() && TKTopHomeValid(v) && !gPanelOpen && !gPushed && gBarWantsVisible && gBarWantsAlpha > 0.01;
}
static void TKTopLearnHome(UIView *v) {
    if (TKTopPinActive() || !TKTopShouldPin(v)) return;
    CGRect r = [v convertRect:v.bounds toView:nil];
    if (r.origin.y > 120) return; // dragged row must not become home
    CGPoint c = CGPointMake(CGRectGetMidX(r), CGRectGetMidY(r));
    NSTimeInterval now = CACurrentMediaTime();
    if (!objc_getAssociatedObject(v, kTopHomeKey)) // new copy inherits same-class home Y
        for (UIView *o in gTopViews.allObjects)
            if (o != v && o.class == v.class && objc_getAssociatedObject(o, kTopHomeKey) &&
                CGSizeEqualToSize([objc_getAssociatedObject(o, kTopHomeWinKey) CGSizeValue], v.window.bounds.size)) {
                objc_setAssociatedObject(v, kTopHomeKey, objc_getAssociatedObject(o, kTopHomeKey), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                objc_setAssociatedObject(v, kTopHomeSuperKey, [NSValue valueWithPointer:(__bridge void *)v.superview], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                objc_setAssociatedObject(v, kTopHomeWinKey, [NSValue valueWithCGSize:v.window.bounds.size], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                break;
            }
    NSValue *home = objc_getAssociatedObject(v, kTopHomeKey);
    if (home && !TKTopHomeValid(v)) { // rotated/reparented: old home dead, relearn
        objc_setAssociatedObject(v, kTopHomeKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        home = nil;
    }
    NSValue *cand = objc_getAssociatedObject(v, kTopCandKey);
    if (!cand || fabs(cand.CGPointValue.y - c.y) > 0.5 ||
        [objc_getAssociatedObject(v, kTopCandSuperKey) pointerValue] != (__bridge void *)v.superview ||
        !CGSizeEqualToSize([objc_getAssociatedObject(v, kTopCandWinKey) CGSizeValue], v.window.bounds.size)) {
        objc_setAssociatedObject(v, kTopCandKey, [NSValue valueWithCGPoint:c], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kTopCandSinceKey, @(now), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kTopCandSuperKey, [NSValue valueWithPointer:(__bridge void *)v.superview], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(v, kTopCandWinKey, [NSValue valueWithCGSize:v.window.bounds.size], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    NSTimeInterval stable = now - [objc_getAssociatedObject(v, kTopCandSinceKey) doubleValue];
    BOOL shifted = home && fabs(c.y - home.CGPointValue.y) > 2;
    if (shifted && (stable < 1.0 || now - gPullLastSeen < 2)) return; // delayed rehome only
    if (stable < (now < gPullCooldownUntil ? 0.5 : 0.25)) return;
    if (!home || fabs(home.CGPointValue.y - c.y) > 0.5)
        TKLog([NSString stringWithFormat:@"top home %@ cy=%.1f", NSStringFromClass(v.class), c.y]);
    objc_setAssociatedObject(v, kTopHomeKey, [NSValue valueWithCGPoint:c], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(v, kTopHomeSuperKey, [NSValue valueWithPointer:(__bridge void *)v.superview], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(v, kTopHomeWinKey, [NSValue valueWithCGSize:v.window.bounds.size], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static const void *kTopGlassKey = &kTopGlassKey;
static void TKStripPosAnims(CALayer *l) { // presentation must not lag the clamped model
    if (!l.animationKeys.count) return;
    for (NSString *k in l.animationKeys)
        if ([k containsString:@"position"] || [k containsString:@"transform"] || [k containsString:@"bounds"])
            [l removeAnimationForKey:k];
}
static void TKTopPinRowY(UIView *v) { // caller checked frontmost
    if (!TKTopRowPinEligible(v)) return;
    [CATransaction begin]; [CATransaction setDisableActions:YES]; // snap, never animate back
    if (v.transform.ty != 0) { // drag via transform: strip Y, keep the rest
        CGAffineTransform t = v.transform; t.ty = 0;
        IMP ot = TKTopOrig(v, @selector(setTransform:));
        if (ot) ((void (*)(id,SEL,CGAffineTransform))ot)(v, @selector(setTransform:), t); else v.transform = t;
    }
    CGPoint home = [objc_getAssociatedObject(v, kTopHomeKey) CGPointValue];
    CGRect r = [v convertRect:v.bounds toView:nil];
    CGFloat dy = CGRectGetMidY(r) - home.y;
    if (fabs(dy) > 0.5) {
        TKStripPosAnims(v.layer);
        for (UIView *a = v.superview; a && a != (UIView *)v.window; a = a.superview) TKStripPosAnims(a.layer);
        CGPoint target = [v.superview convertPoint:home fromView:nil]; // ancestor offset accounted
        CGPoint c = v.center; c.y = target.y;
        IMP o = TKTopOrig(v, @selector(setCenter:));
        if (o) ((void (*)(id,SEL,CGPoint))o)(v, @selector(setCenter:), c); else v.center = c;
        UIView *g = objc_getAssociatedObject(v, kTopGlassKey);
        if (g && g.superview == v.superview) { TKStripPosAnims(g.layer); CGPoint gc = g.center; gc.y = c.y; g.center = gc; }
    }
    [CATransaction commit];
    static int n;
    if (n++ < 20) TKLog([NSString stringWithFormat:@"top row pin %@ dy=%.1f", NSStringFromClass(v.class), dy]);
}
static const void *kTopStaleKey = &kTopStaleKey; static const void *kStaleNKey = &kStaleNKey;
@interface UIView (TKFlexPrivate)
- (UIView *)_flexInteractionGestureView;
@end
@interface TKTopGlass : UIVisualEffectView
@property (nonatomic, weak) UIView *owner;
@property (nonatomic, weak) UIView *flexSourceView;
@property (nonatomic, weak) NSLayoutConstraint *pin;
@property (nonatomic, strong) UIVisualEffectView *pill;
@end
@implementation TKTopGlass
- (UIView *)_flexInteractionGestureView { // DYKiller DKGlassFlexView: squeeze from source touches
    UIView *src = self.flexSourceView;
    if (src && src.window) return src;
    return [UIView instancesRespondToSelector:@selector(_flexInteractionGestureView)] ? [super _flexInteractionGestureView] : self;
}
@end
static NSHashTable *gTopGlasses;
// no alpha sync: a visual effect view renders wrong below alpha 1
static void TKTopInkSync(UIView *v) { // light scene: dark ink or text vanishes in white glass
    if (v.class == objc_getClass("TikTokFeedTabControl")) {
        int dark = 0, light = 0;
        NSMutableArray *probe = [NSMutableArray arrayWithObject:v];
        while (probe.count) {
            UIView *x = probe.lastObject; [probe removeLastObject];
            if (!x.hidden && x.alpha > 0.5 && [x isKindOfClass:UILabel.class]) {
                UILabel *l = (UILabel *)x;
                CGFloat r=0,g=0,b=0,a=0;
                if (l.text.length > 1 && l.bounds.size.width > 40 && [l.textColor getRed:&r green:&g blue:&b alpha:&a] && a > 0.5 &&
                    fmax(r,fmax(g,b)) - fmin(r,fmin(g,b)) < 0.15) {
                    CGFloat lum = 0.299*r + 0.587*g + 0.114*b;
                    if (lum < 0.3) dark++; else if (lum > 0.7) light++;
                }
            }
            if (!x.hidden) [probe addObjectsFromArray:x.subviews];
        }
        NSTimeInterval nowI = CACurrentMediaTime();
        if (nowI - gInkFlipAt > 1) { // majority vote, cooldown: no 10Hz oscillation
            if (gInkLight && dark > light && dark >= 2) { gInkLight = NO; gInkFlipAt = nowI; TKLog(@"ink flip light-scene"); }
            else if (!gInkLight && light > dark && light >= 2) { gInkLight = YES; gInkFlipAt = nowI; TKLog(@"ink flip dark-scene"); }
        }
    }
    UIColor *ink = gInkLight ? UIColor.whiteColor : UIColor.blackColor;
    NSMutableArray *stk = [NSMutableArray arrayWithObject:v];
    while (stk.count) {
        UIView *x = stk.lastObject; [stk removeLastObject];
        if ([x isKindOfClass:UILabel.class] && ((UILabel *)x).text.length && ![((UILabel *)x).textColor isEqual:ink]) ((UILabel *)x).textColor = ink;
        else if ([x isKindOfClass:UIImageView.class]) x.tintColor = ink;
        [stk addObjectsFromArray:x.subviews];
    }
}
static void TKTopOverlapLog(NSString *branch, NSString *hideCls, CGRect hr, NSString *keepCls, CGRect kr) {
    static NSMutableSet *seen;
    if (!seen) seen = [NSMutableSet set];
    if (seen.count >= 40) return;
    NSString *sig = [NSString stringWithFormat:@"%@|%@|%@|%d,%d,%d,%d|%d,%d,%d,%d", branch, hideCls, keepCls,
        (int)hr.origin.x/10, (int)hr.origin.y/10, (int)hr.size.width/10, (int)hr.size.height/10,
        (int)kr.origin.x/10, (int)kr.origin.y/10, (int)kr.size.width/10, (int)kr.size.height/10];
    if ([seen containsObject:sig]) return;
    [seen addObject:sig];
    TKLog([NSString stringWithFormat:@"top overlap %@ hide %@ %@ vs keep %@ %@",
        branch, hideCls, NSStringFromCGRect(hr), keepCls, NSStringFromCGRect(kr)]);
}
static const void *kTopNativeKey = &kTopNativeKey;
static UIView *TKTopNativeBackdrop(UIView *v, TKTopGlass *g, CGRect gr) { // descendant, sibling or ancestor capsule
    NSMutableArray *stk = [NSMutableArray arrayWithArray:v.subviews];
    if (v.superview) for (UIView *sib in v.superview.subviews) if (sib != v && sib != g) [stk addObject:sib];
    for (UIView *a = v.superview; a && a != (UIView *)v.window; a = a.superview) [stk addObject:a];
    if ([v isKindOfClass:UIVisualEffectView.class]) [stk addObject:v];
    CGFloat ga = gr.size.width * gr.size.height;
    BOOL was = objc_getAssociatedObject(v, kTopNativeKey) != nil;
    while (stk.count) {
        UIView *x = stk.lastObject; [stk removeLastObject];
        if (x == g || [x isKindOfClass:TKTopGlass.class]) continue;
        BOOL isSibRoot = x.superview == v.superview && x != v;
        if ([x isKindOfClass:UIVisualEffectView.class] && ((UIVisualEffectView *)x).effect &&
            !x.hidden && x.alpha > 0.5 && x.layer.opacity > 0.5 && !x.layer.hidden) {
            CGFloat prod = 1; BOOL vis = YES;
            for (UIView *a = x; a && a != (UIView *)v.window; a = a.superview) { if (a.hidden) vis = NO; prod *= a.alpha; }
            if (vis && prod > 0.5) {
                CGRect xr = [x convertRect:x.bounds toView:nil];
                CGRect inter = CGRectIntersection(gr, xr);
                CGFloat xa = xr.size.width * xr.size.height;
                CGFloat smaller = fmin(ga, xa);
                if (!CGRectIsNull(inter) && smaller > 0 && xa < ga * 1.8 &&
                    inter.size.width * inter.size.height > smaller * (was ? 0.4 : 0.55)) return x; // hysteresis
            }
        }
        if (!isSibRoot && x != v && ![x isKindOfClass:UIVisualEffectView.class]) [stk addObjectsFromArray:x.subviews];
        else if (x.superview == v || [v.subviews containsObject:x]) [stk addObjectsFromArray:x.subviews];
    }
    return nil;
}
static BOOL TKTopBehind(UIView *v, UIView *o) { // hetero pair: behind one yields
    NSMutableSet *anc = [NSMutableSet set];
    for (UIView *a = v; a; a = a.superview) [anc addObject:a];
    UIView *b = o, *lca = nil;
    while (b) { if ([anc containsObject:b]) { lca = b; break; } b = b.superview; }
    if (!lca || lca == v || lca == o) {
        if (v.window != o.window) return NO;
        UIView *ra = v; while (ra.superview && ra.superview != v.window) ra = ra.superview;
        UIView *rb = o; while (rb.superview && rb.superview != o.window) rb = rb.superview;
        return ra != rb && [v.window.subviews indexOfObject:rb] > [v.window.subviews indexOfObject:ra];
    }
    UIView *ca = v; while (ca.superview != lca) ca = ca.superview;
    UIView *cb = o; while (cb.superview != lca) cb = cb.superview;
    return [lca.subviews indexOfObject:cb] > [lca.subviews indexOfObject:ca];
}
static void TKTopGlassShow(UIView *v) {
    TKTopGlass *g = objc_getAssociatedObject(v, kTopGlassKey);
    BOOL hide = v.hidden || v.alpha <= 0.01;
    if (g && !hide && v.window && g.window == v.window) {
        CGRect gr = [g convertRect:g.bounds toView:nil];
        UIView *nat = TKTopNativeBackdrop(v, g, gr);
        objc_setAssociatedObject(v, kTopNativeKey, nat ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (nat) {
            TKTopOverlapLog(@"native", NSStringFromClass(v.class), gr,
                [NSString stringWithFormat:@"%@/%@", NSStringFromClass(nat.class), NSStringFromClass(((UIVisualEffectView *)nat).effect.class)],
                [nat convertRect:nat.bounds toView:nil]);
            hide = YES;
        } else if (gTopGlasses) { // stale or hetero overlap: behind copy yields
            for (TKTopGlass *o in gTopGlasses.allObjects) {
                if (o == g || o.hidden || !o.window || o.window != v.window || !o.owner || o.owner == v) continue;
                if (o.owner.hidden || o.owner.alpha <= 0.01) continue;
                BOOL oFront = TKTopFrontmost(o.owner), vFront = TKTopFrontmost(v);
                if (!oFront) continue;
                if (vFront && o.owner.class == v.class) continue;
                if (vFront && !TKTopBehind(v, o.owner)) continue;
                CGRect orr = [o convertRect:o.bounds toView:nil];
                CGRect inter = CGRectIntersection(gr, orr);
                CGFloat smaller = fmin(gr.size.width * gr.size.height, orr.size.width * orr.size.height);
                if (!CGRectIsNull(inter) && smaller > 0 && inter.size.width * inter.size.height > smaller * 0.5) {
                    TKTopOverlapLog(@"hetero", NSStringFromClass(v.class), gr, NSStringFromClass(o.owner.class), orr);
                    hide = YES; break;
                }
            }
        }
    }
    if (g && g.hidden != hide) g.hidden = hide;
}
static __weak UILabel *gPullLabel;
static CGFloat gPullLabelOrigAlpha;
static BOOL gPullLabelHidden; // native refresh text hidden
static NSTimeInterval gPullSince, gPullSpinSince;
static __weak UILabel *gPullCooldownLabel; // timed-out label ignored until it leaves/reuses
static NSHashTable *gPullExtra; // second refresh labels hidden too
static const void *kPullOrigAlphaKey = &kPullOrigAlphaKey; static const void *kPullOrigHiddenKey = &kPullOrigHiddenKey;
static IMP gLabelSetAlphaOrig, gLabelSetHiddenOrig;
static void TKLabelSetAlpha(id self, SEL _cmd, CGFloat a) { if (self == gPullLabel || [gPullExtra containsObject:self]) a = 0; if (gLabelSetAlphaOrig) ((void (*)(id,SEL,CGFloat))gLabelSetAlphaOrig)(self, _cmd, a); }
static void TKLabelSetHidden(id self, SEL _cmd, BOOL h) { if (self == gPullLabel || [gPullExtra containsObject:self]) h = YES; if (gLabelSetHiddenOrig) ((void (*)(id,SEL,BOOL))gLabelSetHiddenOrig)(self, _cmd, h); }
static void TKHookPullLabel(void) { static BOOL done; if (done) return; done = YES; TKHookMethod(UILabel.class, @selector(setAlpha:), (IMP)TKLabelSetAlpha, &gLabelSetAlphaOrig); TKHookMethod(UILabel.class, @selector(setHidden:), (IMP)TKLabelSetHidden, &gLabelSetHiddenOrig); }
static void TKPullClassify(NSString *t, CGFloat labelY) {
    gPullSpinning = [t containsString:@"正在刷新"] || [t containsString:@"刷新中"] || [t containsString:@"Refreshing"] || [t containsString:@"重新整理中"] || [t containsString:@"正在重新整理"];
}
static void TKPullLabelRestore(void) {
    UILabel *main = gPullLabel; NSArray *extra = gPullExtra.allObjects;
    gPullLabelHidden = NO; gPullLabel = nil; [gPullExtra removeAllObjects];
    if (main) { main.alpha = gPullLabelOrigAlpha; NSNumber *oh = objc_getAssociatedObject(main, kPullOrigHiddenKey); main.hidden = oh ? oh.boolValue : NO; objc_setAssociatedObject(main, kPullOrigHiddenKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    for (UIView *x in extra) { NSNumber *o = objc_getAssociatedObject(x, kPullOrigAlphaKey); if (o) x.alpha = o.doubleValue; NSNumber *oh = objc_getAssociatedObject(x, kPullOrigHiddenKey); if (oh) x.hidden = oh.boolValue; objc_setAssociatedObject(x, kPullOrigAlphaKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); objc_setAssociatedObject(x, kPullOrigHiddenKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); } gPullSpinning = NO; gPullSince = 0; gPullSpinSince = 0;
}
static void TKPullLabelHide(UILabel *v) {
    TKHookPullLabel();
    if (gPullLabel != v) { TKPullLabelRestore(); gPullLabel = v; gPullLabelOrigAlpha = v.alpha; objc_setAssociatedObject(v, kPullOrigHiddenKey, @(v.hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    gPullLabelHidden = YES;
    if (v.alpha != 0) v.alpha = 0;
    if (!v.hidden) v.hidden = YES; // hook keeps it buried between scans: never dragged into view
}
static BOOL TKPullRefreshVisible(void) {
    static NSTimeInterval last; static BOOL cached;
    NSTimeInterval now = CACurrentMediaTime();
    if (now - last < 0.15) { if (cached && gPullLabelHidden && gPullLabel && gPullLabel.alpha != 0) gPullLabel.alpha = 0; return cached; }
    last = now; cached = NO;
    NSMutableArray *stk = [NSMutableArray array];
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes)
        if ([sc isKindOfClass:UIWindowScene.class])
            for (UIWindow *w in ((UIWindowScene *)sc).windows) if (w.isKeyWindow) [stk addObject:w];
    UILabel *best = nil; CGFloat bestY = 0; NSString *bestT = nil; NSMutableArray *matches = [NSMutableArray array];
    while (stk.count) {
        UIView *v = stk.lastObject; [stk removeLastObject];
        if ((v.hidden || v.alpha <= 0.1) && v != gPullLabel && ![gPullExtra containsObject:v]) continue;
        if ([v isKindOfClass:UILabel.class] && (v != gPullCooldownLabel || now > gPullCooldownUntil)) {
            NSString *t = ((UILabel *)v).text;
            if (t && ([t containsString:@"下拉刷新"] || [t containsString:@"松开刷新"] ||
                      [t containsString:@"松手刷新"] || [t containsString:@"正在刷新"] ||
                      [t containsString:@"刷新中"] || [t containsString:@"Pull to refresh"] ||
                      [t containsString:@"Release to refresh"] || [t containsString:@"Refreshing"] ||
                      [t containsString:@"下拉重新整理"] || [t containsString:@"鬆開重新整理"] ||
                      [t containsString:@"正在重新整理"])) {
                CGRect r = [v convertRect:v.bounds toView:nil];
                if (r.origin.y > 30 && r.origin.y < v.window.bounds.size.height * 0.6) { // deep pull keeps label in range
                    [matches addObject:v];
                    if (!best || r.origin.y > bestY) { best = (UILabel *)v; bestY = r.origin.y; bestT = t; }
                }
            }
        }
        if (best || gPullLabel) { // old native spinner hidden too
            const char *cn = class_getName(v.class);
            if (([v isKindOfClass:UIActivityIndicatorView.class] && ((UIActivityIndicatorView *)v).isAnimating) || strstr(cn, "RefreshSpinner") || strstr(cn, "PullRefresh")) {
                CGRect r = [v convertRect:v.bounds toView:nil];
                if (r.origin.y > 0 && r.origin.y < 320 && r.size.width <= 60 && r.size.height <= 60) {
                    if (!gPullExtra) gPullExtra = [NSHashTable weakObjectsHashTable];
                    if (!objc_getAssociatedObject(v, kPullOrigAlphaKey)) { objc_setAssociatedObject(v, kPullOrigAlphaKey, @(v.alpha), OBJC_ASSOCIATION_RETAIN_NONATOMIC); objc_setAssociatedObject(v, kPullOrigHiddenKey, @(v.hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
                    [gPullExtra addObject:v]; if (v.alpha != 0) v.alpha = 0; if (!v.hidden) v.hidden = YES;
                }
            }
        }
        [stk addObjectsFromArray:v.subviews];
    }
    if (!best) { if (now > gPullCooldownUntil) { gPullCooldownLabel = nil; TKPullLabelRestore(); } return NO; }
    BOOL wasSpin = gPullSpinning;
    TKPullLabelHide(best); TKPullClassify(bestT, bestY);
    for (UILabel *m in matches) if (m != best) { // every copy buried, best never in extra
        if (!gPullExtra) gPullExtra = [NSHashTable weakObjectsHashTable];
        if (!objc_getAssociatedObject(m, kPullOrigAlphaKey)) { objc_setAssociatedObject(m, kPullOrigAlphaKey, @(m.alpha), OBJC_ASSOCIATION_RETAIN_NONATOMIC); objc_setAssociatedObject(m, kPullOrigHiddenKey, @(m.hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
        [gPullExtra addObject:m]; if (m.alpha != 0) m.alpha = 0; if (!m.hidden) m.hidden = YES;
    }
    if (!gPullSince) gPullSince = now;
    if (gPullSpinning && !wasSpin) gPullSpinSince = now;
    // parked label stays in tree after refresh: timeout, old stays buried
    if ((gPullSpinning && gPullSpinSince && now - gPullSpinSince > 15) || (gPullSince && now - gPullSince > 20)) {
        gPullCooldownLabel = best; gPullCooldownUntil = now + 20; gPullSince = 0; gPullSpinSince = 0; TKLog(@"pull timeout"); return NO;
    }
    cached = YES;
    return YES;
}
static void TKTopSetHidden(id self, SEL _cmd, BOOL hidden) {
    TKTopRegister(self); objc_setAssociatedObject(self, kTopHKey, @(hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (hidden && (TKTopShouldPin(self) || (TKTopRowPinEligible(self) && TKTopFrontmost(self)))) { TKTopPinLog(self, _cmd); hidden = NO; }
    IMP o = TKTopOrig(self, _cmd); if (o) ((void (*)(id,SEL,BOOL))o)(self, _cmd, hidden);
    TKTopGlassShow(self);
}
static void TKTopSetAlpha(id self, SEL _cmd, CGFloat alpha) {
    TKTopRegister(self); objc_setAssociatedObject(self, kTopAKey, @(alpha), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (alpha < 0.99 && (TKTopShouldPin(self) || (TKTopRowPinEligible(self) && TKTopFrontmost(self)))) { TKTopPinLog(self, _cmd); alpha = 1; }
    IMP o = TKTopOrig(self, _cmd); if (o) ((void (*)(id,SEL,CGFloat))o)(self, _cmd, alpha);
    TKTopGlassShow(self);
}
static void TKTopSetUIE(id self, SEL _cmd, BOOL on) {
    TKTopRegister(self); objc_setAssociatedObject(self, kTopUKey, @(on), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!on && (TKTopShouldPin(self) || (TKTopRowPinEligible(self) && TKTopFrontmost(self)))) { TKTopPinLog(self, _cmd); on = YES; }
    IMP o = TKTopOrig(self, _cmd); if (o) ((void (*)(id,SEL,BOOL))o)(self, _cmd, on);
    TKTopGlassShow(self);
}
static void TKTopSetCenter(id self, SEL _cmd, CGPoint c) {
    TKTopRegister(self);
    if (TKTopRowPinEligible(self) && TKTopFrontmost(self)) {
        CGPoint home = [objc_getAssociatedObject(self, kTopHomeKey) CGPointValue];
        c.y = [((UIView *)self).superview convertPoint:home fromView:nil].y;
    }
    BOOL clamped = TKTopRowPinEligible(self) && TKTopFrontmost(self) && fabs(c.y - ((UIView *)self).center.y) > 0.5;
    if (clamped) { TKStripPosAnims(((UIView *)self).layer); [CATransaction begin]; [CATransaction setDisableActions:YES]; }
    IMP o = TKTopOrig(self, _cmd); if (o) ((void (*)(id,SEL,CGPoint))o)(self, _cmd, c);
    if (clamped) [CATransaction commit];
}
static void TKTopSetFrame(id self, SEL _cmd, CGRect f) {
    TKTopRegister(self);
    if (CGAffineTransformIsIdentity(((UIView *)self).transform) && TKTopRowPinEligible(self) && TKTopFrontmost(self)) {
        CGPoint home = [objc_getAssociatedObject(self, kTopHomeKey) CGPointValue];
        f.origin.y = [((UIView *)self).superview convertPoint:home fromView:nil].y - f.size.height / 2;
    }
    BOOL clamped = CGAffineTransformIsIdentity(((UIView *)self).transform) && TKTopRowPinEligible(self) && TKTopFrontmost(self) && fabs(f.origin.y - ((UIView *)self).frame.origin.y) > 0.5;
    if (clamped) { TKStripPosAnims(((UIView *)self).layer); [CATransaction begin]; [CATransaction setDisableActions:YES]; }
    IMP o = TKTopOrig(self, _cmd); if (o) ((void (*)(id,SEL,CGRect))o)(self, _cmd, f);
    if (clamped) [CATransaction commit];
}
static void TKTopSetTransform(id self, SEL _cmd, CGAffineTransform t) {
    TKTopRegister(self);
    if (t.ty != 0 && TKTopRowPinEligible(self) && TKTopFrontmost(self)) t.ty = 0;
    BOOL clamped = t.ty != 0 && TKTopRowPinEligible(self) && TKTopFrontmost(self);
    if (clamped) { TKStripPosAnims(((UIView *)self).layer); [CATransaction begin]; [CATransaction setDisableActions:YES]; }
    IMP o = TKTopOrig(self, _cmd); if (o) ((void (*)(id,SEL,CGAffineTransform))o)(self, _cmd, t);
    if (clamped) [CATransaction commit];
}
static IMP gScrollSetOffsetOrig;
static void TKScrollSetOffset(id self, SEL _cmd, CGPoint off) {
    // overscroll arms the pin at pull start, before the refresh label scan sees it
    UIScrollView *sv = self;
    if (off.y < 0 && off.y + sv.adjustedContentInset.top < -4 && sv.window &&
        sv.bounds.size.height > 500 && sv.bounds.size.width > 300 && !gPanelOpen && !gPushed &&
        gBarWantsVisible && gBarWantsAlpha > 0.01 && (sv.isDragging || sv.isTracking || sv.isDecelerating)) {
        BOOL vis = CGRectIntersectsRect([sv convertRect:sv.bounds toView:nil], sv.window.bounds);
        for (UIView *a = sv; vis && a; a = a.superview) if (a.hidden || a.alpha <= 0.01) vis = NO;
        BOOL anyHome = NO;
        if (vis) for (UIView *v in gTopViews.allObjects) if (TKTopHomeValid(v)) { anyHome = YES; break; }
        if (vis && anyHome) {
            gPullScroll = sv;
            gPullPinUntil = CACurrentMediaTime() + 1.2;
            TKPinLinkWake();
        }
    }
    if (gScrollSetOffsetOrig) ((void (*)(id,SEL,CGPoint))gScrollSetOffsetOrig)(self, _cmd, off);
}
static void TKHookScroll(void) {
    static BOOL done; if (done) return; done = YES;
    TKHookMethod(UIScrollView.class, @selector(setContentOffset:), (IMP)TKScrollSetOffset, &gScrollSetOffsetOrig);
}
static void TKHookTopBar(void) {
    if (!gTopOrigIMPs) { gTopOrigIMPs = [NSMutableDictionary dictionary]; gTopHooked = [NSMutableSet set]; }
    if (gTopHooked.count == 2) return;
    for (NSString *cn in @[@"TikTokFeedTabControl", @"TTKFeedTabCornerItemView"]) {
        if ([gTopHooked containsObject:cn]) continue;
        Class c = objc_getClass(cn.UTF8String);
        if (!c) continue;
        BOOL ok = YES;
        struct { SEL sel; IMP imp; } hs[] = {
            { @selector(setHidden:), (IMP)TKTopSetHidden },
            { @selector(setAlpha:), (IMP)TKTopSetAlpha },
            { @selector(setUserInteractionEnabled:), (IMP)TKTopSetUIE },
            { @selector(setCenter:), (IMP)TKTopSetCenter },
            { @selector(setFrame:), (IMP)TKTopSetFrame },
            { @selector(setTransform:), (IMP)TKTopSetTransform },
        };
        for (int i = 0; i < 6; i++) {
            IMP orig = NULL;
            ok = TKHookMethod(c, hs[i].sel, hs[i].imp, &orig) && ok;
            if (orig && orig != hs[i].imp)
                gTopOrigIMPs[@(((uintptr_t)c) ^ ((uintptr_t)(void *)hs[i].sel))] =
                    [NSValue valueWithPointer:(void *)orig];
        }
        if (ok) { [gTopHooked addObject:cn]; TKLog([NSString stringWithFormat:@"top hooked %@", cn]); }
    }
}
static void TKTopApply(UIView *v, BOOL h, CGFloat a, BOOL u) {
    IMP oh = TKTopOrig(v, @selector(setHidden:));
    IMP oa = TKTopOrig(v, @selector(setAlpha:));
    IMP ou = TKTopOrig(v, @selector(setUserInteractionEnabled:));
    if (v.hidden != h && oh) ((void (*)(id,SEL,BOOL))oh)(v, @selector(setHidden:), h);
    if (fabs(v.alpha - a) > 0.001 && oa) ((void (*)(id,SEL,CGFloat))oa)(v, @selector(setAlpha:), a);
    if (v.userInteractionEnabled != u && ou) ((void (*)(id,SEL,BOOL))ou)(v, @selector(setUserInteractionEnabled:), u);
}
static BOOL gTopDragging;
static BOOL gSideDragging;
static const void *kPillGrowKey = &kPillGrowKey;
static const void *kHaloKey = &kHaloKey;
static void TKHalo(UIView *v, CGFloat touchX, BOOL on) { (void)v; (void)touchX; (void)on; } // fog layer removed; system flex only
static void TKTopCollectItems(UIView *v, NSMutableArray *out);
@interface TKTopPush : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)push:(UILongPressGestureRecognizer *)gr;
- (void)drag:(UIPanGestureRecognizer *)gr;
@end
@implementation TKTopPush
+ (instancetype)shared { static TKTopPush *x; if (!x) x = [TKTopPush new]; return x; }
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)o { return YES; }
- (void)pinTick:(CADisplayLink *)l {
    if (gPullScroll && gPullScroll.contentOffset.y + gPullScroll.adjustedContentInset.top < -4)
        gPullPinUntil = CACurrentMediaTime() + 1.2; // held pull: pin must not expire mid-hold
    if (!TKTopPinActive()) { l.paused = YES; return; }
    for (UIView *v in gTopViews.allObjects) {
        if (!v.window || gPanelOpen || gPushed || !gBarWantsVisible) continue;
        if (TKTopFrontmost(v)) { if (TKTopRowPinEligible(v)) TKTopPinRowY(v); }
        else if (!v.hidden || v.alpha > 0.01) { // stale copy: no double shadow between polls
            if (!objc_getAssociatedObject(v, kTopHKey)) objc_setAssociatedObject(v, kTopHKey, @(v.hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (!objc_getAssociatedObject(v, kTopAKey)) objc_setAssociatedObject(v, kTopAKey, @(v.alpha), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (!objc_getAssociatedObject(v, kTopUKey)) objc_setAssociatedObject(v, kTopUKey, @(v.userInteractionEnabled), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            objc_setAssociatedObject(v, kTopStaleKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            TKTopApply(v, YES, 0, v.userInteractionEnabled);
            TKTopGlass *g = objc_getAssociatedObject(v, kTopGlassKey); if (g) g.hidden = YES;
        }
    }
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    if ([g isKindOfClass:UIPanGestureRecognizer.class] && g.view.class == objc_getClass("TikTokFeedTabControl")) { // horizontal drags only; pull-refresh stays native
        CGPoint t = [(UIPanGestureRecognizer *)g translationInView:g.view];
        return fabs(t.x) > fabs(t.y);
    }
    return YES;
}
// jelly like the plus circle: overshoot scale, low damping spring back
- (void)jelly:(TKTopGlass *)g on:(BOOL)on {
    if (on) [UIView animateWithDuration:0.22 delay:0 usingSpringWithDamping:0.45 initialSpringVelocity:0.8
        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
        animations:^{ g.transform = CGAffineTransformMakeScale(1.02, 1.06); } completion:nil];
    else [UIView animateWithDuration:0.55 delay:0 usingSpringWithDamping:0.42 initialSpringVelocity:0.9
        options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
        animations:^{ g.transform = CGAffineTransformIdentity; } completion:nil];
}
- (void)push:(UILongPressGestureRecognizer *)gr {
    TKTopGlass *g = objc_getAssociatedObject(gr.view, kTopGlassKey);
    if (!g || gSideDragging) return;
    if (gTopDragging) { TKHalo(g, 0, NO); [self jelly:g on:NO]; return; }
    BOOL on = gr.state == UIGestureRecognizerStateBegan || gr.state == UIGestureRecognizerStateChanged;
    [self jelly:g on:on];
    if (gr.view.class == objc_getClass("TTKFeedTabCornerItemView"))
        TKHalo(g, [gr locationInView:g].x, on);
}
// side buttons drag-deform like the plus circle; click stays native
- (void)sideDrag:(UIPanGestureRecognizer *)gr {
    TKTopGlass *g = objc_getAssociatedObject(gr.view, kTopGlassKey);
    if (!g) return;
    if (gr.state == UIGestureRecognizerStateBegan) gSideDragging = YES;
    if (gr.state == UIGestureRecognizerStateChanged) {
        CGPoint t = [gr translationInView:gr.view];
        CGFloat dx = fmin(fmax(t.x * 0.15, -6), 6), dy = fmin(fmax(t.y * 0.15, -6), 6);
        [g.layer removeAllAnimations];
        g.transform = CGAffineTransformTranslate(CGAffineTransformMakeScale(1.04, 1.10), dx, dy);
        TKHalo(g, [gr locationInView:g].x, YES);
    } else if (gr.state == UIGestureRecognizerStateEnded || gr.state == UIGestureRecognizerStateCancelled || gr.state == UIGestureRecognizerStateFailed) {
        gSideDragging = NO;
        TKHalo(g, 0, NO);
        [self jelly:g on:NO];
    }
}
// drag the pill like the bottom platter; release snaps and taps nearest tab
- (void)drag:(UIPanGestureRecognizer *)gr {
    UIView *v = gr.view;
    TKTopGlass *g = objc_getAssociatedObject(v, kTopGlassKey);
    BOOL terminal = gr.state == UIGestureRecognizerStateEnded || gr.state == UIGestureRecognizerStateCancelled || gr.state == UIGestureRecognizerStateFailed;
    if (terminal) gTopDragging = NO; // reset first: items may vanish mid-drag
    if (!g || !g.pill) return;
    NSMutableArray *items = [NSMutableArray array];
    TKTopCollectItems(v, items);
    if (items.count < 2) { g.pill.hidden = YES; TKHalo(g.pill, 0, NO); if (terminal) { [self jelly:g on:NO]; CGFloat gr2 = [objc_getAssociatedObject(g.pill, kPillGrowKey) doubleValue]; objc_setAssociatedObject(g.pill, kPillGrowKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); CGRect pf2 = g.pill.frame; g.pill.frame = CGRectMake(pf2.origin.x + gr2 / 2, pf2.origin.y, pf2.size.width - gr2, pf2.size.height); } return; } // single item: pill would double the capsule
    CGFloat x = [gr locationInView:g].x, lo = 1e9, hi = -1e9;
    UIView *nearest = nil; CGFloat nd = 1e9;
    for (UIView *it in items) {
        CGFloat cx = CGRectGetMidX([it convertRect:it.bounds toView:g]);
        lo = fmin(lo, cx); hi = fmax(hi, cx);
        if (fabs(cx - x) < nd) { nd = fabs(cx - x); nearest = it; }
    }
    if (gr.state == UIGestureRecognizerStateBegan) {
        gTopDragging = YES; g.pill.hidden = g.pill.frame.size.width > g.bounds.size.width * 0.62; objc_setAssociatedObject(g.pill, kPillGrowKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); [g.pill.layer removeAllAnimations]; [self jelly:g on:YES];
    } else if (gr.state == UIGestureRecognizerStateChanged) {
        if (g.pill.hidden && g.pill.frame.size.width <= g.bounds.size.width * 0.62) g.pill.hidden = NO;
        CGFloat tx = fmin(fmax(x, lo), hi);
        // real glass morphs by bounds, not transform: widen with speed
        CGFloat grow = fmin(fabs([gr velocityInView:g].x) / 60.0, 18);
        CGRect pf = g.pill.frame;
        CGFloat baseW = pf.size.width - (objc_getAssociatedObject(g.pill, kPillGrowKey) ? [objc_getAssociatedObject(g.pill, kPillGrowKey) doubleValue] : 0);
        objc_setAssociatedObject(g.pill, kPillGrowKey, @(grow), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        g.pill.frame = CGRectMake(tx - (baseW + grow) / 2, pf.origin.y, baseW + grow, pf.size.height);
        TKHalo(g.pill, x - g.pill.frame.origin.x, YES);
    } else {
        gTopDragging = NO; [self jelly:g on:NO]; TKHalo(g.pill, 0, NO);
        CGFloat cx = CGRectGetMidX([nearest convertRect:nearest.bounds toView:g]);
        CGFloat grow = [objc_getAssociatedObject(g.pill, kPillGrowKey) doubleValue];
        objc_setAssociatedObject(g.pill, kPillGrowKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        CGRect pf = g.pill.frame; CGFloat bw = pf.size.width - grow;
        [UIView animateWithDuration:0.5 delay:0 usingSpringWithDamping:0.5 initialSpringVelocity:0.7
            options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
            animations:^{ g.pill.frame = CGRectMake(cx - bw / 2, pf.origin.y, bw, pf.size.height); } completion:nil];
        CGPoint tr = [gr translationInView:g];
        if (gr.state == UIGestureRecognizerStateEnded && nearest && fabs(tr.x) > 12 && fabs(tr.x) > fabs(tr.y)) {
            if ([nearest isKindOfClass:UIControl.class])
                [(UIControl *)nearest sendActionsForControlEvents:UIControlEventTouchUpInside];
            else for (UIGestureRecognizer *ogr in nearest.gestureRecognizers)
                if ([ogr isKindOfClass:UITapGestureRecognizer.class] && ogr.enabled) {
                    // replay the item's own tap handler
                    @try {
                        for (id t in [ogr valueForKey:@"targets"] ?: @[]) {
                            id tgt = [t valueForKey:@"target"]; SEL sel = NSSelectorFromString([t valueForKey:@"action"] ?: @"");
                            if (tgt && sel && [tgt respondsToSelector:sel])
                                ((void (*)(id,SEL,id))objc_msgSend)(tgt, sel, ogr);
                        }
                    } @catch (id e) {}
                }
            TKLog([NSString stringWithFormat:@"top drag snap %@", NSStringFromClass(nearest.class)]);
        }
    }
}
@end
static const void *kTopPushKey = &kTopPushKey;
static void TKTopPillSync(UIView *v, TKTopGlass *g);
static void TKTopGlassSync(UIView *v) {
    TKTopGlass *g = objc_getAssociatedObject(v, kTopGlassKey);
    if (!v.superview || !v.window) { [g removeFromSuperview]; return; }
    if (!g) {
        g = [[TKTopGlass alloc] initWithEffect:TKMakeGlassEffect()];
        g.owner = v;
        g.userInteractionEnabled = NO;
        g.translatesAutoresizingMaskIntoConstraints = NO;
        g.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
        Class cc = NSClassFromString(@"UICornerConfiguration");
        SEL cs = NSSelectorFromString(@"capsuleConfiguration");
        if (cc && [cc respondsToSelector:cs] && [g respondsToSelector:NSSelectorFromString(@"setCornerConfiguration:")])
            [g setValue:((id (*)(id,SEL))objc_msgSend)(cc, cs) forKey:@"cornerConfiguration"];
        else { g.layer.cornerRadius = (v.bounds.size.height + 8) / 2; g.layer.masksToBounds = YES; }
        objc_setAssociatedObject(v, kTopGlassKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (!gTopGlasses) gTopGlasses = [NSHashTable weakObjectsHashTable];
        [gTopGlasses addObject:g];
        TKLog([NSString stringWithFormat:@"top glass %@", NSStringFromClass(v.class)]);
    }
    NSArray *subs = v.superview.subviews;
    if (g.superview != v.superview || [subs indexOfObject:g] > [subs indexOfObject:v])
        [v.superview insertSubview:g belowSubview:v];
    { // re-add any glass constraint AutoLayout broke; 999 so native layout wins ties
        BOOL hasX = NO, hasY = NO, hasW = NO, hasH = NO;
        for (NSLayoutConstraint *cn in v.superview.constraints) {
            if (!cn.active || (cn.firstItem != g && cn.secondItem != g)) continue;
            NSLayoutAttribute at = cn.firstItem == g ? cn.firstAttribute : cn.secondAttribute;
            if (at == NSLayoutAttributeCenterX) hasX = YES;
            else if (at == NSLayoutAttributeCenterY) hasY = YES;
            else if (at == NSLayoutAttributeWidth) hasW = YES;
            else if (at == NSLayoutAttributeHeight) hasH = YES;
        }
        NSMutableArray *add = [NSMutableArray array];
        if (!hasX) { NSLayoutConstraint *x = [g.centerXAnchor constraintEqualToAnchor:v.centerXAnchor]; [add addObject:x]; g.pin = x; }
        if (!hasY) [add addObject:[g.centerYAnchor constraintEqualToAnchor:v.centerYAnchor]];
        if (!hasW) [add addObject:[g.widthAnchor constraintEqualToAnchor:v.widthAnchor constant:16]];
        if (!hasH) [add addObject:[g.heightAnchor constraintEqualToAnchor:v.heightAnchor constant:8]];
        for (NSLayoutConstraint *cn in add) cn.priority = 999;
        if (add.count) [NSLayoutConstraint activateConstraints:add];
    }
    if (!objc_getAssociatedObject(v, kTopPushKey)) {
        objc_setAssociatedObject(v, kTopPushKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        UILongPressGestureRecognizer *gr = [[UILongPressGestureRecognizer alloc] initWithTarget:[TKTopPush shared] action:@selector(push:)];
        gr.minimumPressDuration = 0;
        gr.cancelsTouchesInView = NO;
        gr.delaysTouchesBegan = NO;
        gr.delaysTouchesEnded = NO;
        gr.delegate = [TKTopPush shared];
        [v addGestureRecognizer:gr];
        if (v.class == objc_getClass("TikTokFeedTabControl")) {
            UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:[TKTopPush shared] action:@selector(drag:)];
            pan.cancelsTouchesInView = YES; pan.delaysTouchesBegan = NO; pan.delaysTouchesEnded = NO; // recognized drag cancels native tap: no double fire
            pan.delegate = [TKTopPush shared];
            [v addGestureRecognizer:pan];
        } else { // corner buttons flex from their own touches, like plus
            g.flexSourceView = v;
            UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:[TKTopPush shared] action:@selector(sideDrag:)];
            pan.cancelsTouchesInView = YES; pan.delaysTouchesBegan = NO; pan.delaysTouchesEnded = NO; // drag cancels native tap, light tap unaffected
            pan.delegate = [TKTopPush shared];
            [v addGestureRecognizer:pan];
        }
    }
    if (v.class == objc_getClass("TTKFeedTabCornerItemView")) g.flexSourceView = v; // recreated glass keeps flex
    if (!objc_getAssociatedObject(v, kTopNativeKey)) TKTopInkSync(v);
    UIUserInterfaceStyle sty = gInkLight ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight; // follow platter ink flip
    if (g.overrideUserInterfaceStyle != sty) g.overrideUserInterfaceStyle = sty;
    if (g.pill && g.pill.overrideUserInterfaceStyle != sty) g.pill.overrideUserInterfaceStyle = sty;
    TKTopGlassShow(v);
    TKTopPillSync(v, g);
}
static void TKTopCollectItems(UIView *v, NSMutableArray *out) {
    for (UIView *c in v.subviews) {
        if (c.hidden || c.alpha <= 0.01) continue;
        const char *cn = class_getName(c.class);
        if (strstr(cn, "FeedTabItem") && !strstr(cn, "Container") && c.bounds.size.width > 20) [out addObject:c];
        else TKTopCollectItems(c, out);
    }
}
// selected pill slides like the bottom platter; item alpha weights it mid-swipe
static void TKTopPillSync(UIView *v, TKTopGlass *g) {
    if (!g || gTopDragging || v.class != objc_getClass("TikTokFeedTabControl")) return;
    NSMutableArray *items = [NSMutableArray array];
    TKTopCollectItems(v, items);
    if (!items.count || g.bounds.size.width < 10) { g.pill.hidden = YES; return; }
    if (!g.pill) { // native glass lens, same effect as plus circle
        id peff = TKMakeGlassEffect(); // clear lens like bottom platter, no tint fog
        g.pill = [[TKTopGlass alloc] initWithEffect:peff]; ((TKTopGlass *)g.pill).flexSourceView = v;
        g.pill.userInteractionEnabled = NO;
        g.pill.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
        Class cc = NSClassFromString(@"UICornerConfiguration");
        SEL cs = NSSelectorFromString(@"capsuleConfiguration");
        if (cc && [cc respondsToSelector:cs] && [g.pill respondsToSelector:NSSelectorFromString(@"setCornerConfiguration:")])
            [g.pill setValue:((id (*)(id,SEL))objc_msgSend)(cc, cs) forKey:@"cornerConfiguration"];
        else g.pill.layer.masksToBounds = YES;
        [g.contentView addSubview:g.pill];
    }
    static int pillLog;
    if (pillLog++ < 10) {
        NSMutableString *ms = [NSMutableString stringWithString:@"top pill items"];
        for (UIView *it in items) [ms appendFormat:@" %@ a=%.2f sel=%d", NSStringFromClass(it.class), it.alpha,
            [it isKindOfClass:UIControl.class] ? (int)((UIControl *)it).selected : -1];
        TKLog(ms);
    }
    BOOL anySel = NO; CGFloat aMin = 1, aMax = 0;
    for (UIView *it in items) {
        if ([it isKindOfClass:UIControl.class] && ((UIControl *)it).selected) anySel = YES;
        aMin = fmin(aMin, it.alpha); aMax = fmax(aMax, it.alpha);
    }
    if (!anySel && aMax - aMin < 0.05) { g.pill.hidden = YES; return; }
    CGFloat wsum = 0, cx = 0, width = 0;
    for (UIView *it in items) {
        CGFloat w = anySel ? ([it isKindOfClass:UIControl.class] && ((UIControl *)it).selected ? 1 : 0)
                           : (it.alpha - aMin) / (aMax - aMin);
        if (w <= 0.01) continue;
        CGRect r = [it convertRect:it.bounds toView:g];
        wsum += w; cx += CGRectGetMidX(r) * w; width = fmax(width, r.size.width);
    }
    if (wsum <= 0.01) { g.pill.hidden = YES; return; }
    cx /= wsum;
    CGFloat h = g.bounds.size.height - 12, w = width + 16;
    if (items.count < 2 || w > g.bounds.size.width * 0.62) { // pill fills capsule: double ellipse, keep outer only
        TKTopOverlapLog(@"pill", @"TKTopGlassPill", CGRectMake(cx - w / 2, 6, w, h), NSStringFromClass(v.class), g.bounds);
        g.pill.hidden = YES; return;
    }
    CGRect target = CGRectMake(cx - w / 2, 6, w, h);
    if (!CGAffineTransformIsIdentity(g.pill.transform)) g.pill.transform = CGAffineTransformIdentity;
    g.pill.layer.cornerRadius = h / 2;
    if (g.pill.hidden || g.pill.frame.size.width < 1) {
        g.pill.frame = target; g.pill.hidden = g.hidden;
    } else if (fabs(g.pill.frame.origin.x - target.origin.x) > 0.5 || fabs(g.pill.frame.size.width - w) > 0.5) {
        [UIView animateWithDuration:0.35 delay:0 usingSpringWithDamping:0.8 initialSpringVelocity:0.4
            options:UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState
            animations:^{ g.pill.frame = target; } completion:nil];
    }
}
static void TKTopFind(UIView *v) {
    static Class c1, c2;
    if (!c1) c1 = objc_getClass("TikTokFeedTabControl");
    if (!c2) c2 = objc_getClass("TTKFeedTabCornerItemView");
    if (v.class == c1 || v.class == c2) TKTopRegister(v);
    for (UIView *c in v.subviews) TKTopFind(c);
}
static void TKTopDiscover(void) {
    static NSTimeInterval last;
    NSTimeInterval now = CACurrentMediaTime();
    if (now - last < 0.5) return;
    last = now;
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes)
        if ([sc isKindOfClass:UIWindowScene.class])
            for (UIWindow *w in ((UIWindowScene *)sc).windows) TKTopFind(w);
}
// page transitions keep two top sets alive; pinning both doubles text/icons
static BOOL TKTopFrontmost(UIView *v) {
    if (!v.window) return NO;
    for (UIView *o in gTopViews.allObjects) {
        if (o == v || o.class != v.class || !o.window) continue;
        BOOL vis = YES;
        for (UIView *a = o; vis && a; a = a.superview) if (a.hidden || a.alpha <= 0.01) vis = NO;
        if (!vis) continue;
        CGRect rv = [v convertRect:v.bounds toView:nil], ro = [o convertRect:o.bounds toView:nil];
        if (!CGRectIntersectsRect(ro, o.window.bounds)) continue; // offscreen copy cannot kill the real one
        if (fabs(CGRectGetMidX(rv) - CGRectGetMidX(ro)) > 60 ||
            fabs(CGRectGetMidY(rv) - CGRectGetMidY(ro)) > (TKTopPinActive() ? 1000 : 40)) continue; // pull moves stale copy down
        NSMutableSet *anc = [NSMutableSet set];
        for (UIView *a = v; a; a = a.superview) [anc addObject:a];
        UIView *b = o, *lca = nil;
        while (b) { if ([anc containsObject:b]) { lca = b; break; } b = b.superview; }
        if (!lca || lca == v || lca == o) { // different roots: compare window-level order
            if (v.window != o.window) continue;
            UIView *ra = v; while (ra.superview && ra.superview != v.window) ra = ra.superview;
            UIView *rb = o; while (rb.superview && rb.superview != o.window) rb = rb.superview;
            if (ra != rb && [v.window.subviews indexOfObject:rb] > [v.window.subviews indexOfObject:ra]) return NO;
            continue;
        }
        UIView *ca = v; while (ca.superview != lca) ca = ca.superview;
        UIView *cb = o; while (cb.superview != lca) cb = cb.superview;
        if ([lca.subviews indexOfObject:cb] > [lca.subviews indexOfObject:ca]) return NO;
    }
    return YES;
}
static void TKPinLinkWake(void) {
    if (!gPinLink) {
        gPinLink = [CADisplayLink displayLinkWithTarget:[TKTopPush shared] selector:@selector(pinTick:)];
        if (@available(iOS 15.0, *)) gPinLink.preferredFrameRateRange = CAFrameRateRangeMake(80, 120, 120);
        [gPinLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    }
    gPinLink.paused = NO;
}
static void TKTopEnforce(void) {
    gPullRefreshing = TKPullRefreshVisible();
    static BOOL wasPull;
    NSTimeInterval nowE = CACurrentMediaTime();
    if (gPullRefreshing) gPullLastSeen = nowE;
    else if (wasPull) gPullPinUntil = nowE + 1.0; // rebound: keep row home, then release
    wasPull = gPullRefreshing;
    static BOOL wasPin; BOOL expirySnap = wasPin && !TKTopPinActive(); wasPin = TKTopPinActive();
    if (TKTopPinActive()) {
        if (!gPinLink) {
            gPinLink = [CADisplayLink displayLinkWithTarget:[TKTopPush shared] selector:@selector(pinTick:)];
            if (@available(iOS 15.0, *)) gPinLink.preferredFrameRateRange = CAFrameRateRangeMake(80, 120, 120);
            [gPinLink addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
        }
        gPinLink.paused = NO;
    } else if (gPinLink) gPinLink.paused = YES;
    TKTopDiscover();
    for (TKTopGlass *g in gTopGlasses.allObjects) // owner gone: drop the ghost
        if (!g.owner || g.owner.superview != g.superview) [g removeFromSuperview];
    for (UIView *v in gTopViews.allObjects) {
        if (!TKTopFrontmost(v)) { // stale page copy: restore intent, no glass
            TKTopGlass *g = objc_getAssociatedObject(v, kTopGlassKey);
            if (g) g.hidden = YES;
            {
              int staleN = [objc_getAssociatedObject(v, kStaleNKey) intValue] + 1;
              objc_setAssociatedObject(v, kStaleNKey, @(staleN), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
              if (!gPanelOpen && !gPushed && gBarWantsVisible && (TKTopPinActive() || staleN >= 3)) { // stale copy is the double shadow; grace for transitions
                if (!objc_getAssociatedObject(v, kTopHKey)) objc_setAssociatedObject(v, kTopHKey, @(v.hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                if (!objc_getAssociatedObject(v, kTopAKey)) objc_setAssociatedObject(v, kTopAKey, @(v.alpha), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                if (!objc_getAssociatedObject(v, kTopUKey)) objc_setAssociatedObject(v, kTopUKey, @(v.userInteractionEnabled), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                objc_setAssociatedObject(v, kTopStaleKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                TKTopApply(v, YES, 0, v.userInteractionEnabled);
                continue;
              }
            }
            NSNumber *ih = objc_getAssociatedObject(v, kTopHKey);
            BOOL wasStaleHidden = objc_getAssociatedObject(v, kTopStaleKey) != nil;
            if (wasStaleHidden) objc_setAssociatedObject(v, kTopStaleKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (wasStaleHidden || ih || objc_getAssociatedObject(v, kTopAKey) || objc_getAssociatedObject(v, kTopUKey)) TKTopApply(v,
                ih ? [ih boolValue] : NO,
                objc_getAssociatedObject(v, kTopAKey) ? [objc_getAssociatedObject(v, kTopAKey) doubleValue] : 1,
                objc_getAssociatedObject(v, kTopUKey) ? [objc_getAssociatedObject(v, kTopUKey) boolValue] : v.userInteractionEnabled);
            TKTopGlassShow(v);
            continue;
        }
        if (expirySnap && TKTopHomeValid(v) && !gPanelOpen && !gPushed) { // final snap: no residual offset
            gPullPinUntil = nowE + 0.05; TKTopPinRowY(v); gPullPinUntil = 0;
        }
        objc_setAssociatedObject(v, kStaleNKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        TKTopLearnHome(v);
        if (!TKTopPinActive() && TKTopHomeValid(v) && !gPanelOpen && !gPushed && gBarWantsVisible &&
            (nowE - gPullLastSeen < 3 || nowE < gPullCooldownUntil)) { // label lag / rebound residue
            CGFloat dy = CGRectGetMidY([v convertRect:v.bounds toView:nil]) -
                         [objc_getAssociatedObject(v, kTopHomeKey) CGPointValue].y;
            if (fabs(dy) > 2) { gPullPinUntil = nowE + 0.8; TKPinLinkWake(); TKLog([NSString stringWithFormat:@"top row pin arm dy=%.1f", dy]); }
        }
        TKTopPinRowY(v);
        if (TKTopShouldPin(v) || TKTopRowPinEligible(v)) {
            TKTopApply(v, NO, 1, YES); // row pinned home
            if (v.layer.opacity != 1) v.layer.opacity = 1;
        } else if (!TKTopPinActive() || gPanelOpen || gPushed) {
            NSNumber *ih = objc_getAssociatedObject(v, kTopHKey);
            BOOL stale = objc_getAssociatedObject(v, kTopStaleKey) != nil;
            if (stale) objc_setAssociatedObject(v, kTopStaleKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (stale || ih || objc_getAssociatedObject(v, kTopAKey) || objc_getAssociatedObject(v, kTopUKey)) TKTopApply(v,
                ih ? [ih boolValue] : NO,
                objc_getAssociatedObject(v, kTopAKey) ? [objc_getAssociatedObject(v, kTopAKey) doubleValue] : 1,
                objc_getAssociatedObject(v, kTopUKey) ? [objc_getAssociatedObject(v, kTopUKey) boolValue] : YES);
        }
        TKTopGlassSync(v);
    }
}
static void TKDumpTree(UIView *v, int depth, NSMutableString *s) {
    [s appendFormat:@"\n%*s%@ %@ a=%.2f h=%d", depth * 2, "", NSStringFromClass(v.class), NSStringFromCGRect(v.frame), v.alpha, v.hidden];
    if (depth < 4) for (UIView *c in v.subviews) TKDumpTree(c, depth + 1, s);
}
static void TKNativeProbe(UIView *bar) {
    static NSString *last;
    NSMutableString *s = [NSMutableString stringWithString:@"native class:"];
    for (Class c = bar.class; c && c != UIView.class; c = class_getSuperclass(c)) [s appendFormat:@" %@", NSStringFromClass(c)];
    if ([bar isKindOfClass:UITabBar.class]) [s appendFormat:@" items=%lu", (unsigned long)((UITabBar *)bar).items.count];
    [s appendFormat:@" compat=%@", [NSBundle.mainBundle objectForInfoDictionaryKey:@"UIDesignRequiresCompatibility"]];
    for (NSString *cn in @[@"TTKIOS26LiquidGlassSwitch", @"TTKTabBarABTestManager", @"IOS26LiquidGlassSwitchBridge", @"_TtC12TUXSwiftBase14TUXExperiments"])
        [s appendFormat:@" %@=%d", cn, objc_getClass(cn.UTF8String) != nil];
    TKDumpTree(bar, 0, s);
    if (![s isEqualToString:last]) { last = [s copy]; TKLog(s); }
}
static void TKInstallCapsule(void) {
    UIWindow *win = nil;
    for (UIScene *sc in UIApplication.sharedApplication.connectedScenes)
        if ([sc isKindOfClass:UIWindowScene.class])
            for (UIWindow *w in ((UIWindowScene *)sc).windows) if (w.isKeyWindow) win = w;
    if (!win) return;
    TKHookTopBar();
    TKTopEnforce();
    // related-search strip lives in the comment panel, which can be up
    // while bar 1 is gone; clear it regardless of the bar lookup below
    static __weak UIView *gCachedBar;
    UIView *bar = (gCachedBar.window == win && gCachedBar.bounds.size.width > 300)
                  ? gCachedBar : TKFindTabBar(win, 14);
    gCachedBar = bar;
    if (!bar) { // panel open may remove bar 1; capsule must not stay over input
        if (gCapsule.superview) [gCapsule removeFromSuperview];
        return;
    }
    TKHookBarLayout(bar.class);
    TKHookRelatedSearch();
    if (TK_NATIVE) { TKNativeProbe(bar); return; }
    TKStyleNativeBar(bar);
    if (gCapsule) {
        // do not add here: want==0 below removes it again, and add+remove
        // every 0.1s poll churns the layer tree while the panel is open
        CGRect hf = gCapsule.frame;
        // host is a sibling of the native bar, so both use the same coords
        hf.origin.y = CGRectGetMaxY(bar.frame) - 94;
        hf.origin.x = bar.frame.origin.x;
        hf.size.width = bar.bounds.size.width;
        if (!CGRectEqualToRect(gCapsule.frame, hf)) {
            gCapsule.frame = hf;
            CGFloat w2 = hf.size.width;
            gOurTabBar.frame = CGRectMake(0, 86 - 83 + 9, w2 - 12 - 56, 83);
            gPlusView.frame = CGRectMake(w2 - 21 - 56, 86 - 56 - 11, 56, 56); // center aligned with platter
        }
        if (bar.alpha != 0 && gOrigSetAlphaIMP)
            ((void (*)(id,SEL,CGFloat))gOrigSetAlphaIMP)(bar, @selector(setAlpha:), 0);
        for (UIView *v in bar.subviews) if (v != gCapsule) {
            if (!v.hidden) v.hidden = YES;
            if (v.layer.opacity != 0) v.layer.opacity = 0;
            if (v.userInteractionEnabled) v.userInteractionEnabled = NO;
        }
        static NSTimeInterval lastPanelCheck;
        NSTimeInterval nowP = CACurrentMediaTime();
        if (nowP - lastPanelCheck > 0.2) {
            lastPanelCheck = nowP; gPanelOpen = NO;
            NSMutableArray *stk = [NSMutableArray array];
            for (UIScene *sc in UIApplication.sharedApplication.connectedScenes)
                if ([sc isKindOfClass:UIWindowScene.class])
                    [stk addObjectsFromArray:((UIWindowScene *)sc).windows];
            if (!stk.count && bar.window) [stk addObject:bar.window];
            while (stk.count && !gPanelOpen) {
                UIView *v = stk.lastObject; [stk removeLastObject];
                if (v.hidden && ![v isKindOfClass:UIWindow.class]) continue; // hidden subtree cannot count
                if (!gPanelOpen && v.bounds.size.height > 200 && v.window &&
                    strstr(class_getName(v.class), "Comment")) {
                    // a dismissed panel can linger under a hidden ancestor;
                    // only a truly visible panel counts, else the capsule
                    // stays hidden after the panel closes
                    BOOL vis = YES;
                    for (UIView *a = v; vis && a; a = a.superview)
                        if (a.hidden || a.alpha <= 0.1) vis = NO;
                    if (vis) gPanelOpen = YES;
                }
                if ([v isKindOfClass:UILabel.class]) {
                    NSString *t = ((UILabel *)v).text;
                    if (t && ([t containsString:@"添加评论"] || [t containsString:@"Add comment"])) {
                        // a dismissed panel can linger in the window with a
                        // hidden ancestor; only a truly visible label counts,
                        // else the capsule stays hidden after the panel closes
                        BOOL vis = v.window != nil;
                        for (UIView *a = v; vis && a; a = a.superview)
                            if (a.hidden || a.alpha <= 0.1) vis = NO;
                        if (vis) gPanelOpen = YES;
                        // DYKiller way: replace effect on existing carrier, never insert a layer
                        UIView *a = v;
                        for (int i = 0; i < 5 && a.superview && a.superview.bounds.size.height <= 140; i++) a = a.superview;
                        NSMutableArray *sub = [NSMutableArray arrayWithObject:a];
                        while (sub.count) {
                            UIView *x = sub.lastObject; [sub removeLastObject];
                            if ([x isKindOfClass:UIVisualEffectView.class] && x.bounds.size.width > 100 && x.bounds.size.height <= 120) {
                                UIVisualEffectView *g = (UIVisualEffectView *)x;
                                static Class gc;
                                if (!gc) gc = NSClassFromString(@"UIGlassEffect");
                                if (!gc || ![g.effect isKindOfClass:gc]) {
                                    id eff = TKMakeGlassEffect();
                                    if (eff) @try { g.effect = eff; } @catch (__unused NSException *e) {}
                                }
                            }
                            [sub addObjectsFromArray:x.subviews];
                        }
                    }
                }
                [stk addObjectsFromArray:v.subviews];
            }
        }
        // full-window scan: at most 4x/s while open, not every 0.1s poll;
        // a newly appearing strip is caught within 0.25s
        gPushed = NO;
        for (UIResponder *r = bar; r; r = r.nextResponder) {
            if ([r isKindOfClass:UITabBarController.class]) {
                UIViewController *sel = ((UITabBarController *)r).selectedViewController;
                // walk container hierarchy for any nav stack pushed past root
                NSMutableArray *vcs = sel ? [NSMutableArray arrayWithObject:sel] : [NSMutableArray array];
                while (vcs.count && !gPushed) {
                    UIViewController *vc = vcs.lastObject; [vcs removeLastObject];
                    if ([vc isKindOfClass:UINavigationController.class] &&
                        ((UINavigationController *)vc).viewControllers.count > 1) gPushed = YES;
                    [vcs addObjectsFromArray:vc.childViewControllers];
                }
                break;
            }
        }
        if (gBarWantsVisible) gBarVisTrusted = YES;
        BOOL want = !gPanelOpen && !gPushed && (!gBarVisTrusted || gBarWantsVisible) && gBarWantsAlpha > 0.01;
        { static int lastWant = -1;
          if (want != lastWant) { lastWant = want;
              TKLog([NSString stringWithFormat:@"want %d panel=%d pushed=%d barVis=%d barAlpha=%.2f super=%@",
                     want, gPanelOpen, gPushed, gBarWantsVisible, gBarWantsAlpha,
                     NSStringFromClass(bar.superview.class)]); } }
        { static int lastPP = -1; int pp = (gPanelOpen ? 2 : 0) | (gPushed ? 1 : 0);
          if (pp != lastPP) { lastPP = pp; TKTopEnforce(); } }
        // same superview as the native bar: transitions, covers and modals
        // apply to the glass bar too
        if (bar.superview && gCapsule.superview != bar.superview) [bar.superview addSubview:gCapsule];
        else if (bar.superview && bar.superview.subviews.lastObject != gCapsule) [bar.superview bringSubviewToFront:gCapsule];
        if (gCapsule.hidden == want) gCapsule.hidden = !want;

        // sync selected state from TikTok's controller (DYKiller mirrors every layout)
        for (UIResponder *r = bar; r; r = r.nextResponder) {
            if ([r isKindOfClass:UITabBarController.class]) {
                NSInteger idx = ((UITabBarController *)r).selectedIndex;
                for (UITabBarItem *it in gOurTabBar.items)
                    if (it.tag == idx && gOurTabBar.selectedItem != it) gOurTabBar.selectedItem = it;
                break;
            }
        }

        // Ink polarity + badge were captured in TKStyleNativeBar before
        // bar 1 was dismantled; apply them here.
        {
            NSString *badge = gSampledBadge;
            { static int appliedInk = -1;
              BOOL fresh = gHasSample && CACurrentMediaTime() - gSampleAt < 2 && CACurrentMediaTime() - gInkFlipAt > 3;
              BOOL light = fresh ? gSampledLight : gInkLight; // stale sample must not revert top flip
              if (light != gInkLight || appliedInk != (int)light) {
                    gInkLight = light; appliedInk = (int)light;
                    CGFloat white = light ? 1 : 0;
                    for (NSUInteger i = 0; i < gOurTabBar.items.count && i < gIconNames.count; i++) {
                        UIImage *base = [UIImage systemImageNamed:gIconNames[i]
                            withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:22 weight:UIImageSymbolWeightRegular]];
                        gOurTabBar.items[i].image = [base imageWithTintColor:[UIColor colorWithWhite:white alpha:0.6] renderingMode:UIImageRenderingModeAlwaysOriginal];
                        gOurTabBar.items[i].selectedImage = [base imageWithTintColor:[UIColor colorWithWhite:white alpha:1] renderingMode:UIImageRenderingModeAlwaysOriginal];
                    }
                    gPlusIcon.image = [[UIImage systemImageNamed:@"plus" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:24 weight:UIImageSymbolWeightSemibold]]
                        imageWithTintColor:[UIColor colorWithWhite:white alpha:1] renderingMode:UIImageRenderingModeAlwaysOriginal];
                    gOurTabBar.overrideUserInterfaceStyle = light ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
                    gPlatterDirty = YES;
                }
            }
            for (UITabBarItem *it in gOurTabBar.items)
                if (it.tag == 2 && ((badge && ![it.badgeValue isEqualToString:badge]) ||
                                    (!badge && it.badgeValue && gHasSample)))
                    it.badgeValue = badge;
        }
        TKApplyPlatterGlass();
        TKAlignPlus();
        return;
    }
    gOrigBar = bar;
    TKHookBarLayout(bar.class);
    CGFloat w = bar.bounds.size.width;
    // DYKiller form: self-built UITabBar (system floating glass platter) + separate glass circle plus key
    UIView *host = [[TKGlassHostView alloc] initWithFrame:CGRectMake(bar.frame.origin.x, CGRectGetMaxY(bar.frame) - 94, bar.bounds.size.width, 86)];
    host.tag = 777001;
    CGFloat gap = 12, plusSide = 56;
    NSArray *titles = @[@"首页", @"朋友", @"收件箱", @"主页"];
    NSArray *icons = @[@"house.fill", @"person.2.fill", @"message.fill", @"person.fill"];
    gIconNames = icons;
    UITabBar *tb = [[UITabBar alloc] initWithFrame:CGRectMake(0, 86 - 83 + 9, w - gap - plusSide, 83)];
    tb.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    gTabProxy = [TKGlassTabProxy new];
    tb.delegate = gTabProxy;
    NSMutableArray *items = [NSMutableArray array];
    for (NSInteger i = 0; i < 4; i++) {
        UIImage *base = [UIImage systemImageNamed:icons[i] withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:22 weight:UIImageSymbolWeightRegular]];
        UITabBarItem *it = [[UITabBarItem alloc] initWithTitle:nil
            image:[base imageWithTintColor:[UIColor colorWithWhite:1 alpha:0.6] renderingMode:UIImageRenderingModeAlwaysOriginal]
            tag:i];
        it.selectedImage = [base imageWithTintColor:UIColor.whiteColor renderingMode:UIImageRenderingModeAlwaysOriginal];
        it.accessibilityLabel = titles[i];
        [items addObject:it];
    }
    tb.items = items;
    tb.selectedItem = items[0];
    [host addSubview:tb];
    gOurTabBar = tb;
    id effect = TKMakeGlassEffect();
    UIVisualEffectView *plus = [[UIVisualEffectView alloc] initWithEffect:effect];
    plus.frame = CGRectMake(w - 21 - plusSide, 86 - plusSide - 11, plusSide, plusSide); // center aligned with platter
    plus.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    Class ccCls = NSClassFromString(@"UICornerConfiguration");
    SEL capSel = NSSelectorFromString(@"capsuleConfiguration");
    if (ccCls && [ccCls respondsToSelector:capSel] && [plus respondsToSelector:NSSelectorFromString(@"setCornerConfiguration:")])
        [plus setValue:((id (*)(id,SEL))objc_msgSend)(ccCls, capSel) forKey:@"cornerConfiguration"];
    else { plus.layer.cornerRadius = plusSide/2; plus.layer.masksToBounds = YES; }
    UIImageView *plusIcon = [[UIImageView alloc] initWithFrame:CGRectInset(plus.bounds, 14, 14)];
    plusIcon.image = [[UIImage systemImageNamed:@"plus" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:24 weight:UIImageSymbolWeightSemibold]]
        imageWithTintColor:UIColor.whiteColor renderingMode:UIImageRenderingModeAlwaysOriginal];
    plusIcon.contentMode = UIViewContentModeScaleAspectFit;
    [plus.contentView addSubview:plusIcon];
    gPlusIcon = plusIcon;
    gPlusView = plus;
    UIButton *plusHit = [UIButton buttonWithType:UIButtonTypeCustom];
    plusHit.frame = plus.bounds;
    plusHit.tag = 99;
    [plusHit addTarget:[NSClassFromString(@"TKGlassCapsuleTarget") class] action:@selector(tkTap:) forControlEvents:UIControlEventTouchUpInside];
    [plus.contentView addSubview:plusHit];
    [host addSubview:plus];
    if (bar.superview) [bar.superview addSubview:host]; else [bar addSubview:host];
    gCapsule = host;
}
@interface TKGlassCapsuleTarget : NSObject
+ (void)tkTap:(UIButton *)b;
@end
@implementation TKGlassCapsuleTarget
+ (void)tkTap:(UIButton *)b { TKTabTap(b); }
@end
static void TKImageAdded(const struct mach_header *mh, intptr_t slide) {
    (void)mh; (void)slide;
    TKHookBarLayout(objc_getClass("TTKTabBar"));
    TKHookSnapshotHelpers();
    TKHookTopBar();
    TKHookScroll();
}
__attribute__((constructor)) static void TKGlassInit(void) {
    // hook native bar layout before first frame renders (cold-start flash otherwise).
    // MusicallyCore may load after us, so also hook when its image arrives.
    TKHookBarLayout(objc_getClass("TTKTabBar"));
    TKHookTopBar();
    TKHookScroll();
    _dyld_register_func_for_add_image(TKImageAdded);
    TKLog([NSString stringWithFormat:@"BOOT friendfix sibling off=%@ tuxOff=%d", TKOffKey, TK_TUX_OFF]);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{ TKPatchABDatabase(); });
    dispatch_async(dispatch_get_main_queue(), ^{
        for (int i = 1; i <= 20; i++)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, i*0.1*NSEC_PER_SEC), dispatch_get_main_queue(), ^{ TKInstallCapsule(); });
        // panel open stops bar layout; poll so capsule hides over comment input
        NSTimer *poll = [NSTimer timerWithTimeInterval:0.1 repeats:YES block:^(NSTimer *t) { TKInstallCapsule(); }];
        poll.tolerance = 0.03; // let the runloop coalesce wakeups
        [[NSRunLoop mainRunLoop] addTimer:poll forMode:NSRunLoopCommonModes]; // run during pull/scroll tracking
    });
    for (NSString *cn in @[@"TTKIOS26LiquidGlassSwitch", @"TTKTabBarABTestManager", @"IOS26LiquidGlassSwitchBridge"]) {
        Class c = objc_getClass(cn.UTF8String);
        if (!c) continue;
        for (NSString *name in @[@"isLiquidGlassStyleEnabled",@"isLiquidGlassTabBarChromeEnabled",
            @"isTabBarIOS26LiquidGlassFixEnabled",@"isLiquidGlassTabBarEnabled",@"isLiquidGlassTabBarAllowed",
            @"liquidGlassEnabled",@"isLiquidGlassEnabled"]) {
            SEL s = NSSelectorFromString(name);
            if (class_getInstanceMethod(c, s)) TKHookMethod(c, s, (IMP)yesIMP, NULL);
            else if (class_getClassMethod(c, s)) TKHookMethod(object_getClass(c), s, (IMP)yesIMP, NULL);
        }
    }
    Class tux = objc_getClass("_TtC12TUXSwiftBase14TUXExperiments");
    if (tux && !TK_TUX_OFF) {
        NSArray *sels = @[@"isLiquidGlassButtonEnabled",@"isLiquidGlassMenuEnabled",
            @"isLiquidGlassIntroPanelEnabled",@"isLiquidGlassToastEnabled",
            @"isLiquidGlassCenterToastEnabled",@"isLiquidGlassBottomToastEnabled",
            @"isLiquidGlassFloatingNoticeEnabled",@"isLiquidGlassInAppPushEnabled",
            @"isLiquidGlassModalEnabled",@"isLiquidGlassPopoverEnabled",
            @"isLiquidGlassSheetEnabled",@"isLiquidGlassDialogEnabled",@"isLiquidGlassStyleEnabled"];
        for (NSString *name in sels) {
            SEL s = NSSelectorFromString(name);
            if (class_getInstanceMethod(tux, s)) TKHookMethod(tux, s, (IMP)yesIMP, NULL);
            else class_addMethod(tux, s, (IMP)yesIMP, "B@:");
        }
        void (^force)(void) = ^{
            SEL sh = sel_registerName("shared");
            if (![tux respondsToSelector:sh]) return;
            id ex = nil;
            @try { ex = ((id (*)(id, SEL))objc_msgSend)(tux, sh); } @catch (__unused NSException *e) {}
            if (!ex) return;
            unsigned int count = 0;
            Ivar *ivars = class_copyIvarList(tux, &count);
            for (unsigned int i = 0; i < count; i++) {
                const char *name = ivar_getName(ivars[i]);
                if (name && strncmp(name, "_isLiquidGlass", 14) == 0) {
                    *((uint8_t *)(__bridge void *)ex + ivar_getOffset(ivars[i])) = 1;
                }
            }
            if (ivars) free(ivars);
        };
        dispatch_async(dispatch_get_main_queue(), force);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), force);
    }
}

static __weak id gTranslator;
static id TKV(id o, NSString *k) {
    if (!o) return nil;
    @try { return [o valueForKey:k]; } @catch (__unused NSException *e) { return nil; }
}
static BOOL TKUsable(id t) {
    SEL sel = NSSelectorFromString(@"_translateComments:skipRefresh:forceTranslate:extraParams:");
    if (![t respondsToSelector:sel]) return NO;
    NSMethodSignature *sig = [t methodSignatureForSelector:sel];
    if (sig.numberOfArguments != 6) return NO;
    const char *a=[sig getArgumentTypeAtIndex:2],*b=[sig getArgumentTypeAtIndex:3],
               *c=[sig getArgumentTypeAtIndex:4],*d=[sig getArgumentTypeAtIndex:5];
    return a[0]=='@' && (b[0]=='B'||b[0]=='c') && (c[0]=='B'||c[0]=='c') && d[0]=='@';
}
static id TKCommentOfRow(UIView *v) {
    static Class itemCls, cellCls;
    if (!itemCls) itemCls = NSClassFromString(@"_TtC17TikTokCommentImpl18TTKCommentItemView");
    if (!cellCls) cellCls = NSClassFromString(@"AWECommentPanelBaseCell");
    if (itemCls && [v isKindOfClass:itemCls]) return TKV(v,@"comment") ?: NSNull.null;
    if (cellCls && [v isKindOfClass:cellCls]) return TKV(v,@"commentModel") ?: NSNull.null;
    return nil;
}
static id TKFindTranslator(UIView *root, int depth) {
    if (TKCommentOfRow(root)) {
        id t = TKV(root,@"translationController");
        if (!t && [root isKindOfClass:UITableViewCell.class]) {
            UIView *table = root.superview;
            while (table && ![table isKindOfClass:UITableView.class]) table = table.superview;
            t = TKV(((UITableView *)table).delegate, @"translationController");
        }
        return t;
    }
    if (depth <= 0) return nil;
    for (UIView *s in root.subviews) { id t = TKFindTranslator(s, depth-1); if (t) return t; }
    return nil;
}
static IMP origTranslatorInit;
static id hookTranslatorInit(id self, SEL sel, NSInteger style, id refer, id aweme) {
    id r = ((id (*)(id,SEL,NSInteger,id,id))origTranslatorInit)(self, sel, style, refer, aweme);
    gTranslator = r;
    return r;
}
static NSMutableSet *gTranslatedIDs;
@interface TKRowButton : UIButton
@property (nonatomic, strong) id comment;
@property (nonatomic, copy) NSString *cid;
@end
@implementation TKRowButton
// visual stays 24pt (style unchanged); touch area expands to 44pt so
// taps near the heart still land instead of falling through to the cell
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    return CGRectContainsPoint(CGRectInset(self.bounds, -10, -10), point);
}
- (void)tkRowTap {
    id t = gTranslator;
    if (!t) gTranslator = t = TKFindTranslator(self.window, 40);
    if (!TKUsable(t) || !self.comment || !self.cid.length) return;
    if (!gTranslatedIDs) gTranslatedIDs = [NSMutableSet set];
    BOOL on = [gTranslatedIDs containsObject:self.cid];
    SEL sel = NSSelectorFromString(@"_translateComments:skipRefresh:forceTranslate:extraParams:");
    SEL show = NSSelectorFromString(@"_showOriginalContentForCommentIDs:skipRefresh:");
    if (!on) {
        [gTranslatedIDs addObject:self.cid];
        @try { ((void (*)(id,SEL,id,BOOL,BOOL,id))objc_msgSend)(t, sel, @[self.comment], NO, YES, nil); }
        @catch (__unused NSException *e) {}
    } else {
        [gTranslatedIDs removeObject:self.cid];
        if ([t respondsToSelector:show])
            @try { ((void (*)(id,SEL,id,BOOL))objc_msgSend)(t, show, @[self.cid], NO); }
            @catch (__unused NSException *e) {}
    }
    [self tkRestyle];
}
- (void)tkRestyle {
    BOOL on = self.cid.length && [gTranslatedIDs containsObject:self.cid];
    if (self.selected == on && self.backgroundColor) return; // layout-hot: no redundant writes
    self.selected = on;
    self.backgroundColor = on ? [UIColor colorWithRed:0 green:145/255.0 blue:1 alpha:1]
                              : [UIColor colorWithWhite:1 alpha:0.12];
}
@end
static UILabel *TKFindReplyLabel(UIView *v, int depth) {
    if ([v isKindOfClass:UILabel.class]) {
        NSString *tx = ((UILabel *)v).text;
        if ([tx isEqualToString:@"回复"] || [tx isEqualToString:@"Reply"]) return (UILabel *)v;
    }
    if (depth <= 0) return nil;
    for (UIView *s in v.subviews) { UILabel *l = TKFindReplyLabel(s, depth-1); if (l) return l; }
    return nil;
}
static IMP origCellLayout, origItemLayout;
static const void *kRowBtnKey = &kRowBtnKey;
static Class gCellCls, gItemCls;
static void hookCellLayout(id self, SEL sel) {
    IMP orig = (gItemCls && [self isKindOfClass:gItemCls] && origItemLayout) ? origItemLayout : origCellLayout;
    if (orig) ((void (*)(id,SEL))orig)(self, sel);
    UIView *cell = self;
    id comment = TKCommentOfRow(cell);
    if (!comment || comment == NSNull.null) return;
    NSString *cid = [TKV(comment,@"commentID") description] ?: [TKV(comment,@"cid") description];
    if (!cid.length) return;
    // Fast path: same comment, button already anchored in a live hierarchy.
    // Constraints follow the like button, so rescanning the whole cell
    // (convertRect per subview) on every layout only burns scroll time.
    {
        TKRowButton *fb = objc_getAssociatedObject(cell, kRowBtnKey);
        if (fb && fb.window && fb.superview && [fb.cid isEqualToString:cid]) {
            if (fb.superview.subviews.lastObject != fb) [fb.superview bringSubviewToFront:fb];
            [fb tkRestyle];
            return;
        }
    }
    UILabel *reply = TKFindReplyLabel(cell, 12);
    if (!reply) return;
    UIView *like = nil;
    NSMutableArray *stack = [NSMutableArray arrayWithObject:cell];
    while (stack.count) {
        UIView *v = stack.lastObject; [stack removeLastObject];
        for (UIView *s in v.subviews) [stack addObject:s];
        if (v == cell || v == reply) continue;
        CGRect vf = [v convertRect:v.bounds toView:cell];
        if (vf.origin.x > cell.bounds.size.width - 160 && vf.size.width >= 16 && vf.size.width <= 60 &&
            fabs(CGRectGetMidY(vf) - CGRectGetMidY([reply convertRect:reply.bounds toView:cell])) < 20) {
            if (!like || vf.origin.x < [like convertRect:like.bounds toView:cell].origin.x) like = v;
        }
    }
    if (!like) return;
    TKRowButton *b = objc_getAssociatedObject(cell, kRowBtnKey);
    if (!b) {
        b = [TKRowButton buttonWithType:UIButtonTypeCustom];
        UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightBold];
        UIImage *glyph = [UIImage systemImageNamed:@"translate" withConfiguration:cfg]
                      ?: [UIImage systemImageNamed:@"character.bubble" withConfiguration:cfg];
        glyph = [glyph imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
        [b setImage:glyph forState:UIControlStateNormal];
        [b setImage:glyph forState:UIControlStateSelected];
        b.tintColor = UIColor.whiteColor;
        b.layer.cornerRadius = 12;
        [b addTarget:b action:@selector(tkRowTap) forControlEvents:UIControlEventTouchUpInside];
        objc_setAssociatedObject(cell, kRowBtnKey, b, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    b.comment = comment;
    b.cid = cid;
    b.userInteractionEnabled = YES;
    if (b.superview) [b.superview bringSubviewToFront:b];
    [b tkRestyle];
    if (b.superview != like.superview) {
        [b removeFromSuperview];
        b.translatesAutoresizingMaskIntoConstraints = NO;
        [like.superview addSubview:b];
        [NSLayoutConstraint activateConstraints:@[
            [b.rightAnchor constraintEqualToAnchor:like.leftAnchor constant:-8],
            [b.centerYAnchor constraintEqualToAnchor:like.centerYAnchor],
            [b.widthAnchor constraintEqualToConstant:24],
            [b.heightAnchor constraintEqualToConstant:24],
        ]];
        [like.superview bringSubviewToFront:b];
    }
}
static BOOL gTrHooked, gCellHooked, gItemHooked, gTranslatorHooked;
static void TKTranslateTryHook(void) {
    if (gTrHooked) return;
    if (!gCellCls) gCellCls = NSClassFromString(@"AWECommentPanelBaseCell");
    if (!gItemCls) gItemCls = NSClassFromString(@"_TtC17TikTokCommentImpl18TTKCommentItemView");
    BOOL newly = NO;
    if (gCellCls && !gCellHooked) { gCellHooked = TKHookMethod(gCellCls, @selector(layoutSubviews), (IMP)hookCellLayout, &origCellLayout); newly = newly || gCellHooked; }
    if (gItemCls && gItemCls != gCellCls && !gItemHooked) { gItemHooked = TKHookMethod(gItemCls, @selector(layoutSubviews), (IMP)hookCellLayout, &origItemLayout); newly = newly || gItemHooked; }
    Class tr = NSClassFromString(@"AWECommentsTranslationController");
    if (tr && !gTranslatorHooked)
        gTranslatorHooked = TKHookMethod(tr, NSSelectorFromString(@"initWithCommentPanelStyle:referString:awemeModel:"), (IMP)hookTranslatorInit, &origTranslatorInit);
    if (newly) { // rows already on screen (first panel open) need a relayout
        NSMutableArray *stk = [NSMutableArray array];
        for (UIScene *sc in UIApplication.sharedApplication.connectedScenes)
            if ([sc isKindOfClass:UIWindowScene.class]) [stk addObjectsFromArray:((UIWindowScene *)sc).windows];
        while (stk.count) { UIView *v = stk.lastObject; [stk removeLastObject];
            if ((gCellCls && [v isKindOfClass:gCellCls]) || (gItemCls && [v isKindOfClass:gItemCls])) [v setNeedsLayout];
            [stk addObjectsFromArray:v.subviews]; }
        TKLog(@"translate hooked");
    }
    gTrHooked = gCellHooked && gItemHooked && gTranslatorHooked;
}
__attribute__((constructor)) static void TKTranslateInit(void) {
    TKTranslateTryHook();
    dispatch_async(dispatch_get_main_queue(), ^{
        NSTimer *retry = [NSTimer scheduledTimerWithTimeInterval:0.5 repeats:YES block:^(NSTimer *t) {
            TKTranslateTryHook();
            if (gTrHooked) [t invalidate];
        }];
        retry.tolerance = 0.1;
    });
}
