import SwiftUI

struct TodoRowView: View {
    let item: TodoItem
    let isSelected: Bool
    let isEditing: Bool
    let onSelect: () -> Void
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
            } else {
                // A sibling Button, not a background/ancestor onTapGesture: on macOS a
                // Button and an ancestor onTapGesture can both fire for the same click,
                // which previously caused missed/duplicate taps. Siblings with their own
                // non-overlapping hit regions avoid that. Expanding both the label and
                // the button itself to fill the row makes the WHOLE remaining area
                // (not just the text) the hit target.
                Button(action: onSelect) {
                    HStack {
                        Text(item.text)
                            .font(.system(size: Theme.itemFontSize))
                            .strikethrough(item.isDone)
                            .foregroundStyle(item.isDone ? .secondary : .primary)
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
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
    }
}
