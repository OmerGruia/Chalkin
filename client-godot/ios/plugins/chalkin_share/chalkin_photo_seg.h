#pragma once
#import <Foundation/Foundation.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Build a complete Chalkin canvas bundle from a source photo.
/// cropX, cropY, cropW, cropH are normalized [0..1] crop coordinates in the source image.
/// targetColors: 10 (Breeze) / 14 (Relaxing) / 18 (Masterpiece)
/// maxRegions:   95 (Breeze) / 145 (Relaxing) / 195 (Masterpiece)
/// Returns YES on success and writes art_color.jpg, thumb.jpg, id_map.png, lineart.png, meta.json, seeds.json into outDir.
BOOL chalkin_build_custom_canvas(
    NSString *srcPath,
    NSString *outDir,
    NSString *canvasId,
    NSString *title,
    NSString *difficulty,
    double cropX,
    double cropY,
    double cropW,
    double cropH,
    int targetColors,
    int maxRegions,
    NSString **outError
);

#ifdef __cplusplus
}
#endif
