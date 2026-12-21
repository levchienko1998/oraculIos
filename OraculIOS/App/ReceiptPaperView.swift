import SwiftUI

struct ReceiptPaperShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + 5))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + 5, y: rect.minY),
            control: CGPoint(x: rect.minX, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - 5, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + 5),
            control: CGPoint(x: rect.maxX, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - 7))
        var x = rect.maxX
        var up = true
        while x > rect.minX {
            x = max(rect.minX, x - 9)
            path.addLine(to: CGPoint(x: x, y: rect.maxY - (up ? 0 : 7)))
            up.toggle()
        }
        path.closeSubpath()
        return path
    }
}

struct BlankReceiptView: View {
    let language: AppLanguage
    var hasPrintedToday = false
    var festive = false

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: festive ? "gift.fill" : "receipt")
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(festive ? OracleTheme.winterRed : OracleTheme.ink)
            Text(hasPrintedToday
                ? language.text(russian: "ЧЕК СОХРАНЕН", english: "RECEIPT SAVED", ukrainian: "ЧЕК ЗБЕРЕЖЕНО")
                : language.text(russian: "КАССА ГОТОВА", english: "REGISTER READY", ukrainian: "КАСА ГОТОВА"))
                .font(.system(.headline, design: .monospaced, weight: .bold))
            Text(hasPrintedToday ? language.text(
                russian: "Ваш чек остается в архиве. Можно открыть чек дня или пробить дополнительный.",
                english: "Your receipt is safe in the archive. Reopen today's receipt or print an extra.", ukrainian: "Чек збережено в архіві. Відкрий чек дня знову або пробий додатковий."
            ) : language.text(
                russian: "Нажмите красную клавишу, чтобы пробить сегодняшний чек судьбы.",
                english: "Press the red key to print today's receipt of fate.", ukrainian: "Натисни червону клавішу, щоб надрукувати сьогоднішній чек долі."
            ))
                .font(.system(.caption, design: .monospaced))
                .multilineTextAlignment(.center)
                .foregroundStyle((festive ? OracleTheme.winterInk : OracleTheme.ink).opacity(0.75))
        }
        .foregroundStyle(festive ? OracleTheme.winterInk : OracleTheme.ink)
        .padding(.horizontal, 28)
        .padding(.vertical, 50)
        .frame(maxWidth: .infinity)
        .background(ReceiptPaperShape().fill(festive ? OracleTheme.winterPaper : OracleTheme.paper))
        .overlay(alignment: .top) {
            if festive { NewYearGarland().frame(height: 32).padding(.horizontal, 14) }
        }
        .padding(.bottom, 8)
        .accessibilityElement(children: .combine)
    }
}

struct StoreStampView: View {
    let imprint: FateStoreImprint

    var body: some View {
        let seal = StoreSeal(store: imprint.store)
        Text(imprint.stamp)
            .font(.system(size: 11, weight: .heavy, design: .monospaced))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 13)
            .padding(.vertical, 7)
            .overlay(seal.stroke(style: StrokeStyle(lineWidth: 1.3, dash: seal.dash)))
            .frame(maxWidth: .infinity)
    }
}

struct ReceiptPaperView: View {
    let receipt: ReceiptDocument
    let visibleLineCount: Int
    let offers: [ReceiptOffer]
    let acceptedOfferIDs: Set<UUID>
    let interfaceLanguage: AppLanguage
    let onAcceptOffer: (ReceiptOffer) -> Void

    private var palette: ReceiptPalette {
        ReceiptPalette(kind: receipt.kind, imprint: receipt.storeImprint)
    }

    private var lines: [String] {
        Array(receipt.textLines.prefix(max(0, visibleLineCount)))
    }

    var body: some View {
        VStack(spacing: 0) {
            if receipt.storeImprint?.store == .newYear {
                NewYearGarland()
                    .frame(height: 27)
                    .padding(.bottom, 8)
            }
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                    if let imprint = receipt.storeImprint, line == imprint.stamp {
                        StoreStampView(imprint: imprint)
                            .foregroundStyle(palette.accent)
                            .padding(.vertical, 8)
                    } else {
                        receiptLine(line, index: index)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if !offers.isEmpty && visibleLineCount >= receipt.textLines.count {
                offersView
                    .padding(.top, 18)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, receipt.kind.isRare && receipt.storeImprint != nil ? 46 : 24)
        .padding(.bottom, 28)
        .foregroundStyle(palette.ink)
        .background(ReceiptPaperShape().fill(palette.paper))
        .overlay(alignment: .topTrailing) {
            if receipt.kind.isRare {
                Text(receipt.kind.checkType(language: receipt.receiptLanguage))
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundStyle(OracleTheme.accentColor(for: receipt.kind))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .overlay {
                        RoundedRectangle(cornerRadius: 2)
                            .stroke(OracleTheme.accentColor(for: receipt.kind), lineWidth: 2)
                    }
                    .rotationEffect(.degrees(-7))
                    .padding(13)
            }
        }
        .shadow(color: .black.opacity(0.28), radius: 12, y: 6)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private func receiptLine(_ line: String, index: Int) -> some View {
        let isCentered = index < 2 || line == receipt.storeImprint?.farewell
        let isStoreTitle = index == 0 && receipt.storeImprint != nil
        let forecastLabel = receipt.predictionLabel + ":"
        let isImportant = line == forecastLabel || receipt.notices.contains(line)
        let isSeparator = line.hasPrefix("---")

        Text(line.isEmpty ? " " : line)
            .font(.system(
                size: isStoreTitle ? 14 : isImportant ? 12.5 : 11.5,
                weight: isImportant || index == 0 ? .bold : .regular,
                design: .monospaced
            ))
            .foregroundStyle(isImportant || isStoreTitle ? palette.accent : palette.ink)
            .strikethrough(receipt.isCanceledLine(at: index), color: OracleTheme.red)
            .accessibilityLabel(receipt.isCanceledLine(at: index)
                ? "\(receipt.receiptLanguage.text(russian: "Отменено", english: "Canceled", ukrainian: "Скасовано")): \(line)"
                : line)
            .opacity(isSeparator ? 0.48 : 1)
            .multilineTextAlignment(isCentered ? .center : .leading)
            .frame(maxWidth: .infinity, alignment: isCentered ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var offersView: some View {
        VStack(alignment: .leading, spacing: 9) {
            Rectangle()
                .fill(palette.ink.opacity(0.4))
                .frame(height: 1)
            Text(interfaceLanguage.text(
                russian: "С ЭТИМ ЧЕКОМ ТАКЖЕ БЕРУТ",
                english: "CUSTOMERS ALSO BOUGHT", ukrainian: "ІЗ ЦИМ ЧЕКОМ ТАКОЖ БЕРУТЬ"
            ))
                .font(.system(size: 10, weight: .bold, design: .monospaced))
            ForEach(offers) { offer in
                Button {
                    onAcceptOffer(offer)
                } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(offer.displayName)
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                            Text(offer.discountPercent > 0
                                ? "\(interfaceLanguage.text(russian: "СКИДКА", english: "DISCOUNT", ukrainian: "ЗНИЖКА")) \(offer.discountPercent)%"
                                : interfaceLanguage.text(russian: "БЕЗ ЛИШНЕЙ НАЦЕНКИ", english: "NO EXTRA MARKUP", ukrainian: "БЕЗ ЗАЙВОЇ НАЦІНКИ")
                            )
                                .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                                .opacity(0.62)
                        }
                        Spacer(minLength: 6)
                        Image(systemName: acceptedOfferIDs.contains(offer.id) ? "checkmark.circle.fill" : "plus.circle")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(acceptedOfferIDs.contains(offer.id) ? OracleTheme.green : OracleTheme.red)
                    }
                    .foregroundStyle(palette.ink)
                    .padding(10)
                    .background(palette.ink.opacity(0.055))
                    .overlay {
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(palette.ink.opacity(0.18), lineWidth: 1)
                    }
                }
                .buttonStyle(.plain)
                .disabled(acceptedOfferIDs.contains(offer.id))
            }
        }
    }
}
