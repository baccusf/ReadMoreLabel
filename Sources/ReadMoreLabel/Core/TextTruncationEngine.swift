import CoreText
import Foundation
import UIKit

/// Pure TextKit 2 text measurement, truncation, and hit-testing engine shared by UIKit and SwiftUI components.
@MainActor
final class TextTruncationEngine {
    static let shared = TextTruncationEngine()

    private let cache: TruncationCache

    init(cache: TruncationCache? = nil) {
        self.cache = cache ?? .shared
    }

    // MARK: - Public Truncation API

    /// Computes truncated (or untouched) attributed text for the given request.
    func truncate(_ request: TextTruncationRequest) -> TextTruncationResult {
        guard request.originalText.length > 0 else {
            return .noTruncationNeeded(styledText: NSAttributedString())
        }

        let styledText = applyingDefaultAttributes(
            to: request.originalText,
            font: request.defaultFont,
            textColor: request.defaultTextColor,
            textAlignment: request.textAlignment,
            lineBreakMode: request.lineBreakMode
        )

        guard request.containerWidth > 0, request.numberOfLines > 0 else {
            return .noTruncationNeeded(styledText: styledText)
        }

        if let cached = cache.value(for: request) {
            return cached
        }

        let result: TextTruncationResult
        switch request.position {
        case .end:
            result = computeEndTruncation(styledText: styledText, request: request)
        case .newLine:
            result = computeNewLineTruncation(styledText: styledText, request: request)
        }

        cache.store(result, for: request)
        return result
    }

    /// Builds an expanded attributed string with an optional trailing "Read Less" suffix.
    func makeExpandedText(
        originalText: NSAttributedString,
        readLessText: NSAttributedString?,
        position: ReadMorePosition,
        spaceBetween: String = " ",
        newLineCharacter: String = "\n",
        readLessAttributeKey: NSAttributedString.Key = ReadMoreLabel.AttributeKey.isReadLess,
        readLessLinkURL: URL? = nil,
        defaultFont: UIFont,
        defaultTextColor: UIColor?,
        textAlignment: NSTextAlignment,
        lineBreakMode: NSLineBreakMode = .byWordWrapping,
        isRTL: Bool = false
    ) -> (attributedText: NSAttributedString, readLessRange: NSRange?) {
        guard originalText.length > 0 else {
            return (NSAttributedString(), nil)
        }

        let styledText = applyingDefaultAttributes(
            to: originalText,
            font: defaultFont,
            textColor: defaultTextColor,
            textAlignment: textAlignment,
            lineBreakMode: lineBreakMode
        )

        guard let readLessText, readLessText.length > 0 else {
            return (styledText, nil)
        }

        let defaultAttributes = makeDefaultAttributes(
            font: defaultFont,
            textColor: defaultTextColor,
            textAlignment: textAlignment,
            lineBreakMode: lineBreakMode
        )
        let lastAttributes = lastTextAttributes(in: styledText, fallback: defaultAttributes)
        let result = NSMutableAttributedString(attributedString: styledText)

        switch position {
        case .end:
            let separator = isRTL ? "\u{00A0}" : spaceBetween
            result.append(NSAttributedString(string: separator, attributes: lastAttributes))
        case .newLine:
            result.append(NSAttributedString(string: newLineCharacter, attributes: lastAttributes))
        }

        let readLessStart = result.length
        let styledReadLess = mergeMissingAttributes(lastAttributes, into: readLessText)
        if isRTL {
            styledReadLess.append(NSAttributedString(string: "\u{200F}", attributes: lastAttributes))
        }
        result.append(styledReadLess)

        let readLessRange = NSRange(location: readLessStart, length: styledReadLess.length)
        result.addAttribute(readLessAttributeKey, value: true, range: readLessRange)
        if let readLessLinkURL {
            result.addAttribute(.link, value: readLessLinkURL, range: readLessRange)
        }

        return (result, readLessRange)
    }

    // MARK: - Measurement & Hit Testing

    /// Measures the rendered bounding size of an attributed string constrained to `maxWidth` and optional `maximumNumberOfLines`.
    func measureSize(
        of attributedText: NSAttributedString,
        maxWidth: CGFloat,
        maximumNumberOfLines: Int = 0,
        lineFragmentPadding: CGFloat = 0,
        lineBreakMode: NSLineBreakMode = .byWordWrapping
    ) -> CGSize {
        guard attributedText.length > 0, maxWidth > 0 else {
            return .zero
        }

        let (textContentStorage, textLayoutManager, _) = createTextKit2Stack(
            for: attributedText,
            containerWidth: maxWidth,
            lineFragmentPadding: lineFragmentPadding,
            lineBreakMode: lineBreakMode,
            maximumNumberOfLines: maximumNumberOfLines
        )
        _ = textContentStorage // Keep strong reference alive during enumeration

        var maxFragmentWidth: CGFloat = 0
        var totalHeight: CGFloat = 0
        var lineCount = 0
        let documentStart = textLayoutManager.documentRange.location

        textLayoutManager.enumerateTextLayoutFragments(from: documentStart, options: []) { fragment in
            for lineFragment in fragment.textLineFragments {
                if maximumNumberOfLines > 0, lineCount >= maximumNumberOfLines {
                    return false
                }
                let lineFrame = fragment.layoutFragmentFrame
                let lineMaxY = lineFrame.origin.y + lineFragment.typographicBounds.maxY
                totalHeight = max(totalHeight, lineMaxY)
                maxFragmentWidth = max(maxFragmentWidth, lineFragment.typographicBounds.width)
                lineCount += 1
            }
            return true
        }

        return CGSize(width: ceil(min(maxFragmentWidth, maxWidth)), height: ceil(totalHeight))
    }

    /// Performs vertical-alignment-aware hit testing against interactive ReadMore / ReadLess ranges with optional hit slop.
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
        guard (readMoreRange?.length ?? 0) > 0 || (readLessRange?.length ?? 0) > 0 else {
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

        // 1. Exact character-level hit test first.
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

        // 2. Hit-slop fallback for comfortable touch targets around small interactive links.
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

    // MARK: - Default Attribute Styling (Preserving Existing Per-Range Attributes)

    /// Applies default font, text color, and paragraph alignment only where missing so existing `NSAttributedString` styling is preserved.
    func applyingDefaultAttributes(
        to attributedText: NSAttributedString,
        font: UIFont,
        textColor: UIColor?,
        textAlignment: NSTextAlignment,
        lineBreakMode: NSLineBreakMode
    ) -> NSAttributedString {
        guard attributedText.length > 0 else {
            return NSAttributedString()
        }

        let fullRange = NSRange(location: 0, length: attributedText.length)
        let mutable = NSMutableAttributedString(attributedString: attributedText)

        attributedText.enumerateAttributes(in: fullRange, options: []) { existingAttributes, range, _ in
            if existingAttributes[.font] == nil {
                mutable.addAttribute(.font, value: font, range: range)
            }
            if let textColor, existingAttributes[.foregroundColor] == nil {
                mutable.addAttribute(.foregroundColor, value: textColor, range: range)
            }
            if existingAttributes[.paragraphStyle] == nil {
                let paragraphStyle = NSMutableParagraphStyle()
                paragraphStyle.alignment = textAlignment
                paragraphStyle.lineBreakMode = lineBreakMode
                paragraphStyle.lineBreakStrategy = [.pushOut, .hangulWordPriority]
                mutable.addAttribute(.paragraphStyle, value: paragraphStyle, range: range)
            }
        }

        return mutable
    }

    // MARK: - Private Truncation Logic

    private struct LineFragmentInfo {
        let fragment: NSTextLayoutFragment
        let lineFragment: NSTextLineFragment
    }

    private struct LastLineContext {
        let lineFragment: NSTextLineFragment
        let lineLocalLocation: Int
        let lineGlobalStart: Int
        let lineGlobalRange: NSRange

        /// Computes the character index within `lastLineText` where truncation should occur.
        func truncationIndex(
            lastLineText: NSAttributedString,
            containerWidth: CGFloat,
            reservedWidth: CGFloat,
            isRTL: Bool
        ) -> Int {
            let maxAvailableWidth = max(0, containerWidth - reservedWidth)
            let truncatePoint = CGPoint(
                x: isRTL ? reservedWidth : maxAvailableWidth,
                y: lineFragment.typographicBounds.midY
            )

            let rawIndexInFragment = lineFragment.characterIndex(for: truncatePoint)
            guard rawIndexInFragment != NSNotFound else {
                return 0
            }

            // NSTextLineFragment.characterIndex(for:) returns an offset within its parent NSTextLayoutFragment.
            // Subtracting lineFragment.characterRange.location yields the exact offset within this line regardless of newlines.
            let localIndex = rawIndexInFragment - lineLocalLocation
            return TextTruncationEngine.safeCharacterBoundary(
                in: lastLineText.string as NSString,
                proposedIndex: localIndex
            )
        }
    }

    private func computeEndTruncation(
        styledText: NSAttributedString,
        request: TextTruncationRequest
    ) -> TextTruncationResult {
        let (textContentStorage, textLayoutManager, lineFragments, documentStart) = collectLineFragments(
            for: styledText,
            containerWidth: request.containerWidth,
            lineFragmentPadding: request.lineFragmentPadding,
            lineBreakMode: request.lineBreakMode
        )
        _ = textContentStorage

        guard let context = makeLastLineContext(
            numberOfLines: request.numberOfLines,
            fragments: lineFragments,
            textLayoutManager: textLayoutManager,
            documentStart: documentStart
        ) else {
            return .noTruncationNeeded(styledText: styledText)
        }

        let defaultAttributes = makeDefaultAttributes(
            font: request.defaultFont,
            textColor: request.defaultTextColor,
            textAlignment: request.textAlignment,
            lineBreakMode: request.lineBreakMode
        )

        let suffixInfo = makeReadMoreSuffix(
            for: styledText,
            ellipsisText: request.ellipsisText,
            readMoreText: request.readMoreText,
            spaceBetween: request.spaceBetween,
            attributeKey: request.readMoreAttributeKey,
            linkURL: request.readMoreLinkURL,
            defaultAttributes: defaultAttributes,
            isRTL: request.isRTL
        )

        let suffixWidth = measureSingleLineWidth(
            of: suffixInfo.attributedString,
            containerWidth: request.containerWidth,
            lineFragmentPadding: request.lineFragmentPadding,
            lineBreakMode: request.lineBreakMode
        )

        let prefixText = styledText.attributedSubstring(from: NSRange(location: 0, length: context.lineGlobalStart))
        let lastLineText = styledText.attributedSubstring(from: context.lineGlobalRange)

        var truncateIndex = context.truncationIndex(
            lastLineText: lastLineText,
            containerWidth: request.containerWidth,
            reservedWidth: suffixWidth,
            isRTL: request.isRTL
        )

        // Ensure combined text fits within `request.numberOfLines` without wrapping the suffix onto an extra line.
        let (finalText, readMoreRange) = buildFittingCandidate(
            prefixText: prefixText,
            lastLineText: lastLineText,
            initialTruncateIndex: &truncateIndex,
            maxAllowedLines: request.numberOfLines,
            containerWidth: request.containerWidth,
            lineFragmentPadding: request.lineFragmentPadding,
            lineBreakMode: request.lineBreakMode
        ) { truncatedLine in
            let combined = NSMutableAttributedString(attributedString: prefixText)
            combined.append(truncatedLine)
            let suffixStart = combined.length
            combined.append(suffixInfo.attributedString)
            let range = NSRange(
                location: suffixStart + suffixInfo.readMoreRange.location,
                length: suffixInfo.readMoreRange.length
            )
            return (combined, range)
        }

        return .truncated(
            attributedText: finalText,
            readMoreRange: readMoreRange,
            displayedLineCount: request.numberOfLines
        )
    }

    private func computeNewLineTruncation(
        styledText: NSAttributedString,
        request: TextTruncationRequest
    ) -> TextTruncationResult {
        let (textContentStorage, textLayoutManager, lineFragments, documentStart) = collectLineFragments(
            for: styledText,
            containerWidth: request.containerWidth,
            lineFragmentPadding: request.lineFragmentPadding,
            lineBreakMode: request.lineBreakMode
        )
        _ = textContentStorage

        guard let context = makeLastLineContext(
            numberOfLines: request.numberOfLines,
            fragments: lineFragments,
            textLayoutManager: textLayoutManager,
            documentStart: documentStart
        ) else {
            return .noTruncationNeeded(styledText: styledText)
        }

        let defaultAttributes = makeDefaultAttributes(
            font: request.defaultFont,
            textColor: request.defaultTextColor,
            textAlignment: request.textAlignment,
            lineBreakMode: request.lineBreakMode
        )
        let lastAttributes = lastTextAttributes(in: styledText, fallback: defaultAttributes)

        let ellipsis = mergeMissingAttributes(lastAttributes, into: request.ellipsisText)
        let ellipsisWidth: CGFloat = ellipsis.length > 0
            ? measureSingleLineWidth(
                of: ellipsis,
                containerWidth: request.containerWidth,
                lineFragmentPadding: request.lineFragmentPadding,
                lineBreakMode: request.lineBreakMode
            )
            : 0

        let lineBreak = NSAttributedString(string: request.newLineCharacter, attributes: lastAttributes)
        let readMore = mergeMissingAttributes(lastAttributes, into: request.readMoreText)
        if request.isRTL, readMore.length > 0 {
            readMore.append(NSAttributedString(string: "\u{200F}", attributes: lastAttributes))
        }

        let prefixText = styledText.attributedSubstring(from: NSRange(location: 0, length: context.lineGlobalStart))
        let lastLineText = styledText.attributedSubstring(from: context.lineGlobalRange)

        var truncateIndex = context.truncationIndex(
            lastLineText: lastLineText,
            containerWidth: request.containerWidth,
            reservedWidth: ellipsisWidth,
            isRTL: request.isRTL
        )

        // Ensure body + ellipsis fits within `request.numberOfLines`.
        let (bodyWithEllipsis, _) = buildFittingCandidate(
            prefixText: prefixText,
            lastLineText: lastLineText,
            initialTruncateIndex: &truncateIndex,
            maxAllowedLines: request.numberOfLines,
            containerWidth: request.containerWidth,
            lineFragmentPadding: request.lineFragmentPadding,
            lineBreakMode: request.lineBreakMode
        ) { truncatedLine in
            let combined = NSMutableAttributedString(attributedString: prefixText)
            combined.append(truncatedLine)
            if ellipsis.length > 0 {
                combined.append(ellipsis)
            }
            return (combined, NSRange(location: 0, length: 0))
        }

        if request.omitNewLineReadMoreInText {
            return .truncated(
                attributedText: bodyWithEllipsis,
                readMoreRange: NSRange(location: bodyWithEllipsis.length, length: 0),
                displayedLineCount: request.numberOfLines
            )
        }

        let finalText = NSMutableAttributedString(attributedString: bodyWithEllipsis)
        finalText.append(lineBreak)

        let readMoreStart = finalText.length
        finalText.append(readMore)

        let readMoreRange = NSRange(location: readMoreStart, length: readMore.length)
        if readMoreRange.length > 0 {
            finalText.addAttribute(request.readMoreAttributeKey, value: true, range: readMoreRange)
            if let linkURL = request.readMoreLinkURL {
                finalText.addAttribute(.link, value: linkURL, range: readMoreRange)
            }
        }

        return .truncated(
            attributedText: finalText,
            readMoreRange: readMoreRange,
            displayedLineCount: request.numberOfLines + 1
        )
    }

    /// Iteratively trims the last line (by composed character boundaries) if kerning/ligatures cause line overflow.
    private func buildFittingCandidate(
        prefixText: NSAttributedString,
        lastLineText: NSAttributedString,
        initialTruncateIndex: inout Int,
        maxAllowedLines: Int,
        containerWidth: CGFloat,
        lineFragmentPadding: CGFloat,
        lineBreakMode: NSLineBreakMode,
        builder: (NSAttributedString) -> (NSMutableAttributedString, NSRange)
    ) -> (NSMutableAttributedString, NSRange) {
        let lastLineNSString = lastLineText.string as NSString
        var candidateIndex = initialTruncateIndex

        // Bound iterations to the line length (capped at 128) so long Hangul/word wraps always converge.
        let maxAdjustments = min(max(32, lastLineNSString.length), 128)
        var adjustments = 0

        while true {
            let slicedLine = trimmingTrailingLineBreaks(
                lastLineText.attributedSubstring(from: NSRange(location: 0, length: candidateIndex))
            )
            let (candidateText, candidateRange) = builder(slicedLine)

            let lineCount = countLines(
                of: candidateText,
                containerWidth: containerWidth,
                lineFragmentPadding: lineFragmentPadding,
                lineBreakMode: lineBreakMode,
                stopAfterLines: maxAllowedLines
            )

            if lineCount <= maxAllowedLines || candidateIndex <= 0 || adjustments >= maxAdjustments {
                initialTruncateIndex = candidateIndex
                return (candidateText, candidateRange)
            }

            // Step back by one full composed character sequence (emoji-safe).
            let previousCharRange = lastLineNSString.rangeOfComposedCharacterSequence(at: candidateIndex - 1)
            candidateIndex = previousCharRange.location
            adjustments += 1
        }
    }

    // MARK: - TextKit 2 Helpers

    private func createTextKit2Stack(
        for attributedText: NSAttributedString,
        containerWidth: CGFloat,
        lineFragmentPadding: CGFloat = 0,
        lineBreakMode: NSLineBreakMode = .byWordWrapping,
        maximumNumberOfLines: Int = 0
    ) -> (NSTextContentStorage, NSTextLayoutManager, NSTextContainer) {
        let textContentStorage = NSTextContentStorage()
        let textLayoutManager = NSTextLayoutManager()
        let textContainer = NSTextContainer(
            size: CGSize(width: containerWidth, height: .greatestFiniteMagnitude)
        )

        textContentStorage.attributedString = NSAttributedString(attributedString: attributedText)
        textContentStorage.addTextLayoutManager(textLayoutManager)
        textLayoutManager.textContainer = textContainer

        textContainer.lineFragmentPadding = lineFragmentPadding
        textContainer.lineBreakMode = lineBreakMode
        textContainer.maximumNumberOfLines = maximumNumberOfLines
        textContainer.widthTracksTextView = false
        textContainer.heightTracksTextView = false

        textLayoutManager.ensureLayout(for: textLayoutManager.documentRange)

        return (textContentStorage, textLayoutManager, textContainer)
    }

    private func collectLineFragments(
        for attributedText: NSAttributedString,
        containerWidth: CGFloat,
        lineFragmentPadding: CGFloat,
        lineBreakMode: NSLineBreakMode
    ) -> (NSTextContentStorage, NSTextLayoutManager, [LineFragmentInfo], NSTextLocation) {
        let (textContentStorage, textLayoutManager, _) = createTextKit2Stack(
            for: attributedText,
            containerWidth: containerWidth,
            lineFragmentPadding: lineFragmentPadding,
            lineBreakMode: lineBreakMode
        )

        var collected: [LineFragmentInfo] = []
        let documentStart = textLayoutManager.documentRange.location

        textLayoutManager.enumerateTextLayoutFragments(from: documentStart, options: []) { fragment in
            for lineFragment in fragment.textLineFragments {
                collected.append(LineFragmentInfo(fragment: fragment, lineFragment: lineFragment))
            }
            return true
        }

        return (textContentStorage, textLayoutManager, collected, documentStart)
    }

    private func countLines(
        of attributedText: NSAttributedString,
        containerWidth: CGFloat,
        lineFragmentPadding: CGFloat,
        lineBreakMode: NSLineBreakMode,
        stopAfterLines: Int = 0
    ) -> Int {
        let (textContentStorage, textLayoutManager, _) = createTextKit2Stack(
            for: attributedText,
            containerWidth: containerWidth,
            lineFragmentPadding: lineFragmentPadding,
            lineBreakMode: lineBreakMode,
            maximumNumberOfLines: stopAfterLines > 0 ? stopAfterLines + 1 : 0
        )
        _ = textContentStorage

        var count = 0
        textLayoutManager.enumerateTextLayoutFragments(
            from: textLayoutManager.documentRange.location,
            options: []
        ) { fragment in
            count += fragment.textLineFragments.count
            if stopAfterLines > 0, count > stopAfterLines {
                return false
            }
            return true
        }
        return count
    }

    private func measureSingleLineWidth(
        of attributedText: NSAttributedString,
        containerWidth: CGFloat,
        lineFragmentPadding: CGFloat,
        lineBreakMode: NSLineBreakMode
    ) -> CGFloat {
        guard attributedText.length > 0 else { return 0 }
        let line = CTLineCreateWithAttributedString(attributedText)
        let width = CTLineGetTypographicBounds(line, nil, nil, nil)
        return ceil(CGFloat(width) + lineFragmentPadding * 2)
    }

    private func makeLastLineContext(
        numberOfLines: Int,
        fragments: [LineFragmentInfo],
        textLayoutManager: NSTextLayoutManager,
        documentStart: NSTextLocation
    ) -> LastLineContext? {
        guard numberOfLines > 0, numberOfLines < fragments.count else {
            return nil
        }

        let info = fragments[numberOfLines - 1]
        let fragmentStart = textLayoutManager.offset(
            from: documentStart,
            to: info.fragment.rangeInElement.location
        )
        let localLocation = info.lineFragment.characterRange.location
        let globalStart = fragmentStart + localLocation
        let globalRange = NSRange(location: globalStart, length: info.lineFragment.characterRange.length)

        return LastLineContext(
            lineFragment: info.lineFragment,
            lineLocalLocation: localLocation,
            lineGlobalStart: globalStart,
            lineGlobalRange: globalRange
        )
    }

    private func makeReadMoreSuffix(
        for baseText: NSAttributedString,
        ellipsisText: NSAttributedString,
        readMoreText: NSAttributedString,
        spaceBetween: String,
        attributeKey: NSAttributedString.Key,
        linkURL: URL?,
        defaultAttributes: [NSAttributedString.Key: Any],
        isRTL: Bool
    ) -> (attributedString: NSAttributedString, readMoreRange: NSRange) {
        let lastAttributes = lastTextAttributes(in: baseText, fallback: defaultAttributes)

        let suffix = NSMutableAttributedString()
        let styledEllipsis = mergeMissingAttributes(lastAttributes, into: ellipsisText)
        suffix.append(styledEllipsis)

        let separator = isRTL ? "\u{00A0}" : spaceBetween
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
            suffix.addAttribute(attributeKey, value: true, range: readMoreRange)
            if let linkURL {
                suffix.addAttribute(.link, value: linkURL, range: readMoreRange)
            }
        }

        return (suffix, readMoreRange)
    }

    // MARK: - Attribute & String Utilities

    private func makeDefaultAttributes(
        font: UIFont,
        textColor: UIColor?,
        textAlignment: NSTextAlignment,
        lineBreakMode: NSLineBreakMode
    ) -> [NSAttributedString.Key: Any] {
        var attributes: [NSAttributedString.Key: Any] = [.font: font]
        if let textColor {
            attributes[.foregroundColor] = textColor
        }
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineBreakMode = lineBreakMode
        paragraphStyle.lineBreakStrategy = [.pushOut, .hangulWordPriority]
        paragraphStyle.alignment = textAlignment
        paragraphStyle.usesDefaultHyphenation = false
        attributes[.paragraphStyle] = paragraphStyle
        return attributes
    }

    private func lastTextAttributes(
        in attributedText: NSAttributedString,
        fallback: [NSAttributedString.Key: Any]
    ) -> [NSAttributedString.Key: Any] {
        guard attributedText.length > 0 else { return fallback }
        return attributedText.attributes(at: attributedText.length - 1, effectiveRange: nil)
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
        ) { existingAttributes, range, _ in
            for (key, value) in baseAttributes where existingAttributes[key] == nil {
                mutable.addAttribute(key, value: value, range: range)
            }
        }
        return mutable
    }

    private func trimmingTrailingLineBreaks(_ attributedText: NSAttributedString) -> NSAttributedString {
        guard attributedText.length > 0 else { return attributedText }

        let mutable = NSMutableAttributedString(attributedString: attributedText)
        while mutable.length > 0 {
            let lastUnit = (mutable.string as NSString).character(at: mutable.length - 1)
            if lastUnit == 0x000A || lastUnit == 0x000D { // \n or \r
                mutable.deleteCharacters(in: NSRange(location: mutable.length - 1, length: 1))
            } else {
                break
            }
        }
        return mutable
    }

    nonisolated static func safeCharacterBoundary(in string: NSString, proposedIndex: Int) -> Int {
        let clamped = max(0, min(proposedIndex, string.length))
        guard clamped > 0, clamped < string.length else { return clamped }

        let composedRange = string.rangeOfComposedCharacterSequence(at: clamped)
        if composedRange.location < clamped {
            return composedRange.location
        }
        return clamped
    }

    // MARK: - Hit Testing Helpers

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
