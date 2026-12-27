import CoreGraphics
import Foundation
import ImageIO
import UIKit
import UniformTypeIdentifiers
import WidgetKit

/// Bridges `.widget_request` payloads from `Documents/exports/` into the shared
/// App Group container used by `ChalkinWidget`.
///
/// Ordering guarantees:
///   - A lock-protected generation counter is incremented synchronously on each
///     incoming request so older work can never overwrite newer state or leave
///     mismatched title/picture pairs.
///   - When an image is present and decodable: write the downscaled JPEG under a
///     fresh filename (`widget_art_<uuid>.jpg`), re-check generation, atomically
///     replace `widget_state.json`, then delete older `widget_art_*` files.
///   - When a `progress`/`finished` request has no image (or decoding/writing it
///     fails), still publish `title` and `percent` with `image: ""` and remove
///     old art so the widget shows the Chalkin plant where the picture goes.
///   - When a request is invalid or has an empty title, publish the empty state
///     and remove old art.
private enum ChalkinWidgetBridge {
    static let appGroupID = "group.com.omergruia.chalkin"
    static let stateFileName = "widget_state.json"
    static let artPrefix = "widget_art_"
    static let maxPixelSize = 600
    static let jpegQuality: CGFloat = 0.85

    static let queue = DispatchQueue(label: "com.omergruia.chalkin.widget")
    static let generationLock = NSLock()
    private static var latestGeneration: UInt64 = 0

    static func nextGeneration() -> UInt64 {
        generationLock.lock()
        latestGeneration &+= 1
        let gen = latestGeneration
        generationLock.unlock()
        return gen
    }

    static func isCurrent(_ generation: UInt64) -> Bool {
        generationLock.lock()
        let current = (generation == latestGeneration)
        generationLock.unlock()
        return current
    }

    static func isValidToken(_ value: String) -> Bool {
        let bytes = value.utf8
        guard (1...80).contains(bytes.count) else { return false }
        for b in bytes {
            let ok = (b >= 65 && b <= 90)   // A-Z
                || (b >= 97 && b <= 122)    // a-z
                || (b >= 48 && b <= 57)     // 0-9
                || b == 95                  // _
                || b == 45                  // -
            if !ok { return false }
        }
        return true
    }

    /// Acquires a UIKit background task and returns an idempotent completion closure
    /// that calls `endBackgroundTask` directly, exactly once across every path,
    /// including when the expiration handler fires before `beginBackgroundTask` returns.
    static func beginBackgroundTask() -> (() -> Void) {
        let app = UIApplication.shared
        let lock = NSLock()
        var taskID: UIBackgroundTaskIdentifier = .invalid
        var expired = false
        var ended = false

        let finish: () -> Void = {
            lock.lock()
            if ended {
                lock.unlock()
                return
            }
            expired = true
            let id = taskID
            if id != .invalid {
                taskID = .invalid
                ended = true
            }
            lock.unlock()
            if id != .invalid {
                app.endBackgroundTask(id)
            }
        }

        let acquired = app.beginBackgroundTask(withName: "chalkin.widget", expirationHandler: finish)
        var endNow = false
        lock.lock()
        if expired {
            if !ended {
                ended = true
                endNow = true
            }
        } else {
            taskID = acquired
        }
        lock.unlock()
        if endNow && acquired != .invalid {
            app.endBackgroundTask(acquired)
        }
        return finish
    }

    static func downscaleToJPEG(atPath imagePath: String) -> Data? {
        guard !imagePath.isEmpty else { return nil }
        let url = URL(fileURLWithPath: imagePath)
        guard FileManager.default.isReadableFile(atPath: url.path) else {
            NSLog("[Chalkin] widget image unreadable: %@", imagePath)
            return nil
        }
        let sourceOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false,
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions as CFDictionary) else {
            NSLog("[Chalkin] widget image source failed: %@", imagePath)
            return nil
        }
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: false,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) else {
            NSLog("[Chalkin] widget thumbnail decode failed: %@", imagePath)
            return nil
        }

        // Flatten onto warm paper (#F5F0E6) in sRGB so transparent PNGs look right
        // and the JPEG stays compact and memory-light for the widget extension.
        let width = max(1, cgImage.width)
        let height = max(1, cgImage.height)
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                  data: nil,
                  width: width,
                  height: height,
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: colorSpace,
                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
              ) else {
            return nil
        }
        ctx.setFillColor(red: 245.0 / 255.0, green: 240.0 / 255.0, blue: 230.0 / 255.0, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.interpolationQuality = .high
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let flattened = ctx.makeImage() else { return nil }

        let output = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(
            output,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {
            return nil
        }
        let destOptions: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: jpegQuality,
        ]
        CGImageDestinationAddImage(dest, flattened, destOptions as CFDictionary)
        guard CGImageDestinationFinalize(dest), output.length > 0 else {
            return nil
        }
        return output as Data
    }

    static func removeOldArt(in dir: URL, keeping keepName: String?) {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            return
        }
        for item in items {
            let name = item.lastPathComponent
            if name.hasPrefix(artPrefix) && name != keepName {
                try? fm.removeItem(at: item)
            }
        }
    }

    static func writeState(_ state: [String: Any], to dir: URL) -> Bool {
        guard let jsonData = try? JSONSerialization.data(withJSONObject: state, options: []) else {
            return false
        }
        let stateURL = dir.appendingPathComponent(stateFileName)
        do {
            try jsonData.write(to: stateURL, options: .atomic)
            return true
        } catch {
            NSLog("[Chalkin] widget state write failed: %@", error.localizedDescription)
            return false
        }
    }

    static func publishEmpty(in container: URL, generation: UInt64) {
        guard isCurrent(generation) else { return }
        let emptyState: [String: Any] = [
            "kind": "empty",
            "title": "",
            "percent": 0,
            "pack": "",
            "id": "",
            "image": "",
        ]
        if writeState(emptyState, to: container) {
            removeOldArt(in: container, keeping: nil)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    static func process(data: Data, generation: UInt64) {
        let finish = beginBackgroundTask()
        queue.async {
            defer { finish() }

            guard isCurrent(generation) else { return }
            guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) else {
                NSLog("[Chalkin] widget app group container unavailable: %@", appGroupID)
                return
            }

            guard let raw = try? JSONSerialization.jsonObject(with: data, options: []),
                  let dict = raw as? [String: Any],
                  let kind = dict["kind"] as? String else {
                NSLog("[Chalkin] widget request JSON invalid; publishing empty state")
                publishEmpty(in: container, generation: generation)
                return
            }

            if kind == "empty" {
                publishEmpty(in: container, generation: generation)
                return
            }

            guard kind == "progress" || kind == "finished" else {
                NSLog("[Chalkin] widget request unknown kind: %@; publishing empty state", kind)
                publishEmpty(in: container, generation: generation)
                return
            }

            let title = (dict["title"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else {
                NSLog("[Chalkin] widget request missing title; publishing empty state")
                publishEmpty(in: container, generation: generation)
                return
            }

            let rawPercent = (dict["percent"] as? NSNumber)?.intValue ?? 0
            let percent = min(100, max(0, rawPercent))

            let rawPack = dict["pack"] as? String ?? ""
            let rawID = dict["id"] as? String ?? ""
            let validLink = isValidToken(rawPack) && isValidToken(rawID)
            let pack = validLink ? rawPack : ""
            let id = validLink ? rawID : ""

            let imagePath = dict["image"] as? String ?? ""
            var newArtName = ""
            var newArtURL: URL? = nil

            if !imagePath.isEmpty {
                guard isCurrent(generation) else { return }
                if let jpegData = downscaleToJPEG(atPath: imagePath) {
                    guard isCurrent(generation) else { return }
                    let candidateName = "\(artPrefix)\(UUID().uuidString.lowercased()).jpg"
                    let candidateURL = container.appendingPathComponent(candidateName)
                    do {
                        try jpegData.write(to: candidateURL, options: .atomic)
                        newArtName = candidateName
                        newArtURL = candidateURL
                    } catch {
                        NSLog("[Chalkin] widget image write failed: %@", error.localizedDescription)
                    }
                }
            }

            guard isCurrent(generation) else {
                if let url = newArtURL {
                    try? FileManager.default.removeItem(at: url)
                }
                return
            }

            let state: [String: Any] = [
                "kind": kind,
                "title": title,
                "percent": percent,
                "pack": pack,
                "id": id,
                "image": newArtName,
            ]
            if writeState(state, to: container) {
                removeOldArt(in: container, keeping: newArtName.isEmpty ? nil : newArtName)
                WidgetCenter.shared.reloadAllTimelines()
            } else if let url = newArtURL {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }
}

@_cdecl("chalkin_widget_apply_request")
public func chalkin_widget_apply_request(_ bytes: UnsafePointer<UInt8>?, _ length: Int) {
    let generation = ChalkinWidgetBridge.nextGeneration()
    let data: Data
    if let bytes = bytes, length > 0 {
        data = Data(bytes: bytes, count: length)
    } else {
        data = Data()
    }
    ChalkinWidgetBridge.process(data: data, generation: generation)
}
