import SwiftUI

extension AppLanguage {
    var anomalyCollectionTitle: String {
        text(russian: "Коллекция аномалий", english: "Anomaly collection", ukrainian: "Колекція аномалій")
    }
}

private extension ReceiptKind {
    var badgeColor: Color {
        switch self {
        case .paymentDeclined: Color(red: 1, green: 0.55, blue: 0.45)
        case .fateRefund: OracleTheme.teal
        case .future: Color(red: 0.52, green: 0.8, blue: 1)
        case .serviceDocument: OracleTheme.yellow
        case .classified: Color(red: 0.82, green: 0.7, blue: 1)
        case .regular: OracleTheme.paper
        }
    }
}

/// The same five 24-unit line drawings as the Android terminal and collection.
private struct AnomalyIcon: Shape {
    let kind: ReceiptKind

    func path(in rect: CGRect) -> Path {
        let unit = min(rect.width, rect.height) / 24
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.midX + (x - 12) * unit, y: rect.midY + (y - 12) * unit)
        }
        var path = Path()
        switch kind {
        case .paymentDeclined:
            path.addLines([point(3, 5), point(21, 5), point(21, 19), point(3, 19)])
            path.closeSubpath()
            path.addLines([point(3, 10), point(21, 10)])
            path.addLines([point(14, 13), point(18, 17)])
            path.addLines([point(18, 13), point(14, 17)])
        case .fateRefund:
            path.addLines([point(9, 4), point(3, 10), point(9, 16)])
            path.addLines([point(4, 10), point(15, 10)])
            path.addCurve(to: point(14, 21), control1: point(23, 10), control2: point(23, 21))
            path.addLine(to: point(10, 21))
        case .future:
            path.addArc(center: point(12, 12), radius: 9 * unit, startAngle: .degrees(-90),
                        endAngle: .zero, clockwise: true)
            path.addLines([point(12, 7), point(12, 12), point(16, 15)])
            path.addLines([point(16, 3), point(21, 3), point(21, 8)])
            path.addLines([point(21, 3), point(16, 8)])
        case .serviceDocument:
            path.addLines([point(5, 3), point(15, 3), point(19, 7), point(19, 21), point(5, 21)])
            path.closeSubpath()
            path.addLines([point(14, 3), point(14, 8), point(19, 8)])
            path.addLines([point(9, 12), point(15, 12)])
            path.addLines([point(9, 16), point(13, 16)])
        case .classified:
            path.addLines([point(5, 10), point(19, 10), point(19, 21), point(5, 21)])
            path.closeSubpath()
            path.move(to: point(8, 10))
            path.addArc(center: point(12, 7), radius: 4 * unit, startAngle: .degrees(180),
                        endAngle: .degrees(360), clockwise: false)
            path.addLine(to: point(16, 10))
            path.addLines([point(12, 14), point(12, 17)])
        case .regular:
            break
        }
        return path
    }
}

struct AnomalyBadge: View {
    let kind: ReceiptKind
    var stacked = false

    var body: some View {
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
        let side: CGFloat = stacked ? 26 : 20
        layout {
            AnomalyIcon(kind: kind)
                .stroke(style: StrokeStyle(lineWidth: side * 1.9 / 24, lineCap: .round, lineJoin: .round))
                .frame(width: side, height: side)
                .accessibilityHidden(true)
            Text(kind.anomalyCode)
                .font(.system(.caption, design: .monospaced, weight: .black))
        }
        .fixedSize()
        .foregroundStyle(OracleTheme.ink)
        .padding(.horizontal, 8)
        .padding(.vertical, stacked ? 7 : 4)
        .background(kind.badgeColor, in: RoundedRectangle(cornerRadius: 5))
        .overlay {
            RoundedRectangle(cornerRadius: 5)
                .strokeBorder(OracleTheme.ink, lineWidth: 1)
        }
        .rotationEffect(.degrees(-5))
        .accessibilityElement(children: .combine)
    }
}

private struct CollectionProgress: View {
    let profile: OracleProfile
    let title: String
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 4))
        VStack(spacing: 10) {
            layout {
                Text(title)
                    .font(.system(.subheadline, design: .monospaced, weight: .bold))
                    .foregroundStyle(OracleTheme.paper)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("\(profile.discoveredAnomalyCount)/\(ReceiptKind.rareCases.count)")
                    .font(.system(.headline, design: .monospaced, weight: .black))
                    .foregroundStyle(OracleTheme.yellow)
                    .fixedSize()
            }
            HStack(spacing: 5) {
                ForEach(ReceiptKind.rareCases) { kind in
                    Capsule()
                        .fill(profile.anomaly(for: kind).count > 0 ? kind.badgeColor : Color.white.opacity(0.16))
                        .frame(height: 6)
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

struct AnomalyCollectionLink: View {
    @ObservedObject var viewModel: OracleViewModel
    let language: AppLanguage
    let onOpen: (ReceiptDocument) -> Void

    var body: some View {
        NavigationLink {
            AnomalyCollectionView(viewModel: viewModel, language: language, onOpen: onOpen, showsDone: false)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "seal.fill")
                    .font(.title2)
                    .foregroundStyle(OracleTheme.yellow)
                    .accessibilityHidden(true)
                CollectionProgress(profile: viewModel.profile, title: language.anomalyCollectionTitle)
                Image(systemName: "chevron.right")
                    .font(.subheadline.bold())
                    .foregroundStyle(OracleTheme.muted)
                    .accessibilityHidden(true)
            }
            .padding(14)
        }
        .buttonStyle(TerminalKeyStyle(color: OracleTheme.panel))
    }
}

struct AnomalyCollectionView: View {
    @ObservedObject var viewModel: OracleViewModel
    let language: AppLanguage
    let onOpen: (ReceiptDocument) -> Void
    var showsDone = true
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    private var profile: OracleProfile { viewModel.profile }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                summary
                ForEach(ReceiptKind.rareCases) { kind in
                    let progress = profile.anomaly(for: kind)
                    if progress.count > 0 {
                        discovered(kind, progress: progress)
                    } else {
                        locked(code: kind.anomalyCode)
                    }
                }
            }
            .padding(14)
        }
        .background(OracleTheme.background.ignoresSafeArea())
        .navigationTitle(language.anomalyCollectionTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsDone {
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text(russian: "ГОТОВО", english: "DONE", ukrainian: "ГОТОВО")) { dismiss() }
                        .font(.system(.caption, design: .monospaced, weight: .bold))
                        .foregroundStyle(OracleTheme.yellow)
                }
            }
        }
    }

    private var summary: some View {
        let complete = profile.discoveredAnomalyCount == ReceiptKind.rareCases.count
        let title = complete
            ? language.text(russian: "Коллекция собрана!", english: "Collection complete!", ukrainian: "Колекцію зібрано!")
            : language.text(russian: "Найдено типов", english: "Types discovered", ukrainian: "Знайдено типів")
        let hint = complete ? language.text(
            russian: "Выберите значок для своего терминала.",
            english: "Choose a badge for your terminal.",
            ukrainian: "Виберіть значок для свого термінала."
        ) : language.text(
            russian: "Каждый новый тип редкого чека открывает значок. Выберите один для своего терминала.",
            english: "Each new type of rare receipt unlocks a badge. Choose one for your terminal.",
            ukrainian: "Кожен новий тип рідкісного чека відкриває значок. Виберіть один для свого термінала."
        )
        return VStack(alignment: .leading, spacing: 12) {
            CollectionProgress(profile: profile, title: title)
            Text(hint)
            if !complete && profile.settings.supportModeEnabled {
                Text(language.text(
                    russian: "В режиме поддержки новые аномалии не появляются.",
                    english: "New anomalies are paused in support mode.",
                    ukrainian: "У режимі підтримки нові аномалії не з’являються."
                ))
                .foregroundStyle(OracleTheme.yellow)
            }
        }
        .font(.subheadline)
        .foregroundStyle(OracleTheme.muted)
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
        .background(OracleTheme.panel, in: RoundedRectangle(cornerRadius: 10))
    }

    private var cardLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: 14))
    }

    private func locked(code: String) -> some View {
        let status = language.text(russian: "Пока не найдено", english: "Not discovered yet", ukrainian: "Ще не знайдено")
        return cardLayout {
            Text(code)
                .font(.system(.caption, design: .monospaced, weight: .black))
                .fixedSize()
                .padding(8)
                .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(OracleTheme.muted) }
            VStack(alignment: .leading, spacing: 4) {
                Text("???")
                    .font(.system(.headline, design: .monospaced, weight: .black))
                    .tracking(3)
                Text(status)
                    .font(.subheadline)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(OracleTheme.muted)
        .padding(16)
        .background(OracleTheme.panel.opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(OracleTheme.muted.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(code + " · " + status)
    }

    private func discovered(_ kind: ReceiptKind, progress: AnomalyProgress) -> some View {
        let selected = profile.activeAnomalyBadge == kind
        let ink = OracleTheme.inkColor(for: kind)
        return VStack(alignment: .leading, spacing: 10) {
            cardLayout {
                AnomalyBadge(kind: kind, stacked: true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(kind.title(language: language))
                        .font(.system(.headline, design: .monospaced, weight: .black))
                    Text(language.text(russian: "Найдено: \(progress.count)", english: "Found: \(progress.count)", ukrainian: "Знайдено: \(progress.count)"))
                    if !progress.lastDate.isEmpty {
                        Text(language.text(
                            russian: "Последняя находка: \(progress.lastDate)",
                            english: "Last found: \(progress.lastDate)",
                            ukrainian: "Остання знахідка: \(progress.lastDate)"
                        ))
                    }
                    if selected {
                        Label(language.text(russian: "На терминале", english: "On terminal", ukrainian: "На терміналі"), systemImage: "checkmark.circle.fill")
                            .bold()
                    }
                }
                .font(.system(.caption, design: .monospaced))
            }
            .accessibilityElement(children: .combine)
            Divider().overlay(ink.opacity(0.25))
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { actions(kind, selected: selected) }
                VStack(spacing: 8) { actions(kind, selected: selected) }
            }
            .font(.system(.subheadline, design: .monospaced, weight: .bold))
        }
        .foregroundStyle(ink)
        .padding(16)
        .padding(.bottom, 6)
        .background(ReceiptPaperShape().fill(OracleTheme.paperColor(for: kind)))
    }

    @ViewBuilder
    private func actions(_ kind: ReceiptKind, selected: Bool) -> some View {
        let badgeTitle = selected
            ? language.text(russian: "Снять значок", english: "Remove badge", ukrainian: "Зняти значок")
            : language.text(russian: "Выбрать значок", english: "Use badge", ukrainian: "Вибрати значок")
        Button {
            viewModel.setAnomalyBadge(selected ? nil : kind)
        } label: {
            Text(badgeTitle)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(TerminalKeyStyle(color: selected ? kind.badgeColor : OracleTheme.yellow, foreground: OracleTheme.ink))
        .accessibilityLabel(badgeTitle + " · " + kind.title(language: language))
        .accessibilityAddTraits(selected ? .isSelected : [])

        if let receipt = profile.latestReceipt(for: kind) {
            let openTitle = language.text(russian: "Открыть последний чек", english: "Open latest receipt", ukrainian: "Відкрити останній чек")
            Button {
                onOpen(receipt)
            } label: {
                Text(openTitle)
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(TerminalKeyStyle(color: OracleTheme.panel, foreground: OracleTheme.paper))
            .accessibilityLabel(openTitle + " · " + kind.title(language: language))
        }
    }
}
