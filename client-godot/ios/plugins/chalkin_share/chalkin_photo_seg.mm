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

struct Lab3 {
    float L, a, b;
};

static inline float srgb_to_linear(float c) {
    return (c <= 0.04045f) ? (c / 12.92f) : powf((c + 0.055f) / 1.055f, 2.4f);
}

static inline float lab_f(float t) {
    return (t > 0.008856f) ? cbrtf(t) : (7.787f * t + 16.0f / 116.0f);
}

static inline Lab3 rgb_to_lab(uint8_t r8, uint8_t g8, uint8_t b8) {
    float r = srgb_to_linear(r8 / 255.0f);
    float g = srgb_to_linear(g8 / 255.0f);
    float b = srgb_to_linear(b8 / 255.0f);
    float x = (r * 0.4124564f + g * 0.3575761f + b * 0.1804375f) / 0.95047f;
    float y = (r * 0.2126729f + g * 0.7151522f + b * 0.0721750f);
    float z = (r * 0.0193339f + g * 0.1191920f + b * 0.9503041f) / 1.08883f;
    float fx = lab_f(x);
    float fy = lab_f(y);
    float fz = lab_f(z);
    return {116.0f * fy - 16.0f, 500.0f * (fx - fy), 200.0f * (fy - fz)};
}

static inline float lab_dist2(const Lab3 &u, const Lab3 &v) {
    float dL = u.L - v.L;
    float da = u.a - v.a;
    float db = u.b - v.b;
    return dL * dL + da * da + db * db;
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

        // 3. Downsample 2x (450x600) for super-fast K-means++ in CIELAB
        const int SW = W / 2;
        const int SH = H / 2;
        const size_t SN = (size_t)SW * (size_t)SH;
        std::vector<Lab3> sLab(SN);
        for (int y = 0; y < SH; y++) {
            for (int x = 0; x < SW; x++) {
                size_t p3 = ((size_t)(y * 2) * W + (x * 2)) * 3;
                sLab[(size_t)y * SW + x] = rgb_to_lab(smoothRGB[p3], smoothRGB[p3 + 1], smoothRGB[p3 + 2]);
            }
        }

        int K = std::max(8, std::min(24, targetColors));
        std::vector<Lab3> centers;
        centers.reserve(K);
        // Deterministic K-means++ seeding (subsampled stride 19)
        centers.push_back(sLab[SN / 2]);
        std::vector<float> minD2(SN, 1e30f);
        for (int c = 1; c < K; c++) {
            float bestD = -1.0f;
            size_t bestIdx = 0;
            const Lab3 &lastC = centers.back();
            for (size_t i = 0; i < SN; i += 17) {
                float d = lab_dist2(sLab[i], lastC);
                if (d < minD2[i]) minD2[i] = d;
                if (minD2[i] > bestD) {
                    bestD = minD2[i];
                    bestIdx = i;
                }
            }
            centers.push_back(sLab[bestIdx]);
        }

        // 8 Lloyd iterations on stride-5 subsample
        std::vector<Lab3> sumC(K);
        std::vector<int> cntC(K);
        for (int iter = 0; iter < 8; iter++) {
            for (int c = 0; c < K; c++) { sumC[c] = {0, 0, 0}; cntC[c] = 0; }
            for (size_t i = 0; i < SN; i += 5) {
                float best = 1e30f;
                int bestK = 0;
                for (int c = 0; c < K; c++) {
                    float d = lab_dist2(sLab[i], centers[c]);
                    if (d < best) { best = d; bestK = c; }
                }
                sumC[bestK].L += sLab[i].L;
                sumC[bestK].a += sLab[i].a;
                sumC[bestK].b += sLab[i].b;
                cntC[bestK]++;
            }
            for (int c = 0; c < K; c++) {
                if (cntC[c] > 0) {
                    centers[c].L = sumC[c].L / cntC[c];
                    centers[c].a = sumC[c].a / cntC[c];
                    centers[c].b = sumC[c].b / cntC[c];
                }
            }
        }

        // Merge perceptually near-duplicate centers (tighter threshold for Masterpiece to keep rich detail)
        std::vector<bool> activeC(K, true);
        const float mergeDelta = (maxRegions > 200) ? 7.5f : ((maxRegions > 100) ? 9.0f : 10.5f);
        const float mergeThresh2 = mergeDelta * mergeDelta;
        for (int i = 0; i < K; i++) {
            if (!activeC[i]) continue;
            for (int j = i + 1; j < K; j++) {
                if (!activeC[j]) continue;
                if (lab_dist2(centers[i], centers[j]) < mergeThresh2) {
                    int ti = std::max(1, cntC[i]);
                    int tj = std::max(1, cntC[j]);
                    centers[i].L = (centers[i].L * ti + centers[j].L * tj) / (ti + tj);
                    centers[i].a = (centers[i].a * ti + centers[j].a * tj) / (ti + tj);
                    centers[i].b = (centers[i].b * ti + centers[j].b * tj) / (ti + tj);
                    cntC[i] += cntC[j];
                    activeC[j] = false;
                }
            }
        }
        std::vector<Lab3> finalCenters;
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
                float d = lab_dist2(sLab[i], finalCenters[c]);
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
                float cd = sqrtf(lab_dist2(finalCenters[ccColor[r]], finalCenters[ccColor[nb]]));
                float score = cd - std::min(12.0f, kv.second * 0.15f);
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
                    adj[bestNb][nb2] += kv.second;
                    adj[nb2][bestNb] += kv.second;
                }
            }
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

        // Upsample id_map to 900x1200 (2x nearest + 1 majority smoothing pass for crisp curves)
        std::vector<uint16_t> idMap(N, 1);
        for (int y = 0; y < H; y++) {
            int sy = std::min(SH - 1, y / 2);
            for (int x = 0; x < W; x++) {
                int sx = std::min(SW - 1, x / 2);
                idMap[(size_t)y * W + x] = (uint16_t)ccMap[(size_t)sy * SW + sx];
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
            Lab3 ml = rgb_to_lab(mr, mg, mb);
            float best = 1e30f;
            int bestP = 0;
            for (int c = 0; c < FK; c++) {
                float d = lab_dist2(ml, finalCenters[c]);
                if (d < best) { best = d; bestP = c; }
            }
            regRawPal[rid] = bestP;
            palSumR[bestP] += sumR[rid];
            palSumG[bestP] += sumG[rid];
            palSumB[bestP] += sumB[rid];
            palArea[bestP] += regArea[rid];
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

        // 8. Generate crisp anti-aliased espresso #2B2521 boundary lineart.png
        std::vector<uint8_t> edgeMask(N, 0);
        for (int y = 0; y < H - 1; y++) {
            for (int x = 0; x < W - 1; x++) {
                size_t i = (size_t)y * W + x;
                uint16_t c = idMap[i];
                if (idMap[i + 1] != c || idMap[i + W] != c) {
                    edgeMask[i] = 255;
                    edgeMask[i + 1] = 200;
                    edgeMask[i + W] = 200;
                }
            }
        }
        std::vector<uint8_t> lineRGBA(N * 4, 0);
        for (int y = 0; y < H; y++) {
            for (int x = 0; x < W; x++) {
                size_t i = (size_t)y * W + x;
                int acc = edgeMask[i] * 4;
                int wsum = 4;
                if (x > 0) { acc += edgeMask[i - 1]; wsum++; }
                if (x + 1 < W) { acc += edgeMask[i + 1]; wsum++; }
                if (y > 0) { acc += edgeMask[i - W]; wsum++; }
                if (y + 1 < H) { acc += edgeMask[i + W]; wsum++; }
                uint8_t a = (uint8_t)std::min(235, (acc / wsum));
                lineRGBA[i * 4 + 0] = 0x2B;
                lineRGBA[i * 4 + 1] = 0x25;
                lineRGBA[i * 4 + 2] = 0x21;
                lineRGBA[i * 4 + 3] = a;
            }
        }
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
