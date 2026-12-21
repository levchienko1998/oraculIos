import SwiftUI
import UIKit

enum OracleTheme {
    static let background = Color(red: 22 / 255, green: 22 / 255, blue: 21 / 255)
    static let panel = Color(red: 42 / 255, green: 41 / 255, blue: 38 / 255)
    static let paper = Color(red: 255 / 255, green: 248 / 255, blue: 232 / 255)
    static let ink = Color(red: 28 / 255, green: 26 / 255, blue: 22 / 255)
    static let muted = Color(red: 196 / 255, green: 190 / 255, blue: 178 / 255)
    static let red = Color(red: 233 / 255, green: 79 / 255, blue: 55 / 255)
    static let teal = Color(red: 46 / 255, green: 196 / 255, blue: 182 / 255)
    static let yellow = Color(red: 235 / 255, green: 194 / 255, blue: 54 / 255)
    static let green = Color(red: 62 / 255, green: 159 / 255, blue: 87 / 255)
    static let winterPaper = Color(red: 1, green: 247 / 255, blue: 228 / 255)
    static let winterInk = Color(red: 18 / 255, green: 59 / 255, blue: 50 / 255)
    static let winterRed = Color(red: 167 / 255, green: 39 / 255, blue: 53 / 255)
    static let winterGold = Color(red: 1, green: 205 / 255, blue: 96 / 255)

    static func paperColor(for kind: ReceiptKind) -> Color {
        switch kind {
        case .regular: paper
        case .paymentDeclined: Color(red: 1, green: 241 / 255, blue: 236 / 255)
        case .fateRefund: Color(red: 239 / 255, green: 250 / 255, blue: 241 / 255)
        case .future: Color(red: 238 / 255, green: 247 / 255, blue: 252 / 255)
        case .serviceDocument: Color(red: 246 / 255, green: 245 / 255, blue: 240 / 255)
        case .classified: Color(red: 242 / 255, green: 239 / 255, blue: 230 / 255)
        }
    }

    static func inkColor(for kind: ReceiptKind) -> Color {
        switch kind {
        case .regular: ink
        case .paymentDeclined: Color(red: 48 / 255, green: 28 / 255, blue: 25 / 255)
        case .fateRefund: Color(red: 25 / 255, green: 52 / 255, blue: 42 / 255)
        case .future: Color(red: 23 / 255, green: 45 / 255, blue: 61 / 255)
        case .serviceDocument: Color(red: 37 / 255, green: 38 / 255, blue: 39 / 255)
        case .classified: Color(red: 20 / 255, green: 20 / 255, blue: 18 / 255)
        }
    }

    static func accentColor(for kind: ReceiptKind) -> Color {
        switch kind {
        case .regular: red
        case .paymentDeclined: Color(red: 198 / 255, green: 44 / 255, blue: 44 / 255)
        case .fateRefund: Color(red: 30 / 255, green: 125 / 255, blue: 87 / 255)
        case .future: Color(red: 32 / 255, green: 111 / 255, blue: 157 / 255)
        case .serviceDocument: Color(red: 82 / 255, green: 84 / 255, blue: 86 / 255)
        case .classified: Color(red: 196 / 255, green: 48 / 255, blue: 41 / 255)
        }
    }
}

struct ReceiptPalette {
    let paper: Color
    let ink: Color
    let accent: Color

    init(kind: ReceiptKind, imprint: FateStoreImprint?) {
        switch imprint?.store ?? .classic {
        case .classic:
            paper = OracleTheme.paperColor(for: kind)
            ink = OracleTheme.inkColor(for: kind)
            accent = OracleTheme.accentColor(for: kind)
        case .hope:
            paper = Color(red: 236 / 255, green: 248 / 255, blue: 233 / 255)
            ink = Color(red: 22 / 255, green: 56 / 255, blue: 39 / 255)
            accent = Color(red: 33 / 255, green: 100 / 255, blue: 65 / 255)
        case .bureau:
            paper = Color(red: 1, green: 240 / 255, blue: 208 / 255)
            ink = Color(red: 64 / 255, green: 43 / 255, blue: 20 / 255)
            accent = Color(red: 147 / 255, green: 72 / 255, blue: 16 / 255)
        case .night:
            paper = Color(red: 238 / 255, green: 240 / 255, blue: 1)
            ink = Color(red: 29 / 255, green: 36 / 255, blue: 69 / 255)
            accent = Color(red: 65 / 255, green: 69 / 255, blue: 144 / 255)
        case .newYear:
            paper = OracleTheme.winterPaper
            ink = OracleTheme.winterInk
            accent = OracleTheme.winterRed
        }
    }
}

/// Same silhouette on the roll, in the preview, and in exported images.
struct StoreSeal: Shape {
    let store: FateStore
    var unit: CGFloat = 1

    var dash: [CGFloat] { store == .night ? [4 * unit, 3 * unit] : [] }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        switch store {
        case .classic: break
        case .hope: path.addRoundedRect(in: rect, cornerSize: CGSize(width: rect.height / 2, height: rect.height / 2))
        case .bureau:
            path.addRect(rect)
            path.addRect(rect.insetBy(dx: unit * 3, dy: unit * 3))
        case .night: path.addRect(rect)
        case .newYear:
            // Clipped corners and two ribbon holes give the stamp a gift-tag silhouette.
            let cut = min(unit * 6, rect.height / 3, rect.width / 4)
            path.move(to: CGPoint(x: rect.minX + cut, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + cut))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - cut))
            path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + cut, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - cut))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + cut))
            path.closeSubpath()
            for x in [rect.minX + cut, rect.maxX - cut] {
                path.addEllipse(in: CGRect(x: x - 1.5 * unit, y: rect.midY - 1.5 * unit, width: 3 * unit, height: 3 * unit))
            }
        }
        return path
    }
}

/// A single vector drawing for the paper roll, the terminal and the exported PNGs.
struct NewYearGarland: View {
    var onDark = false

    var body: some View {
        Canvas { context, size in
            context.withCGContext { cg in
                Self.draw(in: CGRect(origin: .zero, size: size), onDark: onDark, context: cg)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    nonisolated static func draw(in rect: CGRect, onDark: Bool, context: CGContext) {
        let h = min(rect.height, rect.width / 8)
        guard h > 0 else { return }
        let gold = onDark ? UIColor(OracleTheme.winterGold) : UIColor(red: 0.85, green: 0.56, blue: 0.07, alpha: 1)
        let green = onDark ? UIColor(red: 0.46, green: 0.83, blue: 0.63, alpha: 1) : UIColor(OracleTheme.winterInk)
        let red = onDark ? UIColor(OracleTheme.red) : UIColor(OracleTheme.winterRed)
        let colors = [red, gold, green, red]
        context.saveGState()
        defer { context.restoreGState() }
        context.translateBy(x: rect.midX, y: rect.midY - 0.44 * h)
        context.setLineWidth(0.046 * h)
        context.setLineCap(.round)
        context.setStrokeColor((onDark ? gold : green).cgColor)
        for end in [-rect.width * 0.49, rect.width * 0.49] {
            context.move(to: .zero)
            context.addQuadCurve(to: CGPoint(x: end, y: 0), control: CGPoint(x: end / 2, y: 0.72 * h))
            context.strokePath()
            for (i, color) in colors.enumerated() {
                let t = CGFloat(i + 1) / CGFloat(colors.count + 1)
                let x = end * t
                let y = 1.44 * h * t * (1 - t) // point on the quadratic string
                let radius = (i.isMultiple(of: 2) ? 0.14 : 0.18) * h
                let center = y + 0.12 * h + radius
                context.move(to: CGPoint(x: x, y: y))
                context.addLine(to: CGPoint(x: x, y: center))
                context.strokePath()
                context.setFillColor(color.cgColor)
                context.fillEllipse(in: CGRect(x: x - radius, y: center - radius, width: 2 * radius, height: 2 * radius))
                context.setFillColor(UIColor.white.withAlphaComponent(0.8).cgColor)
                context.fillEllipse(in: CGRect(x: x - radius / 2, y: center - radius / 2,
                                               width: radius / 2, height: radius / 2))
            }
        }
        context.move(to: .zero)
        context.addLine(to: CGPoint(x: 0, y: h * 0.3))
        context.strokePath()
        context.setFillColor(gold.cgColor)
        context.move(to: CGPoint(x: 0, y: 0.12 * h))
        for i in 1..<10 {
            let angle = CGFloat(i) * .pi / 5
            let r = (i.isMultiple(of: 2) ? 0.39 : 0.19) * h
            context.addLine(to: CGPoint(x: sin(angle) * r, y: 0.51 * h - cos(angle) * r))
        }
        context.fillPath()
    }
}

private struct TerminalReduceMotionKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var terminalReduceMotion: Bool {
        get { self[TerminalReduceMotionKey.self] }
        set { self[TerminalReduceMotionKey.self] = newValue }
    }
}

struct TerminalKeyStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.terminalReduceMotion) private var localReduceMotion
    private var reduceMotion: Bool { systemReduceMotion || localReduceMotion }
    var color: Color
    var foreground: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(foreground)
            .background(configuration.isPressed ? color.opacity(0.68) : color)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(.white.opacity(configuration.isPressed ? 0.35 : 0.18), lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: configuration.isPressed)
    }
}
