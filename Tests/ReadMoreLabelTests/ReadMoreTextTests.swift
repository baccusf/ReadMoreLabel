@testable import ReadMoreLabel
import SwiftUI
import UIKit
import XCTest

@MainActor
final class ReadMoreTextTests: XCTestCase {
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

        let bridged = SwiftUITextFitter.swiftUIAttributedString(from: nsAttr)
        XCTAssertEqual(String(bridged.characters), "Read More..")
        let firstRun = bridged.runs.first
        XCTAssertNotNil(firstRun?.foregroundColor)
        XCTAssertNotNil(firstRun?.font)
        XCTAssertEqual(firstRun?.link, URL(string: "readmorelabel://expand"))
    }

    func testSwiftUILineSpacingAndCustomActionModifierCompileAndFit() {
        let fitter = SwiftUITextFitter(countLimit: 16)
        let bodyFont = UIFont.preferredFont(forTextStyle: .body)
        let korean = NSAttributedString(
            string: "줄 간격이 적용된 상태에서도 SwiftUI ReadMoreText는 정확히 3줄 안에 말줄임표와 더보기 링크를 깔끔하게 배치합니다. 긴 문장일수록 줄 간격이 가독성에 큰 차이를 만듭니다."
        )

        let result = fitter.fit(
            sourceText: korean,
            width: 320,
            lineLimit: 3,
            lineSpacing: 6,
            position: .end,
            ellipsisText: NSAttributedString(string: ".."),
            readMoreText: NSAttributedString(string: "더보기", attributes: [.foregroundColor: UIColor.systemBlue]),
            linkURL: URL(string: "readmorelabel://expand"),
            font: bodyFont,
            textColor: .label,
            alignment: .leading,
            nsAlignment: .left,
            isRTL: false,
            omitNewLineReadMore: false
        )

        XCTAssertTrue(result.needsTruncation)
        XCTAssertTrue(String(result.attributedText.characters).hasSuffix(".. 더보기"))

        let clamped = UIHostingController(
            rootView: Text(result.attributedText).lineLimit(3).lineSpacing(6).frame(width: 320, alignment: .leading)
        ).sizeThatFits(in: CGSize(width: 320, height: UIView.layoutFittingExpandedSize.height)).height
        let unlimited = UIHostingController(
            rootView: Text(result.attributedText).lineLimit(nil).lineSpacing(6).frame(width: 320, alignment: .leading)
        ).sizeThatFits(in: CGSize(width: 320, height: UIView.layoutFittingExpandedSize.height)).height
        XCTAssertEqual(unlimited, clamped, accuracy: 1.0)

        // Verify full fluent modifier chain with custom @ViewBuilder action compiles and sizes cleanly.
        let customActionView = ReadMoreText(korean.string)
            .collapsedLineLimit(3)
            .lineSpacing(6)
            .tapBehavior(.entireView)
            .onExpandedChange { _ in }
            .onTruncationChange { _ in }
            .readMoreAction { isExpanded in
                HStack(spacing: 4) {
                    Text(isExpanded ? "접기" : "더보기")
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                }
            }
        let host = UIHostingController(rootView: customActionView)
        let size = host.sizeThatFits(in: CGSize(width: 320, height: UIView.layoutFittingExpandedSize.height))
        XCTAssertGreaterThan(size.height, 0)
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
