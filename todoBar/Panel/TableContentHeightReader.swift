import AppKit
import SwiftUI

/// Placed behind a List: reports the exact height of its rows, read from the backing
/// NSTableView (bottom edge of the last row). Measuring the rows from SwiftUI instead — an
/// onGeometryChange on each row — made text fields inside List cells lose keyboard focus.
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
        private var frameObserver: NSObjectProtocol?
        private var lastHeight: CGFloat?
        private var measureScheduled = false

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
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
            guard height != lastHeight else { return }
            lastHeight = height
            onChange?(height)
        }

        /// Finds the List's table (its scroll view sits exactly where this background view does) and
        /// re-measures whenever anything inside it changes frame: rows added, removed or re-wrapped.
        private func attachToTable() -> NSTableView? {
            guard let root = window?.contentView, !bounds.isEmpty else { return nil }
            let center = NSPoint(x: convert(bounds, to: nil).midX, y: convert(bounds, to: nil).midY)
            guard let found = Self.table(in: root, containing: center) else { return nil }
            table = found
            // The table can be rebuilt (weak ref goes nil) and re-found; don't stack observers.
            removeFrameObserver()
            frameObserver = NotificationCenter.default.addObserver(
                forName: NSView.frameDidChangeNotification, object: nil, queue: .main
            ) { [weak self] note in
                guard let self, let table = self.table, let view = note.object as? NSView,
                      view === table || view.isDescendant(of: table) else { return }
                self.scheduleMeasure()
            }
            return found
        }

        private func removeFrameObserver() {
            if let frameObserver { NotificationCenter.default.removeObserver(frameObserver) }
            frameObserver = nil
        }

        deinit { removeFrameObserver() }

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
