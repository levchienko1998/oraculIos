import SwiftUI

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
