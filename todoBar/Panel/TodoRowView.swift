import SwiftUI

struct TodoRowView: View {
    let item: TodoItem
    let isSelected: Bool
    let isEditing: Bool
    let onToggle: () -> Void
    let onDelete: () -> Void
    let onCommitEdit: (String) -> Void

    @State private var isHovering = false
    @State private var editingText = ""
    @FocusState private var editorFocused: Bool

    var body: some View {
        HStack(spacing: Theme.rowContentSpacing) {
            Button(action: onToggle) {
                checkbox
            }
            .buttonStyle(.plain)

            if isEditing {
                TextField("", text: $editingText)
                    .textFieldStyle(.plain)
                    .font(.system(size: Theme.itemFontSize))
                    .focused($editorFocused)
                    .onSubmit {
                        onCommitEdit(editingText)
                    }
                    .onAppear {
                        editingText = item.text
                        editorFocused = true
                    }
                    // Clicking elsewhere saves the edit; Esc / ↑↓ end editing first, so they still cancel.
                    .onChange(of: editorFocused) { _, focused in
                        if !focused && isEditing { onCommitEdit(editingText) }
                    }
            } else {
                Text(item.text)
                    .font(.system(size: Theme.itemFontSize))
                    .strikethrough(item.isDone)
                    .foregroundStyle(item.isDone ? .secondary : .primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if (isHovering || isSelected) && !isEditing {
                Button(action: onDelete) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(minHeight: Theme.rowMinHeight)
        .padding(.horizontal, Theme.rowHorizontalPadding)
        .background(isSelected ? Color.primary.opacity(Theme.selectionFillOpacity) : Color.clear)
        .background(HideListSelectionHighlight())
        .clipShape(RoundedRectangle(cornerRadius: Theme.selectionCornerRadius, style: .continuous))
        .onHover { hovering in isHovering = hovering }
    }

    @ViewBuilder
    private var checkbox: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Theme.checkboxCornerRadius, style: .continuous)
                .fill(item.isDone ? Color.gray.opacity(Theme.checkboxFillOpacity) : Color.clear)
            RoundedRectangle(cornerRadius: Theme.checkboxCornerRadius, style: .continuous)
                .strokeBorder(Color(nsColor: .tertiaryLabelColor), lineWidth: item.isDone ? 0 : Theme.checkboxStrokeWidth)
            if item.isDone {
                Image(systemName: "checkmark")
                    .font(.system(size: Theme.checkmarkFontSize, weight: .bold))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: Theme.checkboxSize, height: Theme.checkboxSize)
        // An unchecked box is a clear fill, which isn't hit-testable; without this the click falls through to the List row.
        .contentShape(Rectangle())
    }
}
