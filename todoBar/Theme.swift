import AppKit
import SwiftUI

enum Theme {
    // MARK: Colors (follow the panel's light/dark appearance)

    static let background = dynamic(light: 0xF7F8F5, dark: 0x151C19)
    static let ink = dynamic(light: 0x151C19, dark: 0xF7F8F5)
    /// Inactive tabs, the unfocused lane, done items and their lines.
    static let muted = dynamic(light: 0x5C6761, dark: 0xA3AFA8)
    /// The focused lane: its count, its name and the lines beside its items.
    static let accent = dynamic(light: 0x126047, dark: 0x65C6A0)
    /// The lines beside the other lane's items.
    static let quietLine = dynamic(light: 0x7F8C85, dark: 0x909D96)
    static let rule = dynamic(light: 0xE1E5E0, dark: 0x2B3430)
    /// Selected row, and the tab being renamed. Neutral on purpose: never the accent.
    static let selection = dynamic(light: 0xEAEEEA, dark: 0x242D29)

    private static func dynamic(light: Int, dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(
                srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1
            )
        })
    }

    // MARK: Panel

    static let panelWidth: CGFloat = 320
    /// The panel fits its content up to this share of the screen's visible height, then the lanes scroll.
    static let panelMaxScreenFraction: CGFloat = 0.7
    static let panelPadding: CGFloat = 12
    static let panelCornerRadius: CGFloat = 12
    static let panelBorderWidth: CGFloat = 0.5
    /// Space below the rules, and below a lane's name.
    static let sectionSpacing: CGFloat = 16
    /// Space between the panel and a Settings window placed beside it.
    static let settingsPanelGap: CGFloat = 12

    // MARK: Lane

    /// Fits two digits. The count and name are centered in it, so they share one axis in both lanes.
    static let laneCountWidth: CGFloat = 42
    /// How far the column reaches into the panel's padding, so the centered names line up with the tabs.
    static let laneCountOutset: CGFloat = 5
    static let laneCountFontSize: CGFloat = 34
    /// Any lower and the count would shrink to fit.
    static let laneCountHeight: CGFloat = 32
    static let laneNameFontSize: CGFloat = 13
    static let laneNameSpacing: CGFloat = -2
    static let laneTrailingTapMinHeight: CGFloat = 32
    static let focusChange = Animation.easeOut(duration: 0.2)

    // MARK: Rows

    static let itemFontSize: CGFloat = 15
    static let addRowIconSize: CGFloat = 10
    static let rowMinHeight: CGFloat = 24
    static let rowLineSpacing: CGFloat = 1
    static let rowPadding: CGFloat = 8
    static let rowVerticalPadding: CGFloat = 2
    static let rowCornerRadius: CGFloat = 6
    /// Always kept free at a row's end for the delete button, so showing it never re-wraps the text.
    static let deleteButtonWidth: CGFloat = 20

    /// A deleted row fades while the rows below close the gap. Nil (at once) with Reduce Motion on.
    static var removal: Animation? {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .easeOut(duration: 0.2)
    }

    // MARK: Line (stands beside an open item, falls over to become a done item's strikethrough)

    static let lineThickness: CGFloat = 3
    /// Fallen, it ends exactly where the text starts.
    static let lineLength: CGFloat = 15
    static let fallenLineThickness: CGFloat = 1.5
    /// The line's space, from the row's edge to the text. Any taller and it would stretch the row.
    static let markWidth = rowPadding + lineLength
    static let markHeight: CGFloat = 20
    /// How far above the text's baseline the fallen line and the strikethrough run.
    static let strikeHeight = itemFontSize * 0.28
    /// How far the line leans while the pointer is over it.
    static let lineHoverLean: Double = 16
    static let lineFall = Animation.timingCurve(0.5, 0, 0.3, 1.25, duration: 0.3)
    static let strikeDuration: Double = 0.3
    static let strike = Animation.easeOut(duration: strikeDuration)
    /// The second half of either direction waits for the first: fall then strike, unstrike then stand.
    static let lineStepDelay: Double = 0.24

    // MARK: Tabs

    /// The rule sits right at its bottom edge.
    static let tabBarHeight: CGFloat = 28
    static let tabFontSize: CGFloat = 13
    static let tabCountFontSize: CGFloat = 12
    static let tabAddFontSize: CGFloat = 16
    /// A tab's width while there's room and its name fits in it.
    nonisolated static let tabEqualWidth: CGFloat = 96
    /// Keeps a name off its neighbors.
    static let tabPadding: CGFloat = 5
    static let tabAddWidth: CGFloat = 24
    static let tabCountSpacing: CGFloat = 3
    /// The active tab's line, lying on the rule below the tabs.
    static let tabLineThickness: CGFloat = 2
    static let tabRenameVerticalPadding: CGFloat = 3
}
