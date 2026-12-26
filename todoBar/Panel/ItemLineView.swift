import SwiftUI

/// The line beside an item: standing while it's open, fallen flat (into the strikethrough) once
/// it's done. Also drawn, standing, on the new row so it looks like a row.
struct ItemLineView: View {
    /// Its lane is the focused one, so its line is in the accent color.
    let isLaneFocused: Bool
    let isDone: Bool
    var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let length = Theme.lineLength
        let thickness = Theme.lineThickness
        let strikeHeight = Theme.strikeHeight
        // The middle of the letters sits a little above their strikethrough.
        let letterMiddle = Theme.itemFontSize * 0.1
        // Never once it has fallen: it would come apart from the strikethrough right after a click.
        let lean = isHovering && !isDone ? Theme.lineHoverLean : 0
        Capsule()
            .fill(isDone ? Theme.muted : isLaneFocused ? Theme.accent : Theme.quietLine)
            .animation(Theme.focusChange, value: isLaneFocused)
            .frame(width: length, height: thickness)
            .scaleEffect(y: isDone ? Theme.fallenLineThickness / thickness : 1)
            // Falls over from its foot, which slides up to the text's strikethrough height.
            .rotationEffect(
                .degrees(isDone ? 0 : lean - 90),
                anchor: UnitPoint(x: thickness / 2 / length, y: 0.5)
            )
            .offset(y: isDone ? 0 : (length - thickness) / 2 - letterMiddle)
            .animation(reduceMotion ? nil : Theme.lineFall.delay(isDone ? 0 : Theme.lineStepDelay), value: isDone)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: isHovering)
            // The finished strikethrough runs under this line too; from then on only that one shows,
            // so the whole stroke is a single line with no seam.
            .opacity(isDone ? 0 : 1)
            .animation(
                reduceMotion ? nil : .linear(duration: 0.01).delay(isDone ? Theme.lineStepDelay + Theme.strikeDuration : 0),
                value: isDone
            )
            .frame(width: Theme.markWidth, height: Theme.markHeight, alignment: .trailing)
            // Centers the mark on the strikethrough of the row's first line of text.
            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + strikeHeight }
    }
}
