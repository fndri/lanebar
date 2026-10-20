import SwiftUI

struct NewRowView: View {
    @ObservedObject var store: TodoStore
    let session: UUID
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField("", text: $store.newRowText)
            .textFieldStyle(.plain)
            .font(.system(size: Theme.itemFontSize))
            .focused($isFocused)
            .padding(.leading, Theme.checkboxSize + Theme.rowContentSpacing)
            .padding(.trailing, Theme.rowHorizontalPadding)
            .frame(minHeight: Theme.rowMinHeight)
            .onAppear { isFocused = true }
            .onChange(of: isFocused) { _, focused in
                if !focused {
                    store.finishNewRow(session: session, tabIndex: store.activeTabIndex)
                }
            }
    }
}
