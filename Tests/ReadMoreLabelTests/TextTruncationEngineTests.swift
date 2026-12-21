@testable import ReadMoreLabel
import UIKit
import XCTest

@MainActor
final class TextTruncationEngineTests: XCTestCase {
    private var engine: TextTruncationEngine!
    private var cache: TruncationCache!

    override func setUp() async throws {
        try await super.setUp()
        cache = TruncationCache(countLimit: 32)
        engine = TextTruncationEngine(cache: cache)
    }

    override func tearDown() async throws {
        engine = nil
        cache = nil
        try await super.tearDown()
    }

    func testMultilineNewlineParagraphWrappingTruncatesWithinLineLimit() {
        // Paragraph 1 has a newline; paragraph 2 wraps across multiple lines.
        // Previously, `hasNewlines` skipped subtracting lineFragment.characterRange.location, causing overflow.
        let text = "Line 1\n" + String(
            repeating: "Paragraph two wraps over several lines so truncation happens on a wrapped line after a newline. ",
            count: 4
        )
        let request = makeRequest(text: text, width: 260, numberOfLines: 3, position: .end)

        let result = engine.truncate(request)
        XCTAssertTrue(result.needsTruncation)
        XCTAssertTrue(result.attributedText.string.hasSuffix(".. Read More.."))

        let size = engine.measureSize(of: result.attributedText, maxWidth: 260)
        let singleLineHeight = engine.measureSize(
            of: NSAttributedString(string: "Ag", attributes: [.font: UIFont.systemFont(ofSize: 16)]),
            maxWidth: 260
        ).height
        // Should fit within 3 lines (with small tolerance for line leading/rounding).
        XCTAssertLessThanOrEqual(size.height, singleLineHeight * 3.5)
    }

    func testComposedEmojiBoundariesAreNeverSplit() {
        let emojiRun = String(repeating: "👨‍👩‍👧‍👦🇰🇷✨", count: 40)
        let request = makeRequest(text: emojiRun, width: 220, numberOfLines: 2, position: .end)

        let result = engine.truncate(request)
        XCTAssertTrue(result.needsTruncation)

        let rendered = result.attributedText.string
        // Valid UTF-16 string without lone surrogates or replacement characters.
        XCTAssertFalse(rendered.contains("\u{FFFD}"))
        XCTAssertTrue(rendered.hasSuffix(".. Read More.."))
    }

    func testSafeCharacterBoundaryStepsBackFromMiddleOfComposedSequence() {
        let str = "A👨‍👩‍👧‍👦B" as NSString
        // Index 0 = 'A', 1..11 = family emoji (length 11 in UTF-16), 12 = 'B'
        let midEmojiIndex = 4
        let safeIndex = TextTruncationEngine.safeCharacterBoundary(in: str, proposedIndex: midEmojiIndex)
        XCTAssertEqual(safeIndex, 1)
    }

    func testRTLTruncationIncludesRLMMarker() {
        let arabic = String(
            repeating: "هذا نص طويل باللغة العربية يوضح وظائف ReadMoreLabel مع دعم كامل للاتجاه من اليمين إلى اليسار. ",
            count: 4
        )
        let request = makeRequest(
            text: arabic,
            width: 260,
            numberOfLines: 3,
            position: .end,
            readMore: "اقرأ المزيد",
            alignment: .right,
            isRTL: true
        )

        let result = engine.truncate(request)
        XCTAssertTrue(result.needsTruncation)
        XCTAssertTrue(result.attributedText.string.contains("اقرأ المزيد"))
        XCTAssertTrue(result.attributedText.string.contains("\u{200F}"))
    }

    func testOmitNewLineReadMoreInTextForSwiftUIMode() {
        let longText = String(repeating: "SwiftUI native button sits on a new line below this body text. ", count: 6)
        let request = TextTruncationRequest(
            originalText: NSAttributedString(string: longText),
            containerWidth: 260,
            numberOfLines: 3,
            position: .newLine,
            ellipsisText: NSAttributedString(string: "..."),
            readMoreText: NSAttributedString(string: "More"),
            defaultFont: UIFont.systemFont(ofSize: 16),
            defaultTextColor: .label,
            textAlignment: .left,
            omitNewLineReadMoreInText: true
        )

        let result = engine.truncate(request)
        XCTAssertTrue(result.needsTruncation)
        XCTAssertTrue(result.attributedText.string.hasSuffix("..."))
        XCTAssertFalse(result.attributedText.string.contains("More"))
    }

    func testHitTestAccountsForVerticalCentering() {
        let longText = String(repeating: "Tap testing with vertical centering inside a tall UILabel frame. ", count: 6)
        let request = makeRequest(text: longText, width: 300, numberOfLines: 3, position: .end)
        let result = engine.truncate(request)

        guard case let .truncated(attributedText, readMoreRange, _) = result else {
            return XCTFail("Expected truncated result")
        }

        let textSize = engine.measureSize(of: attributedText, maxWidth: 300)
        // Tall container (height = 300) centers text vertically around y = 150.
        let tallSize = CGSize(width: 300, height: 300)
        let verticalOffset = (tallSize.height - textSize.height) * 0.5

        // Tap near the top-right (y = 10) should miss because text is centered far lower.
        let topMiss = engine.hitTest(
            at: CGPoint(x: 260, y: 10),
            in: attributedText,
            containerSize: tallSize,
            readMoreRange: readMoreRange,
            readLessRange: nil
        )
        XCTAssertEqual(topMiss, .none)

        // Tap near the bottom-right of the vertically centered 3rd line should hit `.readMore`.
        let centeredBottomLineY = verticalOffset + textSize.height - 8
        let centeredHit = engine.hitTest(
            at: CGPoint(x: 250, y: centeredBottomLineY),
            in: attributedText,
            containerSize: tallSize,
            readMoreRange: readMoreRange,
            readLessRange: nil,
            hitSlop: 12
        )
        XCTAssertEqual(centeredHit, .readMore)
    }

    func testKoreanHangulWordWrappingFitsReadMoreWithinLineLimit() {
        let korean = "ReadMoreText는 TextKit 2 코어 엔진과 네이티브 SwiftUI 렌더링을 결합한 컴포넌트입니다. 마지막 줄 끝에서 자연스럽게 말줄임표와 더보기 링크가 이어지며, 탭하면 부드러운 애니메이션으로 펼쳐지고 다시 접을 수도 있습니다."
        let request = makeRequest(
            text: korean,
            width: 320,
            numberOfLines: 3,
            position: .end,
            readMore: "더보기.."
        )

        let result = engine.truncate(request)
        XCTAssertTrue(result.needsTruncation)
        XCTAssertTrue(result.attributedText.string.hasSuffix(".. 더보기.."))

        // Verify the resulting text also fits within 3 lines when rendered by UILabel (which uses standard Hangul word priority).
        let uiLabel = UILabel(frame: CGRect(x: 0, y: 0, width: 320, height: 500))
        uiLabel.numberOfLines = 0
        uiLabel.attributedText = result.attributedText
        let fullHeight = uiLabel.sizeThatFits(CGSize(width: 320, height: CGFloat.greatestFiniteMagnitude)).height

        uiLabel.numberOfLines = 3
        let clampedHeight = uiLabel.sizeThatFits(CGSize(width: 320, height: CGFloat.greatestFiniteMagnitude)).height

        XCTAssertEqual(fullHeight, clampedHeight, accuracy: 1.0)
    }

    func testCacheReturnsConsistentResult() {
        let longText = String(repeating: "Caching test string for repeated layout calls. ", count: 6)
        let request = makeRequest(text: longText, width: 280, numberOfLines: 2, position: .end)

        let first = engine.truncate(request)
        let second = engine.truncate(request)

        XCTAssertEqual(first.attributedText, second.attributedText)
        XCTAssertEqual(first.readMoreRange, second.readMoreRange)
    }

    // MARK: - Helpers

    private func makeRequest(
        text: String,
        width: CGFloat,
        numberOfLines: Int,
        position: ReadMorePosition,
        readMore: String = "Read More..",
        alignment: NSTextAlignment = .left,
        isRTL: Bool = false
    ) -> TextTruncationRequest {
        TextTruncationRequest(
            originalText: NSAttributedString(string: text),
            containerWidth: width,
            numberOfLines: numberOfLines,
            position: position,
            ellipsisText: NSAttributedString(string: ".."),
            readMoreText: NSAttributedString(string: readMore),
            defaultFont: UIFont.systemFont(ofSize: 16),
            defaultTextColor: .label,
            textAlignment: alignment,
            isRTL: isRTL
        )
    }
}
