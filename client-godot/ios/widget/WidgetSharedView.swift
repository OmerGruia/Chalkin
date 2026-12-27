import SwiftUI
#if os(iOS)
import WidgetKit
#endif

// Palette tokens mirrored from client-godot/autoload/game_state.gd (LIGHT_TOKENS / NIGHT_TOKENS).
enum ChalkinWidgetPalette {
    static func bg(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x1E1B18) : Color(hex: 0xF5F0E6)
    }

    static func surface(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x2A2521) : Color(hex: 0xFAF7F2)
    }

    static func surfaceAlt(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x36302B) : Color(hex: 0xEFE8DA)
    }

    static func text(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xF4EFE6) : Color(hex: 0x241F1A)
    }

    static func textMuted(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0xB8AEA2) : Color(hex: 0x6E655B)
    }

    static func accent(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x6B9AC4) : Color(hex: 0x3D5A80)
    }

    static func border(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(hex: 0x463E37) : Color(hex: 0xD9CEBE)
    }

    static func backgroundGradient(_ scheme: ColorScheme) -> LinearGradient {
        LinearGradient(
            colors: [
                surface(scheme),
                scheme == .dark ? bg(scheme) : surfaceAlt(scheme),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

private extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1.0)
    }
}

enum ChalkinWidgetKind: String, Codable, Equatable {
    case progress
    case finished
    case empty
}

struct ChalkinWidgetSnapshot: Codable, Equatable {
    let kind: ChalkinWidgetKind
    let title: String
    let percent: Int
    let pack: String
    let id: String
    let image: String

    static let empty = ChalkinWidgetSnapshot(
        kind: .empty,
        title: "",
        percent: 0,
        pack: "",
        id: "",
        image: ""
    )

    var clampedPercent: Int {
        min(100, max(0, percent))
    }

    var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var deepLinkURL: URL {
        guard kind != .empty,
              Self.isValidToken(pack),
              Self.isValidToken(id),
              let url = URL(string: "chalkin://paint?pack=\(pack)&id=\(id)") else {
            return URL(string: "chalkin://open")!
        }
        return url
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

    static func sanitized(from raw: Data?) -> ChalkinWidgetSnapshot {
        guard let raw = raw,
              let decoded = try? JSONDecoder().decode(ChalkinWidgetSnapshot.self, from: raw) else {
            return .empty
        }
        if decoded.kind == .empty || decoded.trimmedTitle.isEmpty {
            return .empty
        }
        // Only allow a bare filename (no directory traversal or absolute paths).
        // If empty or unsafe, drop the image name so title and percent still show
        // with the Chalkin plant in the picture slot.
        let fileName = decoded.image
        let safeImage = (!fileName.isEmpty
            && !fileName.contains("/")
            && !fileName.contains("\\")
            && !fileName.contains("..")) ? fileName : ""
        return ChalkinWidgetSnapshot(
            kind: decoded.kind,
            title: decoded.trimmedTitle,
            percent: decoded.clampedPercent,
            pack: decoded.pack,
            id: decoded.id,
            image: safeImage
        )
    }
}

enum ChalkinWidgetFamily {
    case small
    case medium
}

struct ChalkinWidgetContentView: View {
    let family: ChalkinWidgetFamily
    let snapshot: ChalkinWidgetSnapshot
    let artwork: Image?
    let emptyArt: Image?
    let isTinted: Bool
    @Environment(\.colorScheme) private var colorScheme

    init(
        family: ChalkinWidgetFamily,
        snapshot: ChalkinWidgetSnapshot,
        artwork: Image?,
        emptyArt: Image?,
        isTinted: Bool = false
    ) {
        self.family = family
        self.snapshot = snapshot
        self.artwork = artwork
        self.emptyArt = emptyArt
        self.isTinted = isTinted
    }

    private var accessibilityText: String {
        switch snapshot.kind {
        case .empty:
            return "Start painting"
        case .finished:
            return "\(snapshot.trimmedTitle), finished"
        case .progress:
            return "\(snapshot.trimmedTitle), \(snapshot.clampedPercent) percent painted. Keep painting"
        }
    }

    var body: some View {
        Group {
            switch family {
            case .small:
                smallBody
            case .medium:
                mediumBody
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var smallBody: some View {
        if snapshot.kind == .empty {
            VStack(spacing: 8) {
                emptyArtView(size: 74)
                Text("Start painting")
                    .font(.system(size: 13, weight: .medium, design: .serif))
                    .foregroundStyle(isTinted ? Color.primary : ChalkinWidgetPalette.text(colorScheme))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(12)
        } else if let artwork = artwork {
            ZStack(alignment: .bottomLeading) {
                GeometryReader { geo in
                    desaturatedIfTinted(artwork.resizable())
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                    .mask {
                        if isTinted {
                            // Fade the picture out near the bottom instead of laying down a black
                            // scrim that WidgetKit turns into a solid tint wash in tinted/clear mode.
                            LinearGradient(
                                stops: [
                                    .init(color: .white, location: 0.0),
                                    .init(color: .white, location: 0.38),
                                    .init(color: .white.opacity(0.18), location: 0.72),
                                    .init(color: .clear, location: 1.0),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        } else {
                            Color.white
                        }
                    }
                }

                if !isTinted {
                    LinearGradient(
                        colors: [
                            .clear,
                            Color(white: colorScheme == .dark ? 0.08 : 0.10, opacity: 0.55),
                            Color(white: colorScheme == .dark ? 0.06 : 0.08, opacity: 0.80),
                        ],
                        startPoint: .init(x: 0.5, y: 0.34),
                        endPoint: .bottom
                    )
                }

                VStack(alignment: .leading, spacing: 2.5) {
                    Text(snapshot.trimmedTitle)
                        .font(.system(size: 13, weight: .semibold, design: .serif))
                        .foregroundStyle(isTinted ? Color.primary : .white)
                        .lineLimit(2)
                        .minimumScaleFactor(0.80)
                        .multilineTextAlignment(.leading)
                        .shadow(color: isTinted ? .clear : .black.opacity(0.28), radius: 2, y: 1)

                    if snapshot.kind == .finished {
                        Text("Finished")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(isTinted ? Color.secondary : .white.opacity(0.94))
                            .lineLimit(1)
                    } else {
                        HStack(spacing: 6) {
                            Text("\(snapshot.clampedPercent)%")
                                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                .foregroundStyle(isTinted ? Color.primary : .white)
                            miniProgressBar(
                                fraction: Double(snapshot.clampedPercent) / 100.0,
                                track: isTinted ? Color.primary.opacity(0.28) : .white.opacity(0.34),
                                fill: isTinted ? Color.primary : .white
                            )
                        }
                    }
                }
                .padding(.horizontal, 13)
                .padding(.bottom, 12)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        } else {
            // No picture: show the Chalkin plant on the paper background with title and percentage.
            VStack(spacing: 6) {
                Spacer(minLength: 0)
                emptyArtView(size: 58)
                Spacer(minLength: 2)
                VStack(alignment: .leading, spacing: 2.5) {
                    Text(snapshot.trimmedTitle)
                        .font(.system(size: 13, weight: .semibold, design: .serif))
                        .foregroundStyle(isTinted ? Color.primary : ChalkinWidgetPalette.text(colorScheme))
                        .lineLimit(2)
                        .minimumScaleFactor(0.82)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if snapshot.kind == .finished {
                        Text("Finished")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(isTinted ? Color.secondary : ChalkinWidgetPalette.accent(colorScheme))
                            .lineLimit(1)
                    } else {
                        HStack(spacing: 6) {
                            Text("\(snapshot.clampedPercent)%")
                                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                .foregroundStyle(isTinted ? Color.primary : ChalkinWidgetPalette.accent(colorScheme))
                            miniProgressBar(
                                fraction: Double(snapshot.clampedPercent) / 100.0,
                                track: isTinted ? Color.primary.opacity(0.22) : ChalkinWidgetPalette.border(colorScheme),
                                fill: isTinted ? Color.primary : ChalkinWidgetPalette.accent(colorScheme)
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private var mediumBody: some View {
        if snapshot.kind == .empty {
            GeometryReader { geo in
                let artSize = min(96, max(64, geo.size.height - 44))
                HStack(spacing: 18) {
                    emptyArtView(size: artSize)
                    Text("Start painting")
                        .font(.system(size: 19, weight: .semibold, design: .serif))
                        .foregroundStyle(isTinted ? Color.primary : ChalkinWidgetPalette.text(colorScheme))
                        .lineLimit(2)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
            }
        } else {
            GeometryReader { geo in
                let vPad: CGFloat = 12
                let hPad: CGFloat = geo.size.width < 310 ? 12 : 14
                let gap: CGFloat = geo.size.width < 310 ? 12 : 14
                let artSize = max(64, geo.size.height - vPad * 2)
                let titleSize: CGFloat = geo.size.width < 310 ? 15.5 : 17

                HStack(spacing: gap) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(isTinted ? Color.clear : ChalkinWidgetPalette.surfaceAlt(colorScheme))
                        if let artwork = artwork {
                            desaturatedIfTinted(artwork.resizable())
                                .scaledToFill()
                                .frame(width: artSize, height: artSize)
                                .clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        } else {
                            emptyArtView(size: artSize * 0.68)
                        }
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(
                                isTinted ? Color.primary.opacity(0.25) : ChalkinWidgetPalette.border(colorScheme),
                                lineWidth: 1
                            )
                    }
                    .frame(width: artSize, height: artSize)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(snapshot.trimmedTitle)
                            .font(.system(size: titleSize, weight: .semibold, design: .serif))
                            .foregroundStyle(isTinted ? Color.primary : ChalkinWidgetPalette.text(colorScheme))
                            .lineLimit(2)
                            .minimumScaleFactor(0.82)
                            .fixedSize(horizontal: false, vertical: true)

                        if snapshot.kind == .finished {
                            Text("Finished")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(isTinted ? Color.secondary : ChalkinWidgetPalette.accent(colorScheme))
                                .lineLimit(1)
                        } else {
                            Text("\(snapshot.clampedPercent)% painted")
                                .font(.system(size: 13, weight: .medium).monospacedDigit())
                                .foregroundStyle(isTinted ? Color.primary : ChalkinWidgetPalette.accent(colorScheme))
                                .lineLimit(1)

                            miniProgressBar(
                                fraction: Double(snapshot.clampedPercent) / 100.0,
                                track: isTinted ? Color.primary.opacity(0.22) : ChalkinWidgetPalette.border(colorScheme),
                                fill: isTinted ? Color.primary : ChalkinWidgetPalette.accent(colorScheme)
                            )
                            .frame(maxWidth: 160)

                            Text("Keep painting")
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(isTinted ? Color.secondary : ChalkinWidgetPalette.textMuted(colorScheme))
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, hPad)
                .padding(.vertical, vPad)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private func desaturatedIfTinted(_ image: Image) -> some View {
        #if os(iOS)
        if #available(iOS 18.0, *), isTinted {
            image.widgetAccentedRenderingMode(.desaturated)
        } else {
            image
        }
        #else
        image
        #endif
    }

    @ViewBuilder
    private func emptyArtView(size: CGFloat) -> some View {
        if let emptyArt = emptyArt {
            let showBadge = colorScheme == .dark && !isTinted
            ZStack {
                if showBadge {
                    Circle()
                        .fill(ChalkinWidgetPalette.bg(.light))
                        .overlay(
                            Circle()
                                .strokeBorder(ChalkinWidgetPalette.border(.dark), lineWidth: 1)
                        )
                        .frame(width: size + 10, height: size + 10)
                }
                desaturatedIfTinted(emptyArt.resizable())
                    .scaledToFit()
                    .frame(width: size, height: size)
            }
            .frame(width: showBadge ? size + 10 : size,
                   height: showBadge ? size + 10 : size)
        } else {
            Image(systemName: "paintbrush.pointed")
                .font(.system(size: size * 0.48, weight: .light))
                .foregroundStyle(isTinted ? Color.primary : ChalkinWidgetPalette.accent(colorScheme))
                .frame(width: size, height: size)
        }
    }

    private func miniProgressBar(fraction: Double, track: Color, fill: Color) -> some View {
        let clamped = min(1.0, max(0.0, fraction))
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(track)
                Capsule(style: .continuous)
                    .fill(fill)
                    .frame(width: max(clamped > 0 ? 4 : 0, geo.size.width * clamped))
            }
        }
        .frame(height: 4)
    }
}
