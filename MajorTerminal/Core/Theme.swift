import SwiftUI

public enum MT {
    public static let bg = Color(red: 0.03, green: 0.03, blue: 0.035)
    public static let surface = Color(red: 0.08, green: 0.08, blue: 0.095)
    public static let surfaceHigh = Color(red: 0.13, green: 0.13, blue: 0.15)
    public static let border = Color.white.opacity(0.14)
    public static let borderStrong = Color.white.opacity(0.32)
    public static let primary = Color.white
    public static let onPrimary = Color.black
    public static let muted = Color(white: 0.62)
    public static let dim = Color(white: 0.40)

    public static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

public struct MTCardModifier: ViewModifier {
    var radius: CGFloat = 14
    public func body(content: Content) -> some View {
        content
            .background(MT.surface)
            .overlay(RoundedRectangle(cornerRadius: radius).stroke(MT.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: radius))
    }
}

public extension View {
    func mtCard(radius: CGFloat = 14) -> some View {
        modifier(MTCardModifier(radius: radius))
    }
}

public struct MTBadge: View {
    let text: String
    var inverted: Bool = false
    public var body: some View {
        Text(text)
            .font(MT.mono(10, weight: .bold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(inverted ? MT.primary : MT.surfaceHigh)
            .foregroundColor(inverted ? MT.onPrimary : MT.primary)
            .overlay(Capsule().stroke(MT.border, lineWidth: inverted ? 0 : 1))
            .clipShape(Capsule())
    }
}
