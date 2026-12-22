import Foundation
import UIKit

/// Position where the "Read More" (or "Read Less") action text is placed when text is truncated.
public enum ReadMorePosition: Int, Sendable, Hashable, CaseIterable {
    /// Placed inline at the end of the last visible line (`text.. Read More..`).
    case end = 0
    /// Placed on a new line below the truncated text.
    case newLine = 1
}

/// Controls which regions of a `ReadMoreLabel` or `ReadMoreText` trigger expand/collapse on tap.
public enum ReadMoreTapBehavior: Int, Sendable, Hashable, CaseIterable {
    /// Only tapping the "Read More" or "Read Less" action toggles expansion (default).
    case actionOnly = 0
    /// Tapping anywhere on the text view toggles expansion (regular `.link` URLs still take priority).
    case entireView = 1
}

/// Interactive hit-test target resolved by `TextTruncationEngine`.
enum ReadMoreHitTarget: Equatable, Sendable {
    case none
    case readMore
    case readLess
    case link(URL)
}

/// Result produced by `TextTruncationEngine`.
enum TextTruncationResult {
    case noTruncationNeeded(styledText: NSAttributedString)
    case truncated(
        attributedText: NSAttributedString,
        readMoreRange: NSRange,
        displayedLineCount: Int
    )

    var needsTruncation: Bool {
        switch self {
        case .noTruncationNeeded:
            return false
        case .truncated:
            return true
        }
    }

    var attributedText: NSAttributedString {
        switch self {
        case let .noTruncationNeeded(styledText):
            return styledText
        case let .truncated(attributedText, _, _):
            return attributedText
        }
    }

    var readMoreRange: NSRange? {
        switch self {
        case .noTruncationNeeded:
            return nil
        case let .truncated(_, range, _):
            return range
        }
    }
}

/// Parameters defining a single text truncation layout calculation.
struct TextTruncationRequest {
    let originalText: NSAttributedString
    let containerWidth: CGFloat
    let numberOfLines: Int
    let position: ReadMorePosition
    let ellipsisText: NSAttributedString
    let readMoreText: NSAttributedString
    let spaceBetween: String
    let newLineCharacter: String
    let readMoreAttributeKey: NSAttributedString.Key
    let readMoreLinkURL: URL?
    let defaultFont: UIFont
    let defaultTextColor: UIColor?
    let textAlignment: NSTextAlignment
    let lineBreakMode: NSLineBreakMode
    let lineFragmentPadding: CGFloat
    let lineSpacing: CGFloat
    let isRTL: Bool
    /// When `true` and `position == .newLine`, the engine omits appending `\n + readMoreText`
    /// so SwiftUI can render a native `Button` on the next line while still returning the truncated body + ellipsis.
    let omitNewLineReadMoreInText: Bool

    init(
        originalText: NSAttributedString,
        containerWidth: CGFloat,
        numberOfLines: Int,
        position: ReadMorePosition,
        ellipsisText: NSAttributedString,
        readMoreText: NSAttributedString,
        spaceBetween: String = " ",
        newLineCharacter: String = "\n",
        readMoreAttributeKey: NSAttributedString.Key = ReadMoreLabel.AttributeKey.isReadMore,
        readMoreLinkURL: URL? = nil,
        defaultFont: UIFont,
        defaultTextColor: UIColor?,
        textAlignment: NSTextAlignment,
        lineBreakMode: NSLineBreakMode = .byWordWrapping,
        lineFragmentPadding: CGFloat = 0,
        lineSpacing: CGFloat = 0,
        isRTL: Bool = false,
        omitNewLineReadMoreInText: Bool = false
    ) {
        self.originalText = originalText
        self.containerWidth = containerWidth
        self.numberOfLines = numberOfLines
        self.position = position
        self.ellipsisText = ellipsisText
        self.readMoreText = readMoreText
        self.spaceBetween = spaceBetween
        self.newLineCharacter = newLineCharacter
        self.readMoreAttributeKey = readMoreAttributeKey
        self.readMoreLinkURL = readMoreLinkURL
        self.defaultFont = defaultFont
        self.defaultTextColor = defaultTextColor
        self.textAlignment = textAlignment
        self.lineBreakMode = lineBreakMode
        self.lineFragmentPadding = lineFragmentPadding
        self.lineSpacing = max(0, lineSpacing)
        self.isRTL = isRTL
        self.omitNewLineReadMoreInText = omitNewLineReadMoreInText
    }
}
