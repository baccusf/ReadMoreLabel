@testable import ReadMoreLabel
import SwiftUI
import UIKit
import XCTest

@MainActor
final class ReadMoreLabelTests: XCTestCase {
    private var label: ReadMoreLabel!
    private let longEnglishText = String(
        repeating: "This is a very long text that should definitely exceed three lines when laid out at 300pt width. ",
        count: 6
    )

    override func setUp() async throws {
        try await super.setUp()
        TruncationCache.shared.removeAll()
        label = ReadMoreLabel(frame: CGRect(x: 0, y: 0, width: 300, height: 100))
        label.font = UIFont.systemFont(ofSize: 16)
    }

    override func tearDown() async throws {
        label = nil
        try await super.tearDown()
    }

    // MARK: - Basic State Tests

    func testInitialState() {
        XCTAssertEqual(label.numberOfLines, 3)
        XCTAssertFalse(label.isExpanded)
        XCTAssertEqual(label.readMoreText.string, "Read More..")
        XCTAssertEqual(label.ellipsisText.string, "..")
        XCTAssertNil(label.readLessText)
        XCTAssertEqual(label.readMorePosition, .end)
    }

    func testEmptyAndNilTextDoesNotCrashAndClearsDisplay() {
        label.text = longEnglishText
        label.layoutIfNeeded()
        XCTAssertTrue(label.isExpandable)

        // Setting empty string must not crash and must clear rendered text.
        label.text = ""
        label.layoutIfNeeded()
        XCTAssertFalse(label.isExpandable)
        XCTAssertFalse(label.isExpanded)
        XCTAssertTrue((label.attributedText?.length ?? 0) == 0)

        // Setting nil text must not crash.
        label.text = longEnglishText
        label.layoutIfNeeded()
        label.text = nil
        label.layoutIfNeeded()
        XCTAssertFalse(label.isExpandable)
        XCTAssertTrue((label.attributedText?.length ?? 0) == 0)

        // Setting empty / nil attributedText must not crash.
        label.attributedText = NSAttributedString(string: "")
        label.layoutIfNeeded()
        XCTAssertFalse(label.isExpandable)

        label.attributedText = nil
        label.layoutIfNeeded()
        XCTAssertFalse(label.isExpandable)
    }

    func testExpandableWithShortText() {
        label.text = "Short text"
        label.layoutIfNeeded()

        XCTAssertFalse(label.isExpandable)
        label.expand()
        XCTAssertFalse(label.isExpanded)
    }

    func testExpandableWithLongText() {
        label.text = longEnglishText
        label.layoutIfNeeded()

        XCTAssertTrue(label.isExpandable)
        XCTAssertTrue(label.attributedText?.string.contains("Read More..") == true)
    }

    func testExpandAndCollapseProgrammatically() {
        label.text = longEnglishText
        label.layoutIfNeeded()

        XCTAssertFalse(label.isExpanded)

        label.setExpanded(true)
        XCTAssertTrue(label.isExpanded)
        XCTAssertEqual(label.attributedText?.string, longEnglishText)

        label.setExpanded(false)
        XCTAssertFalse(label.isExpanded)
        XCTAssertTrue(label.attributedText?.string.contains("Read More..") == true)
    }

    func testSetExpandedBeforeLayoutIsPreservedWhenLaidOut() {
        let zeroFrameLabel = ReadMoreLabel(frame: .zero)
        zeroFrameLabel.font = UIFont.systemFont(ofSize: 16)
        zeroFrameLabel.numberOfLines = 3
        zeroFrameLabel.text = longEnglishText

        // Calling setExpanded(true) while bounds.width == 0 should be remembered.
        zeroFrameLabel.setExpanded(true)
        XCTAssertTrue(zeroFrameLabel.isExpanded)

        // Once laid out at 300pt width, it should render expanded text.
        zeroFrameLabel.frame = CGRect(x: 0, y: 0, width: 300, height: 400)
        zeroFrameLabel.setNeedsLayout()
        zeroFrameLabel.layoutIfNeeded()

        XCTAssertTrue(zeroFrameLabel.isExpandable)
        XCTAssertTrue(zeroFrameLabel.isExpanded)
        XCTAssertEqual(zeroFrameLabel.attributedText?.string, longEnglishText)
    }

    func testNumberOfLinesZeroDisablesTruncation() {
        label.numberOfLines = 0
        label.text = longEnglishText
        label.layoutIfNeeded()

        XCTAssertFalse(label.isExpandable)
        XCTAssertFalse(label.isExpanded)
        XCTAssertEqual(label.attributedText?.string, longEnglishText)
    }

    // MARK: - AttributedText Preservation

    func testAttributedTextPreservesCustomPerRangeStyles() {
        let boldFont = UIFont.boldSystemFont(ofSize: 20)
        let attributed = NSMutableAttributedString(string: longEnglishText)
        let highlightRange = NSRange(location: 0, length: 4)
        attributed.addAttribute(.font, value: boldFont, range: highlightRange)
        attributed.addAttribute(.foregroundColor, value: UIColor.systemRed, range: highlightRange)

        let defaultFont = UIFont.systemFont(ofSize: 16)
        label.font = defaultFont
        label.textColor = .label
        label.attributedText = attributed
        label.layoutIfNeeded()

        guard let rendered = label.attributedText else {
            return XCTFail("Expected rendered attributedText")
        }

        let renderedFont = rendered.attribute(.font, at: 0, effectiveRange: nil) as? UIFont
        let renderedColor = rendered.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor
        XCTAssertEqual(renderedFont, boldFont)
        XCTAssertEqual(renderedColor, UIColor.systemRed)

        // Unstyled range should receive the label's configured default font, even after expand/re-layout.
        let defaultRangeFont = rendered.attribute(.font, at: 10, effectiveRange: nil) as? UIFont
        XCTAssertEqual(defaultRangeFont, defaultFont)

        label.expand()
        let expandedDefaultFont = label.attributedText?.attribute(.font, at: 10, effectiveRange: nil) as? UIFont
        XCTAssertEqual(expandedDefaultFont, defaultFont)
    }

    // MARK: - Read Less & Accessibility

    func testReadLessTextAppendedWhenExpanded() {
        label.readLessText = NSAttributedString(
            string: "Read Less",
            attributes: [.foregroundColor: UIColor.systemRed]
        )
        label.text = longEnglishText
        label.layoutIfNeeded()

        label.expand()
        XCTAssertTrue(label.isExpanded)
        XCTAssertTrue(label.attributedText?.string.hasSuffix("Read Less") == true)

        label.collapse()
        XCTAssertFalse(label.isExpanded)
        XCTAssertTrue(label.attributedText?.string.contains("Read More..") == true)
    }

    func testAccessibilityActivateTogglesExpansionAndNotifiesDelegate() {
        let mockDelegate = MockReadMoreLabelDelegate()
        label.delegate = mockDelegate
        label.readLessText = NSAttributedString(string: "Collapse")
        label.text = longEnglishText
        label.layoutIfNeeded()

        XCTAssertTrue(label.accessibilityTraits.contains(.button))
        XCTAssertEqual(label.accessibilityCustomActions?.first?.name, "Read More..")

        // Expand via VoiceOver activate
        XCTAssertTrue(label.accessibilityActivate())
        XCTAssertTrue(label.isExpanded)
        XCTAssertTrue(mockDelegate.didChangeExpandedStateCalled)
        XCTAssertTrue(mockDelegate.lastExpandedState)

        // Collapse via VoiceOver activate when readLessText is configured
        mockDelegate.didChangeExpandedStateCalled = false
        XCTAssertEqual(label.accessibilityCustomActions?.first?.name, "Collapse")
        XCTAssertTrue(label.accessibilityActivate())
        XCTAssertFalse(label.isExpanded)
        XCTAssertTrue(mockDelegate.didChangeExpandedStateCalled)
        XCTAssertFalse(mockDelegate.lastExpandedState)
    }

    func testProgrammaticSetExpandedDoesNotNotifyDelegate() {
        let mockDelegate = MockReadMoreLabelDelegate()
        label.delegate = mockDelegate
        label.text = longEnglishText
        label.layoutIfNeeded()

        label.setExpanded(true)
        XCTAssertTrue(label.isExpanded)
        XCTAssertFalse(mockDelegate.didChangeExpandedStateCalled)
    }

    // MARK: - Positions & Reuse

    func testNewLinePositionIncludesEllipsisAndReadMoreOnSeparateLine() {
        label.readMorePosition = .newLine
        label.ellipsisText = NSAttributedString(string: "...")
        label.readMoreText = NSAttributedString(string: "See More")
        label.text = longEnglishText
        label.layoutIfNeeded()

        XCTAssertTrue(label.isExpandable)
        let rendered = label.attributedText?.string ?? ""
        XCTAssertTrue(rendered.contains("...\nSee More"))
    }

    func testPrepareForReuseResetsExpandedState() {
        label.text = longEnglishText
        label.layoutIfNeeded()
        label.expand()
        XCTAssertTrue(label.isExpanded)

        label.prepareForReuse()
        XCTAssertFalse(label.isExpanded)
    }

    func testSizeThatFitsReflectsExpandedVsCollapsedHeight() {
        label.text = longEnglishText
        label.layoutIfNeeded()

        let collapsedSize = label.sizeThatFits(CGSize(width: 300, height: CGFloat.greatestFiniteMagnitude))
        label.expand()
        let expandedSize = label.sizeThatFits(CGSize(width: 300, height: CGFloat.greatestFiniteMagnitude))

        XCTAssertGreaterThan(expandedSize.height, collapsedSize.height)
    }

    // MARK: - SwiftUI ReadMoreText Bridging

    func testSwiftUIAttributedStringBridgingPreservesForegroundColorAndFont() {
        let font = UIFont.boldSystemFont(ofSize: 17)
        let nsAttr = NSAttributedString(
            string: "Read More..",
            attributes: [
                .foregroundColor: UIColor.systemBlue,
                .font: font,
                .link: URL(string: "readmorelabel://expand")!,
            ]
        )

        let bridged = ReadMoreText.swiftUIAttributedString(from: nsAttr)
        XCTAssertEqual(String(bridged.characters), "Read More..")
        let firstRun = bridged.runs.first
        XCTAssertNotNil(firstRun?.foregroundColor)
        XCTAssertNotNil(firstRun?.font)
        XCTAssertEqual(firstRun?.link, URL(string: "readmorelabel://expand"))
    }

    func testSwiftUIRenderingKoreanEndPositionDoesNotClipReadMore() {
        let fitter = SwiftUITextFitter(countLimit: 32)
        let bodyFont = UIFont.preferredFont(forTextStyle: .body)

        // Card 1: Styled AttributedString (mixed 16pt bold prefix + body text)
        let styledCard = NSMutableAttributedString(
            string: "AttributedString 강조 테스트: ",
            attributes: [
                .foregroundColor: UIColor.systemPink,
                .font: UIFont.boldSystemFont(ofSize: 16),
            ]
        )
        styledCard.append(NSAttributedString(
            string: "부분적으로 적용된 볼드 폰트와 색상이 자르기 및 펼치기 이후에도 유실되지 않고 그대로 유지됩니다. 외부 @Binding 없이도 내부 @State만으로 간편하게 사용할 수 있습니다."
        ))

        // Card 2: Plain Korean text (strict Hangul word wrapping in SwiftUI)
        let plainCard = NSAttributedString(
            string: "ReadMoreText는 TextKit 2 코어 엔진과 네이티브 SwiftUI 렌더링을 결합한 컴포넌트입니다. 마지막 줄 끝에서 자연스럽게 말줄임표와 더보기 링크가 이어지며, 탭하면 부드러운 애니메이션으로 펼쳐지고 다시 접을 수도 있습니다."
        )

        let testCases: [(name: String, source: NSAttributedString, readMore: String)] = [
            ("StyledCard", styledCard, "더보기"),
            ("PlainKoreanCard", plainCard, "더보기.."),
        ]

        for width in [CGFloat(260), CGFloat(296), CGFloat(320), CGFloat(338), CGFloat(360)] {
            for testCase in testCases {
                let result = fitter.fit(
                    sourceText: testCase.source,
                    width: width,
                    lineLimit: 3,
                    position: .end,
                    ellipsisText: NSAttributedString(string: ".."),
                    readMoreText: NSAttributedString(
                        string: testCase.readMore,
                        attributes: [.foregroundColor: UIColor.systemBlue]
                    ),
                    linkURL: URL(string: "readmorelabel://expand"),
                    font: bodyFont,
                    textColor: .label,
                    alignment: .leading,
                    nsAlignment: .left,
                    isRTL: false,
                    omitNewLineReadMore: false
                )

                XCTAssertTrue(result.needsTruncation, "\(testCase.name) at width \(width) should truncate")
                XCTAssertTrue(
                    String(result.attributedText.characters).hasSuffix(".. \(testCase.readMore)"),
                    "\(testCase.name) at width \(width) should end with read more suffix"
                )

                let clampedHost = UIHostingController(
                    rootView: Text(result.attributedText)
                        .lineLimit(3)
                        .frame(width: width, alignment: .leading)
                )
                let unlimitedHost = UIHostingController(
                    rootView: Text(result.attributedText)
                        .lineLimit(nil)
                        .frame(width: width, alignment: .leading)
                )

                let targetSize = CGSize(width: width, height: UIView.layoutFittingExpandedSize.height)
                let clampedHeight = clampedHost.sizeThatFits(in: targetSize).height
                let unlimitedHeight = unlimitedHost.sizeThatFits(in: targetSize).height

                XCTAssertEqual(
                    unlimitedHeight,
                    clampedHeight,
                    accuracy: 1.0,
                    "\(testCase.name) at width \(width) overflowed 3 lines in SwiftUI Text (unlimited=\(unlimitedHeight), clamped=\(clampedHeight), text=\(String(result.attributedText.characters)))"
                )
            }
        }
    }
}

// MARK: - Mock Delegate

@MainActor
final class MockReadMoreLabelDelegate: ReadMoreLabelDelegate {
    var didChangeExpandedStateCalled = false
    var lastExpandedState = false

    func readMoreLabel(_ label: ReadMoreLabel, didChangeExpandedState isExpanded: Bool) {
        didChangeExpandedStateCalled = true
        lastExpandedState = isExpanded
    }
}
