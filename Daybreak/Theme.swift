import SwiftUI

enum Theme {
    static let background = Color(red: 0.055, green: 0.067, blue: 0.085)
    static let surface = Color(red: 0.105, green: 0.12, blue: 0.15)
    static let inset = Color(red: 0.14, green: 0.155, blue: 0.18)
    static let line = Color.white.opacity(0.09)
    static let accent = Color(red: 1, green: 0.55, blue: 0.27)
    static let text = Color(red: 0.96, green: 0.96, blue: 0.95)
    static let secondary = Color(red: 0.70, green: 0.72, blue: 0.75)
}

struct DaybreakMark: View {
    var size: CGFloat = 42
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.32).fill(Theme.accent)
            Image(systemName: "sunrise.fill")
                .font(.system(size: size * 0.52, weight: .semibold))
                .foregroundStyle(Theme.background)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct Panel: ViewModifier {
    var padding: CGFloat = 18
    func body(content: Content) -> some View {
        content.padding(padding)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 23))
            .overlay(RoundedRectangle(cornerRadius: 23).strokeBorder(Theme.line))
    }
}

extension View {
    func panel(_ padding: CGFloat = 18) -> some View { modifier(Panel(padding: padding)) }
}

struct PrimaryButton: View {
    var title: String
    var symbol: String? = nil
    var loading = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                if loading { ProgressView().tint(Theme.background) }
                else if let symbol { Image(systemName: symbol).fontWeight(.semibold) }
                Text(title).fontWeight(.semibold)
            }
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(Theme.background)
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .disabled(loading)
    }
}
