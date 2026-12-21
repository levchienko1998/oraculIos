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
        let forecastLabel = receipt.predictionLabel + ":"
        let imprint = receipt.storeImprint
        let palette = ReceiptPalette(kind: receipt.kind, imprint: imprint)
        let headerGap: CGFloat = imprint != nil && receipt.kind.isRare ? 92 : 0
        let isNewYear = imprint?.store == .newYear
        let garlandHeight: CGFloat = isNewYear ? 100 : 0

        let measured = receipt.textLines.enumerated().map { index, line -> CGFloat in
            if line == imprint?.stamp { return 112 }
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
        let paperHeight = measured.reduce(0, +) + CGFloat(max(0, measured.count - 1)) * lineSpacing
            + 190 + headerGap + garlandHeight
        let canvasHeight = paperHeight + 140
        // A transferred paper may be much taller than one printed by this terminal.
        let format = UIGraphicsImageRendererFormat()
        format.scale = min(format.scale, 8192 / canvasHeight, sqrt(12_000_000 / (canvasWidth * canvasHeight)))
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: canvasWidth, height: canvasHeight), format: format)

        return renderer.image { context in
            let graphics = context.cgContext
            UIColor(isNewYear ? OracleTheme.winterInk : OracleTheme.background).setFill()
            graphics.fill(CGRect(x: 0, y: 0, width: canvasWidth, height: canvasHeight))

            let paperRect = CGRect(x: paperX, y: 54, width: paperWidth, height: paperHeight)
            let paperPath = jaggedPaperPath(in: paperRect)
            graphics.saveGState()
            graphics.setShadow(offset: CGSize(width: 0, height: 18), blur: 24, color: UIColor.black.withAlphaComponent(0.42).cgColor)
            UIColor(palette.paper).setFill()
            paperPath.fill()
            graphics.restoreGState()

            var y = paperRect.minY + 78 + headerGap
            if isNewYear {
                // Keep the ornament below any anomaly stamp and out of the printed lines.
                let strip = CGRect(x: contentX, y: y, width: contentWidth, height: garlandHeight * 0.76)
                NewYearGarland.draw(in: strip, onDark: false, context: graphics)
                y += garlandHeight
            }
            for (index, line) in receipt.textLines.enumerated() {
                if let imprint, line == imprint.stamp {
                    drawStoreSeal(imprint, center: CGPoint(x: paperRect.midX, y: y + measured[index] / 2),
                                  size: 29, color: UIColor(palette.accent), context: graphics)
                    y += measured[index] + lineSpacing
                    continue
                }
                let important = line == forecastLabel || receipt.notices.contains(line)
                let font = index == 0 || important ? boldFont : bodyFont
                let paragraph = NSMutableParagraphStyle()
                paragraph.alignment = index < 2 || line == imprint?.farewell ? .center : .left
                paragraph.lineBreakMode = .byWordWrapping
                let color = UIColor(important || (index == 0 && imprint != nil) ? palette.accent : palette.ink)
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
        let palette = ReceiptPalette(kind: kind, imprint: content.storeImprint)
        let isNewYear = content.storeImprint?.store == .newYear
        let ink = UIColor(palette.ink)
        let red = UIColor(red: 197 / 255, green: 58 / 255, blue: 43 / 255, alpha: 1)
        let accent = kind == .regular && content.storeImprint == nil ? red : UIColor(palette.accent)
        func y(_ fraction: CGFloat) -> CGFloat { paper.minY + paper.height * fraction }

        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let graphics = context.cgContext
            UIColor(isNewYear ? OracleTheme.winterInk : OracleTheme.background).setFill()
            graphics.fill(CGRect(origin: .zero, size: size))
            drawCardPaper(paper, color: UIColor(palette.paper), context: graphics)
            if isNewYear {
                let strip = CGRect(x: paper.minX, y: 0, width: paper.width, height: paper.minY)
                NewYearGarland.draw(in: strip.insetBy(dx: 0, dy: strip.height * 0.12), onDark: true, context: graphics)
            }
            let mark = CGPoint(x: column.midX, y: y(0.085))
            if let imprint = content.storeImprint {
                drawStoreSeal(imprint, center: mark, size: story ? 36 : 30, color: accent, context: graphics)
            } else {
                drawSpark(center: mark, radius: story ? 50 : 36, color: accent)
            }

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
            let bodyHeight = column.height * (content.disclaimer == nil ? 0.32 : 0.28)
            let body = CGRect(x: column.minX, y: y(0.35), width: column.width, height: bodyHeight)
            drawBody(content, in: body, maxSize: story ? 86 : 72, ink: ink, strike: red, context: graphics)
            if let disclaimer = content.disclaimer {
                label(disclaimer, at: y(0.677), size: story ? 31 : 26, color: ink.withAlphaComponent(0.78))
            }
            let footer = "\(content.receiptNumber) / \(content.typeLabel)"
            drawBarcode(footer, center: CGPoint(x: column.midX, y: y(0.81)), height: story ? 102 : 68, color: ink, context: graphics)
            label(footer, at: y(0.91), size: story ? 34 : 30, color: ink)
        }
    }

    static func renderWeeklyReport(_ report: WeeklyReport, language: AppLanguage) -> UIImage {
        let size = CGSize(width: 1080, height: 1350)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let paper = CGRect(origin: .zero, size: size).insetBy(dx: 64, dy: 55)
        let column = paper.insetBy(dx: 60, dy: 0)
        let ink = UIColor(OracleTheme.ink)
        let teal = UIColor(red: 20 / 255, green: 99 / 255, blue: 83 / 255, alpha: 1)
        let period = report.dateRange(language: language)
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let graphics = context.cgContext
            UIColor(OracleTheme.background).setFill()
            graphics.fill(CGRect(origin: .zero, size: size))
            drawCardPaper(paper, color: UIColor(OracleTheme.paper), context: graphics)

            func label(_ text: String, y: CGFloat, size: CGFloat, weight: UIFont.Weight = .bold,
                       color: UIColor = ink, x: CGFloat = column.minX, width: CGFloat = column.width,
                       alignment: NSTextAlignment = .left) {
                var font = UIFont.monospacedSystemFont(ofSize: size, weight: weight)
                let measured = (text as NSString).size(withAttributes: [.font: font]).width
                if measured > width {
                    font = UIFont.monospacedSystemFont(ofSize: size * width / measured, weight: weight)
                }
                let style = NSMutableParagraphStyle()
                style.alignment = alignment
                (text as NSString).draw(in: CGRect(x: x, y: y - font.lineHeight / 2, width: width, height: font.lineHeight + 3),
                                       withAttributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
            }
            func rows(_ values: [(label: String, value: Int)], y: CGFloat, step: CGFloat) {
                for (i, row) in values.enumerated() {
                    let middle = y + CGFloat(i) * step
                    label(row.label, y: middle, size: 43, weight: .medium, width: column.width - 214)
                    label(String(row.value), y: middle, size: 64, weight: .heavy, color: teal,
                          x: column.maxX - 200, width: 200, alignment: .right)
                }
            }

            let seal = CGRect(x: column.maxX - 132, y: 118, width: 132, height: 132)
            graphics.setStrokeColor(teal.cgColor)
            graphics.stroke(seal, width: 7)
            graphics.stroke(seal.insetBy(dx: 10, dy: 10), width: 3)
            label("Z", y: seal.midY, size: 92, weight: .black, color: teal, x: seal.minX, width: seal.width, alignment: .center)
            label(language.shiftCloseTitle.uppercased(), y: 145, size: 34, color: teal, width: 670)
            label(language.weeklyReportTitle, y: 214, size: 53, weight: .heavy, width: 670)
            label(period, y: 301, size: 42, weight: .medium)

            graphics.setLineDash(phase: 0, lengths: [16, 10])
            graphics.setStrokeColor(ink.withAlphaComponent(0.52).cgColor)
            for y: CGFloat in [360, 700, 1064] {
                graphics.move(to: CGPoint(x: column.minX, y: y))
                graphics.addLine(to: CGPoint(x: column.maxX, y: y))
                graphics.setLineWidth(3)
                graphics.strokePath()
            }
            rows(report.totals(language: language), y: 430, step: 100)
            if let message = report.message(language: language) {
                drawSpark(center: CGPoint(x: paper.midX, y: 824), radius: 50, color: teal)
                label(message, y: 947, size: 43, alignment: .center)
            } else {
                label(language.outcomeQuestion.uppercased(), y: 753, size: 36, color: teal)
                rows(report.marks(language: language), y: 832, step: 84)
            }
            drawBarcode(period, center: CGPoint(x: paper.midX, y: 1150), height: 78, color: ink, context: graphics)
            label(language.text(russian: "ФИСКАЛЬНЫЙ ОРАКУЛ", english: "FISCAL ORACLE", ukrainian: "ФІСКАЛЬНИЙ ОРАКУЛ"),
                  y: 1235, size: 32, alignment: .center)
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

    private static func drawStoreSeal(
        _ imprint: FateStoreImprint, center: CGPoint, size: CGFloat, color: UIColor, context: CGContext
    ) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedSystemFont(ofSize: size, weight: .heavy), .foregroundColor: color
        ]
        let bounds = (imprint.stamp as NSString).size(withAttributes: attributes)
        let rect = CGRect(x: center.x - bounds.width / 2, y: center.y - bounds.height / 2,
                          width: bounds.width, height: bounds.height)
        let seal = StoreSeal(store: imprint.store, unit: size / 11)
        context.saveGState()
        context.setStrokeColor(color.cgColor)
        context.setLineWidth(seal.unit * 1.3)
        context.setLineDash(phase: 0, lengths: seal.dash)
        context.addPath(seal.path(in: rect.insetBy(dx: -13 * seal.unit, dy: -7 * seal.unit)).cgPath)
        context.strokePath()
        (imprint.stamp as NSString).draw(at: rect.origin, withAttributes: attributes)
        context.restoreGState()
    }

    private static func drawStamp(_ text: String, kind: ReceiptKind, in rect: CGRect, context: CGContext) {
        context.saveGState()
        context.translateBy(x: rect.maxX - 220, y: rect.minY + 88)
        context.rotate(by: -0.12)
        let color = UIColor(OracleTheme.accentColor(for: kind))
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
}
