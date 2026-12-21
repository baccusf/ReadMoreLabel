#if canImport(SwiftUI)
import SwiftUI
import UIKit

/// Verifies and refines truncated `AttributedString` output against SwiftUI's own `Text` layout engine.
///
/// Reuses a single `UIHostingController` for measurement, computes the target clamped line height once
/// per layout key, narrows binary search around TextKit 2's estimate, and caches results to keep scrolling smooth.
@MainActor
final class SwiftUITextFitter {
    static let shared = SwiftUITextFitter()

    struct FitResult {
        let needsTruncation: Bool
        let attributedText: AttributedString
    }

    private struct MeasurementView: View {
        let attributedText: AttributedString
        let lineLimit: Int?
        let alignment: TextAlignment
        let layoutDirection: LayoutDirection
        let width: CGFloat

        private var frameAlignment: Alignment {
            switch alignment {
            case .leading:
                return .leading
            case .center:
                return .center
            case .trailing:
                return .trailing
            }
        }

        var body: some View {
            Text(attributedText)
                .lineLimit(lineLimit)
                .multilineTextAlignment(alignment)
                .environment(\.layoutDirection, layoutDirection)
                .frame(width: width, alignment: frameAlignment)
        }
    }

    private struct CacheKey: Hashable {
        let sourceText: NSAttributedString
        let quantizedWidth: Int
        let lineLimit: Int
        let position: ReadMorePosition
        let ellipsisText: NSAttributedString
        let readMoreText: NSAttributedString
        let linkURL: URL?
        let font: UIFont
        let textColor: UIColor
        let alignmentRaw: Int
        let isRTL: Bool
        let omitNewLineReadMore: Bool
    }

    private final class KeyBox: NSObject {
        let key: CacheKey
        init(_ key: CacheKey) { self.key = key }
        override var hash: Int { key.hashValue }
        override func isEqual(_ object: Any?) -> Bool {
            guard let other = object as? KeyBox else { return false }
            return key == other.key
        }
    }

    private final class ValueBox: NSObject {
        let value: FitResult
        init(_ value: FitResult) { self.value = value }
    }

    private let cache: NSCache<KeyBox, ValueBox>

    /// Single reused hosting controller to avoid per-iteration UIView/ViewGraph allocations during scroll.
    private lazy var measurementHost: UIHostingController<MeasurementView> = {
        let controller = UIHostingController(
            rootView: MeasurementView(
                attributedText: AttributedString(),
                lineLimit: nil,
                alignment: .leading,
                layoutDirection: .leftToRight,
                width: 1
            )
        )
        controller.view.backgroundColor = .clear
        return controller
    }()

    init(countLimit: Int = 256) {
        let cache = NSCache<KeyBox, ValueBox>()
        cache.countLimit = countLimit
        self.cache = cache
    }

    func removeAllCachedResults() {
        cache.removeAllObjects()
    }

    func fit(
        sourceText: NSAttributedString,
        width: CGFloat,
        lineLimit: Int,
        position: ReadMorePosition,
        ellipsisText: NSAttributedString,
        readMoreText: NSAttributedString,
        linkURL: URL?,
        font: UIFont,
        textColor: UIColor,
        alignment: TextAlignment,
        nsAlignment: NSTextAlignment,
        isRTL: Bool,
        omitNewLineReadMore: Bool
    ) -> FitResult {
        guard sourceText.length > 0 else {
            return FitResult(needsTruncation: false, attributedText: AttributedString())
        }

        let engine = TextTruncationEngine.shared
        let styledFull = engine.applyingDefaultAttributes(
            to: sourceText,
            font: font,
            textColor: textColor,
            textAlignment: nsAlignment,
            lineBreakMode: .byWordWrapping
        )

        guard width > 0, lineLimit > 0 else {
            return FitResult(
                needsTruncation: false,
                attributedText: ReadMoreText.swiftUIAttributedString(from: styledFull)
            )
        }

        let cacheKey = CacheKey(
            sourceText: NSAttributedString(attributedString: sourceText),
            quantizedWidth: Int((width * 2).rounded()),
            lineLimit: lineLimit,
            position: position,
            ellipsisText: NSAttributedString(attributedString: ellipsisText),
            readMoreText: NSAttributedString(attributedString: readMoreText),
            linkURL: linkURL,
            font: font,
            textColor: textColor,
            alignmentRaw: nsAlignment.rawValue,
            isRTL: isRTL,
            omitNewLineReadMore: omitNewLineReadMore
        )

        if let cached = cache.object(forKey: KeyBox(cacheKey))?.value {
            return cached
        }

        let direction: LayoutDirection = isRTL ? .rightToLeft : .leftToRight
        let fullSwiftUIAttr = ReadMoreText.swiftUIAttributedString(from: styledFull)

        // 1. Measure target clamped height ONCE and check whether full text already fits.
        let clampedHeight = measureHeight(
            fullSwiftUIAttr,
            width: width,
            lineLimit: lineLimit,
            alignment: alignment,
            direction: direction
        )
        let fullHeight = measureHeight(
            fullSwiftUIAttr,
            width: width,
            lineLimit: nil,
            alignment: alignment,
            direction: direction
        )

        if fullHeight <= clampedHeight + 0.5 {
            let result = FitResult(needsTruncation: false, attributedText: fullSwiftUIAttr)
            cache.setObject(ValueBox(result), forKey: KeyBox(cacheKey))
            return result
        }

        // 2. Fast path: test TextTruncationEngine's baseline candidate (only 1 unlimited measurement).
        let request = TextTruncationRequest(
            originalText: sourceText,
            containerWidth: width,
            numberOfLines: lineLimit,
            position: position,
            ellipsisText: ellipsisText,
            readMoreText: readMoreText,
            readMoreAttributeKey: ReadMoreLabel.AttributeKey.isReadMore,
            readMoreLinkURL: linkURL,
            defaultFont: font,
            defaultTextColor: textColor,
            textAlignment: nsAlignment,
            isRTL: isRTL,
            omitNewLineReadMoreInText: omitNewLineReadMore
        )
        let tk2Result = engine.truncate(request)
        var initialUpperBound = styledFull.length

        if tk2Result.needsTruncation {
            let tk2SwiftUIAttr = ReadMoreText.swiftUIAttributedString(from: tk2Result.attributedText)
            let tk2Height = measureHeight(
                tk2SwiftUIAttr,
                width: width,
                lineLimit: nil,
                alignment: alignment,
                direction: direction
            )
            if tk2Height <= clampedHeight + 0.5 {
                let result = FitResult(needsTruncation: true, attributedText: tk2SwiftUIAttr)
                cache.setObject(ValueBox(result), forKey: KeyBox(cacheKey))
                return result
            }

            // Narrow upper bound to TK2's prefix length (before ellipsis/readMore) since TK2 already overflowed SwiftUI.
            if let readMoreRange = tk2Result.readMoreRange {
                initialUpperBound = min(styledFull.length, readMoreRange.location)
            }
        }

        // 3. Exact SwiftUI narrowed binary search using the already-computed `clampedHeight`.
        let suffix = buildSuffix(
            styledFull: styledFull,
            position: position,
            ellipsisText: ellipsisText,
            readMoreText: readMoreText,
            linkURL: linkURL,
            font: font,
            textColor: textColor,
            isRTL: isRTL,
            omitNewLineReadMore: omitNewLineReadMore
        )

        let exactAttr = binarySearchFittingPrefix(
            styledFull: styledFull,
            suffix: suffix,
            initialUpperBound: initialUpperBound,
            targetMaxHeight: clampedHeight + 0.5,
            width: width,
            alignment: alignment,
            direction: direction
        )

        let result = FitResult(needsTruncation: true, attributedText: exactAttr)
        cache.setObject(ValueBox(result), forKey: KeyBox(cacheKey))
        return result
    }

    // MARK: - Private Helpers

    private func measureHeight(
        _ attributedText: AttributedString,
        width: CGFloat,
        lineLimit: Int?,
        alignment: TextAlignment,
        direction: LayoutDirection
    ) -> CGFloat {
        measurementHost.rootView = MeasurementView(
            attributedText: attributedText,
            lineLimit: lineLimit,
            alignment: alignment,
            layoutDirection: direction,
            width: width
        )
        measurementHost.view.invalidateIntrinsicContentSize()
        let targetSize = CGSize(width: width, height: UIView.layoutFittingExpandedSize.height)
        return measurementHost.sizeThatFits(in: targetSize).height
    }

    private func binarySearchFittingPrefix(
        styledFull: NSAttributedString,
        suffix: NSAttributedString,
        initialUpperBound: Int,
        targetMaxHeight: CGFloat,
        width: CGFloat,
        alignment: TextAlignment,
        direction: LayoutDirection
    ) -> AttributedString {
        let nsString = styledFull.string as NSString
        var high = max(0, min(initialUpperBound, styledFull.length))
        // Probe a narrow 24-character window first (typical Hangul word-wrap delta is 4–16 chars).
        var low = max(0, high - 24)
        var bestLength = 0

        let probeLow = TextTruncationEngine.safeCharacterBoundary(in: nsString, proposedIndex: low)
        let lowCandidate = composeCandidate(styledFull: styledFull, prefixLength: probeLow, suffix: suffix)
        if measureHeight(lowCandidate, width: width, lineLimit: nil, alignment: alignment, direction: direction) <= targetMaxHeight {
            bestLength = probeLow
            low = probeLow + 1
        } else {
            high = max(0, probeLow - 1)
            low = 0
        }

        while low <= high {
            let mid = low + (high - low) / 2
            let safeMid = TextTruncationEngine.safeCharacterBoundary(in: nsString, proposedIndex: mid)
            let candidate = composeCandidate(styledFull: styledFull, prefixLength: safeMid, suffix: suffix)

            if measureHeight(candidate, width: width, lineLimit: nil, alignment: alignment, direction: direction) <= targetMaxHeight {
                bestLength = safeMid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }

        while bestLength < styledFull.length {
            let nextRange = nsString.rangeOfComposedCharacterSequence(at: bestLength)
            let nextEnd = NSMaxRange(nextRange)
            let candidate = composeCandidate(styledFull: styledFull, prefixLength: nextEnd, suffix: suffix)
            if measureHeight(candidate, width: width, lineLimit: nil, alignment: alignment, direction: direction) <= targetMaxHeight {
                bestLength = nextEnd
            } else {
                break
            }
        }

        return composeCandidate(styledFull: styledFull, prefixLength: bestLength, suffix: suffix)
    }

    private func composeCandidate(
        styledFull: NSAttributedString,
        prefixLength: Int,
        suffix: NSAttributedString
    ) -> AttributedString {
        let prefix = trimmingTrailingWhitespaceAndLineBreaks(
            styledFull.attributedSubstring(from: NSRange(location: 0, length: prefixLength))
        )
        let combined = NSMutableAttributedString(attributedString: prefix)
        combined.append(suffix)
        return ReadMoreText.swiftUIAttributedString(from: combined)
    }

    private func buildSuffix(
        styledFull: NSAttributedString,
        position: ReadMorePosition,
        ellipsisText: NSAttributedString,
        readMoreText: NSAttributedString,
        linkURL: URL?,
        font: UIFont,
        textColor: UIColor,
        isRTL: Bool,
        omitNewLineReadMore: Bool
    ) -> NSAttributedString {
        let lastAttributes: [NSAttributedString.Key: Any] = if styledFull.length > 0 {
            styledFull.attributes(at: styledFull.length - 1, effectiveRange: nil)
        } else {
            [.font: font, .foregroundColor: textColor]
        }

        let suffix = NSMutableAttributedString()
        suffix.append(mergeMissingAttributes(lastAttributes, into: ellipsisText))

        if position == .newLine, omitNewLineReadMore {
            return suffix
        }

        let separator = position == .newLine ? "\n" : (isRTL ? "\u{00A0}" : " ")
        if !separator.isEmpty {
            suffix.append(NSAttributedString(string: separator, attributes: lastAttributes))
        }

        let readMoreStart = suffix.length
        let styledReadMore = mergeMissingAttributes(lastAttributes, into: readMoreText)
        if isRTL, styledReadMore.length > 0 {
            styledReadMore.append(NSAttributedString(string: "\u{200F}", attributes: lastAttributes))
        }
        suffix.append(styledReadMore)

        let readMoreRange = NSRange(location: readMoreStart, length: styledReadMore.length)
        if readMoreRange.length > 0 {
            suffix.addAttribute(ReadMoreLabel.AttributeKey.isReadMore, value: true, range: readMoreRange)
            if let linkURL {
                suffix.addAttribute(.link, value: linkURL, range: readMoreRange)
            }
        }

        return suffix
    }

    private func mergeMissingAttributes(
        _ baseAttributes: [NSAttributedString.Key: Any],
        into attributedText: NSAttributedString
    ) -> NSMutableAttributedString {
        let mutable = NSMutableAttributedString(attributedString: attributedText)
        guard mutable.length > 0 else { return mutable }

        attributedText.enumerateAttributes(
            in: NSRange(location: 0, length: attributedText.length),
            options: []
        ) { existing, range, _ in
            for (key, value) in baseAttributes where existing[key] == nil {
                mutable.addAttribute(key, value: value, range: range)
            }
        }
        return mutable
    }

    private func trimmingTrailingWhitespaceAndLineBreaks(_ attributedText: NSAttributedString) -> NSAttributedString {
        guard attributedText.length > 0 else { return attributedText }

        let mutable = NSMutableAttributedString(attributedString: attributedText)
        let trimSet = CharacterSet.whitespacesAndNewlines
        while mutable.length > 0 {
            let lastUnit = (mutable.string as NSString).character(at: mutable.length - 1)
            if let scalar = UnicodeScalar(lastUnit), trimSet.contains(scalar) {
                mutable.deleteCharacters(in: NSRange(location: mutable.length - 1, length: 1))
            } else {
                break
            }
        }
        return mutable
    }
}
#endif
