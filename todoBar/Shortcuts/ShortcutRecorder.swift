import AppKit
import Combine

struct ShortcutConflict: Equatable {
    let actionA: ShortcutAction
    let actionB: ShortcutAction

    func involves(_ action: ShortcutAction) -> Bool {
        actionA == action || actionB == action
    }

    func other(than action: ShortcutAction) -> ShortcutAction {
        actionA == action ? actionB : actionA
    }
}

final class ShortcutRecorder: ObservableObject {
    @Published var recordingAction: ShortcutAction?
    @Published var conflict: ShortcutConflict?

    private var monitor: Any?
    private let store: ShortcutStore

    init(store: ShortcutStore) {
        self.store = store
    }

    func startRecording(_ action: ShortcutAction) {
        stopRecording()
        conflict = nil
        recordingAction = action
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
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

    func clearConflict() {
        conflict = nil
    }

    private func handleCapturedEvent(_ event: NSEvent) {
        guard let action = recordingAction else { return }

        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if event.keyCode == 53, modifiers.isEmpty {
            stopRecording()
            return
        }

        let combo = KeyCombo(keyCode: event.keyCode, modifierFlags: modifiers, displaySymbol: KeyCombo.symbol(for: event))

        if let conflicting = store.conflictingAction(for: combo, excluding: action) {
            conflict = ShortcutConflict(actionA: action, actionB: conflicting)
            stopRecording()
            return
        }

        conflict = nil
        store.setCombo(combo, for: action)
        stopRecording()
    }
}
