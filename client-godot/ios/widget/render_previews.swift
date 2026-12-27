// Renders ChalkinWidgetContentView to PNG files on macOS via SwiftUI ImageRenderer.
// Run from repo root:
//   swiftc -O -parse-as-library -target arm64-apple-macos14.0 -framework SwiftUI -framework AppKit \
//     client-godot/ios/widget/WidgetSharedView.swift \
//     client-godot/ios/widget/render_previews.swift \
//     -o /tmp/render_widget_previews && /tmp/render_widget_previews <out_dir>
import AppKit
import Foundation
import SwiftUI

struct PreviewWrapper: View {
    let family: ChalkinWidgetFamily
    let size: CGSize
    let snapshot: ChalkinWidgetSnapshot
    let artwork: Image?
    let emptyArt: Image?
    let scheme: ColorScheme
    let isTinted: Bool

    var body: some View {
        ChalkinWidgetContentView(
            family: family,
            snapshot: snapshot,
            artwork: artwork,
            emptyArt: emptyArt,
            isTinted: isTinted
        )
        .frame(width: size.width, height: size.height)
        .background {
            if isTinted {
                Color(white: scheme == .dark ? 0.14 : 0.72)
            } else {
                ChalkinWidgetPalette.backgroundGradient(scheme)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .environment(\.colorScheme, scheme)
    }
}

func loadNSImage(path: String) -> NSImage? {
    guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
    return NSImage(data: data)
}

@MainActor
func renderCase(
    name: String,
    family: ChalkinWidgetFamily,
    size: CGSize,
    snapshot: ChalkinWidgetSnapshot,
    artwork: Image?,
    emptyArt: Image?,
    scheme: ColorScheme,
    isTinted: Bool,
    outDir: URL
) {
    let view = PreviewWrapper(
        family: family,
        size: size,
        snapshot: snapshot,
        artwork: artwork,
        emptyArt: emptyArt,
        scheme: scheme,
        isTinted: isTinted
    )
    let renderer = ImageRenderer(content: view)
    renderer.scale = 2.0
    guard let cg = renderer.cgImage,
          let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
        fputs("Failed to render \(name)\n", stderr)
        exit(1)
    }
    let fileURL = outDir.appendingPathComponent("\(name).png")
    try! png.write(to: fileURL)
    print("wrote \(fileURL.lastPathComponent)")
}

@main
struct RenderWidgetPreviews {
    @MainActor
    static func main() {
        let outDirPath = CommandLine.arguments.count > 1
            ? CommandLine.arguments[1]
            : "/private/tmp/claude-501/-Users-omergruia--t3-projects-chalkin/b800a6ad-fd93-4c93-94bb-71810ece9df4/scratchpad/widget-previews"
        let outDir = URL(fileURLWithPath: outDirPath)
        let fm = FileManager.default
        try? fm.createDirectory(at: outDir, withIntermediateDirectories: true)

        let cwd = fm.currentDirectoryPath
        let emptyNS = loadNSImage(path: "\(cwd)/client-godot/assets/splash/launch_logo.png")
        let artCandidates = [
            "\(cwd)/client-godot/assets/create_demo/painted.webp",
            "\(cwd)/client-godot/assets/mock_canvases/conservatory_teacup/thumb.webp",
            "\(cwd)/client-godot/assets/mock_canvases/ftue_sunlit_fern/thumb.webp",
        ]
        let artNS = artCandidates.compactMap { loadNSImage(path: $0) }.first
        let artImg = artNS.map { Image(nsImage: $0) }
        let emptyImg = emptyNS.map { Image(nsImage: $0) }

        let cases: [(String, ChalkinWidgetSnapshot, Bool)] = [
            ("progress", ChalkinWidgetSnapshot(kind: .progress, title: "Sunlit Fern", percent: 42, pack: "hero_studio", id: "ftue_sunlit_fern", image: "art.jpg"), true),
            ("finished", ChalkinWidgetSnapshot(kind: .finished, title: "Morning Teacup", percent: 100, pack: "conservatory", id: "conservatory_teacup", image: "art.jpg"), true),
            ("empty", .empty, false),
            ("long", ChalkinWidgetSnapshot(kind: .progress, title: "Quiet Afternoon Tea Beside the Sunlit Conservatory Window", percent: 67, pack: "conservatory", id: "conservatory_teacup", image: "art.jpg"), true),
            ("nopic", ChalkinWidgetSnapshot(kind: .progress, title: "Morning Teacup", percent: 42, pack: "conservatory", id: "conservatory_teacup", image: ""), false),
        ]

        let sizes: [(String, ChalkinWidgetFamily, CGSize)] = [
            ("small", .small, CGSize(width: 158, height: 158)),
            ("medium", .medium, CGSize(width: 338, height: 158)),
        ]
        let schemes: [(String, ColorScheme)] = [("light", .light), ("dark", .dark)]

        for (caseName, snap, useArt) in cases {
            for (famName, fam, sz) in sizes {
                for (schemeName, scheme) in schemes {
                    renderCase(
                        name: "\(famName)_\(schemeName)_\(caseName)",
                        family: fam,
                        size: sz,
                        snapshot: snap,
                        artwork: useArt ? artImg : nil,
                        emptyArt: emptyImg,
                        scheme: scheme,
                        isTinted: false,
                        outDir: outDir
                    )
                }
            }
        }

        // Additional medium sizes (smallest iPhone 292x141 and largest 364x170).
        let mediumSizes: [(String, CGSize)] = [
            ("medium_292x141", CGSize(width: 292, height: 141)),
            ("medium_364x170", CGSize(width: 364, height: 170)),
        ]
        for (label, sz) in mediumSizes {
            renderCase(
                name: "\(label)_light_progress",
                family: .medium,
                size: sz,
                snapshot: cases[0].1,
                artwork: artImg,
                emptyArt: emptyImg,
                scheme: .light,
                isTinted: false,
                outDir: outDir
            )
            renderCase(
                name: "\(label)_dark_nopic",
                family: .medium,
                size: sz,
                snapshot: cases[4].1,
                artwork: nil,
                emptyArt: emptyImg,
                scheme: .dark,
                isTinted: false,
                outDir: outDir
            )
        }

        // Tinted previews (with picture and no picture).
        for (famName, fam, sz) in sizes {
            renderCase(
                name: "\(famName)_tinted_progress",
                family: fam,
                size: sz,
                snapshot: cases[0].1,
                artwork: artImg,
                emptyArt: emptyImg,
                scheme: .dark,
                isTinted: true,
                outDir: outDir
            )
            renderCase(
                name: "\(famName)_tinted_nopic",
                family: fam,
                size: sz,
                snapshot: cases[4].1,
                artwork: nil,
                emptyArt: emptyImg,
                scheme: .dark,
                isTinted: true,
                outDir: outDir
            )
        }
    }
}
