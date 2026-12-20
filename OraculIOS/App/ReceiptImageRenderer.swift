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

    static func renderCard(_ content: ReceiptCardContent, kind: ReceiptKind, height: Int) -> UIImage {
        let size = CGSize(width: ReceiptShareFormat.pixelWidth, height: height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1 // The export dimensions are pixels, regardless of the phone's display scale.
        format.opaque = true
        let story = size.height > size.width
        let paper = CGRect(origin: .zero, size: size).insetBy(dx: 64, dy: story ? 220 : 64)
        let column = paper.insetBy(dx: 60, dy: 0)
        let ink = inkColor(for: kind)
        let red = UIColor(red: 197 / 255, green: 58 / 255, blue: 43 / 255, alpha: 1)
        let accent = kind == .regular ? red : accentColor(for: kind)
        func y(_ fraction: CGFloat) -> CGFloat { paper.minY + paper.height * fraction }

        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let graphics = context.cgContext
            UIColor(red: 22 / 255, green: 22 / 255, blue: 21 / 255, alpha: 1).setFill()
            graphics.fill(CGRect(origin: .zero, size: size))
            drawCardPaper(paper, color: paperColor(for: kind), context: graphics)
            drawSpark(center: CGPoint(x: column.midX, y: y(0.085)), radius: story ? 50 : 36, color: accent)

            graphics.setStrokeColor(ink.withAlphaComponent(0.53).cgColor)
            graphics.setLineWidth(3)
            graphics.setLineDash(phase: 0, lengths: [15, 11])
            for ruleY in [y(0.22), y(0.73)] {
                graphics.move(to: CGPoint(x: column.minX, y: ruleY))
                graphics.addLine(to: CGPoint(x: column.maxX, y: ruleY))
                graphics.strokePath()
            }

            func label(_ text: String, at midY: CGFloat, size: CGFloat, color: UIColor) {
                var attributes: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedSystemFont(ofSize: size, weight: .bold),
                    .foregroundColor: color, .kern: size * 0.06
                ]
                var bounds = (text as NSString).size(withAttributes: attributes)
                if bounds.width > column.width {
                    let smaller = size * column.width / bounds.width
                    attributes[.font] = UIFont.monospacedSystemFont(ofSize: smaller, weight: .bold)
                    attributes[.kern] = smaller * 0.06
                    bounds = (text as NSString).size(withAttributes: attributes)
                }
                let origin = CGPoint(x: column.midX - bounds.width / 2, y: midY - bounds.height / 2)
                (text as NSString).draw(at: origin, withAttributes: attributes)
            }
            label(content.brand, at: y(0.16), size: story ? 40 : 36, color: ink)
            label(content.label, at: y(0.29), size: story ? 38 : 32, color: content.isCanceled ? red : accent)
            let body = CGRect(x: column.minX, y: y(0.35), width: column.width, height: column.height * 0.32)
            drawBody(content, in: body, maxSize: story ? 86 : 72, ink: ink, strike: red, context: graphics)
            let footer = "\(content.receiptNumber) / \(content.typeLabel)"
            drawBarcode(footer, center: CGPoint(x: column.midX, y: y(0.81)), height: story ? 102 : 68, color: ink, context: graphics)
            label(footer, at: y(0.91), size: story ? 34 : 30, color: ink)
        }
    }

    private static func drawBody(
        _ content: ReceiptCardContent, in area: CGRect, maxSize: Int, ink: UIColor, strike: UIColor, context: CGContext
    ) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.lineHeightMultiple = 1.09
        let options: NSStringDrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
        let constraint = CGSize(width: area.width, height: .greatestFiniteMagnitude)
        let text = content.text as NSString
        var attributes: [NSAttributedString.Key: Any] = [.foregroundColor: ink, .paragraphStyle: paragraph]
        if content.isCanceled {
            attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
            attributes[.strikethroughColor] = strike
        }
        func measure(_ size: Int) -> CGFloat {
            attributes[.font] = UIFont.monospacedSystemFont(ofSize: CGFloat(size), weight: .heavy)
            return ceil(text.boundingRect(with: constraint, options: options, attributes: attributes, context: nil).height)
        }
        var low = 18
        var high = maxSize
        while low < high {
            let middle = (low + high + 1) / 2
            if measure(middle) <= area.height {
                low = middle
            } else {
                high = middle - 1
            }
        }
        let height = measure(low)
        let scale = min(1, area.height / max(1, height))
        context.saveGState()
        context.translateBy(x: area.midX, y: area.midY)
        context.scaleBy(x: scale, y: scale)
        text.draw(
            with: CGRect(x: -area.width / 2, y: -height / 2, width: area.width, height: height + 2),
            options: options, attributes: attributes, context: nil
        )
        context.restoreGState()
    }

    private static func drawCardPaper(_ rect: CGRect, color: UIColor, context: CGContext) {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        for x in stride(from: rect.minX, to: rect.maxX, by: 28) {
            path.addLine(to: CGPoint(x: x + 14, y: rect.minY + 14))
            path.addLine(to: CGPoint(x: x + 28, y: rect.minY))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        for x in stride(from: rect.maxX, to: rect.minX, by: -28) {
            path.addLine(to: CGPoint(x: x - 14, y: rect.maxY - 14))
            path.addLine(to: CGPoint(x: x - 28, y: rect.maxY))
        }
        path.close()
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: 12), blur: 0, color: UIColor.black.withAlphaComponent(0.38).cgColor)
        color.setFill()
        path.fill()
        context.restoreGState()
    }

    private static func drawSpark(center: CGPoint, radius: CGFloat, color: UIColor) {
        let spark = UIBezierPath()
        spark.move(to: CGPoint(x: center.x, y: center.y - radius))
        for index in 1..<16 {
            let angle = CGFloat(index) * .pi / 8
            let length = radius * (index % 2 != 0 ? 0.32 : index % 4 == 0 ? 1 : 0.7)
            spark.addLine(to: CGPoint(x: center.x + sin(angle) * length, y: center.y - cos(angle) * length))
        }
        spark.close()
        color.setFill()
        spark.fill()
    }

    private static func drawBarcode(_ footer: String, center: CGPoint, height: CGFloat, color: UIColor, context: CGContext) {
        // Decorative only; the bars do not encode any hidden receipt fields.
        let pattern = Array(footer.utf8)
        color.setFill()
        var x = center.x - 288
        var index = 0
        while x < center.x + 288 {
            let byte = pattern[index % pattern.count]
            let width = CGFloat(1 + byte % 4) * 3
            context.fill(CGRect(x: x, y: center.y - height / 2, width: min(width, center.x + 288 - x), height: height))
            x += width + CGFloat(1 + (byte / 4) % 3) * 3
            index += 1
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
