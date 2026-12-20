import UIKit

enum ReceiptImageRenderer {
    static func render(_ receipt: ReceiptDocument) -> UIImage {
        let canvasWidth: CGFloat = 1_080
        let paperX: CGFloat = 70
        let paperWidth: CGFloat = 940
        let contentX = paperX + 72
        let contentWidth = paperWidth - 144
        let bodyFont = UIFont.monospacedSystemFont(ofSize: 29, weight: .regular)
        let boldFont = UIFont.monospacedSystemFont(ofSize: 29, weight: .bold)
        let lineSpacing: CGFloat = 9
        let forecastLabel = receipt.receiptLanguage.text(russian: "ПРЕДСКАЗАНИЕ:", english: "FORECAST:", ukrainian: "ПЕРЕДБАЧЕННЯ:")

        let measured = receipt.textLines.enumerated().map { index, line -> CGFloat in
            let font = index == 0 || line == forecastLabel || receipt.notices.contains(line) ? boldFont : bodyFont
            if line.isEmpty { return font.lineHeight }
            let rect = (line as NSString).boundingRect(
                with: CGSize(width: contentWidth, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: font],
                context: nil
            )
            return ceil(max(font.lineHeight, rect.height))
        }
        let paperHeight = measured.reduce(0, +) + CGFloat(max(0, measured.count - 1)) * lineSpacing + 190
        let canvasHeight = paperHeight + 140
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: canvasWidth, height: canvasHeight))

        return renderer.image { context in
            let graphics = context.cgContext
            UIColor(red: 22 / 255, green: 22 / 255, blue: 21 / 255, alpha: 1).setFill()
            graphics.fill(CGRect(x: 0, y: 0, width: canvasWidth, height: canvasHeight))

            let paperRect = CGRect(x: paperX, y: 54, width: paperWidth, height: paperHeight)
            let paperPath = jaggedPaperPath(in: paperRect)
            graphics.saveGState()
            graphics.setShadow(offset: CGSize(width: 0, height: 18), blur: 24, color: UIColor.black.withAlphaComponent(0.42).cgColor)
            paperColor(for: receipt.kind).setFill()
            paperPath.fill()
            graphics.restoreGState()

            var y = paperRect.minY + 78
            for (index, line) in receipt.textLines.enumerated() {
                let important = line == forecastLabel || receipt.notices.contains(line)
                let font = index == 0 || important ? boldFont : bodyFont
                let paragraph = NSMutableParagraphStyle()
                paragraph.alignment = index < 2 ? .center : .left
                paragraph.lineBreakMode = .byWordWrapping
                let color = important ? accentColor(for: receipt.kind) : inkColor(for: receipt.kind)
                var attributes: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: color,
                    .paragraphStyle: paragraph
                ]
                if receipt.isCanceledLine(at: index) {
                    attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
                    attributes[.strikethroughColor] = UIColor(red: 199 / 255, green: 61 / 255, blue: 50 / 255, alpha: 1)
                }
                let height = measured[index]
                if !line.isEmpty {
                    (line as NSString).draw(
                        with: CGRect(x: contentX, y: y, width: contentWidth, height: height + 4),
                        options: [.usesLineFragmentOrigin, .usesFontLeading],
                        attributes: attributes,
                        context: nil
                    )
                }
                y += height + lineSpacing
            }

            if receipt.kind.isRare {
                drawStamp(
                    receipt.kind.checkType(language: receipt.receiptLanguage),
                    kind: receipt.kind,
                    in: paperRect,
                    context: graphics
                )
            }
        }
    }

    private static func jaggedPaperPath(in rect: CGRect) -> UIBezierPath {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - 18))
        var x = rect.maxX
        var raised = false
        while x > rect.minX {
            x = max(rect.minX, x - 24)
            path.addLine(to: CGPoint(x: x, y: rect.maxY - (raised ? 0 : 18)))
            raised.toggle()
        }
        path.close()
        return path
    }

    private static func drawStamp(_ text: String, kind: ReceiptKind, in rect: CGRect, context: CGContext) {
        context.saveGState()
        context.translateBy(x: rect.maxX - 220, y: rect.minY + 88)
        context.rotate(by: -0.12)
        let color = accentColor(for: kind)
        context.setStrokeColor(color.cgColor)
        context.setLineWidth(6)
        context.stroke(CGRect(x: -150, y: -30, width: 300, height: 62))
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        (text as NSString).draw(
            in: CGRect(x: -145, y: -18, width: 290, height: 45),
            withAttributes: [
                .font: UIFont.monospacedSystemFont(ofSize: 25, weight: .black),
                .foregroundColor: color,
                .paragraphStyle: paragraph
            ]
        )
        context.restoreGState()
    }

    private static func paperColor(for kind: ReceiptKind) -> UIColor {
        switch kind {
        case .regular: UIColor(red: 1, green: 248 / 255, blue: 232 / 255, alpha: 1)
        case .paymentDeclined: UIColor(red: 1, green: 241 / 255, blue: 236 / 255, alpha: 1)
        case .fateRefund: UIColor(red: 239 / 255, green: 250 / 255, blue: 241 / 255, alpha: 1)
        case .future: UIColor(red: 238 / 255, green: 247 / 255, blue: 252 / 255, alpha: 1)
        case .serviceDocument: UIColor(red: 246 / 255, green: 245 / 255, blue: 240 / 255, alpha: 1)
        case .classified: UIColor(red: 242 / 255, green: 239 / 255, blue: 230 / 255, alpha: 1)
        }
    }

    private static func inkColor(for kind: ReceiptKind) -> UIColor {
        switch kind {
        case .regular: UIColor(red: 28 / 255, green: 26 / 255, blue: 22 / 255, alpha: 1)
        case .paymentDeclined: UIColor(red: 48 / 255, green: 28 / 255, blue: 25 / 255, alpha: 1)
        case .fateRefund: UIColor(red: 25 / 255, green: 52 / 255, blue: 42 / 255, alpha: 1)
        case .future: UIColor(red: 23 / 255, green: 45 / 255, blue: 61 / 255, alpha: 1)
        case .serviceDocument: UIColor(red: 37 / 255, green: 38 / 255, blue: 39 / 255, alpha: 1)
        case .classified: UIColor(red: 20 / 255, green: 20 / 255, blue: 18 / 255, alpha: 1)
        }
    }

    private static func accentColor(for kind: ReceiptKind) -> UIColor {
        switch kind {
        case .regular: UIColor(red: 233 / 255, green: 79 / 255, blue: 55 / 255, alpha: 1)
        case .paymentDeclined: UIColor(red: 198 / 255, green: 44 / 255, blue: 44 / 255, alpha: 1)
        case .fateRefund: UIColor(red: 30 / 255, green: 125 / 255, blue: 87 / 255, alpha: 1)
        case .future: UIColor(red: 32 / 255, green: 111 / 255, blue: 157 / 255, alpha: 1)
        case .serviceDocument: UIColor(red: 82 / 255, green: 84 / 255, blue: 86 / 255, alpha: 1)
        case .classified: UIColor(red: 196 / 255, green: 48 / 255, blue: 41 / 255, alpha: 1)
        }
    }
}
