// SPDX-License-Identifier: GPL-3.0-or-later
// Madeira Converter Exception: see LICENSE-EXCEPTION.md

import SwiftUI
import UIKit
import Observation

// Themes (Settings › Appearance › Theme): the app's accent color and, in dark mode, a page
// background with a soft glow at its top, Play's gradient, the colors of Settings' icons and of
// "On". Default is the app without a theme: every part below then gives back what the page had
// before (AppTheme.palette is nil). In light mode a theme only changes the accent, in a deeper
// shade that reads on white. With Reduce Transparency the background is one plain color.
//
// Text on a theme: the accent reads on the theme's background and on a row, `ink` on the accent
// and on every color of Play's gradient (4.5:1 or more: tests/host/check-app-theme.py).

enum AppTheme: String, CaseIterable, Identifiable {
    case standard = "default", madeira, midnight, ocean, sunset

    /// Settings › Appearance › Theme. Default when it was never set.
    static let key = "madeiraTheme"
    /// The picked theme. A page that reads it (or a color below) redraws when it changes.
    static var current: AppTheme { AppThemeChoice.shared.theme }

    var id: String { rawValue }
    var title: String {
        switch self {
        case .standard: return "Default"
        case .madeira: return "Madeira"
        case .midnight: return "Midnight"
        case .ocean: return "Ocean"
        case .sunset: return "Sunset"
        }
    }

    /// A theme's colors, as 0xRRGGBB.
    struct Palette {
        /// The accent in dark mode, and in light mode.
        let accent: Int, lightAccent: Int
        /// The page behind the rows, also the color of text on the accent (`ink`).
        let background: Int
        /// The glow at the top of the page, from left to right.
        let glow: [Int]
        /// Play, from left to right.
        let play: [Int]
        /// The squares of Settings' icons, white symbols on them.
        let icons: [Int]
        /// The value "On".
        let on = 0x7cf2c0
        var ink: Int { background }
    }

    /// nil: Default, the app's own colors.
    var palette: Palette? {
        switch self {
        case .standard: return nil
        case .madeira:
            return Palette(accent: 0xd95cff, lightAccent: 0x9a1fc4, background: 0x0e0b19,
                           glow: [0xff7a7a, 0xd95cff, 0x6f7bff], play: [0xff7a7a, 0xd95cff, 0x6f7bff],
                           icons: [0x8b5cf6, 0x4173f0, 0xc13bdb])
        case .midnight:
            return Palette(accent: 0x8fa2ff, lightAccent: 0x4457d6, background: 0x070a14,
                           glow: [0x3a4fb8, 0x5b6ce0, 0x3c3f9e], play: [0xb3bfff, 0x8fa2ff, 0x7f86f2],
                           icons: [0x5b6ce0, 0x4a78c4, 0x7a5cd6])
        case .ocean:
            return Palette(accent: 0x35c4dc, lightAccent: 0x0b7285, background: 0x06141c,
                           glow: [0x1fae9a, 0x35c4dc, 0x2f7fd0], play: [0x5fe3d0, 0x35c4dc, 0x4a9dff],
                           icons: [0x0e8a9e, 0x2f7fd0, 0x1f8f78])
        case .sunset:
            return Palette(accent: 0xff9a62, lightAccent: 0xb8470f, background: 0x1a0d10,
                           glow: [0xd98f3f, 0xf0703f, 0xd0476a], play: [0xffc46b, 0xff9a62, 0xff6f7d],
                           icons: [0xd9622b, 0xd0476a, 0xb07416])
        }
    }

    // MARK: Colors

    /// The accent for `.tint` at the app's root; nil leaves the system's.
    var tint: Color? { palette.map { Color(uiColor: .theme(light: $0.lightAccent, dark: $0.accent)) } }
    /// The picked theme's accent, where a view asks for the accent color itself.
    static var accent: Color { current.tint ?? .accentColor }
    /// Text and symbols on the accent: white on the system's blue and in light mode, else the theme's ink.
    static var onAccent: Color { current.palette.map { Color(uiColor: .theme(light: 0xffffff, dark: $0.ink)) } ?? .white }
    /// A Settings icon's square: `own` without a theme and in light mode, else the theme's color number `index`.
    static func icon(_ index: Int, own: Color) -> Color {
        guard let icons = current.palette?.icons else { return own }
        let dark = UIColor(rgb: icons[index % icons.count]), light = UIColor(own)
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

/// The picked theme where every page can read it. AppThemeRoot keeps it in step with the setting.
@Observable final class AppThemeChoice {
    static let shared = AppThemeChoice()
    fileprivate(set) var theme = UserDefaults.standard.string(forKey: AppTheme.key).flatMap(AppTheme.init) ?? .standard
}

private extension UIColor {
    convenience init(rgb: Int) {
        self.init(red: CGFloat(rgb >> 16 & 0xff) / 255, green: CGFloat(rgb >> 8 & 0xff) / 255, blue: CGFloat(rgb & 0xff) / 255, alpha: 1)
    }
    static func theme(light: Int, dark: Int) -> UIColor {
        let light = UIColor(rgb: light), dark = UIColor(rgb: dark)
        return UIColor { $0.userInterfaceStyle == .dark ? dark : light }
    }
}

private extension Color {
    init(rgb: Int) { self.init(uiColor: UIColor(rgb: rgb)) }
}

// MARK: - The app's root

private struct AppThemeDarkKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// The app is in dark mode. Not `colorScheme`: a page over a game's art is dark in light mode
    /// too (StockArtScheme), and keeps its own look there.
    var appThemeDark: Bool {
        get { self[AppThemeDarkKey.self] }
        set { self[AppThemeDarkKey.self] = newValue }
    }
}

/// The theme's tint over the whole app, on the first view of a window.
struct AppThemeRoot: ViewModifier {
    @AppStorage(AppTheme.key) private var theme = AppTheme.standard
    @Environment(\.colorScheme) private var colorScheme
    func body(content: Content) -> some View {
        content
            .tint(theme.tint)
            .environment(\.appThemeDark, colorScheme == .dark)
            .onChange(of: theme) { _, now in AppThemeChoice.shared.theme = now }
    }
}

// MARK: - Backgrounds

/// The page behind the rows: the theme's color with its glow at the top (no glow with Reduce
/// Transparency); `plain` without a theme and in light mode.
struct AppThemeBackground: View {
    let plain: Color
    @Environment(\.appThemeDark) private var dark
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var body: some View {
        if dark, let palette = AppTheme.current.palette {
            Color(rgb: palette.background)
                .overlay(alignment: .top) {
                    if !reduceTransparency {
                        LinearGradient(colors: palette.glow.map { Color(rgb: $0) }, startPoint: UnitPoint(x: 0.12, y: 0), endPoint: UnitPoint(x: 0.88, y: 0))
                            .mask {
                                // Strongest at the top edge, gone before the rows; a little weaker at the sides.
                                LinearGradient(stops: [.init(color: .black.opacity(0.62), location: 0), .init(color: .black.opacity(0.4), location: 0.3),
                                                       .init(color: .black.opacity(0.13), location: 0.65), .init(color: .clear, location: 1)],
                                               startPoint: .top, endPoint: .bottom)
                            }
                            .mask {
                                LinearGradient(colors: [.black.opacity(0.7), .black, .black, .black.opacity(0.7)], startPoint: .leading, endPoint: .trailing)
                            }
                            .frame(height: 300)
                    }
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        } else {
            plain.ignoresSafeArea()
        }
    }
}

/// A list or form on the theme's background; the one Apple draws without a theme and in light mode.
private struct AppThemeListBackground: ViewModifier {
    @Environment(\.appThemeDark) private var dark
    func body(content: Content) -> some View {
        let on = dark && AppTheme.current.palette != nil
        content
            .scrollContentBackground(on ? .hidden : .automatic)
            .background { if on { AppThemeBackground(plain: .clear) } }
    }
}

extension View {
    func appThemeListBackground() -> some View { modifier(AppThemeListBackground()) }
    /// A button in the bar over a themed page: the label color, as Apple's back button. The accent
    /// does not read on its own glow.
    func appThemeBarButton() -> some View { tint(AppTheme.current.palette == nil ? nil : .primary) }
}

// MARK: - Parts

/// Play with a theme: Apple's large capsule filled with the theme's gradient (the accent in light mode).
struct AppThemePlayStyle: ButtonStyle {
    let palette: AppTheme.Palette
    @Environment(\.appThemeDark) private var dark
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(AppTheme.onAccent)
            .padding(.horizontal, 20).frame(minHeight: 50)
            .background {
                if dark {
                    Capsule().fill(LinearGradient(colors: palette.play.map { Color(rgb: $0) }, startPoint: .leading, endPoint: .trailing))
                } else {
                    Capsule().fill(AppTheme.accent)
                }
            }
            .opacity(!enabled ? 0.4 : configuration.isPressed ? 0.75 : 1)
            .contentShape(Capsule())
    }
}

/// Apple's filled button in the accent color. Apple keeps its label white, which does not read on a
/// theme's bright accent: with a theme the label is AppTheme.onAccent. A button with a tint of its
/// own (red for delete, blue for a mod) keeps .borderedProminent.
struct AppThemeProminentStyle: PrimitiveButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        if enabled, AppTheme.current.palette != nil {
            Button(role: configuration.role, action: configuration.trigger) { configuration.label.foregroundStyle(AppTheme.onAccent) }
                .buttonStyle(.borderedProminent)
        } else {
            Button(configuration).buttonStyle(.borderedProminent)
        }
    }
}
extension PrimitiveButtonStyle where Self == AppThemeProminentStyle {
    static var appProminent: AppThemeProminentStyle { AppThemeProminentStyle() }
}

/// A row's value "On" in the theme's green (dark mode). `on` false, or no theme: the row as it is.
struct AppThemeOnValue: ViewModifier {
    let on: Bool
    @Environment(\.appThemeDark) private var dark
    @ViewBuilder func body(content: Content) -> some View {
        if on, dark, let palette = AppTheme.current.palette {
            content.labeledContentStyle(OnStyle(color: Color(rgb: palette.on)))
        } else {
            content
        }
    }
    private struct OnStyle: LabeledContentStyle {
        let color: Color
        func makeBody(configuration: Configuration) -> some View {
            LabeledContent { configuration.content.foregroundStyle(color) } label: { configuration.label }
        }
    }
}

// MARK: - Picker

/// Settings › Appearance › Theme: a round swatch and a name for each theme. Each is a button of
/// its own, for touch, VoiceOver and the controller (left and right walk them, A picks one).
struct AppThemePicker: View {
    @AppStorage(AppTheme.key) private var picked = AppTheme.standard
    @ScaledMetric(relativeTo: .caption) private var width: CGFloat = 56
    var body: some View {
        // One row across the whole card, whatever its width; more rows only when large text needs them.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) { swatches }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: width), spacing: 4)], spacing: 12) { swatches }
        }
        .padding(.vertical, 4)
    }
    private var swatches: some View {
        ForEach(AppTheme.allCases) { theme in
            let on = theme == picked
            Button { picked = theme } label: {
                VStack(spacing: 6) {
                    AppThemeSwatch(theme: theme)
                        .padding(5)
                        .overlay { if on { Circle().strokeBorder(theme.tint ?? .accentColor, lineWidth: 2.5) } }
                    Text(L(theme.title)).font(.caption.weight(on ? .semibold : .regular))
                        .foregroundStyle(on ? Color.primary : Color.secondary)
                        .lineLimit(1).minimumScaleFactor(0.8)
                }
                .frame(minWidth: width, idealWidth: width, maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            // Not the list's own button: the row holds five, and a tap presses only the one under it.
            .buttonStyle(.plain)
            .accessibilityLabel(L(theme.title))
            .accessibilityAddTraits(on ? .isSelected : [])
            .padItem("ap-theme-" + theme.rawValue, cornerRadius: 12) { picked = theme }
        }
    }
}

/// A theme as a small ball: Play's gradient over the page's color; Default is the system's blue.
private struct AppThemeSwatch: View {
    let theme: AppTheme
    var body: some View {
        Circle()
            .fill(fill)
            .overlay {
                // A little light from above, and an edge that shows on a dark row.
                Circle().fill(LinearGradient(colors: [.white.opacity(0.28), .clear], startPoint: .top, endPoint: .center))
                Circle().strokeBorder(Color.primary.opacity(0.18), lineWidth: 1)
            }
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)
    }
    private var fill: AnyShapeStyle {
        guard let palette = theme.palette else { return AnyShapeStyle(Color(uiColor: .systemBlue)) }
        // Midnight is the dark one: its page's color, lit from below. The others are Play's gradient.
        let colors = theme == .midnight ? [palette.background, palette.background, palette.icons[0]] : palette.play
        return AnyShapeStyle(LinearGradient(colors: colors.map { Color(rgb: $0) }, startPoint: .topLeading, endPoint: .bottomTrailing))
    }
}
