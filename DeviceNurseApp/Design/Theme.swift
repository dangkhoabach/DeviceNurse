import AppKit
import SwiftUI

/// DeviceNurse's colours, light and dark, taken from the magenta of its icon.
/// Text on each of them has a contrast of 4.5:1 or more.
enum Theme {
    static let windowColor = nsColor(light: 0xFBF9FA, dark: 0x161315)
    static let window = Color(nsColor: windowColor)
    static let sidebar = color(light: 0xF3EFF2, dark: 0x1D191C)
    static let card = color(light: 0xFFFFFF, dark: 0x221E21)
    static let line = color(light: 0xE6E0E4, dark: 0x332E32)
    static let strongLine = color(light: 0xD0C8CE, dark: 0x463F44)
    /// The empty part of a bar.
    static let track = color(light: 0xE1DBDF, dark: 0x3B3539)

    static let text = color(light: 0x1F191D, dark: 0xF3F4F6)
    static let secondaryText = color(light: 0x494047, dark: 0xCECACD)
    static let muted = color(light: 0x685F65, dark: 0xA79FA5)

    /// Fills only, under white text.
    static let accent = color(light: 0xB3207F, dark: 0xC42E97)
    /// The accent as text, icons and outlines.
    static let accentText = color(light: 0xA01675, dark: 0xF18FD0)
    static let selection = color(light: 0xF18FD0, dark: 0xF18FD0).opacity(0.18)

    static let good = color(light: 0x15803D, dark: 0x4ADE80)
    static let warning = color(light: 0xA8500A, dark: 0xFDBA4D)
    static let bad = color(light: 0xC52A2A, dark: 0xFF7B7B)
    /// The sign inside a filled seal.
    static let onSeal = color(light: 0xFFFFFF, dark: 0x14101A)

    static func color(light: UInt32, dark: UInt32) -> Color { Color(nsColor: nsColor(light: light, dark: dark)) }

    static func nsColor(light: UInt32, dark: UInt32) -> NSColor {
        func make(_ hex: UInt32) -> NSColor {
            NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
        let lightColor = make(light), darkColor = make(dark)
        return NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? darkColor : lightColor }
    }
}

extension View {
    func card(border: Color = Theme.line, width: CGFloat = 1) -> some View {
        background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(border, lineWidth: width))
            // One card after the other for VoiceOver, not row by row across two side by side.
            .accessibilityElement(children: .contain)
    }

    /// A button beside the main one.
    @ViewBuilder
    func sideButton() -> some View {
        if #available(macOS 26, *) {
            buttonStyle(.glass).buttonBorderShape(.capsule).tint(nil as Color?)
        } else {
            buttonStyle(.bordered).tint(nil as Color?)
        }
    }

    func heading(_ size: CGFloat) -> some View {
        font(.system(size: size, weight: .bold)).foregroundStyle(Theme.text).accessibilityAddTraits(.isHeader)
    }
}

/// The one main button of a page: Liquid Glass from macOS 26, the prominent button before it.
struct MainButton: View {
    let title: LocalizedStringKey
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    /// In a window that is behind, macOS takes the accent away, and white text would be lost on the grey.
    @Environment(\.controlActiveState) private var windowState

    init(_ title: LocalizedStringKey, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        if #available(macOS 26, *) {
            button.buttonStyle(.glassProminent).tint(Theme.accent).buttonBorderShape(.capsule)
        } else {
            button.buttonStyle(.borderedProminent).tint(Theme.accent)
        }
    }

    private var button: some View {
        Button(action: action) {
            Text(title).fontWeight(.semibold).lineLimit(1)
                .foregroundStyle(!isEnabled ? Theme.muted : windowState == .inactive ? Theme.secondaryText : .white)
                .padding(.horizontal, 4)
        }
    }
}

/// Something in the title bar without the glass macOS 26 puts behind buttons.
struct PlainToolbarItem<Content: View>: ToolbarContent {
    let placement: ToolbarItemPlacement
    @ViewBuilder let content: Content

    var body: some ToolbarContent {
        if #available(macOS 26, *) {
            ToolbarItem(placement: placement) { content }.sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: placement) { content }
        }
    }
}

/// Pushes the buttons after it to the right end of the title bar.
struct ToolbarGap: ToolbarContent {
    var body: some ToolbarContent {
        if #available(macOS 26, *) {
            ToolbarSpacer(.flexible, placement: .primaryAction)
        } else {
            ToolbarItem(placement: .primaryAction) { Spacer() }
        }
    }
}
