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
            accentColor: .blue,
            isRTL: false
        ),
        SampleItem(
            title: "New Line (.newLine) + Native Button (English)",
            text: "In newLine mode, ReadMoreText uses the shared TextKit 2 truncation engine for exact line breaking and ellipsis placement, while rendering a native SwiftUI Button below the text. This works seamlessly inside ScrollView and LazyVStack with Dynamic Type and VoiceOver support out of the box.",
            readMore: "Read More",
            readLess: "Show Less",
            ellipsis: "...",
            position: .newLine,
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
            accentColor: .teal,
            isRTL: true
        ),
        SampleItem(
            title: "Expand Only (No Read Less)",
            text: "When readLessText is omitted, tapping Read More expands the text permanently just like the classic ReadMoreLabel behavior. This is ideal for social feeds, product descriptions, and comment threads where users rarely collapse text after opening it.",
            readMore: "Continue reading →",
            readLess: nil,
            ellipsis: "..",
            position: .end,
            accentColor: .orange,
            isRTL: false
        ),
    ]

    @State private var isAnimationEnabled: Bool = true
    @State private var collapsedLines: Int = 3

    private var hasAnyExpanded: Bool {
        items.contains(where: \.isExpanded)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                controlsCard
                attributedStringCard

                ForEach($items) { $item in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(item.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        ReadMoreText(item.text, isExpanded: $item.isExpanded)
                            .collapsedLineLimit(collapsedLines)
                            .readMoreText(item.readMore, color: item.accentColor)
                            .readLessText(item.readLess, color: item.accentColor)
                            .ellipsisText(item.ellipsis)
                            .readMorePosition(item.position)
                            .expandAnimation(isAnimationEnabled ? .easeInOut(duration: 0.25) : nil)
                            .environment(\.layoutDirection, item.isRTL ? .rightToLeft : .leftToRight)
                    }
                    .padding(16)
                    .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 12))
                }
            }
            .padding(16)
        }
        .navigationTitle("SwiftUI Examples")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var controlsCard: some View {
        VStack(spacing: 12) {
            Toggle("Enable Animation", isOn: $isAnimationEnabled)

            Stepper("Collapsed Lines: \(collapsedLines)", value: $collapsedLines, in: 1...5)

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
    }

    private var attributedStringCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Styled AttributedString (Uncontrolled)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            ReadMoreText(makeStyledAttributedText())
                .collapsedLineLimit(collapsedLines)
                .readMoreText("더보기", color: .indigo)
                .readLessText("접기", color: .indigo)
                .expandAnimation(isAnimationEnabled ? .easeInOut(duration: 0.25) : nil)
        }
        .padding(16)
        .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 12))
    }

    private func makeStyledAttributedText() -> AttributedString {
        var prefix = AttributedString("AttributedString 강조 테스트: ")
        prefix.foregroundColor = .systemPink
        prefix.font = .boldSystemFont(ofSize: 16)

        let body = AttributedString(
            "부분적으로 적용된 볼드 폰트와 색상이 자르기 및 펼치기 이후에도 유실되지 않고 그대로 유지됩니다. 외부 @Binding 없이도 내부 @State만으로 간편하게 사용할 수 있습니다."
        )
        return prefix + body
    }
}

#Preview {
    NavigationStack {
        SwiftUIExampleView()
    }
}
