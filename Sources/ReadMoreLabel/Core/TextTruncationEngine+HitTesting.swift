import Foundation
import UIKit

extension TextTruncationEngine {
    /// Performs vertical-alignment-aware hit testing against interactive ReadMore, ReadLess, and embedded `.link` URL ranges.
    func hitTest(
        at location: CGPoint,
        in attributedText: NSAttributedString,
        containerSize: CGSize,
        readMoreRange: NSRange?,
        readLessRange: NSRange?,
        readMoreAttributeKey: NSAttributedString.Key = ReadMoreLabel.AttributeKey.isReadMore,
        readLessAttributeKey: NSAttributedString.Key = ReadMoreLabel.AttributeKey.isReadLess,
        lineFragmentPadding: CGFloat = 0,
        lineBreakMode: NSLineBreakMode = .byWordWrapping,
        hitSlop: CGFloat = 8
    ) -> ReadMoreHitTarget {
        guard attributedText.length > 0, containerSize.width > 0 else {
            return .none
        }
        let hasActionRange = (readMoreRange?.length ?? 0) > 0 || (readLessRange?.length ?? 0) > 0
        guard hasActionRange || containsLinkAttribute(in: attributedText) else {
            return .none
        }

        let (textContentStorage, textLayoutManager, _) = createTextKit2Stack(
            for: attributedText,
            containerWidth: containerSize.width,
            lineFragmentPadding: lineFragmentPadding,
            lineBreakMode: lineBreakMode
        )
        _ = textContentStorage

        let documentStart = textLayoutManager.documentRange.location
        var totalTextHeight: CGFloat = 0
        var fragments: [(fragment: NSTextLayoutFragment, lineFragment: NSTextLineFragment)] = []

        textLayoutManager.enumerateTextLayoutFragments(from: documentStart, options: []) { fragment in
            totalTextHeight = max(totalTextHeight, fragment.layoutFragmentFrame.maxY)
            for lineFragment in fragment.textLineFragments {
                fragments.append((fragment, lineFragment))
            }
            return true
        }

        // UILabel vertically centers text when bounds.height exceeds text height.
        let verticalOffset = max(0, (containerSize.height - totalTextHeight) * 0.5)
        let adjustedLocation = CGPoint(x: location.x, y: location.y - verticalOffset)

        // 1. Exact character-level hit test first (actions + embedded links).
        for (fragment, lineFragment) in fragments {
            let lineOrigin = CGPoint(
                x: fragment.layoutFragmentFrame.origin.x + lineFragment.typographicBounds.origin.x,
                y: fragment.layoutFragmentFrame.origin.y + lineFragment.typographicBounds.origin.y
            )
            let lineRect = CGRect(origin: lineOrigin, size: lineFragment.typographicBounds.size)

            guard lineRect.contains(adjustedLocation) else { continue }

            let relativePoint = CGPoint(
                x: adjustedLocation.x - lineOrigin.x,
                y: adjustedLocation.y - lineOrigin.y
            )
            let indexInFragment = lineFragment.characterIndex(for: relativePoint)
            guard indexInFragment != NSNotFound else { continue }

            let fragmentStart = textLayoutManager.offset(from: documentStart, to: fragment.rangeInElement.location)
            let globalIndex = fragmentStart + indexInFragment

            if let target = matchTarget(
                at: globalIndex,
                in: attributedText,
                readMoreRange: readMoreRange,
                readLessRange: readLessRange,
                readMoreAttributeKey: readMoreAttributeKey,
                readLessAttributeKey: readLessAttributeKey
            ) {
                return target
            }
        }

        // 2. Hit-slop fallback for comfortable touch targets around small ReadMore / ReadLess links.
        guard hitSlop > 0 else { return .none }

        if let readMoreRange, readMoreRange.length > 0,
           isPoint(adjustedLocation, nearRange: readMoreRange, in: fragments, layoutManager: textLayoutManager, documentStart: documentStart, hitSlop: hitSlop)
        {
            return .readMore
        }

        if let readLessRange, readLessRange.length > 0,
           isPoint(adjustedLocation, nearRange: readLessRange, in: fragments, layoutManager: textLayoutManager, documentStart: documentStart, hitSlop: hitSlop)
        {
            return .readLess
        }

        return .none
    }

    // MARK: - Private Hit Testing Helpers

    private func containsLinkAttribute(in attributedText: NSAttributedString) -> Bool {
        var found = false
        attributedText.enumerateAttribute(
            .link,
            in: NSRange(location: 0, length: attributedText.length),
            options: []
        ) { value, _, stop in
            if value != nil {
                found = true
                stop.pointee = true
            }
        }
        return found
    }

    private func matchTarget(
        at index: Int,
        in attributedText: NSAttributedString,
        readMoreRange: NSRange?,
        readLessRange: NSRange?,
        readMoreAttributeKey: NSAttributedString.Key,
        readLessAttributeKey: NSAttributedString.Key
    ) -> ReadMoreHitTarget? {
        guard index >= 0, index < attributedText.length else { return nil }

        let attributes = attributedText.attributes(at: index, effectiveRange: nil)
        if let readMoreRange,
           NSLocationInRange(index, readMoreRange),
           (attributes[readMoreAttributeKey] as? Bool) == true
        {
            return .readMore
        }
        if let readLessRange,
           NSLocationInRange(index, readLessRange),
           (attributes[readLessAttributeKey] as? Bool) == true
        {
            return .readLess
        }
        if let rawLink = attributes[.link] {
            if let url = rawLink as? URL {
                return .link(url)
            }
            if let urlString = rawLink as? String, let url = URL(string: urlString) {
                return .link(url)
            }
        }
        return nil
    }

    private func isPoint(
        _ point: CGPoint,
        nearRange targetRange: NSRange,
        in fragments: [(fragment: NSTextLayoutFragment, lineFragment: NSTextLineFragment)],
        layoutManager: NSTextLayoutManager,
        documentStart: NSTextLocation,
        hitSlop: CGFloat
    ) -> Bool {
        for (fragment, lineFragment) in fragments {
            let fragmentStart = layoutManager.offset(from: documentStart, to: fragment.rangeInElement.location)
            let lineRange = NSRange(
                location: fragmentStart + lineFragment.characterRange.location,
                length: lineFragment.characterRange.length
            )
            let intersection = NSIntersectionRange(lineRange, targetRange)
            guard intersection.length > 0 else { continue }

            let startInFragment = intersection.location - fragmentStart
            let endInFragment = NSMaxRange(intersection) - fragmentStart

            let startPoint = lineFragment.locationForCharacter(at: startInFragment)
            let endPoint = lineFragment.locationForCharacter(at: endInFragment)

            let minX = min(startPoint.x, endPoint.x)
            let maxX = max(startPoint.x, endPoint.x)
            let lineFrame = fragment.layoutFragmentFrame
            let glyphBounds = lineFragment.typographicBounds

            let targetRect = CGRect(
                x: lineFrame.origin.x + glyphBounds.origin.x + minX,
                y: lineFrame.origin.y + glyphBounds.origin.y,
                width: max(maxX - minX, 1),
                height: glyphBounds.height
            ).insetBy(dx: -hitSlop, dy: -hitSlop)

            if targetRect.contains(point) {
                return true
            }
        }
        return false
    }
}
