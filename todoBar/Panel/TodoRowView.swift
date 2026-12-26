import SwiftUI

struct TodoRowView: View {
    let item: TodoItem
    let isLaneFocused: Bool
    let isSelected: Bool
    let isEditing: Bool
    @Binding var editingText: String
    let onToggle: () -> Void
    let onDelete: () -> Void
    let onCommitEdit: () -> Void

    @State private var isHovering = false
    @State private var isHoveringLine = false
    @FocusState private var editorFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            ItemLineView(isLaneFocused: isLaneFocused, isDone: item.isDone, isHovering: isHoveringLine)

            if isEditing {
                TextField("", text: $editingText)
                    .textFieldStyle(.plain)
                    .padding(.vertical, Theme.rowVerticalPadding)
                    .focusEffectDisabled()
                    .foregroundStyle(Theme.ink)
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
                text
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, Theme.rowVerticalPadding)
            }
        }
        .font(.system(size: Theme.itemFontSize))
        .frame(minHeight: Theme.rowMinHeight)
        .padding(.trailing, Theme.deleteButtonWidth)
        .overlay(alignment: .leading) { toggleButton }
        .overlay(alignment: .trailing) {
            if (isHovering || isSelected) && !isEditing { deleteButton }
        }
        .background(isSelected ? Theme.selection : Color.clear)
        .background(HideListSelectionHighlight())
        .clipShape(RoundedRectangle(cornerRadius: Theme.rowCornerRadius, style: .continuous))
        .onHover { hovering in isHovering = hovering }
    }

    private var text: some View {
        Text(item.text)
            .foregroundStyle(item.isDone ? Theme.muted : Theme.ink)
            .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
                GeometryReader { geometry in
                    if let text = layouts.first {
                        StrikethroughLine(text: item.text, layout: text.layout, origin: geometry[text.origin], isDone: item.isDone)
                            .animation(reduceMotion ? nil : Theme.strike.delay(item.isDone ? Theme.lineStepDelay : 0), value: item.isDone)
                    }
                }
            }
            .lineSpacing(Theme.rowLineSpacing)
            .fixedSize(horizontal: false, vertical: true)
            .multilineTextAlignment(.leading)
    }

    /// Lies over the line, which alone is too thin a target, at the full height of the row.
    private var toggleButton: some View {
        Button(action: onToggle) {
            Color.clear
                .frame(width: Theme.markWidth)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHoveringLine = $0 }
        .accessibilityLabel(item.isDone ? "Mark as not done" : "Mark as done")
    }

    private var deleteButton: some View {
        Button(action: onDelete) {
            Image(systemName: "xmark")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Theme.muted)
                .frame(width: Theme.deleteButtonWidth)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Delete")
    }
}
