#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

#ifdef __has_include
#if __has_include("core/object/class_db.h")
#include "core/object/class_db.h"
#include "core/config/engine.h"
#define GODOT_PLUGIN_AVAILABLE 1
#endif
#endif

@interface ChalkinIOSBridge : NSObject
+ (instancetype)shared;
- (void)prepareHaptics;
- (void)triggerHapticWithKind:(NSString *)kind;
- (void)installPencilHoverOnView:(UIView *)view;
- (BOOL)isPencilActive;
- (BOOL)exportTimelapseMP4WithFramesDir:(NSString *)framesDir outPath:(NSString *)outPath fps:(NSInteger)fps;
@end

#ifdef GODOT_PLUGIN_AVAILABLE
class ChalkinIOS : public Object {
    GDCLASS(ChalkinIOS, Object);

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("triggerHaptic", "kind"), &ChalkinIOS::trigger_haptic);
        ClassDB::bind_method(D_METHOD("isPencilActive"), &ChalkinIOS::is_pencil_active);
        ClassDB::bind_method(D_METHOD("exportTimelapseMP4", "frames_dir", "out_path", "fps"), &ChalkinIOS::export_timelapse_mp4);
    }

public:
    ChalkinIOS() {
        [[ChalkinIOSBridge shared] prepareHaptics];
    }

    void trigger_haptic(const String &kind) {
        NSString *nsKind = [NSString stringWithUTF8String:kind.utf8().get_data()];
        [[ChalkinIOSBridge shared] triggerHapticWithKind:nsKind];
    }

    bool is_pencil_active() {
        return [[ChalkinIOSBridge shared] isPencilActive];
    }

    bool export_timelapse_mp4(const String &frames_dir, const String &out_path, int fps) {
        NSString *nsDir = [NSString stringWithUTF8String:frames_dir.utf8().get_data()];
        NSString *nsOut = [NSString stringWithUTF8String:out_path.utf8().get_data()];
        return [[ChalkinIOSBridge shared] exportTimelapseMP4WithFramesDir:nsDir outPath:nsOut fps:fps];
    }
};

static ChalkinIOS *chalkin_ios_singleton = nullptr;

extern "C" void chalkin_ios_init() {
    ClassDB::register_class<ChalkinIOS>();
    chalkin_ios_singleton = memnew(ChalkinIOS);
    Engine::get_singleton()->add_singleton(Engine::Singleton("ChalkinIOS", chalkin_ios_singleton));
}

extern "C" void chalkin_ios_deinit() {
    if (chalkin_ios_singleton) {
        memdelete(chalkin_ios_singleton);
        chalkin_ios_singleton = nullptr;
    }
}
#endif
