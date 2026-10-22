import AppKit
import SwiftUI

/// Placed behind a List: reports the exact height of its rows, read from the backing
/// NSTableView (bottom edge of the last row). Measuring the rows from SwiftUI instead — an
/// onGeometryChange on each row — made text fields inside List cells lose keyboard focus.
/// It also keeps the row being typed in scrolled into view, since it already re-runs after every
/// row change and layout.
struct TableContentHeightReader: NSViewRepresentable {
    let onChange: (CGFloat) -> Void

    func makeNSView(context: Context) -> Reader { Reader() }

    func updateNSView(_ reader: Reader, context: Context) {
        reader.onChange = onChange
        reader.scheduleMeasure()
    }

    final class Reader: NSView {
        var onChange: ((CGFloat) -> Void)?
        private weak var table: NSTableView?
        private var lastHeight: CGFloat?
        private var measureScheduled = false
        private var firstResponderObservation: NSKeyValueObservation?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            // Focus landing in a new row or item edit needs a pass even when no row changed size.
            firstResponderObservation = window?.observe(\.firstResponder) { [weak self] _, _ in
                MainActor.assumeIsolated {
                    self?.clearEditorBackground()
                    self?.scheduleMeasure()
                }
            }
            scheduleMeasure()
        }

        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            scheduleMeasure()
        }

        /// Row heights settle during layout, so measure once per run-loop turn, after it. This also
        /// keeps the SwiftUI state write out of the view update.
        func scheduleMeasure() {
            guard !measureScheduled else { return }
            measureScheduled = true
            DispatchQueue.main.async { [weak self] in
                self?.measureScheduled = false
                self?.measure()
            }
        }

        private func measure() {
            guard let table = table ?? attachToTable() else { return }
            let rowCount = table.numberOfRows
            let height = rowCount > 0 ? table.rect(ofRow: rowCount - 1).maxY : 0
            if height != lastHeight {
                lastHeight = height
                onChange?(height)
            }
            clearEditorBackground()
            keepEditedRowVisible(in: table)
        }

        /// A text field being edited in a List cell gets an opaque editor background (white / black);
        /// cleared so the row looks the same while typed in.
        private func clearEditorBackground() {
            guard let table, let editor = window?.firstResponder as? NSTextView, editor.isDescendant(of: table) else { return }
            editor.drawsBackground = false
        }

        /// While a text field in this table has focus, scrolls the least needed to show its row —
        /// or, for a row taller than the lane, the caret's line. Plain AppKit scrolling: no SwiftUI
        /// state is written and focus doesn't move.
        private func keepEditedRowVisible(in table: NSTableView) {
            guard let window, let editor = window.firstResponder as? NSTextView, editor.isDescendant(of: table) else { return }
            let row = table.row(for: editor)
            guard row >= 0 else { return }
            var target = table.rect(ofRow: row)
            if target.height > table.visibleRect.height {
                let caret = editor.firstRect(forCharacterRange: editor.selectedRange(), actualRange: nil)
                target = table.convert(window.convertFromScreen(caret), from: nil)
            }
            table.scrollToVisible(target)
        }

        /// Finds the List's table (its scroll view sits exactly where this background view does) and
        /// re-measures whenever anything inside it changes frame: rows added, removed or re-wrapped.
        private func attachToTable() -> NSTableView? {
            guard let root = window?.contentView, !bounds.isEmpty else { return nil }
            let center = NSPoint(x: convert(bounds, to: nil).midX, y: convert(bounds, to: nil).midY)
            guard let found = Self.table(in: root, containing: center) else { return nil }
            table = found
            // Selector-based, so it's removed automatically when this view goes away. The table can be
            // rebuilt (weak ref goes nil) and re-found; removing first keeps observers from stacking.
            NotificationCenter.default.removeObserver(self, name: NSView.frameDidChangeNotification, object: nil)
            NotificationCenter.default.addObserver(
                self, selector: #selector(viewFrameDidChange(_:)), name: NSView.frameDidChangeNotification, object: nil
            )
            return found
        }

        @objc private func viewFrameDidChange(_ note: Notification) {
            guard let table, let view = note.object as? NSView,
                  view === table || view.isDescendant(of: table) else { return }
            scheduleMeasure()
        }

        private static func table(in view: NSView, containing point: NSPoint) -> NSTableView? {
            if let table = view as? NSTableView, let scrollView = table.enclosingScrollView,
               scrollView.convert(scrollView.bounds, to: nil).contains(point) {
                return table
            }
            for subview in view.subviews {
                if let found = table(in: subview, containing: point) { return found }
            }
            return nil
        }
    }
}
