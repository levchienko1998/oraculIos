import SwiftUI
import WidgetKit

private struct ReceiptColors {
    let terminal: [Color]
    let paper: Color
    let ink: Color
    let heading: Color
    let accent: Color
    let badge: Color

    init(_ palette: WidgetAppearance.Palette) {
        switch palette {
        case .classic:
            terminal = [Color(red: 0.063, green: 0.169, blue: 0.161), Color(red: 0.098, green: 0.267, blue: 0.231)]
            paper = Color(red: 1, green: 0.973, blue: 0.91)
            ink = Color(red: 0.094, green: 0.176, blue: 0.161)
            heading = .white
            accent = Color(red: 0.48, green: 0.89, blue: 0.81)
            badge = Color(red: 1, green: 0.84, blue: 0.47)
        case .graphite:
            terminal = [Color(white: 0.08), Color(white: 0.15)]
            paper = Color(white: 0.21)
            ink = .white
            heading = .white
            accent = Color(white: 0.85)
            badge = Color(white: 0.3)
        case .ivory:
            terminal = [Color(red: 0.94, green: 0.88, blue: 0.76), Color(red: 1, green: 0.96, blue: 0.87)]
            paper = Color(red: 1, green: 0.99, blue: 0.96)
            ink = Color(red: 0.18, green: 0.13, blue: 0.08)
            heading = ink
            accent = Color(red: 0.39, green: 0.25, blue: 0.13)
            badge = paper
        case .lavender:
            terminal = [Color(red: 0.26, green: 0.19, blue: 0.4), Color(red: 0.4, green: 0.28, blue: 0.58)]
            paper = Color(red: 0.95, green: 0.92, blue: 1)
            ink = Color(red: 0.19, green: 0.11, blue: 0.29)
            heading = .white
            accent = Color(red: 0.91, green: 0.82, blue: 1)
            badge = accent
        }
    }
}

/// Shared by the Home Screen widget and its live preview in Settings.
struct WidgetReceipt: View {
    let entry: WidgetSnapshot.Entry
    let wide: Bool
    var fullColor = true
    @Environment(\.colorScheme) private var colorScheme

    private var language: AppLanguage { entry.language }
    private var colors: ReceiptColors { ReceiptColors(entry.appearance.palette) }
    private var opacity: Int { entry.appearance.opacity }
    private var useInk: Bool { fullColor && opacity >= 50 }
    private var headerHeight: CGFloat { wide ? 22 : 19 }
    private let inset: CGFloat = 7
    private let spacing: CGFloat = 5

    // Composite both papers before fading so a 50% setting never becomes
    // two overlapping 50% layers. Keep the foreground at full contrast.
    var surface: some View {
        ZStack {
            LinearGradient(colors: colors.terminal, startPoint: .leading, endPoint: .trailing)
            ReceiptPaper()
                .fill(colors.paper)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .padding(inset)
                .padding(.top, headerHeight + spacing)
        }
        .compositingGroup()
        .opacity(Double(opacity) / 100)
    }

    var body: some View {
        VStack(spacing: spacing) {
            header
            Text(entry.prediction ?? language.text(
                russian: "Пробей чек дня, чтобы увидеть здесь своё предсказание.",
                english: "Print today’s receipt to see your forecast here.",
                ukrainian: "Пробий чек дня, щоб побачити тут своє передбачення."
            ))
            .font(.system(size: wide ? 28 : 21, weight: .medium))
            .foregroundStyle(useInk ? colors.ink : .primary)
            .multilineTextAlignment(.center)
            .lineLimit(10)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, wide ? 12 : 8)
            .padding(.top, 9)
            .padding(.bottom, 6)
            .privacySensitive(entry.prediction != nil)
        }
        .padding(inset)
        .shadow(color: contrastShadow, radius: 1, y: 1)
    }

    private var contrastShadow: Color {
        guard fullColor, !useInk else { return .clear }
        return (colorScheme == .dark ? Color.black : Color.white).opacity(0.9)
    }

    private var header: some View {
        HStack(spacing: wide ? 6 : 4) {
            Image(systemName: "printer.fill")
                .foregroundStyle(useInk ? colors.accent : .primary)
                .widgetAccentable()
                .accessibilityHidden(true)
            Text(wide
                 ? language.text(russian: "Предсказание дня", english: "Today’s forecast", ukrainian: "Передбачення дня")
                 : language.text(russian: "Чек дня", english: "Daily receipt", ukrainian: "Чек дня"))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundStyle(useInk ? colors.heading : .primary)
            Spacer(minLength: 0)
            if let dateLabel = entry.dateLabel {
                Text(dateLabel)
                    .accessibilityLabel(Text(entry.date, format: .dateTime.day().month(.wide)
                        .locale(Locale(identifier: language.localeIdentifier))))
                    .font(.system(size: wide ? 13 : 11, weight: .semibold, design: .monospaced))
                    .fixedSize()
                    .foregroundStyle(useInk ? (opacity == 100 ? colors.ink : colors.heading) : .primary)
                    .padding(.horizontal, wide ? 7 : 5)
                    .padding(.vertical, 3)
                    .background {
                        if fullColor && opacity == 100 { RoundedRectangle(cornerRadius: 6).fill(colors.badge) }
                    }
            }
        }
        .font(.system(size: wide ? 15 : 12, weight: .semibold))
        .frame(height: headerHeight)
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
