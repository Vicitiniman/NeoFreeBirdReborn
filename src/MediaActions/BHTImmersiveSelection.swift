import Foundation

// X's transition index can be unavailable while the immersive viewer is open.
// Read the pager's live position only at the time of the hold. Do not assume
// Swift field offsets or keep references to pages as cards are recycled.
@objc(BHTImmersiveSelection)
public final class BHTImmersiveSelection: NSObject {
    private static func field(_ value: Any, _ name: String) -> Any? {
        guard let result = Mirror(reflecting: value).children.first(where: { $0.label == name })?.value else {
            return nil
        }
        let reflected = Mirror(reflecting: result)
        if reflected.displayStyle == .optional { return reflected.children.first?.value }
        return result
    }

    @objc(indexWithPager:transitionIndex:count:)
    public static func index(pager: AnyObject?, transitionIndex: Int, count: Int) -> Int {
        guard count > 0 else { return -1 }
        var index = transitionIndex
        if let pager {
            guard field(pager, "isAnimatingSnap") as? Bool != true else { return -1 }
            if let liveIndex = field(pager, "currentPageIndex") as? Int {
                index = liveIndex
            }
        }
        if index < 0 || index == NSNotFound { return count == 1 ? 0 : -1 }
        return index < count ? index : -1
    }

    @objc(standaloneItemsForCard:)
    public static func standaloneItems(for card: AnyObject) -> [Any]? {
        guard let model = field(card, "viewModel") else { return nil }
        return field(model, "mediaItems") as? [Any]
    }
}
