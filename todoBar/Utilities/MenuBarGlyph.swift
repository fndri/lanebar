import AppKit

extension NSImage {
    /// The menu bar icon: a standing line beside an item, and below it one that has fallen over.
    static let todoBarGlyph: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.setFill()
            for rect in [
                NSRect(x: 2, y: 3, width: 2, height: 6.5),
                NSRect(x: 6.5, y: 5.25, width: 9.5, height: 2),
                NSRect(x: 2, y: 12.5, width: 14, height: 2)
            ] {
                NSBezierPath(roundedRect: rect, xRadius: 1, yRadius: 1).fill()
            }
            return true
        }
        image.accessibilityDescription = "Lanebar"
        return image
    }()
}
