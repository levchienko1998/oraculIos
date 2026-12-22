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
    private var wide: Bool { family == .systemMedium }
    private var fullColor: Bool { renderingMode == .fullColor && showsBackground }
    private let terminal = LinearGradient(
        colors: [Color(red: 0.063, green: 0.169, blue: 0.161), Color(red: 0.098, green: 0.267, blue: 0.231)],
        startPoint: .leading, endPoint: .trailing
    )
    private let paper = Color(red: 1, green: 0.973, blue: 0.91)
    private let ink = Color(red: 0.094, green: 0.176, blue: 0.161)

    var body: some View {
        if #available(iOS 17, *) {
            receipt.containerBackground(for: .widget) { terminal }
        } else {
            receipt.background(terminal)
        }
    }

    private var receipt: some View {
        VStack(spacing: 5) {
            header
            Text(entry.prediction ?? language.text(
                russian: "Пробей чек дня, чтобы увидеть здесь своё предсказание.",
                english: "Print today’s receipt to see your forecast here.",
                ukrainian: "Пробий чек дня, щоб побачити тут своє передбачення."
            ))
            .font(.system(size: wide ? 28 : 21, weight: .medium))
            .foregroundStyle(fullColor ? ink : .primary)
            .multilineTextAlignment(.center)
            .lineLimit(10)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, wide ? 12 : 8)
            .padding(.top, 9)
            .padding(.bottom, 6)
            .background {
                // Tinted and background-free widgets need the system's own contrast.
                if fullColor { ReceiptPaper().fill(paper).clipShape(ContainerRelativeShape()) }
            }
            .privacySensitive(entry.prediction != nil)
        }
        .padding(7)
        .widgetURL(WidgetSnapshot.dailyURL)
    }

    private var header: some View {
        HStack(spacing: wide ? 6 : 4) {
            Image(systemName: "printer.fill")
                .foregroundStyle(fullColor ? Color(red: 0.48, green: 0.89, blue: 0.81) : .primary)
                .widgetAccentable()
                .accessibilityHidden(true)
            Text(wide
                 ? language.text(russian: "Предсказание дня", english: "Today’s forecast", ukrainian: "Передбачення дня")
                 : language.text(russian: "Чек дня", english: "Daily receipt", ukrainian: "Чек дня"))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundStyle(fullColor ? Color.white : .primary)
            Spacer(minLength: 0)
            if let dateLabel = entry.dateLabel {
                Text(dateLabel)
                    .accessibilityLabel(Text(entry.date, format: .dateTime.day().month(.wide)
                        .locale(Locale(identifier: language.localeIdentifier))))
                    .font(.system(size: wide ? 13 : 11, weight: .semibold, design: .monospaced))
                    .fixedSize()
                    .foregroundStyle(fullColor ? ink : .primary)
                    .padding(.horizontal, wide ? 7 : 5)
                    .padding(.vertical, 3)
                    .background {
                        if fullColor { RoundedRectangle(cornerRadius: 6).fill(Color(red: 1, green: 0.84, blue: 0.47)) }
                    }
            }
        }
        .font(.system(size: wide ? 15 : 12, weight: .semibold))
        .frame(minHeight: wide ? 22 : 19)
        .padding(.horizontal, wide ? 6 : 4)
    }
}

private struct ReceiptPaper: Shape {
    func path(in rect: CGRect) -> Path {
        let teeth = max(1, Int(rect.width / 10))
        let step = rect.width / CGFloat(teeth)
        return Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            for i in 0..<teeth {
                let x = rect.minX + CGFloat(i) * step
                path.addLine(to: CGPoint(x: x + step / 2, y: rect.minY + 3))
                path.addLine(to: CGPoint(x: x + step, y: rect.minY))
            }
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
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
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}
