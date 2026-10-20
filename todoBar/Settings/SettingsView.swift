import SwiftUI
import KeyboardShortcuts

struct SettingsView: View {
    @ObservedObject var shortcutStore: ShortcutStore
    @StateObject private var recorder: ShortcutRecorder
    @State private var launchAtLoginEnabled = LaunchAtLogin.isEnabled

    init(shortcutStore: ShortcutStore) {
        self.shortcutStore = shortcutStore
        _recorder = StateObject(wrappedValue: ShortcutRecorder(store: shortcutStore))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                groupSection(title: "General") {
                    Toggle("Launch at Login", isOn: $launchAtLoginEnabled)
                        .onChange(of: launchAtLoginEnabled) { newValue in
                            LaunchAtLogin.setEnabled(newValue)
                        }
                }

                Text("Shortcuts")
                    .font(.title2.bold())

                groupSection(title: "Global") {
                    HStack {
                        Text("Toggle Panel")
                        Spacer()
                        KeyboardShortcuts.Recorder(for: .togglePanel)
                    }
                }

                groupSection(title: "Items") {
                    ForEach(actions(in: .items), id: \.self) { action in
                        shortcutRow(action)
                    }
                }

                groupSection(title: "Tabs") {
                    ForEach(actions(in: .tabs), id: \.self) { action in
                        shortcutRow(action)
                    }
                }

                groupSection(title: "Other") {
                    ForEach(actions(in: .other), id: \.self) { action in
                        shortcutRow(action)
                    }
                }

                Button("Restore Defaults") {
                    shortcutStore.restoreDefaults()
                    recorder.clearConflict()
                }
                .padding(.top, 8)
            }
            .padding(20)
        }
        .frame(width: 440, height: 520)
    }

    private func actions(in group: ShortcutGroup) -> [ShortcutAction] {
        ShortcutAction.allCases.filter { $0.group == group }
    }

    @ViewBuilder
    private func groupSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)
            VStack(spacing: 8) {
                content()
            }
        }
    }

    @ViewBuilder
    private func shortcutRow(_ action: ShortcutAction) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(action.displayName)
                Spacer()
                ShortcutRecorderButton(action: action, store: shortcutStore, recorder: recorder)
            }
            if let conflict = recorder.conflict, conflict.involves(action) {
                Text("Also used by \(conflict.other(than: action).displayName)")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }
}
