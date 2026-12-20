import SwiftUI

private struct SharePayload: Identifiable {
    let id = UUID()
    let image: UIImage
    let text: String
}

struct ReceiptSharePreview: View {
    let receipt: ReceiptDocument
    let language: AppLanguage
    let onShare: (ReceiptDocument) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var format: ReceiptShareFormat = .receipt
    @State private var selection: ReceiptCardSelection = .forecast
    @State private var preview: SharePayload?
    @State private var outgoing: SharePayload?

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                formatButtons
                if format != .receipt {
                    lineMenu
                }
                if let preview {
                    Image(uiImage: preview.image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityLabel(preview.text)
                    if let height = format.pixelHeight {
                        Text(verbatim: "\(ReceiptShareFormat.pixelWidth) × \(height) px")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(OracleTheme.muted)
                    }
                } else {
                    Text(language.text(russian: "Выберите другую строку", english: "Select another line", ukrainian: "Виберіть інший рядок"))
                        .foregroundStyle(OracleTheme.paper)
                        .frame(maxHeight: .infinity)
                }
                Button {
                    guard let preview, outgoing == nil else { return }
                    outgoing = preview
                    onShare(receipt)
                } label: {
                    Label(language.text(russian: "Поделиться", english: "Share", ukrainian: "Поділитися"), systemImage: "square.and.arrow.up")
                        .font(.system(.headline, design: .monospaced))
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(TerminalKeyStyle(color: OracleTheme.yellow, foreground: OracleTheme.ink))
                .disabled(preview == nil)
                .opacity(preview == nil ? 0.45 : 1)
            }
            .padding(16)
            .background(OracleTheme.background.ignoresSafeArea())
            .navigationTitle(language.text(russian: "Предпросмотр", english: "Preview", ukrainian: "Попередній перегляд"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .foregroundStyle(OracleTheme.paper)
                        .accessibilityLabel(language.text(russian: "Закрыть", english: "Close", ukrainian: "Закрити"))
                }
            }
        }
        .onAppear { if preview == nil { renderPreview() } }
        .sheet(item: $outgoing) { payload in
            ShareSheet(payload: payload)
        }
    }

    private var formatButtons: some View {
        HStack(spacing: 8) {
            ForEach(ReceiptShareFormat.allCases) { option in
                let selected = option == format
                Button {
                    guard !selected else { return }
                    format = option
                    renderPreview()
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: option.icon)
                        Text(option.title(language: language))
                            .font(.system(.subheadline, design: .monospaced, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity, minHeight: 62)
                }
                .buttonStyle(TerminalKeyStyle(
                    color: selected ? OracleTheme.yellow : OracleTheme.panel,
                    foreground: selected ? OracleTheme.ink : OracleTheme.paper
                ))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private var lineMenu: some View {
        Menu {
            Picker("", selection: $selection) {
                Text(forecastTitle).tag(ReceiptCardSelection.forecast)
                ForEach(Array(receipt.items.enumerated()), id: \.element.id) { index, item in
                    Text(itemTitle(index)).tag(ReceiptCardSelection.item(item.id))
                }
            }
        } label: {
            HStack {
                Image(systemName: "text.alignleft")
                Text(selectionTitle)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.up.chevron.down")
                    .foregroundStyle(OracleTheme.yellow)
            }
            .font(.system(.subheadline, design: .monospaced, weight: .semibold))
            .foregroundStyle(OracleTheme.paper)
            .padding(.horizontal, 14)
            .frame(minHeight: 46)
            .background(OracleTheme.panel, in: RoundedRectangle(cornerRadius: 8))
        }
        .onChange(of: selection) { _ in renderPreview() }
    }

    private var forecastTitle: String {
        language.text(russian: "Предсказание", english: "Forecast", ukrainian: "Передбачення")
    }

    private var selectionTitle: String {
        if case let .item(id) = selection, let index = receipt.items.firstIndex(where: { $0.id == id }) {
            return itemTitle(index)
        }
        return forecastTitle
    }

    private func itemTitle(_ index: Int) -> String {
        let item = receipt.items[index]
        let canceled = language.text(russian: "Отменено", english: "Canceled", ukrainian: "Скасовано")
        let prefix = receipt.canceledItemIDs.contains(item.id) ? "[\(canceled)] " : ""
        return "\(index + 1). \(prefix)\(item.displayName)"
    }

    private func renderPreview() {
        if format == .receipt {
            preview = SharePayload(image: ReceiptImageRenderer.render(receipt), text: receipt.plainText)
        } else if let content = receipt.cardContent(for: selection), let height = format.pixelHeight {
            let image = ReceiptImageRenderer.renderCard(content, kind: receipt.kind, height: height)
            preview = SharePayload(image: image, text: content.shareText)
        } else {
            preview = nil
        }
    }
}

private extension ReceiptShareFormat {
    var icon: String {
        switch self {
        case .receipt: "doc.plaintext"
        case .square: "square"
        case .story: "rectangle.portrait"
        }
    }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let payload: SharePayload

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [payload.image, payload.text], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
