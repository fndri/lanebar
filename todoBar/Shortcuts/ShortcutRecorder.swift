import AppKit
import Combine
import KeyboardShortcuts

/// A row in the Settings shortcut list: an in-app action or the global panel toggle.
enum ShortcutRow: Hashable {
    case globalToggle
    case action(ShortcutAction)

    var group: ShortcutGroup {
        switch self {
        case .globalToggle: return .global
        case .action(let action): return action.group
        }
    }
}

extension KeyCombo {
    init(_ shortcut: KeyboardShortcuts.Shortcut) {
        self.init(keyCode: UInt16(shortcut.carbonKeyCode), modifierFlags: shortcut.modifiers, displaySymbol: "")
    }
}

@MainActor
final class ShortcutRecorder: ObservableObject {
    @Published var recordingAction: ShortcutAction?
    /// The row whose binding blocked the last recording; cleared after ~1.5s.
    @Published private(set) var flashingRow: ShortcutRow?

    private var monitor: Any?
    private var flashReset: DispatchWorkItem?
    private let store: ShortcutStore
    private let globalToggleCombo: @MainActor () -> KeyCombo?

    init(store: ShortcutStore,
         globalToggleCombo: @escaping @MainActor () -> KeyCombo? = { KeyboardShortcuts.getShortcut(for: .togglePanel).map { KeyCombo($0) } }) {
        self.store = store
        self.globalToggleCombo = globalToggleCombo
    }

    func startRecording(_ action: ShortcutAction) {
        stopRecording()
        recordingAction = action
        let window = NSApp.keyWindow
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // A key anywhere else (e.g. the panel, after Settings closed mid-recording) ends
            // recording and goes through untouched instead of becoming the new shortcut.
            guard event.window === window, window?.isVisible == true else {
                self?.stopRecording()
                return event
            }
            self?.handleCapturedEvent(event)
            return nil
        }
    }

    func stopRecording() {
        recordingAction = nil
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }

    /// Saves `combo` unless another shortcut already uses it, in which case the old binding stays.
    func record(_ combo: KeyCombo, for action: ShortcutAction) {
        if !rejectsConflict(combo, for: .action(action)) {
            store.setCombo(combo, for: action)
        }
    }

    /// Flashes the row already using `combo` and returns true; false when the combo is free.
    func rejectsConflict(_ combo: KeyCombo, for row: ShortcutRow) -> Bool {
        let conflicting: ShortcutRow?
        if row != .globalToggle, let global = globalToggleCombo(), global.matches(combo) {
            conflicting = .globalToggle
        } else {
            let excluded: ShortcutAction? = if case .action(let action) = row { action } else { nil }
            conflicting = store.conflictingAction(for: combo, excluding: excluded).map(ShortcutRow.action)
        }
        guard let conflicting else { return false }
        flash(conflicting)
        return true
    }

    private func flash(_ row: ShortcutRow) {
        flashReset?.cancel()
        flashingRow = row
        let reset = DispatchWorkItem { [weak self] in self?.flashingRow = nil }
        flashReset = reset
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: reset)
    }

    private func handleCapturedEvent(_ event: NSEvent) {
        guard let action = recordingAction else { return }

        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if event.keyCode == 53, modifiers.isEmpty {
            stopRecording()
            return
        }

        record(KeyCombo(keyCode: event.keyCode, modifierFlags: modifiers, displaySymbol: KeyCombo.symbol(for: event)), for: action)
        stopRecording()
    }
}
