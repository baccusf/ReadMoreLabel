import Foundation
import UIKit

/// Bounded cache for `TextTruncationEngine` layout results to avoid redundant TextKit 2 work during scrolling.
@MainActor
final class TruncationCache {
    static let shared = TruncationCache()

    private final class KeyBox: NSObject {
        let key: CacheKey

        init(_ key: CacheKey) {
            self.key = key
        }

        override var hash: Int {
            key.hashValue
        }

        override func isEqual(_ object: Any?) -> Bool {
            guard let other = object as? KeyBox else { return false }
            return key == other.key
        }
    }

    private final class ValueBox: NSObject {
        let result: TextTruncationResult

        init(_ result: TextTruncationResult) {
            self.result = result
        }
    }

    struct CacheKey: Hashable {
        let originalText: NSAttributedString
        let quantizedWidth: Int
        let numberOfLines: Int
        let position: ReadMorePosition
        let ellipsisText: NSAttributedString
        let readMoreText: NSAttributedString
        let spaceBetween: String
        let newLineCharacter: String
        let readMoreAttributeKeyRaw: String
        let readMoreLinkURL: URL?
        let defaultFont: UIFont
        let defaultTextColor: UIColor?
        let textAlignmentRaw: Int
        let lineBreakModeRaw: Int
        let quantizedPadding: Int
        let quantizedLineSpacing: Int
        let isRTL: Bool
        let omitNewLineReadMoreInText: Bool

        init(request: TextTruncationRequest) {
            originalText = NSAttributedString(attributedString: request.originalText)
            quantizedWidth = Int((request.containerWidth * 2).rounded())
            numberOfLines = request.numberOfLines
            position = request.position
            ellipsisText = NSAttributedString(attributedString: request.ellipsisText)
            readMoreText = NSAttributedString(attributedString: request.readMoreText)
            spaceBetween = request.spaceBetween
            newLineCharacter = request.newLineCharacter
            readMoreAttributeKeyRaw = request.readMoreAttributeKey.rawValue
            readMoreLinkURL = request.readMoreLinkURL
            defaultFont = request.defaultFont
            defaultTextColor = request.defaultTextColor
            textAlignmentRaw = request.textAlignment.rawValue
            lineBreakModeRaw = request.lineBreakMode.rawValue
            quantizedPadding = Int((request.lineFragmentPadding * 2).rounded())
            quantizedLineSpacing = Int((request.lineSpacing * 2).rounded())
            isRTL = request.isRTL
            omitNewLineReadMoreInText = request.omitNewLineReadMoreInText
        }
    }

    private let cache: NSCache<KeyBox, ValueBox>

    init(countLimit: Int = 128) {
        let cache = NSCache<KeyBox, ValueBox>()
        cache.countLimit = countLimit
        self.cache = cache
    }

    func value(for request: TextTruncationRequest) -> TextTruncationResult? {
        let box = KeyBox(CacheKey(request: request))
        return cache.object(forKey: box)?.result
    }

    func store(_ result: TextTruncationResult, for request: TextTruncationRequest) {
        let box = KeyBox(CacheKey(request: request))
        cache.setObject(ValueBox(result), forKey: box)
    }

    func removeAll() {
        cache.removeAllObjects()
    }
}
