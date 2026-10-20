import SwiftUI

struct ShortcutRecorderButton: View {
    let action: ShortcutAction
    @ObservedObject var store: ShortcutStore
    @ObservedObject var recorder: ShortcutRecorder

    var body: some View {
        HStack(spacing: 4) {
            Button {
                recorder.startRecording(action)
            } label: {
                Text(label)
                    .frame(minWidth: 90)
            }
            .buttonStyle(.bordered)

            if store.combo(for: action) != nil {
                Button {
                    store.setCombo(nil, for: action)
                    recorder.clearConflict()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var label: String {
        if recorder.recordingAction == action {
            return "Press shortcut…"
        }
        if let combo = store.combo(for: action) {
            return combo.displayString
        }
        return "Unbound"
    }
}
