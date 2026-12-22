// DYUpdHide v1 — hide the siwenjiajia Douyin tweak's package-update capsule.
// Pure C + ObjC runtime, no SDK headers, so it cross-compiles anywhere.
// Scope: does not modify the tweak binary, its update check, authorization,
// download, or any network path. Only hides the control that registers the
// tweak's own capsule tap action (handleSJJPackageUpdateCapsuleTap:).
// The update card is only reachable by tapping the capsule.
typedef void *id;
typedef void *SEL;
typedef void *Class;
typedef void *Method;
typedef void (*IMP)(void);
typedef unsigned long UIControlEvents;
typedef signed char BOOL;

extern Class objc_getClass(const char *name);
extern SEL sel_registerName(const char *name);
extern Method class_getInstanceMethod(Class cls, SEL name);
extern IMP method_setImplementation(Method m, IMP imp);
extern id objc_msgSend(id self, SEL op, ...);

static IMP DYOrigAddTarget = 0;
static SEL DYCapsuleAction = 0;

static void DYAddTarget(id self, SEL _cmd, id target, SEL action, UIControlEvents events) {
    ((void (*)(id, SEL, id, SEL, UIControlEvents))DYOrigAddTarget)(self, _cmd, target, action, events);
    if (action == DYCapsuleAction) {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(self, sel_registerName("setHidden:"), (BOOL)1);
        ((void (*)(id, SEL, double))objc_msgSend)(self, sel_registerName("setAlpha:"), 0.0);
        ((void (*)(id, SEL, BOOL))objc_msgSend)(self, sel_registerName("setUserInteractionEnabled:"), (BOOL)0);
        ((void (*)(id, SEL, BOOL))objc_msgSend)(self, sel_registerName("setAccessibilityElementsHidden:"), (BOOL)1);
    }
}

__attribute__((constructor))
static void DYUpdHideInit(void) {
    DYCapsuleAction = sel_registerName("handleSJJPackageUpdateCapsuleTap:");
    Class uiControl = objc_getClass("UIControl");
    if (!uiControl) return;
    Method m = class_getInstanceMethod(uiControl, sel_registerName("addTarget:action:forControlEvents:"));
    if (m) DYOrigAddTarget = method_setImplementation(m, (IMP)DYAddTarget);
}
