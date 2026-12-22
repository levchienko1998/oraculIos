import SwiftUI

struct ArchiveView: View {
    @ObservedObject var viewModel: OracleViewModel
    let language: AppLanguage
    let onOpen: (ReceiptDocument) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var receiptToShare: ReceiptDocument?
    @State private var query = ""
    @State private var favoritesOnly = false
    @State private var rareOnly = false

    private var profile: OracleProfile { viewModel.profile }
    private var receipts: [ReceiptDocument] {
        profile.archiveReceipts(query: query, favoritesOnly: favoritesOnly, rareOnly: rareOnly)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                OracleTheme.background.ignoresSafeArea()
                ScrollView {
                    LazyVStack(spacing: 12) {
                        archiveFilters
                        WeeklyReportLink(viewModel: viewModel, language: language)
                        AnomalyCollectionLink(viewModel: viewModel, language: language, onOpen: onOpen)
                        ArchiveTransferLink(viewModel: viewModel, language: language)
                        if profile.history.isEmpty {
                            emptyArchive
                        } else if receipts.isEmpty {
                            noResults
                        } else {
                            ForEach(receipts) { receipt in
                                archiveCard(receipt)
                            }
                        }
                    }
                    .padding(14)
                }
            }
            .navigationTitle(language.text(russian: "АРХИВ ЧЕКОВ", english: "RECEIPT ARCHIVE", ukrainian: "АРХІВ ЧЕКІВ"))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: language.text(russian: "Номер, дата или текст чека", english: "Number, date or receipt text", ukrainian: "Номер, дата або текст чека"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text(russian: "ГОТОВО", english: "DONE", ukrainian: "ГОТОВО")) { dismiss() }
                        .font(.system(.caption, design: .monospaced, weight: .bold))
                        .foregroundStyle(OracleTheme.yellow)
                }
            }
        }
        .sheet(item: $receiptToShare) { receipt in
            ReceiptSharePreview(receipt: receipt, language: language, onShare: viewModel.recordShare)
        }
    }

    private var archiveFilters: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                filterButton(
                    language.text(russian: "ИЗБРАННОЕ", english: "FAVORITES", ukrainian: "ОБРАНЕ"),
                    icon: "star.fill", isOn: $favoritesOnly
                )
                filterButton(
                    language.text(russian: "РЕДКИЕ", english: "RARE", ukrainian: "РІДКІСНІ"),
                    icon: "sparkles", isOn: $rareOnly
                )
            }
            Text(language.text(
                russian: "ПОКАЗАНО \(receipts.count) ИЗ \(profile.history.count) · БЕЗ АВТОУДАЛЕНИЯ",
                english: "SHOWING \(receipts.count) OF \(profile.history.count) · NO AUTO-DELETION", ukrainian: "ПОКАЗАНО \(receipts.count) ІЗ \(profile.history.count) · БЕЗ АВТОВИДАЛЕННЯ"
            ))
            .font(.system(size: 9, weight: .medium, design: .monospaced))
            .foregroundStyle(OracleTheme.muted)
        }
    }

    private func filterButton(_ title: String, icon: String, isOn: Binding<Bool>) -> some View {
        Button { isOn.wrappedValue.toggle() } label: {
            Label(title, systemImage: icon)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .frame(maxWidth: .infinity)
                .frame(height: 44)
        }
        .buttonStyle(TerminalKeyStyle(
            color: isOn.wrappedValue ? OracleTheme.yellow : OracleTheme.panel,
            foreground: isOn.wrappedValue ? OracleTheme.ink : .white
        ))
        .accessibilityValue(isOn.wrappedValue
            ? language.text(russian: "Включено", english: "On", ukrainian: "Увімкнено")
            : language.text(russian: "Выключено", english: "Off", ukrainian: "Вимкнено"))
    }

    private var noResults: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.title)
            Text(language.text(russian: "ЧЕКИ НЕ НАЙДЕНЫ", english: "NO MATCHING RECEIPTS", ukrainian: "ЧЕКІВ НЕ ЗНАЙДЕНО"))
                .font(.system(.headline, design: .monospaced))
            Text(language.text(
                russian: "Измените запрос или отключите фильтры.",
                english: "Try another search or turn off the filters.", ukrainian: "Спробуйте інший запит або вимкніть фільтри."
            ))
            .font(.system(.caption, design: .monospaced))
            Button(language.text(russian: "СБРОСИТЬ ПОИСК И ФИЛЬТРЫ", english: "RESET SEARCH AND FILTERS", ukrainian: "СКИНУТИ ПОШУК І ФІЛЬТРИ")) {
                query = ""
                favoritesOnly = false
                rareOnly = false
            }
            .font(.system(.caption, design: .monospaced, weight: .bold))
            .foregroundStyle(OracleTheme.red)
            .padding(.vertical, 10)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(OracleTheme.ink)
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(ReceiptPaperShape().fill(OracleTheme.paper))
    }

    private var emptyArchive: some View {
        VStack(spacing: 10) {
            Image(systemName: "archivebox")
                .font(.system(size: 30))
            Text(language.text(russian: "АРХИВ ПОКА ПУСТ", english: "ARCHIVE IS EMPTY", ukrainian: "АРХІВ ПОКИ ПОРОЖНІЙ"))
                .font(.system(.headline, design: .monospaced, weight: .bold))
            Text(language.text(
                russian: "Первый пробитый чек появится здесь автоматически.",
                english: "Your first printed receipt will appear here automatically.", ukrainian: "Перший надрукований чек з’явиться тут автоматично."
            ))
                .font(.system(.caption, design: .monospaced))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(OracleTheme.ink)
        .frame(maxWidth: .infinity)
        .padding(30)
        .background(ReceiptPaperShape().fill(OracleTheme.paper))
    }

    private func archiveCard(_ receipt: ReceiptDocument) -> some View {
        let palette = ReceiptPalette(kind: receipt.kind, imprint: receipt.storeImprint)
        let badge = receipt.kind.isRare ? OracleTheme.accentColor(for: receipt.kind) : palette.accent
        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(receipt.number.isEmpty
                         ? language.text(russian: "ЧЕК", english: "RECEIPT", ukrainian: "ЧЕК")
                         : "\(language.text(russian: "ЧЕК N", english: "RECEIPT No.", ukrainian: "ЧЕК №")) \(receipt.number)")
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                    Text(receipt.dateText)
                        .font(.system(size: 9, design: .monospaced))
                        .opacity(0.56)
                }
                Spacer()
                Text(receipt.isWishReceipt ? receipt.shop.uppercased() : receipt.typeLabel)
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundStyle(badge)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .overlay {
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(badge, lineWidth: 1)
                    }
            }

            if let imprint = receipt.storeImprint {
                Text(imprint.title)
                    .font(.system(size: 12, weight: .black, design: .monospaced))
                    .foregroundStyle(palette.accent)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                StoreStampView(imprint: imprint)
                    .foregroundStyle(palette.accent)
            }
            Text(receipt.isWishReceipt ? receipt.cashier : receipt.shop)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
            Text(receipt.prediction.isEmpty ? receipt.plainText : receipt.prediction)
                .font(.system(size: 11, design: .monospaced))
                .lineLimit(3)

            if !receipt.canceledItemIDs.isEmpty {
                Label(language.text(
                    russian: "Отменено: \(receipt.canceledItemIDs.count) · сохранено",
                    english: "Items canceled: \(receipt.canceledItemIDs.count) · saved",
                    ukrainian: "Скасовано: \(receipt.canceledItemIDs.count) · збережено"
                ), systemImage: "minus.circle")
                .font(.system(.caption, design: .monospaced, weight: .semibold))
                .foregroundStyle(OracleTheme.winterRed)
            }

            if receipt.canMarkForecast() {
                forecastMenu(for: receipt, ink: palette.ink)
            }

            HStack(spacing: 8) {
                Button {
                    onOpen(receipt)
                } label: {
                    Label(language.text(russian: "ОТКРЫТЬ", english: "OPEN", ukrainian: "ВІДКРИТИ"), systemImage: "receipt")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .buttonStyle(TerminalKeyStyle(color: OracleTheme.green))

                Button {
                    viewModel.toggleFavorite(receipt)
                } label: {
                    Image(systemName: receipt.isFavorite ? "star.fill" : "star")
                        .font(.system(size: 17, weight: .bold))
                        .frame(width: 46, height: 44)
                }
                .buttonStyle(TerminalKeyStyle(
                    color: receipt.isFavorite ? OracleTheme.yellow : OracleTheme.panel,
                    foreground: receipt.isFavorite ? OracleTheme.ink : .white
                ))
                .accessibilityLabel(receipt.isFavorite
                    ? language.text(russian: "Убрать из избранного", english: "Remove from favorites", ukrainian: "Вилучити з обраного")
                    : language.text(russian: "Добавить в избранное", english: "Add to favorites", ukrainian: "Додати до обраного"))

                Button {
                    receiptToShare = receipt
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .frame(width: 46, height: 44)
                }
                .buttonStyle(TerminalKeyStyle(color: OracleTheme.yellow, foreground: OracleTheme.ink))
                .accessibilityLabel(language.text(russian: "Поделиться чеком", english: "Share receipt", ukrainian: "Поділитися чеком"))
            }
        }
        .foregroundStyle(palette.ink)
        .padding(14)
        .background(ReceiptPaperShape().fill(palette.paper))
        .shadow(color: .black.opacity(0.22), radius: 7, y: 4)
    }

    private func forecastMenu(for receipt: ReceiptDocument, ink: Color) -> some View {
        let question = language.outcomeQuestion
        let mark = receipt.forecastOutcome
        return Menu {
            ForEach(ForecastOutcome.allCases, id: \.self) { option in
                Button {
                    viewModel.setForecastOutcome(option, for: receipt.id)
                } label: {
                    if option == mark {
                        Label(option.title(language: language), systemImage: "checkmark")
                    } else {
                        Text(option.title(language: language))
                    }
                }
            }
            if mark != nil {
                Divider()
                Button {
                    viewModel.setForecastOutcome(nil, for: receipt.id)
                } label: {
                    Label(language.text(russian: "Убрать отметку", english: "Remove mark", ukrainian: "Прибрати відмітку"),
                          systemImage: "minus.circle")
                }
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: mark == nil ? "questionmark.circle" : "checkmark.circle.fill")
                Text(mark?.title(language: language) ?? question)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.caption)
            }
            .font(.system(.subheadline, design: .monospaced, weight: .semibold))
            .foregroundStyle(ink)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(ink.opacity(0.065), in: RoundedRectangle(cornerRadius: 8))
        }
        .accessibilityLabel(question)
        .accessibilityValue(mark?.title(language: language) ?? "")
        .accessibilityIdentifier("forecast-outcome-" + receipt.id.uuidString)
    }
}
