#!/bin/bash
# Builds the timelapse encoder for this Mac and makes a film from a folder of pictures.
# usage: scripts/test_video_encoder.sh <frames dir> <out.mp4> [music.m4a]
set -e
HERE=$(cd "$(dirname "$0")/.." && pwd)
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/main.m" <<'M'
#import "chalkin_video.h"
int main(int argc, char **argv) {
    @autoreleasepool {
        NSString *music = argc > 3 ? @(argv[3]) : @"";
        BOOL ok = chalkin_encode_video(@(argv[1]), @(argv[2]), 30, music);
        AVURLAsset *a = [AVURLAsset URLAssetWithURL:[NSURL fileURLWithPath:@(argv[2])] options:nil];
        AVAssetTrack *v = [a tracksWithMediaType:AVMediaTypeVideo].firstObject;
        printf("%s: %.0fx%.0f, %.1f fps, %.2f s, %lu sound track(s)\n", ok ? "OK" : "FAILED", v.naturalSize.width, v.naturalSize.height,
               v.nominalFrameRate, CMTimeGetSeconds(a.duration), (unsigned long)[a tracksWithMediaType:AVMediaTypeAudio].count);
        return ok ? 0 : 1;
    }
}
M
xcrun clang++ -x objective-c++ -fobjc-arc -O2 -w -I"$HERE/client-godot/ios/plugins/chalkin_share" "$TMP/main.m" -o "$TMP/enc" \
  -framework Foundation -framework AVFoundation -framework CoreMedia -framework CoreVideo -framework CoreGraphics -framework ImageIO
"$TMP/enc" "$@"
