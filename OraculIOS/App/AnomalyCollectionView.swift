import SwiftUI

private extension ReceiptKind {
    var badgeSymbol: String {
        switch self {
        case .paymentDeclined: "xmark.octagon.fill"
        case .fateRefund: "arrow.uturn.backward.circle.fill"
        case .future: "clock.fill"
        case .serviceDocument: "doc.text.fill"
        case .classified: "eye.slash.fill"
        case .regular: "receipt"
        }
    }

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

struct AnomalyBadge: View {
    let kind: ReceiptKind

    var body: some View {
        Label(kind.anomalyCode, systemImage: kind.badgeSymbol)
            .font(.system(size: 12, weight: .black, design: .monospaced))
            .fixedSize()
            .foregroundStyle(OracleTheme.ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(kind.badgeColor, in: RoundedRectangle(cornerRadius: 5))
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .inset(by: 2)
                    .stroke(OracleTheme.ink.opacity(0.35), lineWidth: 1)
            }
    }
}

private struct CollectionProgress: View {
    let profile: OracleProfile
    let title: String

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(title)
                    .font(.system(.subheadline, design: .monospaced, weight: .bold))
                    .foregroundStyle(OracleTheme.paper)
                Spacer(minLength: 4)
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
    }
}

struct AnomalyCollectionLink: View {
    @ObservedObject var viewModel: OracleViewModel
    let language: AppLanguage
    let onOpen: (ReceiptDocument) -> Void

    var body: some View {
        let title = language.text(russian: "Коллекция аномалий", english: "Anomaly collection", ukrainian: "Колекція аномалій")
        NavigationLink {
            AnomalyCollectionView(viewModel: viewModel, language: language, onOpen: onOpen)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "seal.fill")
                    .font(.title2)
                    .foregroundStyle(OracleTheme.yellow)
                CollectionProgress(profile: viewModel.profile, title: title)
                Image(systemName: "chevron.right")
                    .font(.subheadline.bold())
                    .foregroundStyle(OracleTheme.muted)
            }
            .padding(14)
        }
        .buttonStyle(TerminalKeyStyle(color: OracleTheme.panel))
    }
}

private struct AnomalyCollectionView: View {
    @ObservedObject var viewModel: OracleViewModel
    let language: AppLanguage
    let onOpen: (ReceiptDocument) -> Void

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
    }

    private var summary: some View {
        let complete = profile.discoveredAnomalyCount == ReceiptKind.rareCases.count
        let title = complete
            ? language.text(russian: "Коллекция собрана!", english: "Collection complete!", ukrainian: "Колекцію зібрано!")
            : language.text(russian: "Найдено типов", english: "Types discovered", ukrainian: "Знайдено типів")
        return VStack(alignment: .leading, spacing: 12) {
            CollectionProgress(profile: profile, title: title)
            Text(language.text(
                russian: "Каждый новый тип редкого чека открывает значок. Выберите один для своего терминала.",
                english: "Each new type of rare receipt unlocks a badge. Choose one for your terminal.",
                ukrainian: "Кожен новий тип рідкісного чека відкриває значок. Виберіть один для свого термінала."
            ))
            .font(.subheadline)
            .foregroundStyle(OracleTheme.muted)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(OracleTheme.panel, in: RoundedRectangle(cornerRadius: 10))
    }

    private func locked(code: String) -> some View {
        HStack(spacing: 14) {
            Text(code)
                .font(.system(.subheadline, design: .monospaced, weight: .bold))
            Text("???")
                .font(.system(.title3, design: .monospaced, weight: .black))
                .tracking(3)
            Spacer()
            Image(systemName: "lock.fill")
        }
        .foregroundStyle(OracleTheme.muted)
        .padding(18)
        .background(OracleTheme.panel.opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(OracleTheme.muted.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(code + " · " + language.text(russian: "Ещё не найдено", english: "Not discovered yet", ukrainian: "Ще не знайдено"))
    }

    private func discovered(_ kind: ReceiptKind, progress: AnomalyProgress) -> some View {
        let selected = profile.activeAnomalyBadge == kind
        let ink = OracleTheme.inkColor(for: kind)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                AnomalyBadge(kind: kind)
                Spacer()
                if selected {
                    Label(language.text(russian: "На терминале", english: "On terminal", ukrainian: "На терміналі"), systemImage: "checkmark.circle.fill")
                        .font(.system(.caption, design: .monospaced, weight: .bold))
                }
            }
            Text(kind.title(language: language))
                .font(.system(.headline, design: .monospaced, weight: .black))
            VStack(alignment: .leading, spacing: 4) {
                Text(language.text(russian: "Найдено: \(progress.count)", english: "Found: \(progress.count)", ukrainian: "Знайдено: \(progress.count)"))
                if !progress.lastDate.isEmpty {
                    Text(language.text(
                        russian: "Последняя находка: \(progress.lastDate)",
                        english: "Last found: \(progress.lastDate)",
                        ukrainian: "Остання знахідка: \(progress.lastDate)"
                    ))
                }
            }
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(ink.opacity(0.8))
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

        if let receipt = profile.latestReceipt(for: kind) {
            Button {
                onOpen(receipt)
            } label: {
                Text(language.text(russian: "Открыть чек", english: "Open receipt", ukrainian: "Відкрити чек"))
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(TerminalKeyStyle(color: OracleTheme.panel, foreground: OracleTheme.paper))
            .accessibilityHint(language.text(
                russian: "Последний сохранённый чек этого типа",
                english: "Most recent saved receipt of this type",
                ukrainian: "Останній збережений чек цього типу"
            ))
        }
    }
}
