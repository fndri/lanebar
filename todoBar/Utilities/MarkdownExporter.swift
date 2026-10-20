import Foundation

enum MarkdownExporter {
    static func markdown(for tab: TodoTab) -> String {
        var lines: [String] = ["## Now"]
        lines.append(contentsOf: tab.nowItems.map { checklistLine(for: $0) })
        lines.append("")
        lines.append("## Next")
        lines.append(contentsOf: tab.nextItems.map { checklistLine(for: $0) })
        return lines.joined(separator: "\n")
    }

    private static func checklistLine(for item: TodoItem) -> String {
        "- [\(item.isDone ? "x" : " ")] \(item.text)"
    }
}
