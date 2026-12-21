#import "chalkin_photo_seg.h"
#import <UIKit/UIKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CommonCrypto/CommonDigest.h>

#include <vector>
#include <queue>
#include <cmath>
#include <algorithm>
#include <cstdint>
#include <unordered_map>
#include <unordered_set>

namespace {

struct Oklab3 {
    float L, a, b;
};

static inline float srgb_to_linear(float c) {
    return (c <= 0.04045f) ? (c / 12.92f) : powf((c + 0.055f) / 1.055f, 2.4f);
}

static inline Oklab3 rgb_to_oklab(uint8_t r8, uint8_t g8, uint8_t b8) {
    float r = srgb_to_linear(r8 / 255.0f);
    float g = srgb_to_linear(g8 / 255.0f);
    float b = srgb_to_linear(b8 / 255.0f);
    float l = 0.4122214708f * r + 0.5363325363f * g + 0.0514459929f * b;
    float m = 0.2119034982f * r + 0.6806995451f * g + 0.1073969566f * b;
    float s = 0.0883024619f * r + 0.2817188376f * g + 0.6299787005f * b;
    float l_ = cbrtf(l);
    float m_ = cbrtf(m);
    float s_ = cbrtf(s);
    return {
        0.2104542553f * l_ + 0.7936177850f * m_ - 0.0040720468f * s_,
        1.9779984951f * l_ - 2.4285922050f * m_ + 0.4505937099f * s_,
        0.0259040371f * l_ + 0.7827717662f * m_ - 0.8086757660f * s_
    };
}

static inline float oklab_dist2(const Oklab3 &u, const Oklab3 &v) {
    float dL = u.L - v.L;
    float da = u.a - v.a;
    float db = u.b - v.b;
    return dL * dL + da * da + db * db;
}

static inline float oklab_chroma(const Oklab3 &u) {
    return sqrtf(u.a * u.a + u.b * u.b);
}

struct Pt2 {
    float x, y;
};

static float point_seg_dist(const Pt2 &p, const Pt2 &a, const Pt2 &b) {
    float dx = b.x - a.x, dy = b.y - a.y;
    float len2 = dx * dx + dy * dy;
    if (len2 < 1e-6f) return hypotf(p.x - a.x, p.y - a.y);
    float t = std::max(0.0f, std::min(1.0f, ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2));
    return hypotf(p.x - (a.x + t * dx), p.y - (a.y + t * dy));
}

static void rdp_rec(const std::vector<Pt2> &pts, size_t lo, size_t hi, float eps, std::vector<bool> &keep) {
    if (hi <= lo + 1) return;
    float maxD = -1.0f;
    size_t bestIdx = lo;
    for (size_t i = lo + 1; i < hi; i++) {
        float d = point_seg_dist(pts[i], pts[lo], pts[hi]);
        if (d > maxD) { maxD = d; bestIdx = i; }
    }
    if (maxD > eps && bestIdx > lo && bestIdx < hi) {
        keep[bestIdx] = true;
        rdp_rec(pts, lo, bestIdx, eps, keep);
        rdp_rec(pts, bestIdx, hi, eps, keep);
    }
}

static std::vector<Pt2> rdp_simplify(const std::vector<Pt2> &pts, bool closed, float eps) {
    if (pts.size() < 4) return pts;
    std::vector<Pt2> work = pts;
    if (closed && work.size() > 3 && fabsf(work.front().x - work.back().x) < 0.01f && fabsf(work.front().y - work.back().y) < 0.01f) {
        work.pop_back();
    }
    if (work.size() < 4) return pts;
    std::vector<bool> keep(work.size(), false);
    keep.front() = true;
    keep.back() = true;
    if (closed) {
        // Split closed loop at farthest vertex from work[0]
        size_t farIdx = work.size() / 2;
        float farD = -1.0f;
        for (size_t i = 1; i < work.size(); i++) {
            float d = hypotf(work[i].x - work[0].x, work[i].y - work[0].y);
            if (d > farD) { farD = d; farIdx = i; }
        }
        keep[farIdx] = true;
        rdp_rec(work, 0, farIdx, eps, keep);
        rdp_rec(work, farIdx, work.size() - 1, eps, keep);
    } else {
        rdp_rec(work, 0, work.size() - 1, eps, keep);
    }
    std::vector<Pt2> out;
    out.reserve(work.size());
    for (size_t i = 0; i < work.size(); i++) {
        if (keep[i]) out.push_back(work[i]);
    }
    if (closed && out.size() >= 3) out.push_back(out.front());
    return (out.size() >= (closed ? 4u : 2u)) ? out : pts;
}

static std::vector<Pt2> chaikin_smooth_pts(const std::vector<Pt2> &pts, bool closed, int iterations) {
    std::vector<Pt2> cur = rdp_simplify(pts, closed, 0.95f);
    const float cosThresh = cosf(65.0f * (float)M_PI / 180.0f);
    for (int it = 0; it < iterations; it++) {
        size_t n = cur.size();
        if (n < 3) break;
        std::vector<Pt2> nxt;
        nxt.reserve(n * 2);
        if (closed) {
            if (n > 3 && fabsf(cur.front().x - cur.back().x) < 0.01f && fabsf(cur.front().y - cur.back().y) < 0.01f) {
                cur.pop_back();
                n = cur.size();
            }
            for (size_t i = 0; i < n; i++) {
                const Pt2 &p0 = cur[(i + n - 1) % n];
                const Pt2 &p1 = cur[i];
                const Pt2 &p2 = cur[(i + 1) % n];
                float v1x = p1.x - p0.x, v1y = p1.y - p0.y;
                float v2x = p2.x - p1.x, v2y = p2.y - p1.y;
                float l1 = hypotf(v1x, v1y), l2 = hypotf(v2x, v2y);
                bool corner = (l1 > 1e-4f && l2 > 1e-4f) && ((v1x * v2x + v1y * v2y) / (l1 * l2) < cosThresh);
                if (corner) {
                    nxt.push_back(p1);
                    nxt.push_back({0.25f * p1.x + 0.75f * p2.x, 0.25f * p1.y + 0.75f * p2.y});
                } else {
                    nxt.push_back({0.75f * p1.x + 0.25f * p2.x, 0.75f * p1.y + 0.25f * p2.y});
                    nxt.push_back({0.25f * p1.x + 0.75f * p2.x, 0.25f * p1.y + 0.75f * p2.y});
                }
            }
            if (!nxt.empty()) nxt.push_back(nxt.front());
        } else {
            nxt.push_back(cur.front());
            for (size_t i = 0; i + 1 < n; i++) {
                const Pt2 &pa = cur[i];
                const Pt2 &pb = cur[i + 1];
                if (i > 0) {
                    const Pt2 &pm = cur[i - 1];
                    float v1x = pa.x - pm.x, v1y = pa.y - pm.y;
                    float v2x = pb.x - pa.x, v2y = pb.y - pa.y;
                    float l1 = hypotf(v1x, v1y), l2 = hypotf(v2x, v2y);
                    if (l1 > 1e-4f && l2 > 1e-4f && ((v1x * v2x + v1y * v2y) / (l1 * l2) < cosThresh)) {
                        nxt.push_back(pa);
                        nxt.push_back({0.25f * pa.x + 0.75f * pb.x, 0.25f * pa.y + 0.75f * pb.y});
                        continue;
                    }
                }
                nxt.push_back({0.75f * pa.x + 0.25f * pb.x, 0.75f * pa.y + 0.25f * pb.y});
                nxt.push_back({0.25f * pa.x + 0.75f * pb.x, 0.25f * pa.y + 0.75f * pb.y});
            }
            nxt.push_back(cur.back());
        }
        cur.swap(nxt);
    }
    return cur;
}

static void render_smooth_lineart_cg(
    const std::vector<uint16_t> &idMap,
    int w,
    int h,
    std::vector<uint8_t> &outLineRGBA
) {
    const int stride = w + 1;
    std::unordered_map<int, std::vector<int>> adj;
    auto linkEdge = [&](int u, int v) {
        adj[u].push_back(v);
        adj[v].push_back(u);
    };
    for (int y = 0; y < h - 1; y++) {
        for (int x = 0; x < w; x++) {
            if (idMap[(size_t)y * w + x] != idMap[(size_t)(y + 1) * w + x]) {
                linkEdge((y + 1) * stride + x, (y + 1) * stride + (x + 1));
            }
        }
    }
    for (int y = 0; y < h; y++) {
        for (int x = 0; x < w - 1; x++) {
            if (idMap[(size_t)y * w + x] != idMap[(size_t)y * w + (x + 1)]) {
                linkEdge(y * stride + (x + 1), (y + 1) * stride + (x + 1));
            }
        }
    }

    auto edgeKey = [](int u, int v) -> uint64_t {
        uint64_t a = (uint64_t)(u < v ? u : v);
        uint64_t b = (uint64_t)(u < v ? v : u);
        return (a << 32) | b;
    };
    std::unordered_set<uint64_t> visited;

    auto walk = [&](int start, int nxt, bool &closed) -> std::vector<Pt2> {
        std::vector<Pt2> pts;
        pts.push_back({(float)(start % stride), (float)(start / stride)});
        pts.push_back({(float)(nxt % stride), (float)(nxt / stride)});
        visited.insert(edgeKey(start, nxt));
        int prev = start, cur = nxt;
        closed = false;
        while (adj[cur].size() == 2) {
            int n0 = adj[cur][0], n1 = adj[cur][1];
            int cand = (n0 == prev) ? n1 : n0;
            uint64_t ek = edgeKey(cur, cand);
            if (visited.find(ek) != visited.end()) {
                closed = (cand == start);
                break;
            }
            visited.insert(ek);
            pts.push_back({(float)(cand % stride), (float)(cand / stride)});
            prev = cur;
            cur = cand;
        }
        return pts;
    };

    outLineRGBA.assign((size_t)w * (size_t)h * 4, 0);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(
        outLineRGBA.data(), w, h, 8, w * 4, cs,
        (CGBitmapInfo)(kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big)
    );
    if (ctx != NULL) {
        // Flip Y so CoreGraphics matches top-down pixel coordinates
        CGContextTranslateCTM(ctx, 0.0, (CGFloat)h);
        CGContextScaleCTM(ctx, 1.0, -1.0);
        CGContextSetShouldAntialias(ctx, true);
        CGContextSetAllowsAntialiasing(ctx, true);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        CGContextSetLineJoin(ctx, kCGLineJoinRound);
        CGContextSetLineWidth(ctx, 1.8);
        CGContextSetRGBStrokeColor(ctx, 0x2B / 255.0, 0x25 / 255.0, 0x21 / 255.0, 0.90);

        auto strokeChain = [&](const std::vector<Pt2> &raw, bool closed) {
            if (raw.size() < 2) return;
            std::vector<Pt2> sm = chaikin_smooth_pts(raw, closed, 2);
            if (sm.size() < 2) return;
            CGContextBeginPath(ctx);
            CGContextMoveToPoint(ctx, sm[0].x, sm[0].y);
            for (size_t i = 1; i < sm.size(); i++) {
                CGContextAddLineToPoint(ctx, sm[i].x, sm[i].y);
            }
            if (closed) CGContextClosePath(ctx);
            CGContextStrokePath(ctx);
        };

        for (const auto &kv : adj) {
            if (kv.second.size() == 2) continue;
            for (int nb : kv.second) {
                if (visited.find(edgeKey(kv.first, nb)) == visited.end()) {
                    bool closed = false;
                    auto chain = walk(kv.first, nb, closed);
                    strokeChain(chain, closed);
                }
            }
        }
        for (const auto &kv : adj) {
            for (int nb : kv.second) {
                if (visited.find(edgeKey(kv.first, nb)) == visited.end()) {
                    bool closed = false;
                    auto chain = walk(kv.first, nb, closed);
                    strokeChain(chain, true);
                }
            }
        }
        CGContextRelease(ctx);
    }
    CGColorSpaceRelease(cs);
    // Un-premultiply for save_rgba_unpremul_png compatibility
    for (size_t i = 0; i < outLineRGBA.size(); i += 4) {
        uint8_t a = outLineRGBA[i + 3];
        if (a > 0) {
            outLineRGBA[i + 0] = 0x2B;
            outLineRGBA[i + 1] = 0x25;
            outLineRGBA[i + 2] = 0x21;
        }
    }
}

static UIImage *normalize_orientation(UIImage *img) {
    if (img.imageOrientation == UIImageOrientationUp) {
        return img;
    }
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.scale = 1.0;
    fmt.opaque = YES;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:img.size format:fmt];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext * _Nonnull ctx) {
        [img drawInRect:CGRectMake(0, 0, img.size.width, img.size.height)];
    }];
}

static bool render_cropped_rgba(UIImage *img, double cx, double cy, double cw, double ch, int dstW, int dstH, std::vector<uint8_t> &outRGBA) {
    UIImage *up = normalize_orientation(img);
    CGImageRef cg = up.CGImage;
    if (cg == NULL) return false;
    size_t srcW = CGImageGetWidth(cg);
    size_t srcH = CGImageGetHeight(cg);
    if (srcW < 16 || srcH < 16) return false;

    double x = std::max(0.0, std::min(0.95, cx));
    double y = std::max(0.0, std::min(0.95, cy));
    double w = std::max(0.05, std::min(1.0 - x, cw));
    double h = std::max(0.05, std::min(1.0 - y, ch));

    CGRect cropRect = CGRectMake(
        floor(x * (double)srcW),
        floor(y * (double)srcH),
        std::max(16.0, floor(w * (double)srcW)),
        std::max(16.0, floor(h * (double)srcH))
    );
    CGImageRef cropped = CGImageCreateWithImageInRect(cg, cropRect);
    if (cropped == NULL) return false;

    outRGBA.assign((size_t)dstW * (size_t)dstH * 4, 255);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(
        outRGBA.data(), dstW, dstH, 8, dstW * 4, cs,
        (CGBitmapInfo)(kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big)
    );
    bool ok = false;
    if (ctx != NULL) {
        CGContextSetInterpolationQuality(ctx, kCGInterpolationHigh);
        CGContextDrawImage(ctx, CGRectMake(0, 0, dstW, dstH), cropped);
        CGContextRelease(ctx);
        ok = true;
    }
    CGColorSpaceRelease(cs);
    CGImageRelease(cropped);
    return ok;
}

static bool save_rgba_png(const std::vector<uint8_t> &rgba, int w, int h, NSString *path) {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(
        (void *)rgba.data(), w, h, 8, w * 4, cs,
        (CGBitmapInfo)(kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big)
    );
    if (ctx == NULL) {
        CGColorSpaceRelease(cs);
        return false;
    }
    CGImageRef cg = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
    if (cg == NULL) return false;
    UIImage *ui = [UIImage imageWithCGImage:cg];
    CGImageRelease(cg);
    NSData *png = UIImagePNGRepresentation(ui);
    return png != nil && [png writeToFile:path atomically:YES];
}

static bool save_rgba_unpremul_png(const std::vector<uint8_t> &rgba, int w, int h, NSString *path) {
    // Convert straight RGBA to premultiplied for CoreGraphics PNG output
    std::vector<uint8_t> premul(rgba.size());
    for (size_t i = 0; i < rgba.size(); i += 4) {
        uint32_t a = rgba[i + 3];
        premul[i + 0] = (uint8_t)((rgba[i + 0] * a + 127) / 255);
        premul[i + 1] = (uint8_t)((rgba[i + 1] * a + 127) / 255);
        premul[i + 2] = (uint8_t)((rgba[i + 2] * a + 127) / 255);
        premul[i + 3] = (uint8_t)a;
    }
    return save_rgba_png(premul, w, h, path);
}

static bool save_rgb_jpeg(const std::vector<uint8_t> &rgba, int w, int h, NSString *path, CGFloat quality) {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(
        (void *)rgba.data(), w, h, 8, w * 4, cs,
        (CGBitmapInfo)(kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big)
    );
    if (ctx == NULL) {
        CGColorSpaceRelease(cs);
        return false;
    }
    CGImageRef cg = CGBitmapContextCreateImage(ctx);
    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
    if (cg == NULL) return false;
    UIImage *ui = [UIImage imageWithCGImage:cg];
    CGImageRelease(cg);
    NSData *jpg = UIImageJPEGRepresentation(ui, quality);
    return jpg != nil && [jpg writeToFile:path atomically:YES];
}

// Fast edge-preserving separable bilateral smooth on RGB (radius 3 — preserves fine detail)
static void bilateral_smooth_rgb(const std::vector<uint8_t> &srcRGBA, int w, int h, std::vector<uint8_t> &dstRGB) {
    const int R = 3;
    const float inv2SigmaR2 = 1.0f / (2.0f * 22.0f * 22.0f);
    static const float spW[7] = {0.32f, 0.65f, 0.90f, 1.0f, 0.90f, 0.65f, 0.32f};
    std::vector<uint8_t> tmp((size_t)w * (size_t)h * 3);
    dstRGB.resize((size_t)w * (size_t)h * 3);

    // Horizontal pass
    for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
            size_t idx4 = ((size_t)y * w + x) * 4;
            float cr = srcRGBA[idx4], cg = srcRGBA[idx4 + 1], cb = srcRGBA[idx4 + 2];
            float sr = 0, sg = 0, sb = 0, sw = 0;
            for (int dx = -R; dx <= R; dx++) {
                int nx = std::max(0, std::min(w - 1, x + dx));
                size_t n4 = ((size_t)y * w + nx) * 4;
                float nr = srcRGBA[n4], ng = srcRGBA[n4 + 1], nb = srcRGBA[n4 + 2];
                float d2 = (nr - cr) * (nr - cr) + (ng - cg) * (ng - cg) + (nb - cb) * (nb - cb);
                float wt = spW[dx + R] * expf(-d2 * inv2SigmaR2);
                sr += nr * wt; sg += ng * wt; sb += nb * wt; sw += wt;
            }
            size_t idx3 = ((size_t)y * w + x) * 3;
            tmp[idx3] = (uint8_t)std::min(255.0f, sr / sw + 0.5f);
            tmp[idx3 + 1] = (uint8_t)std::min(255.0f, sg / sw + 0.5f);
            tmp[idx3 + 2] = (uint8_t)std::min(255.0f, sb / sw + 0.5f);
        }
    }
    // Vertical pass
    for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
            size_t idx3 = ((size_t)y * w + x) * 3;
            float cr = tmp[idx3], cg = tmp[idx3 + 1], cb = tmp[idx3 + 2];
            float sr = 0, sg = 0, sb = 0, sw = 0;
            for (int dy = -R; dy <= R; dy++) {
                int ny = std::max(0, std::min(h - 1, y + dy));
                size_t n3 = ((size_t)ny * w + x) * 3;
                float nr = tmp[n3], ng = tmp[n3 + 1], nb = tmp[n3 + 2];
                float d2 = (nr - cr) * (nr - cr) + (ng - cg) * (ng - cg) + (nb - cb) * (nb - cb);
                float wt = spW[dy + R] * expf(-d2 * inv2SigmaR2);
                sr += nr * wt; sg += ng * wt; sb += nb * wt; sw += wt;
            }
            dstRGB[idx3] = (uint8_t)std::min(255.0f, sr / sw + 0.5f);
            dstRGB[idx3 + 1] = (uint8_t)std::min(255.0f, sg / sw + 0.5f);
            dstRGB[idx3 + 2] = (uint8_t)std::min(255.0f, sb / sw + 0.5f);
        }
    }
}

static NSString *sha256_hex(NSData *data) {
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
    NSMutableString *hex = [NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH * 2];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) {
        [hex appendFormat:@"%02x", digest[i]];
    }
    return hex;
}

} // namespace

extern "C" BOOL chalkin_build_custom_canvas(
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
) {
    @autoreleasepool {
        UIImage *srcImg = [UIImage imageWithContentsOfFile:srcPath];
        if (srcImg == nil) {
            if (outError) *outError = @"Could not open selected photo.";
            return NO;
        }

        const int W = 900;
        const int H = 1200;
        const size_t N = (size_t)W * (size_t)H;

        std::vector<uint8_t> origRGBA;
        if (!render_cropped_rgba(srcImg, cropX, cropY, cropW, cropH, W, H, origRGBA)) {
            if (outError) *outError = @"Could not crop photo.";
            return NO;
        }

        NSFileManager *fm = [NSFileManager defaultManager];
        [fm createDirectoryAtPath:outDir withIntermediateDirectories:YES attributes:nil error:nil];

        // 1. Save pristine original art_color.jpg & thumb.jpg
        NSString *artPath = [outDir stringByAppendingPathComponent:@"art_color.jpg"];
        if (!save_rgb_jpeg(origRGBA, W, H, artPath, 0.92)) {
            if (outError) *outError = @"Failed to save art_color.jpg.";
            return NO;
        }

        std::vector<uint8_t> thumbRGBA;
        if (render_cropped_rgba(srcImg, cropX, cropY, cropW, cropH, 512, 682, thumbRGBA)) {
            save_rgb_jpeg(thumbRGBA, 512, 682, [outDir stringByAppendingPathComponent:@"thumb.jpg"], 0.88);
        }

        // 2. Single detail-preserving bilateral smooth pass for crisp paintable shapes
        std::vector<uint8_t> smoothRGB;
        bilateral_smooth_rgb(origRGBA, W, H, smoothRGB);

        // 3. Downsample 2x (450x600) for super-fast weighted K-means++ in Oklab
        const int SW = W / 2;
        const int SH = H / 2;
        const size_t SN = (size_t)SW * (size_t)SH;
        std::vector<Oklab3> sLab(SN);
        std::vector<float> sWeight(SN, 1.0f);
        double baseSum = 0.0, boostSum = 0.0;
        std::vector<float> rawBoost(SN, 0.0f);
        std::vector<float> pixChroma(SN, 0.0f);
        for (int y = 0; y < SH; y++) {
            for (int x = 0; x < SW; x++) {
                size_t si = (size_t)y * SW + x;
                size_t p3 = ((size_t)(y * 2) * W + (x * 2)) * 3;
                sLab[si] = rgb_to_oklab(smoothRGB[p3], smoothRGB[p3 + 1], smoothRGB[p3 + 2]);
                pixChroma[si] = oklab_chroma(sLab[si]);
            }
        }
        // 3x3 local neighborhood chroma gate so isolated JPEG noise pixels cannot hijack a swatch
        for (int y = 0; y < SH; y++) {
            for (int x = 0; x < SW; x++) {
                size_t si = (size_t)y * SW + x;
                float cSum = 0.0f;
                int cCnt = 0;
                for (int dy = -1; dy <= 1; dy++) {
                    int ny = y + dy;
                    if (ny < 0 || ny >= SH) continue;
                    for (int dx = -1; dx <= 1; dx++) {
                        int nx = x + dx;
                        if (nx < 0 || nx >= SW) continue;
                        cSum += pixChroma[(size_t)ny * SW + nx];
                        cCnt++;
                    }
                }
                float localC = (cCnt > 0) ? (cSum / (float)cCnt) : pixChroma[si];
                float b = (localC >= 0.05f) ? std::min(1.5f, localC / 0.14f) : 0.0f;
                rawBoost[si] = b;
                baseSum += 1.0;
                boostSum += b;
            }
        }
        // Cap total extra accent weight contribution at ~25%
        float boostScale = (boostSum > 0.25 * baseSum && boostSum > 0.0)
            ? (float)((0.25 * baseSum) / boostSum)
            : 1.0f;
        for (size_t i = 0; i < SN; i++) {
            sWeight[i] = 1.0f + rawBoost[i] * boostScale;
        }

        int K = std::max(8, std::min(24, targetColors));
        std::vector<Oklab3> centers;
        centers.reserve(K);
        // Deterministic weighted farthest-point seeding in Oklab (subsampled stride 17)
        centers.push_back(sLab[SN / 2]);
        std::vector<float> minD2(SN, 1e30f);
        for (int c = 1; c < K; c++) {
            float bestD = -1.0f;
            size_t bestIdx = 0;
            const Oklab3 &lastC = centers.back();
            for (size_t i = 0; i < SN; i += 17) {
                float d = oklab_dist2(sLab[i], lastC);
                if (d < minD2[i]) minD2[i] = d;
                float wd = minD2[i] * sWeight[i];
                if (wd > bestD) {
                    bestD = wd;
                    bestIdx = i;
                }
            }
            centers.push_back(sLab[bestIdx]);
        }

        // 8 weighted Lloyd iterations on stride-5 subsample
        std::vector<Oklab3> sumC(K);
        std::vector<float> wtC(K);
        for (int iter = 0; iter < 8; iter++) {
            for (int c = 0; c < K; c++) { sumC[c] = {0, 0, 0}; wtC[c] = 0.0f; }
            for (size_t i = 0; i < SN; i += 5) {
                float best = 1e30f;
                int bestK = 0;
                for (int c = 0; c < K; c++) {
                    float d = oklab_dist2(sLab[i], centers[c]);
                    if (d < best) { best = d; bestK = c; }
                }
                float w = sWeight[i];
                sumC[bestK].L += sLab[i].L * w;
                sumC[bestK].a += sLab[i].a * w;
                sumC[bestK].b += sLab[i].b * w;
                wtC[bestK] += w;
            }
            for (int c = 0; c < K; c++) {
                if (wtC[c] > 0.0f) {
                    centers[c].L = sumC[c].L / wtC[c];
                    centers[c].a = sumC[c].a / wtC[c];
                    centers[c].b = sumC[c].b / wtC[c];
                }
            }
        }

        // Merge perceptually near-duplicate centers in Oklab (weight-averaged centroids)
        std::vector<bool> activeC(K, true);
        const float mergeDelta = (maxRegions > 200) ? 0.042f : ((maxRegions > 100) ? 0.050f : 0.058f);
        const float mergeThresh2 = mergeDelta * mergeDelta;
        for (int i = 0; i < K; i++) {
            if (!activeC[i]) continue;
            for (int j = i + 1; j < K; j++) {
                if (!activeC[j]) continue;
                if (oklab_dist2(centers[i], centers[j]) < mergeThresh2) {
                    float ti = std::max(1.0f, wtC[i]);
                    float tj = std::max(1.0f, wtC[j]);
                    centers[i].L = (centers[i].L * ti + centers[j].L * tj) / (ti + tj);
                    centers[i].a = (centers[i].a * ti + centers[j].a * tj) / (ti + tj);
                    centers[i].b = (centers[i].b * ti + centers[j].b * tj) / (ti + tj);
                    wtC[i] += wtC[j];
                    activeC[j] = false;
                }
            }
        }
        std::vector<Oklab3> finalCenters;
        for (int i = 0; i < K; i++) {
            if (activeC[i]) finalCenters.push_back(centers[i]);
        }
        int FK = (int)finalCenters.size();

        // Assign each pixel at 450x600 to nearest center, then 3x3 majority filter to clean jagged noise
        std::vector<uint8_t> qMap(SN, 0);
        for (size_t i = 0; i < SN; i++) {
            float best = 1e30f;
            int bestK = 0;
            for (int c = 0; c < FK; c++) {
                float d = oklab_dist2(sLab[i], finalCenters[c]);
                if (d < best) { best = d; bestK = c; }
            }
            qMap[i] = (uint8_t)bestK;
        }
        for (int pass = 0; pass < 1; pass++) {
            std::vector<uint8_t> nextQ = qMap;
            for (int y = 1; y < SH - 1; y++) {
                for (int x = 1; x < SW - 1; x++) {
                    int counts[28] = {0};
                    int bestLabel = qMap[(size_t)y * SW + x];
                    int bestCnt = 0;
                    for (int dy = -1; dy <= 1; dy++) {
                        for (int dx = -1; dx <= 1; dx++) {
                            int lbl = qMap[(size_t)(y + dy) * SW + (x + dx)];
                            counts[lbl]++;
                            if (counts[lbl] > bestCnt) {
                                bestCnt = counts[lbl];
                                bestLabel = lbl;
                            }
                        }
                    }
                    nextQ[(size_t)y * SW + x] = (uint8_t)bestLabel;
                }
            }
            qMap.swap(nextQ);
        }

        // 4. Connected Components on 450x600
        std::vector<int32_t> ccMap(SN, 0);
        int32_t numCC = 0;
        std::vector<int> ccArea(1, 0);
        std::vector<uint8_t> ccColor(1, 0);
        std::vector<size_t> bfsQ;
        bfsQ.reserve(4096);

        for (size_t i = 0; i < SN; i++) {
            if (ccMap[i] != 0) continue;
            numCC++;
            uint8_t col = qMap[i];
            ccColor.push_back(col);
            int area = 0;
            bfsQ.clear();
            bfsQ.push_back(i);
            ccMap[i] = numCC;
            for (size_t head = 0; head < bfsQ.size(); head++) {
                size_t cur = bfsQ[head];
                area++;
                int cx = (int)(cur % SW);
                int cy = (int)(cur / SW);
                const int dxs[4] = {-1, 1, 0, 0};
                const int dys[4] = {0, 0, -1, 1};
                for (int d = 0; d < 4; d++) {
                    int nx = cx + dxs[d], ny = cy + dys[d];
                    if (nx < 0 || nx >= SW || ny < 0 || ny >= SH) continue;
                    size_t ni = (size_t)ny * SW + nx;
                    if (ccMap[ni] == 0 && qMap[ni] == col) {
                        ccMap[ni] = numCC;
                        bfsQ.push_back(ni);
                    }
                }
            }
            ccArea.push_back(area);
        }

        // 5. Build adjacency & iteratively absorb smallest regions while respecting [minRegions..maxRegions]
        const int minRegions = (maxRegions > 200) ? 215 : ((maxRegions > 100) ? 110 : 55);
        const int minAreaSmall = (maxRegions > 200) ? 38 : ((maxRegions > 100) ? 52 : 70);
        std::vector<int32_t> parent(numCC + 1);
        for (int32_t i = 0; i <= numCC; i++) parent[i] = i;
        auto findRoot = [&](int32_t a) {
            while (parent[a] != a) {
                parent[a] = parent[parent[a]];
                a = parent[a];
            }
            return a;
        };

        std::vector<std::unordered_map<int32_t, int>> adj(numCC + 1);
        for (int y = 0; y < SH; y++) {
            for (int x = 0; x < SW; x++) {
                int32_t a = ccMap[(size_t)y * SW + x];
                if (x + 1 < SW) {
                    int32_t b = ccMap[(size_t)y * SW + (x + 1)];
                    if (a != b) { adj[a][b]++; adj[b][a]++; }
                }
                if (y + 1 < SH) {
                    int32_t b = ccMap[(size_t)(y + 1) * SW + x];
                    if (a != b) { adj[a][b]++; adj[b][a]++; }
                }
            }
        }

        struct QItem {
            int area;
            int32_t id;
            bool operator>(const QItem &o) const { return area > o.area; }
        };
        std::priority_queue<QItem, std::vector<QItem>, std::greater<QItem>> pq;
        for (int32_t i = 1; i <= numCC; i++) pq.push({ccArea[i], i});
        int aliveCount = numCC;

        while (!pq.empty() && (aliveCount > maxRegions || (pq.top().area < minAreaSmall && aliveCount > minRegions))) {
            QItem top = pq.top();
            pq.pop();
            int32_t r = findRoot(top.id);
            if (r != top.id || ccArea[r] != top.area) continue;
            if (aliveCount <= minRegions) break;

            // Find best neighbor by lowest color distance weighted by shared border
            int32_t bestNb = -1;
            float bestScore = 1e30f;
            for (const auto &kv : adj[r]) {
                int32_t nb = findRoot(kv.first);
                if (nb == r) continue;
                float cd = sqrtf(oklab_dist2(finalCenters[ccColor[r]], finalCenters[ccColor[nb]]));
                float score = cd - std::min(0.08f, kv.second * 0.001f);
                if (score < bestScore) {
                    bestScore = score;
                    bestNb = nb;
                }
            }
            if (bestNb < 0) continue;

            // Merge r into bestNb
            parent[r] = bestNb;
            ccArea[bestNb] += ccArea[r];
            for (const auto &kv : adj[r]) {
                int32_t nb2 = findRoot(kv.first);
                if (nb2 != bestNb) {
                    adj[nb2].erase(r);
                    adj[bestNb][nb2] += kv.second;
                    adj[nb2][bestNb] += kv.second;
                }
            }
            adj[bestNb].erase(r);
            adj[r].clear();
            aliveCount--;
            pq.push({ccArea[bestNb], bestNb});
        }

        // Remap surviving region IDs to 1..R
        std::unordered_map<int32_t, uint16_t> rootToFinal;
        uint16_t R = 0;
        for (size_t i = 0; i < SN; i++) {
            int32_t rt = findRoot(ccMap[i]);
            auto it = rootToFinal.find(rt);
            if (it == rootToFinal.end()) {
                R++;
                rootToFinal[rt] = R;
                ccMap[i] = R;
            } else {
                ccMap[i] = it->second;
            }
        }

        // If a low-contrast photo produced fewer than minRegions, subdivide largest regions cleanly
        while (R < (uint16_t)minRegions && R < 400) {
            std::vector<int> rCnt(R + 1, 0);
            std::vector<int> minX(R + 1, SW), maxX(R + 1, 0), minY(R + 1, SH), maxY(R + 1, 0);
            for (int y = 0; y < SH; y++) {
                for (int x = 0; x < SW; x++) {
                    uint16_t rid = (uint16_t)ccMap[(size_t)y * SW + x];
                    rCnt[rid]++;
                    if (x < minX[rid]) minX[rid] = x;
                    if (x > maxX[rid]) maxX[rid] = x;
                    if (y < minY[rid]) minY[rid] = y;
                    if (y > maxY[rid]) maxY[rid] = y;
                }
            }
            uint16_t bigId = 0;
            int bigArea = 0;
            for (uint16_t rid = 1; rid <= R; rid++) {
                if (rCnt[rid] > bigArea) {
                    bigArea = rCnt[rid];
                    bigId = rid;
                }
            }
            if (bigId == 0 || bigArea < minAreaSmall * 3) break;

            int spanX = maxX[bigId] - minX[bigId];
            int spanY = maxY[bigId] - minY[bigId];
            int midX = (minX[bigId] + maxX[bigId]) / 2;
            int midY = (minY[bigId] + maxY[bigId]) / 2;
            bool splitVertical = (spanX >= spanY);

            uint16_t newId = R + 1;
            int moved = 0;
            for (int y = minY[bigId]; y <= maxY[bigId]; y++) {
                for (int x = minX[bigId]; x <= maxX[bigId]; x++) {
                    size_t idx = (size_t)y * SW + x;
                    if (ccMap[idx] == bigId) {
                        if ((splitVertical && x > midX) || (!splitVertical && y > midY)) {
                            ccMap[idx] = newId;
                            moved++;
                        }
                    }
                }
            }
            if (moved < minAreaSmall || (bigArea - moved) < minAreaSmall) {
                for (size_t i = 0; i < SN; i++) {
                    if (ccMap[i] == newId) ccMap[i] = bigId;
                }
                break;
            }
            R = newId;
        }

        // Upsample id_map to 900x1200 (2x nearest + real 3x3 majority smoothing pass)
        std::vector<uint16_t> idMapRaw(N, 1);
        for (int y = 0; y < H; y++) {
            int sy = std::min(SH - 1, y / 2);
            for (int x = 0; x < W; x++) {
                int sx = std::min(SW - 1, x / 2);
                idMapRaw[(size_t)y * W + x] = (uint16_t)ccMap[(size_t)sy * SW + sx];
            }
        }
        std::vector<uint16_t> idMap = idMapRaw;
        for (int y = 1; y < H - 1; y++) {
            const uint16_t *r0 = &idMapRaw[(size_t)(y - 1) * W];
            const uint16_t *r1 = &idMapRaw[(size_t)y * W];
            const uint16_t *r2 = &idMapRaw[(size_t)(y + 1) * W];
            uint16_t *dst = &idMap[(size_t)y * W];
            for (int x = 1; x < W - 1; x++) {
                uint16_t c = r1[x];
                // Fast-path uniform 3x3 neighborhoods (skips ~85%+ of interior pixels)
                if (r0[x - 1] == c && r0[x] == c && r0[x + 1] == c &&
                    r1[x - 1] == c && r1[x + 1] == c &&
                    r2[x - 1] == c && r2[x] == c && r2[x + 1] == c) {
                    continue;
                }
                uint16_t labels[9] = {
                    r0[x - 1], r0[x], r0[x + 1],
                    r1[x - 1], c,     r1[x + 1],
                    r2[x - 1], r2[x], r2[x + 1]
                };
                uint16_t bestLbl = c;
                int bestCnt = 0;
                for (int i = 0; i < 9; i++) {
                    int cnt = 0;
                    for (int j = 0; j < 9; j++) {
                        if (labels[j] == labels[i]) cnt++;
                    }
                    if (cnt > bestCnt || (cnt == bestCnt && labels[i] == c)) {
                        bestCnt = cnt;
                        bestLbl = labels[i];
                    }
                }
                dst[x] = bestLbl;
            }
        }

        // 6. Compute per-region stats (mean RGB from origRGBA, area, distance-transform pole-of-inaccessibility centroid)
        std::vector<double> sumR(R + 1, 0), sumG(R + 1, 0), sumB(R + 1, 0);
        std::vector<int> regArea(R + 1, 0);
        for (size_t i = 0; i < N; i++) {
            uint16_t rid = idMap[i];
            regArea[rid]++;
            sumR[rid] += origRGBA[i * 4 + 0];
            sumG[rid] += origRGBA[i * 4 + 1];
            sumB[rid] += origRGBA[i * 4 + 2];
        }

        // Compute distance to region boundary (2-pass chamfer approximation on 450x600 for speed)
        std::vector<float> distBnd(SN, 1e6f);
        for (int y = 0; y < SH; y++) {
            for (int x = 0; x < SW; x++) {
                int32_t c = ccMap[(size_t)y * SW + x];
                bool isEdge = (x == 0 || y == 0 || x == SW - 1 || y == SH - 1);
                if (!isEdge) {
                    if (ccMap[(size_t)y * SW + (x - 1)] != c || ccMap[(size_t)y * SW + (x + 1)] != c ||
                        ccMap[(size_t)(y - 1) * SW + x] != c || ccMap[(size_t)(y + 1) * SW + x] != c) {
                        isEdge = true;
                    }
                }
                if (isEdge) distBnd[(size_t)y * SW + x] = 0.0f;
            }
        }
        for (int y = 1; y < SH - 1; y++) {
            for (int x = 1; x < SW - 1; x++) {
                size_t i = (size_t)y * SW + x;
                float d = distBnd[i];
                d = std::min(d, distBnd[i - 1] + 1.0f);
                d = std::min(d, distBnd[i - SW] + 1.0f);
                d = std::min(d, distBnd[i - SW - 1] + 1.414f);
                d = std::min(d, distBnd[i - SW + 1] + 1.414f);
                distBnd[i] = d;
            }
        }
        for (int y = SH - 2; y >= 1; y--) {
            for (int x = SW - 2; x >= 1; x--) {
                size_t i = (size_t)y * SW + x;
                float d = distBnd[i];
                d = std::min(d, distBnd[i + 1] + 1.0f);
                d = std::min(d, distBnd[i + SW] + 1.0f);
                d = std::min(d, distBnd[i + SW - 1] + 1.414f);
                d = std::min(d, distBnd[i + SW + 1] + 1.414f);
                distBnd[i] = d;
            }
        }

        std::vector<float> bestDist(R + 1, -1.0f);
        std::vector<int> bestX(R + 1, W / 2), bestY(R + 1, H / 2);
        for (int y = 0; y < SH; y++) {
            for (int x = 0; x < SW; x++) {
                uint16_t rid = (uint16_t)ccMap[(size_t)y * SW + x];
                float d = distBnd[(size_t)y * SW + x];
                if (d > bestDist[rid]) {
                    bestDist[rid] = d;
                    bestX[rid] = x * 2 + 1;
                    bestY[rid] = y * 2 + 1;
                }
            }
        }

        // Map each final region to nearest palette color in finalCenters, then compact used palette indices
        std::vector<int> regRawPal(R + 1, 0);
        std::vector<double> palSumR(FK, 0), palSumG(FK, 0), palSumB(FK, 0);
        std::vector<int> palArea(FK, 0);
        for (uint16_t rid = 1; rid <= R; rid++) {
            int cnt = std::max(1, regArea[rid]);
            uint8_t mr = (uint8_t)std::min(255.0, sumR[rid] / cnt);
            uint8_t mg = (uint8_t)std::min(255.0, sumG[rid] / cnt);
            uint8_t mb = (uint8_t)std::min(255.0, sumB[rid] / cnt);
            Oklab3 ml = rgb_to_oklab(mr, mg, mb);
            float best = 1e30f;
            int bestP = 0;
            for (int c = 0; c < FK; c++) {
                float d = oklab_dist2(ml, finalCenters[c]);
                if (d < best) { best = d; bestP = c; }
            }
            regRawPal[rid] = bestP;
            palSumR[bestP] += sumR[rid];
            palSumG[bestP] += sumG[rid];
            palSumB[bestP] += sumB[rid];
            palArea[bestP] += regArea[rid];
        }

        // Post-assignment same-color neighbor merging via union-find
        {
            std::vector<uint16_t> pParent(R + 1);
            for (uint16_t i = 0; i <= R; i++) pParent[i] = i;
            auto pFind = [&](uint16_t a) {
                while (pParent[a] != a) {
                    pParent[a] = pParent[pParent[a]];
                    a = pParent[a];
                }
                return a;
            };
            bool mergedAny = false;
            for (int y = 0; y < H; y++) {
                for (int x = 0; x < W; x++) {
                    size_t i = (size_t)y * W + x;
                    uint16_t a = idMap[i];
                    if (x + 1 < W) {
                        uint16_t b = idMap[i + 1];
                        if (a != b && regRawPal[a] == regRawPal[b]) {
                            uint16_t ra = pFind(a), rb = pFind(b);
                            if (ra != rb) { pParent[rb] = ra; mergedAny = true; }
                        }
                    }
                    if (y + 1 < H) {
                        uint16_t d = idMap[i + W];
                        if (a != d && regRawPal[a] == regRawPal[d]) {
                            uint16_t ra = pFind(a), rd = pFind(d);
                            if (ra != rd) { pParent[rd] = ra; mergedAny = true; }
                        }
                    }
                }
            }
            bool hasEmptyRegion = false;
            for (uint16_t oldId = 1; oldId <= R; oldId++) {
                if (regArea[oldId] == 0) { hasEmptyRegion = true; break; }
            }
            if (mergedAny || hasEmptyRegion) {
                std::unordered_map<uint16_t, uint16_t> rMap;
                uint16_t newR = 0;
                for (size_t i = 0; i < N; i++) {
                    uint16_t rt = pFind(idMap[i]);
                    auto it = rMap.find(rt);
                    if (it == rMap.end()) {
                        newR++;
                        rMap[rt] = newR;
                        idMap[i] = newR;
                    } else {
                        idMap[i] = it->second;
                    }
                }
                std::vector<int> nArea(newR + 1, 0), nRawPal(newR + 1, 0);
                std::vector<double> nSumR(newR + 1, 0), nSumG(newR + 1, 0), nSumB(newR + 1, 0);
                std::vector<float> nBestDist(newR + 1, -1.0f);
                std::vector<int> nBestX(newR + 1, W / 2), nBestY(newR + 1, H / 2);
                for (uint16_t oldId = 1; oldId <= R; oldId++) {
                    if (regArea[oldId] == 0) continue;
                    auto it = rMap.find(pFind(oldId));
                    if (it == rMap.end()) continue;
                    uint16_t nid = it->second;
                    nArea[nid] += regArea[oldId];
                    nSumR[nid] += sumR[oldId];
                    nSumG[nid] += sumG[oldId];
                    nSumB[nid] += sumB[oldId];
                    nRawPal[nid] = regRawPal[oldId];
                    if (bestDist[oldId] > nBestDist[nid]) {
                        nBestDist[nid] = bestDist[oldId];
                        nBestX[nid] = bestX[oldId];
                        nBestY[nid] = bestY[oldId];
                    }
                }
                R = newR;
                regArea.swap(nArea);
                sumR.swap(nSumR);
                sumG.swap(nSumG);
                sumB.swap(nSumB);
                regRawPal.swap(nRawPal);
                bestDist.swap(nBestDist);
                bestX.swap(nBestX);
                bestY.swap(nBestY);
            }
        }

        std::vector<int> palRemap(FK, -1);
        NSMutableArray *paletteJson = [NSMutableArray array];
        int pIdx = 0;
        for (int c = 0; c < FK; c++) {
            if (palArea[c] <= 0) continue;
            pIdx++;
            palRemap[c] = pIdx;
            int pr = (int)std::min(255.0, palSumR[c] / palArea[c] + 0.5);
            int pg = (int)std::min(255.0, palSumG[c] / palArea[c] + 0.5);
            int pb = (int)std::min(255.0, palSumB[c] / palArea[c] + 0.5);
            NSString *hex = [NSString stringWithFormat:@"#%02X%02X%02X", pr, pg, pb];
            [paletteJson addObject:@{
                @"idx": @(pIdx),
                @"name": [NSString stringWithFormat:@"Tone %d", pIdx],
                @"hex": hex,
                @"is_mix": @NO,
                @"recipe": [NSNull null]
            }];
        }

        // 7. Write 16-bit RG id_map.png
        std::vector<uint8_t> idRGBA(N * 4, 255);
        for (size_t i = 0; i < N; i++) {
            uint16_t rid = idMap[i];
            idRGBA[i * 4 + 0] = (uint8_t)(rid & 0xFF);
            idRGBA[i * 4 + 1] = (uint8_t)((rid >> 8) & 0xFF);
            idRGBA[i * 4 + 2] = 0;
            idRGBA[i * 4 + 3] = 255;
        }
        if (!save_rgba_png(idRGBA, W, H, [outDir stringByAppendingPathComponent:@"id_map.png"])) {
            if (outError) *outError = @"Failed to save id_map.png.";
            return NO;
        }

        // 8. Generate smooth Chaikin anti-aliased espresso #2B2521 boundary lineart.png
        std::vector<uint8_t> lineRGBA;
        render_smooth_lineart_cg(idMap, W, H, lineRGBA);
        if (!save_rgba_unpremul_png(lineRGBA, W, H, [outDir stringByAppendingPathComponent:@"lineart.png"])) {
            if (outError) *outError = @"Failed to save lineart.png.";
            return NO;
        }

        // 9. Write meta.json + seeds.json
        NSMutableArray *regionsJson = [NSMutableArray arrayWithCapacity:R];
        NSMutableArray *seedsJson = [NSMutableArray arrayWithCapacity:R];
        for (uint16_t rid = 1; rid <= R; rid++) {
            int cnt = std::max(1, regArea[rid]);
            double mr = (sumR[rid] / cnt) / 255.0;
            double mg = (sumG[rid] / cnt) / 255.0;
            double mb = (sumB[rid] / cnt) / 255.0;
            double luma = 0.299 * mr + 0.587 * mg + 0.114 * mb;
            double ux = (double)bestX[rid] / (double)W;
            double uy = (double)bestY[rid] / (double)H;
            double inscr = std::max(4.0, (double)bestDist[rid] * 2.0);
            int targetP = palRemap[regRawPal[rid]];
            [regionsJson addObject:@{
                @"id": @(rid),
                @"target_palette_idx": @(targetP),
                @"centroid_uv": @[@(ux), @(uy)],
                @"area_px": @(regArea[rid]),
                @"inscribed_radius_px": @(inscr),
                @"canonical_luma": @(luma)
            }];
            [seedsJson addObject:@{
                @"id": @(rid),
                @"uv": @[@(ux), @(uy)]
            }];
        }

        NSDictionary *meta = @{
            @"schema_version": @1,
            @"canvas_id": canvasId,
            @"title": title.length > 0 ? title : @"My Photo",
            @"subtitle": [NSString stringWithFormat:@"My Photo · %@", difficulty.length > 0 ? difficulty : @"Relaxing"],
            @"pack_id": @"custom_photos",
            @"category": @"My Photos",
            @"difficulty": difficulty.length > 0 ? difficulty : @"Relaxing",
            @"has_art_color": @YES,
            @"is_custom_photo": @YES,
            @"tier": @1,
            @"width": @(W),
            @"height": @(H),
            @"layer_count": @1,
            @"region_count": @(R),
            @"palette": paletteJson,
            @"regions": regionsJson
        };
        NSData *metaData = [NSJSONSerialization dataWithJSONObject:meta options:NSJSONWritingPrettyPrinted error:nil];
        if (metaData == nil || ![metaData writeToFile:[outDir stringByAppendingPathComponent:@"meta.json"] atomically:YES]) {
            if (outError) *outError = @"Failed to write meta.json.";
            return NO;
        }
        NSData *seedsData = [NSJSONSerialization dataWithJSONObject:@{@"seeds": seedsJson} options:0 error:nil];
        if (seedsData != nil) {
            [seedsData writeToFile:[outDir stringByAppendingPathComponent:@"seeds.json"] atomically:YES];
        }
        (void)sha256_hex(metaData);
        return YES;
    }
}
