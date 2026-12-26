import SwiftUI

/// Lays the tabs out side by side, equally wide unless a long name needs more: it then takes
/// the room shorter ones can spare. Only when all of them together don't fit are the longest cut.
struct TabRow: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(
            width: widths(proposal, subviews).reduce(0, +),
            height: proposal.height ?? subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths(proposal, subviews)) {
            subview.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width
        }
    }

    private func widths(_ proposal: ProposedViewSize, _ subviews: Subviews) -> [CGFloat] {
        Self.widths(needed: subviews.map { $0.sizeThatFits(.unspecified).width }, available: proposal.width ?? .infinity)
    }

    static func widths(needed: [CGFloat], available: CGFloat) -> [CGFloat] {
        let allFit = needed.reduce(0, +) <= available
        var widths = needed
        var left = available
        var count = CGFloat(needed.count)
        // The ones that can't have an equal share go first; the rest split what they leave.
        for index in needed.indices.sorted(by: { allFit ? needed[$0] > needed[$1] : needed[$0] < needed[$1] }) {
            let share = left / count
            widths[index] = allFit ? max(needed[index], min(share, Theme.tabEqualWidth)) : min(needed[index], share)
            left -= widths[index]
            count -= 1
        }
        return widths
    }
}
