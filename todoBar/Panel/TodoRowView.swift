import SwiftUI

struct TodoRowView: View {
    let item: TodoItem
    let isSelected: Bool
    let isEditing: Bool
    @Binding var editingText: String
    let onToggle: () -> Void
    let onDelete: () -> Void
    let onCommitEdit: () -> Void

    @State private var isHovering = false
    @FocusState private var editorFocused: Bool

    var body: some View {
        HStack(spacing: Theme.rowContentSpacing) {
            Button(action: onToggle) {
                CheckboxView(isDone: item.isDone)
            }
            .buttonStyle(.plain)

            if isEditing {
                TextField("", text: $editingText)
                    .textFieldStyle(.plain)
                    .focusEffectDisabled()
                    .font(.system(size: Theme.itemFontSize))
                    .focused($editorFocused)
                    .onSubmit {
                        onCommitEdit()
                    }
                    .onAppear {
                        editorFocused = true
                    }
                    // Clicking elsewhere saves the edit; Esc / ↑↓ end editing first, so they still cancel.
                    .onChange(of: editorFocused) { _, focused in
                        if !focused && isEditing { onCommitEdit() }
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
}

/// A row's checkbox; also drawn (unchecked, not clickable) on the new row so it looks like a row.
struct CheckboxView: View {
    let isDone: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Theme.checkboxCornerRadius, style: .continuous)
                .fill(isDone ? Color.gray.opacity(Theme.checkboxFillOpacity(for: colorScheme)) : Color.clear)
            RoundedRectangle(cornerRadius: Theme.checkboxCornerRadius, style: .continuous)
                .strokeBorder(Color(nsColor: .tertiaryLabelColor), lineWidth: isDone ? 0 : Theme.checkboxStrokeWidth)
            if isDone {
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
