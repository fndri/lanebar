import SwiftUI

/// Laid out exactly like an item row (checkbox, then text), so it reads as a row being typed into.
struct NewRowView: View {
    @ObservedObject var store: TodoStore
    let session: UUID
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: Theme.rowContentSpacing) {
            CheckboxView(isDone: false)
                .allowsHitTesting(false)
            TextField("", text: $store.newRowText)
                .textFieldStyle(.plain)
                .focusEffectDisabled()
                .font(.system(size: Theme.itemFontSize))
                .focused($isFocused)
                .onAppear { isFocused = true }
                .onChange(of: isFocused) { _, focused in
                    if !focused {
                        store.finishNewRow(session: session, tabIndex: store.activeTabIndex)
                    }
                }
        }
        .frame(minHeight: Theme.rowMinHeight)
        .padding(.horizontal, Theme.rowHorizontalPadding)
    }
}
