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
        private var keyObserver: NSObjectProtocol?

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
                guard keyObserver == nil else { return }
                keyObserver = NotificationCenter.default.addObserver(
                    forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main
                ) { [weak self] _ in self?.tryFocus() }
                return
            }
            done = true
            removeKeyObserver()
            window.makeFirstResponder(field)
            field.currentEditor()?.selectAll(nil)
        }

        private func removeKeyObserver() {
            if let keyObserver { NotificationCenter.default.removeObserver(keyObserver) }
            keyObserver = nil
        }

        deinit { removeKeyObserver() }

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
