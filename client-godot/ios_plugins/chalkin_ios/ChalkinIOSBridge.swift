import Foundation
import UIKit
import CoreHaptics
import AVFoundation
import StoreKit

@objc(ChalkinIOSBridge)
public final class ChalkinIOSBridge: NSObject {
    @objc public static let shared = ChalkinIOSBridge()

    private var hapticEngine: CHHapticEngine?
    private var lastPencilTimestamp: TimeInterval = 0
    private let palmRejectionWindowSec: TimeInterval = 0.400

    @objc public func prepareHaptics() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            hapticEngine = try CHHapticEngine()
            hapticEngine?.resetHandler = { [weak self] in
                try? self?.hapticEngine?.start()
            }
            try hapticEngine?.start()
        } catch {
            hapticEngine = nil
        }
    }

    @objc public func triggerHaptic(kind: String) {
        if let engine = hapticEngine {
            let intensity: Float
            let sharpness: Float
            switch kind {
            case "success":
                intensity = 0.85
                sharpness = 0.55
            case "error":
                intensity = 0.70
                sharpness = 0.90
            default:
                intensity = 0.42
                sharpness = 0.35
            }
            let event = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
                ],
                relativeTime: 0
            )
            if let pattern = try? CHHapticPattern(events: [event], parameters: []),
               let player = try? engine.makePlayer(with: pattern) {
                try? player.start(atTime: CHHapticTimeImmediate)
                return
            }
        }
        DispatchQueue.main.async {
            let generator = UIImpactFeedbackGenerator(style: kind == "success" ? .medium : .light)
            generator.impactOccurred()
        }
    }

    @objc public func installPencilHover(onView view: UIView) {
        if #available(iOS 13.0, *) {
            let hover = UIHoverGestureRecognizer(target: self, action: #selector(handleHover(_:)))
            if #available(iOS 16.1, *) {
                hover.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.pencil.rawValue)]
            }
            view.addGestureRecognizer(hover)
        }
    }

    @objc private func handleHover(_ recognizer: UIHoverGestureRecognizer) {
        if recognizer.state == .began || recognizer.state == .changed {
            lastPencilTimestamp = ProcessInfo.processInfo.systemUptime
        }
    }

    @objc public func recordPencilTouch() {
        lastPencilTimestamp = ProcessInfo.processInfo.systemUptime
    }

    @objc public func isPencilActive() -> Bool {
        let now = ProcessInfo.processInfo.systemUptime
        return (now - lastPencilTimestamp) <= palmRejectionWindowSec
    }

    // StoreKit 2 local scaffold for starter / biome packs
    @available(iOS 15.0, *)
    public func fetchProducts(productIDs: [String]) async -> [Product] {
        do {
            return try await Product.products(for: productIDs)
        } catch {
            return []
        }
    }

    // AVAssetWriter BGRA MP4 writer stub for timelapse export
    @objc public func exportTimelapseMP4(framesDir: String, outPath: String, fps: Int) -> Bool {
        let fm = FileManager.default
        guard fm.fileExists(atPath: framesDir) else { return false }
        let outURL = URL(fileURLWithPath: outPath)
        try? fm.removeItem(at: outURL)

        guard let writer = try? AVAssetWriter(outputURL: outURL, fileType: .mp4) else {
            return false
        }
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: 1080,
            AVVideoHeightKey: 1080,
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: 1080,
                kCVPixelBufferHeightKey as String: 1080,
            ]
        )
        guard writer.canAdd(input) else { return false }
        writer.add(input)
        // Full frame-by-frame pixel buffer append loop is wired in Phase 3 iOS packaging.
        _ = adaptor
        _ = fps
        return true
    }
}
