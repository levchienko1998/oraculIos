import SwiftUI

struct ArchiveView: View {
    let profile: OracleProfile
    let language: AppLanguage
    let onOpen: (ReceiptDocument) -> Void
    let onShare: (ReceiptDocument) -> SharePayload

    @Environment(\.dismiss) private var dismiss
    @State private var sharePayload: SharePayload?

    var body: some View {
        NavigationStack {
            ZStack {
                OracleTheme.background.ignoresSafeArea()
                ScrollView {
                    LazyVStack(spacing: 12) {
                        anomalyRegistry
                        if profile.history.isEmpty {
                            emptyArchive
                        } else {
                            ForEach(profile.history) { receipt in
                                archiveCard(receipt)
                            }
                        }
                    }
                    .padding(14)
                }
            }
            .navigationTitle(language.text(russian: "АРХИВ ЧЕКОВ", english: "RECEIPT ARCHIVE"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text(russian: "ГОТОВО", english: "DONE")) { dismiss() }
                        .font(.system(.caption, design: .monospaced, weight: .bold))
                        .foregroundStyle(OracleTheme.yellow)
                }
            }
        }
        .sheet(item: $sharePayload) { payload in
            ShareSheet(items: payload.items)
        }
    }

    private var anomalyRegistry: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(language.text(russian: "РЕЕСТР АНОМАЛИЙ", english: "ANOMALY REGISTRY"))
                        .font(.system(size: 14, weight: .black, design: .monospaced))
                    Text(language.text(
                        russian: "ОБНАРУЖЕНО \(foundAnomalyCount) ИЗ \(ReceiptKind.rareCases.count)",
                        english: "FOUND \(foundAnomalyCount) OF \(ReceiptKind.rareCases.count)"
                    ))
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundStyle(OracleTheme.muted)
                }
                Spacer()
                Text("\(foundAnomalyCount)/\(ReceiptKind.rareCases.count)")
                    .font(.system(size: 18, weight: .black, design: .monospaced))
                    .foregroundStyle(OracleTheme.teal)
            }

            ForEach(ReceiptKind.rareCases) { kind in
                let progress = profile.anomaly(for: kind)
                HStack(spacing: 10) {
                    Text(kind.anomalyCode)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(progress.count > 0 ? OracleTheme.yellow : OracleTheme.muted.opacity(0.5))
                        .frame(width: 34, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(progress.count > 0 ? kind.title(language: language).uppercased() : "???")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                        if progress.count > 0 {
                            Text(language.text(
                                russian: "НАЙДЕНО: \(progress.count) · \(progress.lastDate)",
                                english: "FOUND: \(progress.count) · \(progress.lastDate)"
                            ))
                                .font(.system(size: 8.5, design: .monospaced))
                                .foregroundStyle(OracleTheme.muted)
                        } else {
                            Text(language.text(
                                russian: "ДОКУМЕНТ ЕЩЕ НЕ ПОПАДАЛСЯ",
                                english: "DOCUMENT NOT YET DISCOVERED"
                            ))
                                .font(.system(size: 8.5, design: .monospaced))
                                .foregroundStyle(OracleTheme.muted.opacity(0.55))
                        }
                    }
                    Spacer()
                    Image(systemName: progress.count > 0 ? "checkmark.seal.fill" : "lock.fill")
                        .foregroundStyle(progress.count > 0 ? OracleTheme.teal : OracleTheme.muted.opacity(0.35))
                }
                .padding(9)
                .background(Color.white.opacity(0.045))
                .clipShape(RoundedRectangle(cornerRadius: 5))
            }
        }
        .foregroundStyle(.white)
        .padding(14)
        .background(OracleTheme.panel)
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(0.13), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var emptyArchive: some View {
        VStack(spacing: 10) {
            Image(systemName: "archivebox")
                .font(.system(size: 30))
            Text(language.text(russian: "АРХИВ ПОКА ПУСТ", english: "ARCHIVE IS EMPTY"))
                .font(.system(.headline, design: .monospaced, weight: .bold))
            Text(language.text(
                russian: "Первый пробитый чек появится здесь автоматически.",
                english: "Your first printed receipt will appear here automatically."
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
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(language.text(russian: "ЧЕК N", english: "RECEIPT No.")) \(receipt.number)")
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                    Text(receipt.dateText)
                        .font(.system(size: 9, design: .monospaced))
                        .opacity(0.56)
                }
                Spacer()
                Text(receipt.typeLabel)
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundStyle(OracleTheme.accentColor(for: receipt.kind))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .overlay {
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(OracleTheme.accentColor(for: receipt.kind), lineWidth: 1)
                    }
            }

            Text(receipt.shop)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
            Text(receipt.prediction)
                .font(.system(size: 11, design: .monospaced))
                .lineLimit(3)

            HStack(spacing: 8) {
                Button {
                    onOpen(receipt)
                } label: {
                    Label(language.text(russian: "ОТКРЫТЬ", english: "OPEN"), systemImage: "receipt")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                }
                .buttonStyle(TerminalKeyStyle(color: OracleTheme.green))

                Button {
                    sharePayload = onShare(receipt)
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .frame(width: 46, height: 38)
                }
                .buttonStyle(TerminalKeyStyle(color: OracleTheme.yellow, foreground: OracleTheme.ink))
                .accessibilityLabel(language.text(russian: "Поделиться чеком", english: "Share receipt"))
            }
        }
        .foregroundStyle(OracleTheme.inkColor(for: receipt.kind))
        .padding(14)
        .background(ReceiptPaperShape().fill(OracleTheme.paperColor(for: receipt.kind)))
        .shadow(color: .black.opacity(0.22), radius: 7, y: 4)
    }

    private var foundAnomalyCount: Int {
        ReceiptKind.rareCases.filter { profile.anomaly(for: $0).count > 0 }.count
    }
}
