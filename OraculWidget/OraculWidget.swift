import SwiftUI
import WidgetKit

private struct DailyEntry: TimelineEntry {
    let date: Date
    let language: AppLanguage
    let prediction: String?

    init(date: Date, snapshot: WidgetSnapshot) {
        self.date = date
        language = snapshot.language ?? .systemLanguage()
        prediction = snapshot.prediction(on: date)
    }
}

private struct DailyProvider: TimelineProvider {
    func placeholder(in context: Context) -> DailyEntry {
        DailyEntry(date: Date(), snapshot: .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyEntry) -> Void) {
        completion(DailyEntry(date: Date(), snapshot: WidgetSnapshot.load() ?? .empty))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyEntry>) -> Void) {
        let now = Date()
        let midnight = WidgetSnapshot.nextMidnight(after: now)
        let snapshot = WidgetSnapshot.load() ?? .empty
        // Pre-supply the empty state: no stale prediction if WidgetKit delays the refresh.
        let entries = [now, midnight].map { DailyEntry(date: $0, snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

private struct DailyReceiptView: View {
    let entry: DailyEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    private var language: AppLanguage { entry.language }
    private let paper = Color(red: 1, green: 0.973, blue: 0.91)
    private let ink = Color(red: 0.11, green: 0.10, blue: 0.09)
    private var wide: Bool { family == .systemMedium }

    var body: some View {
        if #available(iOS 17, *) {
            receipt.containerBackground(for: .widget) { paper }
        } else {
            receipt.padding(14).background(paper)
        }
    }

    private var receipt: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 5) {
                Image(systemName: "printer.fill")
                    .foregroundStyle(renderingMode == .fullColor ? Color(red: 0.74, green: 0.22, blue: 0.13) : .primary)
                    .widgetAccentable()
                    .accessibilityHidden(true)
                Text(language.text(russian: "ЧЕК ДНЯ", english: "DAILY RECEIPT", ukrainian: "ЧЕК ДНЯ"))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Spacer(minLength: 0)
                if wide {
                    Text(entry.date, format: .dateTime.day().month(.abbreviated))
                        .environment(\.locale, Locale(identifier: language.localeIdentifier))
                }
            }
            .font(.system(size: wide ? 13 : 11, weight: .black, design: .monospaced))
            GeometryReader { proxy in
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0.5))
                    path.addLine(to: CGPoint(x: proxy.size.width, y: 0.5))
                }
                .stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
            .frame(height: 1)
            .opacity(0.5)
            Text(entry.prediction ?? language.text(
                russian: "Откройте кассу и пробейте чек дня.",
                english: "Open the register to print today’s receipt.",
                ukrainian: "Відкрийте касу й надрукуйте чек дня."
            ))
            .font(.system(size: wide ? 17 : 14, weight: .semibold, design: .rounded))
            .minimumScaleFactor(0.76)
            .lineLimit(wide ? 4 : 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .privacySensitive(entry.prediction != nil)
            HStack(spacing: 2) {
                ForEach(0..<3, id: \.self) { _ in
                    Image(systemName: "barcode").resizable().frame(width: 19, height: 11)
                }
                Spacer()
                Image(systemName: "arrow.up.right").font(.system(size: 12, weight: .bold))
            }
            .accessibilityHidden(true)
        }
        .foregroundStyle(renderingMode == .fullColor ? ink : .primary)
        .widgetURL(WidgetSnapshot.dailyURL)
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
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
