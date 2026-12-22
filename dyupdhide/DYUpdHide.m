// DYUpdHide v1 — hide the siwenjiajia Douyin tweak's package-update capsule.
//
// Scope is deliberately narrow: this dylib does not modify the tweak's
// binary, does not touch its update check, authorization, download, or
// any network path. It only watches UIControl target-action registration;
// when a control registers the tweak's own capsule tap action
// (handleSJJPackageUpdateCapsuleTap:), that control — the "发现更新"
// capsule button — is hidden. The update card is only reachable by
// tapping the capsule, so it never appears either. Every other control
// in the app passes through untouched.
//
// Static basis (41.5.0beta1 bc81, siwenjiajia.dylib):
//   - capsule button registers addTarget:action:forControlEvents: with
//     action handleSJJPackageUpdateCapsuleTap: before being added to
//     the window (0x2e6d7c), subviews are added onto the button itself;
//   - the capsule presentation range contains no setHidden: call, so
//     hidden=YES set at registration time is not undone by its
//     droplet/capsule/card animations (they animate alpha/transform).
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static IMP DYOrigAddTarget = NULL;

static void DYAddTarget(id self, SEL _cmd, id target, SEL action, UIControlEvents events) {
    ((void (*)(id, SEL, id, SEL, UIControlEvents))DYOrigAddTarget)(self, _cmd, target, action, events);
    if (action == NSSelectorFromString(@"handleSJJPackageUpdateCapsuleTap:")) {
        UIView *capsule = (UIView *)self;
        capsule.hidden = YES;
        capsule.alpha = 0.0;
        capsule.userInteractionEnabled = NO;
        capsule.accessibilityElementsHidden = YES;
    }
}

__attribute__((constructor))
static void DYUpdHideInit(void) {
    @autoreleasepool {
        Method m = class_getInstanceMethod([UIControl class],
                                           @selector(addTarget:action:forControlEvents:));
        if (m) {
            DYOrigAddTarget = method_setImplementation(m, (IMP)DYAddTarget);
        }
    }
}
