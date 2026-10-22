import SwiftUI

enum Theme {
    static func color(for lane: Lane, colorScheme: ColorScheme) -> Color {
        switch (lane, colorScheme) {
        case (.now, .dark): return nowDark
        case (.now, _): return nowLight
        case (.next, .dark): return nextDark
        case (.next, _): return nextLight
        }
    }

    private static func hex(_ r: Int, _ g: Int, _ b: Int) -> Color {
        Color(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255)
    }

    private static let nowLight = hex(0x8A, 0x53, 0x00)
    private static let nowDark = hex(0xE8, 0xA3, 0x3D)
    private static let nextLight = hex(0x4B, 0x4F, 0x9A)
    private static let nextDark = hex(0x9E, 0xA2, 0xD9)

    // Panel
    static let panelWidth: CGFloat = 320
    /// The panel fits its content up to this share of the screen's visible height, then the lanes scroll.
    static let panelMaxScreenFraction: CGFloat = 0.7
    static let panelPadding: CGFloat = 12
    static let panelCornerRadius: CGFloat = 12
    static let panelBottomPadding: CGFloat = 8
    /// Light mode only: laid over the translucent material so a dark wallpaper can't turn the
    /// panel muddy grey and wash out the lane colors.
    static let lightPanelTint = Color.white
    static let lightPanelTintOpacity: Double = 0.88

    // Lane header
    static let laneHeaderFontSize: CGFloat = 12
    static let laneHeaderSpacing: CGFloat = 6
    /// The only separation between lanes (and between the tab bar and the first lane).
    static let laneHeaderTopPadding: CGFloat = 12
    static let laneHeaderCountOpacity: Double = 0.6
    /// Unfocused lane header: label in secondary grey, count and hairline one step lighter.
    static let unfocusedHeaderLabel = Color(nsColor: .secondaryLabelColor)
    static let unfocusedHeaderDetail = Color(nsColor: .tertiaryLabelColor)
    static let laneRowHorizontalInset: CGFloat = 8
    /// Horizontal padding a plain List already adds on each side of its rows.
    static let listBuiltInRowInset: CGFloat = 8
    static let laneTrailingTapMinHeight: CGFloat = 30

    // Rows
    static let rowMinHeight: CGFloat = 30
    static let rowSpacing: CGFloat = 2
    static let rowContentSpacing: CGFloat = 8
    static let rowHorizontalPadding: CGFloat = 6
    static let itemFontSize: CGFloat = 15

    // Checkbox
    static let checkboxSize: CGFloat = 16
    static let checkboxCornerRadius: CGFloat = 4
    static let checkboxStrokeWidth: CGFloat = 1.5
    /// Checked fill (neutral grey): stronger in light mode, where 0.3 all but vanished on white.
    static func checkboxFillOpacity(for colorScheme: ColorScheme) -> Double {
        colorScheme == .dark ? 0.3 : 0.5
    }
    static let checkmarkFontSize: CGFloat = 9

    // Selection
    static let selectionCornerRadius: CGFloat = 6
    static let selectionFillOpacity: Double = 0.08

    // Tabs
    static let tabFontSize: CGFloat = 12
    static let tabSpacing: CGFloat = 4
    static let tabVerticalPadding: CGFloat = 5
    static let tabActiveFillOpacity: Double = 0.08
}
