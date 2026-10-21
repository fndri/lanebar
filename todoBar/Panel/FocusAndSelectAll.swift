import AppKit
import SwiftUI

/// Placed behind a TextField: gives it keyboard focus with all of its text selected as soon as it
/// can. SwiftUI has no select-all API, and a @FocusState request from onAppear lands before the
/// field's NSTextField is in the window, so it was silently dropped. This waits until the field
/// is in the window, laid out, and the window is key, then focuses and selects via AppKit.
struct FocusAndSelectAll: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Anchor() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class Anchor: NSView {
        private var done = false
        private var observingKey = false

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            tryFocus()
        }

        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            tryFocus()
        }

        private func tryFocus() {
            guard !done, let window else { return }
            let frameInWindow = convert(bounds, to: nil)
            let field = window.contentView.flatMap { Self.textField(in: $0, covering: frameInWindow) }
            guard let field, !bounds.isEmpty else { return }
            guard window.isKeyWindow else {
                // Not key yet (e.g. a context menu is still closing): retry once it is.
                guard !observingKey else { return }
                observingKey = true
                // Selector-based, so it's removed automatically when this view goes away.
                NotificationCenter.default.addObserver(
                    self, selector: #selector(windowDidBecomeKey), name: NSWindow.didBecomeKeyNotification, object: window
                )
                return
            }
            done = true
            NotificationCenter.default.removeObserver(self, name: NSWindow.didBecomeKeyNotification, object: nil)
            window.makeFirstResponder(field)
            field.currentEditor()?.selectAll(nil)
        }

        @objc private func windowDidBecomeKey() { tryFocus() }

        /// The editable text field this anchor sits behind (same frame, found by overlap).
        private static func textField(in view: NSView, covering rect: NSRect) -> NSTextField? {
            if let field = view as? NSTextField, field.isEditable,
               field.convert(field.bounds, to: nil).intersects(rect) {
                return field
            }
            for subview in view.subviews {
                if let found = textField(in: subview, covering: rect) { return found }
            }
            return nil
        }
    }
}
