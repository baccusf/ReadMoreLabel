@testable import ReadMoreLabel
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

    func testReadMoreLabelRendersVisibleTextPixelsMatchingPlainUILabel() {
        func nonWhitePixelCount(_ view: UIView) -> Int {
            let renderer = UIGraphicsImageRenderer(size: view.bounds.size)
            let image = renderer.image { ctx in
                UIColor.white.setFill()
                ctx.fill(CGRect(origin: .zero, size: view.bounds.size))
                view.layer.render(in: ctx.cgContext)
            }
            guard let cgImage = image.cgImage,
                  let data = cgImage.dataProvider?.data,
                  let ptr = CFDataGetBytePtr(data)
            else {
                return 0
            }
            let length = CFDataGetLength(data)
            var count = 0
            var index = 0
            while index + 3 < length {
                if ptr[index] < 240 || ptr[index + 1] < 240 || ptr[index + 2] < 240 {
                    count += 1
                }
                index += 4
            }
            return count
        }

        label.frame = CGRect(x: 0, y: 0, width: 350, height: 80)
        label.numberOfLines = 3
        label.textColor = .black
        label.text = longEnglishText
        label.layoutIfNeeded()

        let referenceLabel = UILabel(frame: label.frame)
        referenceLabel.numberOfLines = 3
        referenceLabel.attributedText = label.attributedText

        let readMorePixels = nonWhitePixelCount(label)
        let referencePixels = nonWhitePixelCount(referenceLabel)

        // Guard against ObjC selector collisions with UILabel internals (e.g. UILabel's private `lineSpacing`)
        // that previously caused ReadMoreLabel to draw blank on iOS 16–26.
        XCTAssertGreaterThan(readMorePixels, 5_000)
        XCTAssertEqual(Double(readMorePixels), Double(referencePixels), accuracy: Double(referencePixels) * 0.05)
    }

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

    // MARK: - Tap Behavior, Embedded Links, and Line Spacing

    func testTapBehaviorEntireViewTogglesExpansionOnBodyTap() {
        let mockDelegate = MockReadMoreLabelDelegate()
        label.delegate = mockDelegate
        label.readLessText = NSAttributedString(string: "Read Less")
        label.text = longEnglishText
        label.layoutIfNeeded()

        // Default `.actionOnly`: tapping top-left body should NOT expand.
        XCTAssertEqual(label.tapBehavior, .actionOnly)
        label.handleTap(at: CGPoint(x: 10, y: 10))
        XCTAssertFalse(label.isExpanded)

        // Switch to `.entireView`: tapping body should expand and notify delegate.
        label.tapBehavior = .entireView
        label.handleTap(at: CGPoint(x: 10, y: 10))
        XCTAssertTrue(label.isExpanded)
        XCTAssertTrue(mockDelegate.didChangeExpandedStateCalled)
        XCTAssertTrue(mockDelegate.lastExpandedState)

        // Tapping body again when `readLessText` is set should collapse.
        label.handleTap(at: CGPoint(x: 10, y: 10))
        XCTAssertFalse(label.isExpanded)
        XCTAssertFalse(mockDelegate.lastExpandedState)
    }

    func testEmbeddedURLCoexistsWithReadMoreAndTakesPriorityOverEntireViewTap() {
        let expectedURL = URL(string: "https://example.com/docs")!
        let attributed = NSMutableAttributedString(string: "Visit ExampleLink right here and continue reading. " + longEnglishText)
        let linkRange = (attributed.string as NSString).range(of: "Visit ExampleLink")
        attributed.addAttribute(.link, value: expectedURL, range: linkRange)

        let mockDelegate = MockReadMoreLabelDelegate()
        var closureTappedURL: URL?

        label.frame = CGRect(x: 0, y: 0, width: 300, height: 80)
        label.delegate = mockDelegate
        label.tapBehavior = .entireView
        label.onLinkTap = { url in
            closureTappedURL = url
        }
        label.attributedText = attributed
        label.layoutIfNeeded()

        // Compute top line vertical position accounting for UILabel vertical centering.
        let textHeight = label.sizeThatFits(CGSize(width: 300, height: CGFloat.greatestFiniteMagnitude)).height
        let topLineY = max(0, (label.bounds.height - textHeight) * 0.5) + 8

        let hitTarget = label.handleTap(at: CGPoint(x: 20, y: topLineY))
        XCTAssertEqual(hitTarget, .link(expectedURL))
        XCTAssertEqual(closureTappedURL, expectedURL)
        XCTAssertEqual(mockDelegate.lastTappedURL, expectedURL)
        // Link tap must NOT accidentally expand the label even in `.entireView` mode.
        XCTAssertFalse(label.isExpanded)
    }

    func testLineSpacingIncreasesRenderedHeight() {
        label.text = longEnglishText
        label.layoutIfNeeded()
        let defaultHeight = label.sizeThatFits(CGSize(width: 300, height: CGFloat.greatestFiniteMagnitude)).height

        label.lineSpacing = 8
        label.layoutIfNeeded()
        let spacedHeight = label.sizeThatFits(CGSize(width: 300, height: CGFloat.greatestFiniteMagnitude)).height

        XCTAssertGreaterThan(spacedHeight, defaultHeight)
    }

    func testReadMoreTextWithTextAttachmentTruncatesWithinLineLimit() {
        let action = NSMutableAttributedString(
            string: "자세히 보기 ",
            attributes: [.foregroundColor: UIColor.systemBlue, .font: UIFont.systemFont(ofSize: 15, weight: .semibold)]
        )
        let attachment = NSTextAttachment()
        attachment.bounds = CGRect(x: 0, y: 0, width: 14, height: 14)
        action.append(NSAttributedString(attachment: attachment))

        label.readMoreText = action
        label.text = "UIKit ReadMoreLabel에서도 NSTextAttachment를 활용해 SF Symbols 아이콘이 포함된 더보기 버튼을 바로 구성할 수 있으며 마지막 줄에서 자연스럽게 잘려야 합니다."
        label.layoutIfNeeded()

        XCTAssertTrue(label.isExpandable)
        XCTAssertTrue(label.attributedText?.string.contains("자세히 보기") == true)

        let fullHeight = {
            let check = UILabel(frame: CGRect(x: 0, y: 0, width: 300, height: 500))
            check.numberOfLines = 0
            check.attributedText = label.attributedText
            return check.sizeThatFits(CGSize(width: 300, height: CGFloat.greatestFiniteMagnitude)).height
        }()
        let clampedHeight = label.sizeThatFits(CGSize(width: 300, height: CGFloat.greatestFiniteMagnitude)).height
        XCTAssertEqual(fullHeight, clampedHeight, accuracy: 2.0)
    }
}

// MARK: - Mock Delegate

@MainActor
final class MockReadMoreLabelDelegate: ReadMoreLabelDelegate {
    var didChangeExpandedStateCalled = false
    var lastExpandedState = false
    var lastTappedURL: URL?

    func readMoreLabel(_ label: ReadMoreLabel, didChangeExpandedState isExpanded: Bool) {
        didChangeExpandedStateCalled = true
        lastExpandedState = isExpanded
    }

    func readMoreLabel(_ label: ReadMoreLabel, didTapLink url: URL) {
        lastTappedURL = url
    }
}
