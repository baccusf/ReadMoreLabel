import ReadMoreLabel
import SwiftUI

struct SwiftUIExampleView: View {
    private struct SampleItem: Identifiable {
        let id = UUID()
        let title: String
        let text: String
        let readMore: String
        let readLess: String?
        let ellipsis: String
        let position: ReadMorePosition
        let tapBehavior: ReadMoreTapBehavior
        let accentColor: Color
        let isRTL: Bool
        var isExpanded: Bool = false
    }

    @State private var items: [SampleItem] = [
        SampleItem(
            title: "Inline (.end) + Read Less (한국어)",
            text: "ReadMoreText는 TextKit 2 코어 엔진과 네이티브 SwiftUI 렌더링을 결합한 컴포넌트입니다. 마지막 줄 끝에서 자연스럽게 말줄임표와 더보기 링크가 이어지며, 탭하면 부드러운 애니메이션으로 펼쳐지고 다시 접을 수도 있습니다. 배경이 투명하거나 카드 스타일이어도 그라데이션 가림막 없이 깔끔하게 동작합니다.",
            readMore: "더보기..",
            readLess: "접기",
            ellipsis: "..",
            position: .end,
            tapBehavior: .actionOnly,
            accentColor: .blue,
            isRTL: false
        ),
        SampleItem(
            title: "Tap Anywhere (.entireView) + Line Spacing",
            text: "Instagram이나 YouTube 설명란처럼 '더보기' 글자뿐 아니라 본문 영역 어디를 탭해도 부드럽게 펼쳐지고 다시 접을 수 있습니다. lineSpacing을 조절하면 측정과 렌더링 양쪽에 동일하게 반영되어 어떤 줄 간격에서도 말줄임표가 깨지지 않습니다.",
            readMore: "더보기",
            readLess: "접기",
            ellipsis: "..",
            position: .end,
            tapBehavior: .entireView,
            accentColor: .indigo,
            isRTL: false
        ),
        SampleItem(
            title: "New Line (.newLine) + Native Button (English)",
            text: "In newLine mode, ReadMoreText uses the shared TextKit 2 truncation engine for exact line breaking and ellipsis placement, while rendering a native SwiftUI Button below the text. This works seamlessly with Dynamic Type and VoiceOver support out of the box.",
            readMore: "Read More",
            readLess: "Show Less",
            ellipsis: "...",
            position: .newLine,
            tapBehavior: .actionOnly,
            accentColor: .purple,
            isRTL: false
        ),
        SampleItem(
            title: "RTL Support (العربية)",
            text: "هذا مثال شامل لـ ReadMoreText في SwiftUI مع دعم كامل لاتجاه الكتابة من اليمين إلى اليسار. يتم حساب موضع الاقتطاع بدقة باستخدام TextKit 2 مع الحفاظ على ترتيب النص وعلامات الاتجاه بشكل طبيعي وسلس عند التوسيع والطي.",
            readMore: "اقرأ المزيد",
            readLess: "عرض أقل",
            ellipsis: "...",
            position: .end,
            tapBehavior: .actionOnly,
            accentColor: .teal,
            isRTL: true
        ),
    ]

    @State private var isAnimationEnabled: Bool = true
    @State private var collapsedLines: Int = 3
    @State private var lineSpacing: CGFloat = 4
    @State private var customActionTruncated: Bool = false
    @State private var lastEventLog: String = "Tap any Read More action to test callbacks"

    private var hasAnyExpanded: Bool {
        items.contains(where: \.isExpanded)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                controlsCard
                customActionBuilderCard
                attributedStringWithLinkCard

                ForEach($items) { $item in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(item.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        ReadMoreText(item.text, isExpanded: $item.isExpanded)
                            .collapsedLineLimit(collapsedLines)
                            .lineSpacing(lineSpacing)
                            .readMoreText(item.readMore, color: item.accentColor)
                            .readLessText(item.readLess, color: item.accentColor)
                            .ellipsisText(item.ellipsis)
                            .readMorePosition(item.position)
                            .tapBehavior(item.tapBehavior)
                            .expandAnimation(isAnimationEnabled ? .easeInOut(duration: 0.25) : nil)
                            .onExpandedChange { expanded in
                                lastEventLog = "\(item.title): \(expanded ? "Expanded" : "Collapsed")"
                            }
                            .environment(\.layoutDirection, item.isRTL ? .rightToLeft : .leftToRight)
                    }
                    .padding(16)
                    .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 12))
                    .clipShape(.rect(cornerRadius: 12))
                }
            }
            .padding(16)
        }
        .navigationTitle("SwiftUI Examples")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var controlsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Enable Animation", isOn: $isAnimationEnabled)

            Stepper("Collapsed Lines: \(collapsedLines)", value: $collapsedLines, in: 1...5)

            Stepper("Line Spacing: \(Int(lineSpacing))pt", value: $lineSpacing, in: 0...12, step: 2)

            Text(lastEventLog)
                .font(.caption)
                .foregroundStyle(.secondary)

            Button {
                let nextState = !hasAnyExpanded
                let update = {
                    for index in items.indices {
                        items[index].isExpanded = nextState
                    }
                }
                if isAnimationEnabled {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        update()
                    }
                } else {
                    update()
                }
            } label: {
                Text(hasAnyExpanded ? "Collapse All" : "Expand All")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(16)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 12))
        .clipShape(.rect(cornerRadius: 12))
    }

    private var customActionBuilderCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Custom @ViewBuilder Action")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(customActionTruncated ? "Truncated" : "Fits")
                    .font(.caption2.weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        (customActionTruncated ? Color.blue : Color.green).opacity(0.15),
                        in: Capsule()
                    )
                    .foregroundStyle(customActionTruncated ? .blue : .green)
            }

            ReadMoreText(
                "readMoreAction 클로저를 사용하면 원하는 SwiftUI 뷰(SF Symbols 아이콘, 캡슐 배지 등)를 커스텀 버튼으로 배치할 수 있습니다. onTruncationChange로 잘림 상태를 감지해 상단 배지처럼 외부 UI와 자연스럽게 연동할 수 있습니다."
            )
            .collapsedLineLimit(collapsedLines)
            .lineSpacing(lineSpacing)
            .ellipsisText("...")
            .expandAnimation(isAnimationEnabled ? .easeInOut(duration: 0.25) : nil)
            .onTruncationChange { truncated in
                customActionTruncated = truncated
            }
            .onExpandedChange { expanded in
                lastEventLog = "Custom Action: \(expanded ? "Expanded" : "Collapsed")"
            }
            .readMoreAction { isExpanded in
                HStack(spacing: 4) {
                    Text(isExpanded ? "접기" : "자세히 보기")
                        .font(.subheadline.weight(.semibold))
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.blue, in: Capsule())
                .padding(.top, 4)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 12))
        .clipShape(.rect(cornerRadius: 12))
    }

    private var attributedStringWithLinkCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Styled AttributedString + Embedded URL Link")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            ReadMoreText(makeStyledAttributedText())
                .collapsedLineLimit(collapsedLines)
                .lineSpacing(lineSpacing)
                .readMoreText("더보기", color: .indigo)
                .readLessText("접기", color: .indigo)
                .expandAnimation(isAnimationEnabled ? .easeInOut(duration: 0.25) : nil)
        }
        .padding(16)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 12))
        .clipShape(.rect(cornerRadius: 12))
    }

    private func makeStyledAttributedText() -> AttributedString {
        var prefix = AttributedString("AttributedString 강조 테스트: ")
        prefix.foregroundColor = .systemPink
        prefix.font = .boldSystemFont(ofSize: 16)

        var link = AttributedString("GitHub 저장소")
        link.link = URL(string: "https://github.com/baccusf/ReadMoreLabel")
        link.foregroundColor = .systemBlue
        link.underlineStyle = .single

        let body = AttributedString(
            " 링크가 본문에 포함되어 있어도 일반 URL과 더보기 링크가 충돌 없이 함께 동작합니다. 부분적으로 적용된 볼드 폰트와 색상이 자르기 및 펼치기 이후에도 그대로 유지됩니다."
        )
        return prefix + link + body
    }
}

#Preview {
    NavigationStack {
        SwiftUIExampleView()
    }
}
