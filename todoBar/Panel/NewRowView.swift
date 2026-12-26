import SwiftUI

/// Laid out exactly like an item row (line, then text), so it reads as a row being typed into.
struct NewRowView: View {
    @ObservedObject var store: TodoStore
    let session: UUID
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            ItemLineView(isLaneFocused: true, isDone: false)
            TextField("", text: $store.newRowText)
                .textFieldStyle(.plain)
                .padding(.vertical, Theme.rowVerticalPadding)
                .focusEffectDisabled()
                .font(.system(size: Theme.itemFontSize))
                .foregroundStyle(Theme.ink)
                .focused($isFocused)
                .onAppear { isFocused = true }
                .onChange(of: isFocused) { _, focused in
                    if !focused {
                        store.finishNewRow(session: session, tabIndex: store.activeTabIndex)
                    }
                }
        }
        .frame(minHeight: Theme.rowMinHeight)
        .padding(.trailing, Theme.deleteButtonWidth)
    }
}
