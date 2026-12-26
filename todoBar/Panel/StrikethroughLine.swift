import SwiftUI

/// A done item's strikethrough, drawn instead of using `.strikethrough` so that it is one and the
/// same line as the fallen one: the first text line's stroke starts under it, at its exact height.
struct StrikethroughLine: View {
    let text: String
    let layout: Text.Layout
    /// Where the text's layout sits in this view.
    let origin: CGPoint
    let isDone: Bool

    var body: some View {
        let thickness = Theme.fallenLineThickness
        let strokes = layout.enumerated().map { index, line in
            let bounds = line.typographicBounds.rect
            let lead = index == 0 ? Theme.lineLength : 0
            return CGRect(
                x: origin.x + bounds.minX - lead,
                y: origin.y + line.origin.y - Theme.strikeHeight - thickness / 2,
                width: inkEnd(of: line) - bounds.minX + lead, height: thickness
            )
        }
        Strokes(rects: strokes, progress: isDone ? 1 : 0).fill(Theme.muted)
    }

    /// Where a line's last visible character ends: a wrapped line's bounds include the space it broke at.
    private func inkEnd(of line: Text.Layout.Line) -> CGFloat {
        let characters = Array(text.utf16)
        guard let start = layout.first?.first?.characterIndices.first else { return 0 }
        var end = line.typographicBounds.rect.minX
        for run in line {
            for glyph in run {
                let offset = glyph.characterIndices.first.map { start.distance(to: $0) } ?? 0
                let isSpace = characters.indices.contains(offset)
                    && Unicode.Scalar(characters[offset])?.properties.isWhitespace == true
                if !isSpace { end = max(end, glyph.typographicBounds.rect.maxX) }
            }
        }
        return end
    }

    private nonisolated struct Strokes: Shape {
        let rects: [CGRect]
        var progress: CGFloat
        var animatableData: CGFloat {
            get { progress }
            set { progress = newValue }
        }

        func path(in _: CGRect) -> Path {
            Path { path in
                for rect in rects where progress > 0 {
                    path.addRoundedRect(
                        in: CGRect(x: rect.minX, y: rect.minY, width: rect.width * progress, height: rect.height),
                        cornerSize: CGSize(width: rect.height / 2, height: rect.height / 2)
                    )
                }
            }
        }
    }
}
