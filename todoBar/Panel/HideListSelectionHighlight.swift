import AppKit
import SwiftUI

/// List draws an accent-colored selection; the spec wants our own subtle fill instead
/// (drawn by TodoRowView). Placed inside a row, this finds the backing NSTableView and
/// turns its highlight off while keeping native selection and keyboard handling.
struct HideListSelectionHighlight: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Finder() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class Finder: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            var view = superview
            while let current = view, !(current is NSTableView) { view = current.superview }
            (view as? NSTableView)?.selectionHighlightStyle = .none
        }
    }
}
