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
        HStack(spacing: 8) {
            Button(action: onToggle) {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(item.isDone ? .blue : .secondary)
            }
            .buttonStyle(.plain)

            if isEditing {
                TextField("", text: $editingText)
                    .textFieldStyle(.plain)
                    .focused($editorFocused)
                    .onSubmit {
                        onCommitEdit(editingText)
                    }
                    .onAppear {
                        editingText = item.text
                        editorFocused = true
                    }
            } else {
                Button(action: onSelect) {
                    HStack {
                        Text(item.text)
                            .strikethrough(item.isDone)
                            .foregroundStyle(item.isDone ? .secondary : .primary)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)
            }

            if isHovering && !isEditing {
                Button(action: onDelete) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(isSelected ? Color.accentColor.opacity(0.15) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .onHover { hovering in isHovering = hovering }
    }
}
