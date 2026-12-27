import SwiftUI
import UIKit
import WidgetKit

private enum ChalkinWidgetStore {
    static let appGroupID = "group.com.omergruia.chalkin"
    static let stateFileName = "widget_state.json"

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
    }

    static func load() -> (snapshot: ChalkinWidgetSnapshot, image: UIImage?, emptyArt: UIImage?) {
        guard let dir = containerURL else {
            return (.empty, nil, loadEmptyArt())
        }
        let stateURL = dir.appendingPathComponent(stateFileName)
        let data = try? Data(contentsOf: stateURL)
        let snapshot = ChalkinWidgetSnapshot.sanitized(from: data)
        guard snapshot.kind != .empty else {
            return (.empty, nil, loadEmptyArt())
        }
        var image: UIImage? = nil
        if !snapshot.image.isEmpty {
            let imageURL = dir.appendingPathComponent(snapshot.image)
            if let imageData = try? Data(contentsOf: imageURL) {
                image = UIImage(data: imageData)
            }
        }
        // Only load the bundled Chalkin plant when it will actually be displayed.
        let emptyArt: UIImage? = image == nil ? loadEmptyArt() : nil
        return (snapshot, image, emptyArt)
    }

    static func loadEmptyArt() -> UIImage? {
        guard let url = Bundle.main.url(forResource: "launch_logo", withExtension: "png"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return UIImage(data: data)
    }
}

struct ChalkinWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: ChalkinWidgetSnapshot
    let artwork: UIImage?
    let emptyArt: UIImage?
}

struct ChalkinWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> ChalkinWidgetEntry {
        ChalkinWidgetEntry(
            date: Date(),
            snapshot: .empty,
            artwork: nil,
            emptyArt: ChalkinWidgetStore.loadEmptyArt()
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (ChalkinWidgetEntry) -> Void) {
        let loaded = ChalkinWidgetStore.load()
        completion(
            ChalkinWidgetEntry(
                date: Date(),
                snapshot: loaded.snapshot,
                artwork: loaded.image,
                emptyArt: loaded.emptyArt
            )
        )
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ChalkinWidgetEntry>) -> Void) {
        let loaded = ChalkinWidgetStore.load()
        let entry = ChalkinWidgetEntry(
            date: Date(),
            snapshot: loaded.snapshot,
            artwork: loaded.image,
            emptyArt: loaded.emptyArt
        )
        completion(Timeline(entries: [entry], policy: .never))
    }
}

struct ChalkinWidgetEntryView: View {
    var entry: ChalkinWidgetEntry
    @Environment(\.widgetFamily) private var widgetFamily
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let family: ChalkinWidgetFamily = widgetFamily == .systemMedium ? .medium : .small
        let isTinted = renderingMode != .fullColor
        let art = entry.artwork.map { Image(uiImage: $0) }
        let empty = entry.emptyArt.map { Image(uiImage: $0) }

        ChalkinWidgetContentView(
            family: family,
            snapshot: entry.snapshot,
            artwork: art,
            emptyArt: empty,
            isTinted: isTinted
        )
        .widgetURL(entry.snapshot.deepLinkURL)
        .containerBackground(for: .widget) {
            if isTinted {
                Color.clear
            } else {
                ChalkinWidgetPalette.backgroundGradient(colorScheme)
            }
        }
    }
}

struct ChalkinHomeWidget: Widget {
    let kind: String = "ChalkinHomeWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ChalkinWidgetProvider()) { entry in
            ChalkinWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Chalkin")
        .description("Pick up where you left off.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

@main
struct ChalkinWidgetBundle: WidgetBundle {
    var body: some Widget {
        ChalkinHomeWidget()
    }
}
