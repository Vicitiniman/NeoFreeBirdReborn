import Foundation

private final class Pager {
    var currentPageIndex = 0
    var isAnimatingSnap = false
}
private struct Model {
    let mediaItems: [String]
}
private final class Card {
    var viewModel: Model?
}

@main
struct ImmersiveSelectionTests {
    static func main() {
        let pager = Pager()
        func index(_ fallback: Int, _ count: Int, _ view: AnyObject? = nil) -> Int {
            BHTImmersiveSelection.index(pager: view, transitionIndex: fallback, count: count)
        }
        precondition(index(-1, 0) == -1)
        precondition(index(-1, 1) == 0)
        precondition(index(NSNotFound, 3) == -1)
        precondition(index(1, 3) == 1)
        precondition(index(3, 3) == -1)
        pager.currentPageIndex = 2
        precondition(index(0, 3, pager) == 2)
        precondition(index(0, 1, pager) == -1)
        pager.isAnimatingSnap = true
        precondition(index(0, 3, pager) == -1)
        let card = Card()
        precondition(BHTImmersiveSelection.standaloneItems(for: card) == nil)
        card.viewModel = Model(mediaItems: ["photo", "video", "gif"])
        let items = BHTImmersiveSelection.standaloneItems(for: card)
        precondition(items as? [String] == ["photo", "video", "gif"])
        print("PASS: live page, single media, ambiguous indices, transitions and standalone galleries")
    }
}
