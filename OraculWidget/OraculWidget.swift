import SwiftUI
import WidgetKit

extension WidgetSnapshot.Entry: TimelineEntry {}

private struct DailyProvider: TimelineProvider {
    typealias Entry = WidgetSnapshot.Entry

    func placeholder(in context: Context) -> Entry {
        Entry(date: Date(), snapshot: .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: Date(), snapshot: WidgetSnapshot.load() ?? .empty))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let now = Date()
        let midnight = WidgetSnapshot.nextMidnight(after: now)
        let snapshot = WidgetSnapshot.load() ?? .empty
        // Pre-supply the empty state: no stale prediction if WidgetKit delays the refresh.
        let entries = [now, midnight].map { Entry(date: $0, snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

private struct DailyReceiptView: View {
    let entry: WidgetSnapshot.Entry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    private var language: AppLanguage { entry.language }
    private var isAccessory: Bool { family == .accessoryCircular || family == .accessoryRectangular }
    private var receipt: WidgetReceipt {
        WidgetReceipt(entry: entry, wide: family == .systemMedium,
                      fullColor: renderingMode == .fullColor && showsBackground)
    }

    var body: some View {
        Group {
            if #available(iOS 17, *) {
                content.containerBackground(for: .widget) { background }
            } else {
                content.background { background }
            }
        }
        .widgetURL(WidgetSnapshot.dailyURL)
    }

    @ViewBuilder private var background: some View {
        // Tinted and Lock Screen widgets use the system's own contrast.
        if !isAccessory && renderingMode == .fullColor { receipt.surface }
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: entry.prediction == nil ? "printer.fill" : "checkmark.seal.fill")
                    .font(.title2)
                    .widgetAccentable()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(entry.prediction == nil
                ? language.text(russian: "Пробить чек дня", english: "Print daily receipt", ukrainian: "Пробити чек дня")
                : language.text(russian: "Открыть чек дня", english: "Open daily receipt", ukrainian: "Відкрити чек дня"))
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Label(language.text(russian: "Чек дня", english: "Daily receipt", ukrainian: "Чек дня"),
                      systemImage: "printer.fill")
                    .font(.headline)
                    .widgetAccentable()
                    .lineLimit(1)
                Text(entry.prediction ?? language.text(
                    russian: "Нажмите, чтобы пробить чек.",
                    english: "Tap to print your receipt.",
                    ukrainian: "Торкніться, щоб пробити чек."
                ))
                .font(.caption)
                .lineLimit(3)
                .minimumScaleFactor(0.85)
                .privacySensitive(entry.prediction != nil)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        default:
            receipt
        }
    }
}

@main
struct OraculWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.kind, provider: DailyProvider()) { entry in
            DailyReceiptView(entry: entry)
        }
        .configurationDisplayName("widget.title")
        .description("widget.description")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}
