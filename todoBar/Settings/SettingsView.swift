import SwiftUI
import KeyboardShortcuts

struct GeneralSettingsView: View {
    @State private var launchAtLoginEnabled = LaunchAtLogin.isEnabled
    @AppStorage(Appearance.defaultsKey) private var appearance: Appearance = .system

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Always shows the real state: macOS can refuse the change, and it can be changed in
            // System Settings while this view stays alive (re-read when shown and when Settings is opened).
            Toggle("Launch at Login", isOn: Binding(
                get: { launchAtLoginEnabled },
                set: {
                    LaunchAtLogin.setEnabled($0)
                    launchAtLoginEnabled = LaunchAtLogin.isEnabled
                }
            ))
            .onAppear { launchAtLoginEnabled = LaunchAtLogin.isEnabled }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
                launchAtLoginEnabled = LaunchAtLogin.isEnabled
            }
            Picker("Appearance", selection: $appearance) {
                ForEach(Appearance.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .fixedSize()
            .onChange(of: appearance) { _, newValue in newValue.apply() }
        }
        .padding(20)
        .frame(width: 440, alignment: .leading)
    }
}

struct ShortcutsSettingsView: View {
    @ObservedObject var shortcutStore: ShortcutStore
    @StateObject private var recorder: ShortcutRecorder
    @State private var expandedGroups = Set(ShortcutGroup.allCases)
    /// Last accepted global toggle, put back when a conflicting one is recorded.
    @State private var globalToggle = KeyboardShortcuts.getShortcut(for: .togglePanel)

    init(shortcutStore: ShortcutStore) {
        self.shortcutStore = shortcutStore
        _recorder = StateObject(wrappedValue: ShortcutRecorder(store: shortcutStore))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(ShortcutGroup.allCases, id: \.self) { group in
                    DisclosureGroup(isExpanded: expansion(of: group)) {
                        VStack(spacing: 4) {
                            if group == .global {
                                globalToggleRow
                            }
                            ForEach(actions(in: group), id: \.self) { action in
                                shortcutRow(action)
                            }
                        }
                        .padding(.top, 6)
                    } label: {
                        Text(group.rawValue)
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                }

                Button("Restore Defaults") {
                    shortcutStore.restoreDefaults()
                }
                .padding(.top, 8)
            }
            .padding(20)
        }
        .frame(width: 440, height: 520)
        // Switching to General or closing the window mustn't leave a recording running.
        .onDisappear { recorder.stopRecording() }
        .onChange(of: recorder.flashingRow) { _, row in
            // The flash must be visible even if its row's group was collapsed.
            if let row { expandedGroups.insert(row.group) }
        }
    }

    private func actions(in group: ShortcutGroup) -> [ShortcutAction] {
        ShortcutAction.allCases.filter { $0.group == group }
    }

    private func expansion(of group: ShortcutGroup) -> Binding<Bool> {
        Binding(
            get: { expandedGroups.contains(group) },
            set: { if $0 { expandedGroups.insert(group) } else { expandedGroups.remove(group) } }
        )
    }

    private var globalToggleRow: some View {
        flashable(.globalToggle) {
            HStack {
                Text("Toggle Panel")
                Spacer()
                KeyboardShortcuts.Recorder(for: .togglePanel) { shortcut in
                    // KeyboardShortcuts saves before telling us, so a conflicting combo is undone here.
                    if let shortcut, recorder.rejectsConflict(KeyCombo(shortcut), for: .globalToggle) {
                        KeyboardShortcuts.setShortcut(globalToggle, for: .togglePanel)
                    } else {
                        globalToggle = shortcut
                    }
                }
            }
        }
    }

    private func shortcutRow(_ action: ShortcutAction) -> some View {
        flashable(.action(action)) {
            HStack {
                Text(action.displayName)
                Spacer()
                if action.isCustomizable {
                    ShortcutRecorderButton(action: action, store: shortcutStore, recorder: recorder)
                } else {
                    Text(action.defaultCombo.displayString)
                        .frame(minWidth: 90)
                }
            }
            .foregroundStyle(action.isCustomizable ? .primary : .secondary)
        }
    }

    private func flashable(_ row: ShortcutRow, @ViewBuilder content: () -> some View) -> some View {
        let isFlashing = recorder.flashingRow == row
        return content()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.red.opacity(isFlashing ? 0.25 : 0)))
            .animation(.easeInOut(duration: 0.2), value: isFlashing)
    }
}
