#if canImport(SwiftUI)
import SwiftUI
import UIKit

/// A native SwiftUI text view that truncates overflowing content with an inline or new-line
/// "Read More" (and optional "Read Less") action powered by `TextTruncationEngine`.
public struct ReadMoreText: View {
    // MARK: - Constants

    private static let expandURL = URL(string: "readmorelabel://expand")!
    private static let collapseURL = URL(string: "readmorelabel://collapse")!
    private static let widthThreshold: CGFloat = 0.5

    // MARK: - Environment

    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.multilineTextAlignment) private var multilineTextAlignment
    @Environment(\.lineLimit) private var environmentLineLimit

    // MARK: - State

    @State private var internalIsExpanded: Bool = false
    @State private var measuredWidth: CGFloat = 0

    // MARK: - Configuration Properties

    private let sourceAttributedText: NSAttributedString
    private let externalIsExpanded: Binding<Bool>?

    private var explicitLineLimit: Int?
    private var readMoreAttributedText: NSAttributedString = .init(
        string: "Read More..",
        attributes: [.foregroundColor: UIColor.systemBlue]
    )
    private var readLessAttributedText: NSAttributedString?
    private var ellipsisAttributedText: NSAttributedString = .init(string: "..")
    private var position: ReadMorePosition = .end
    private var fontSpec: FontSpec = .textStyle(.body, weight: .regular)
    private var defaultTextColor: UIColor = .label
    private var expandAnimation: Animation? = .easeInOut(duration: 0.25)

    private enum FontSpec: Equatable {
        case fixed(UIFont)
        case textStyle(UIFont.TextStyle, weight: UIFont.Weight)

        func resolvedFont(for contentSizeCategory: UIContentSizeCategory) -> UIFont {
            let traitCollection = UITraitCollection(preferredContentSizeCategory: contentSizeCategory)
            switch self {
            case let .fixed(font):
                return font
            case let .textStyle(style, weight):
                if weight == .regular {
                    return UIFont.preferredFont(forTextStyle: style, compatibleWith: traitCollection)
                }
                let descriptor = UIFontDescriptor.preferredFontDescriptor(
                    withTextStyle: style,
                    compatibleWith: traitCollection
                )
                return UIFont.systemFont(ofSize: descriptor.pointSize, weight: weight)
            }
        }
    }

    // MARK: - Initialization

    /// Creates a `ReadMoreText` view with internal expansion state.
    public init(_ text: String) {
        sourceAttributedText = NSAttributedString(string: text)
        externalIsExpanded = nil
    }

    /// Creates a `ReadMoreText` view with internal expansion state from an `AttributedString`.
    public init(_ attributedText: AttributedString) {
        sourceAttributedText = NSAttributedString(attributedText)
        externalIsExpanded = nil
    }

    /// Creates a `ReadMoreText` view whose expansion state is bound to external state.
    public init(_ text: String, isExpanded: Binding<Bool>) {
        sourceAttributedText = NSAttributedString(string: text)
        externalIsExpanded = isExpanded
    }

    /// Creates a `ReadMoreText` view from an `AttributedString` whose expansion state is bound to external state.
    public init(_ attributedText: AttributedString, isExpanded: Binding<Bool>) {
        sourceAttributedText = NSAttributedString(attributedText)
        externalIsExpanded = isExpanded
    }

    // MARK: - Computed Helpers

    private var isExpanded: Bool {
        externalIsExpanded?.wrappedValue ?? internalIsExpanded
    }

    private var effectiveLineLimit: Int {
        if let explicitLineLimit {
            return max(0, explicitLineLimit)
        }
        if let environmentLineLimit {
            return max(0, environmentLineLimit)
        }
        return 3
    }

    private var isRTL: Bool {
        layoutDirection == .rightToLeft
    }

    private var resolvedFont: UIFont {
        fontSpec.resolvedFont(for: dynamicTypeSize.uiContentSizeCategory)
    }

    private var nsTextAlignment: NSTextAlignment {
        switch multilineTextAlignment {
        case .leading:
            return isRTL ? .right : .left
        case .center:
            return .center
        case .trailing:
            return isRTL ? .left : .right
        }
    }

    private var horizontalAlignment: HorizontalAlignment {
        switch multilineTextAlignment {
        case .leading:
            return .leading
        case .center:
            return .center
        case .trailing:
            return .trailing
        }
    }

    private var frameAlignment: Alignment {
        switch multilineTextAlignment {
        case .leading:
            return .leading
        case .center:
            return .center
        case .trailing:
            return .trailing
        }
    }

    private var hasReadLess: Bool {
        guard let readLessAttributedText else { return false }
        return readLessAttributedText.length > 0
    }

    // MARK: - Body

    public var body: some View {
        contentView
            .frame(maxWidth: .infinity, alignment: frameAlignment)
            .background {
                Color.clear
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.width
                    } action: { newWidth in
                        guard newWidth > 0, abs(newWidth - measuredWidth) > Self.widthThreshold else {
                            return
                        }
                        measuredWidth = newWidth
                    }
            }
            .environment(\.openURL, OpenURLAction { url in
                handleActionURL(url)
            })
    }

    @ViewBuilder
    private var contentView: some View {
        if sourceAttributedText.length == 0 {
            EmptyView()
        } else if measuredWidth <= 0 || effectiveLineLimit == 0 {
            let styled = TextTruncationEngine.shared.applyingDefaultAttributes(
                to: sourceAttributedText,
                font: resolvedFont,
                textColor: defaultTextColor,
                textAlignment: nsTextAlignment,
                lineBreakMode: .byWordWrapping
            )
            Text(Self.swiftUIAttributedString(from: styled))
                .lineLimit(effectiveLineLimit == 0 || isExpanded ? nil : effectiveLineLimit)
                .multilineTextAlignment(multilineTextAlignment)
        } else {
            let fitResult = computeFitResult(width: measuredWidth)
            switch position {
            case .end:
                endPositionView(result: fitResult)
            case .newLine:
                newLinePositionView(result: fitResult)
            }
        }
    }

    @ViewBuilder
    private func endPositionView(result: SwiftUITextFitter.FitResult) -> some View {
        if isExpanded, result.needsTruncation {
            let expanded = TextTruncationEngine.shared.makeExpandedText(
                originalText: sourceAttributedText,
                readLessText: readLessAttributedText,
                position: .end,
                readLessAttributeKey: ReadMoreLabel.AttributeKey.isReadLess,
                readLessLinkURL: hasReadLess ? Self.collapseURL : nil,
                defaultFont: resolvedFont,
                defaultTextColor: defaultTextColor,
                textAlignment: nsTextAlignment,
                isRTL: isRTL
            )
            Text(Self.swiftUIAttributedString(from: expanded.attributedText))
                .lineLimit(nil)
                .multilineTextAlignment(multilineTextAlignment)
                .accessibilityAction(named: readLessAttributedText?.string ?? "Read Less") {
                    if hasReadLess {
                        setExpanded(false)
                    }
                }
        } else {
            Text(result.attributedText)
                .lineLimit(result.needsTruncation ? effectiveLineLimit : nil)
                .multilineTextAlignment(multilineTextAlignment)
                .accessibilityAction(named: readMoreAttributedText.string) {
                    if result.needsTruncation {
                        setExpanded(true)
                    }
                }
        }
    }

    @ViewBuilder
    private func newLinePositionView(result: SwiftUITextFitter.FitResult) -> some View {
        VStack(alignment: horizontalAlignment, spacing: 4) {
            if isExpanded, result.needsTruncation {
                let fullStyled = TextTruncationEngine.shared.applyingDefaultAttributes(
                    to: sourceAttributedText,
                    font: resolvedFont,
                    textColor: defaultTextColor,
                    textAlignment: nsTextAlignment,
                    lineBreakMode: .byWordWrapping
                )
                Text(Self.swiftUIAttributedString(from: fullStyled))
                    .lineLimit(nil)
                    .multilineTextAlignment(multilineTextAlignment)

                if let readLessAttributedText, readLessAttributedText.length > 0 {
                    Button {
                        setExpanded(false)
                    } label: {
                        Text(Self.swiftUIAttributedString(from: styledActionText(readLessAttributedText)))
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Text(result.attributedText)
                    .lineLimit(result.needsTruncation ? effectiveLineLimit : nil)
                    .multilineTextAlignment(multilineTextAlignment)

                if result.needsTruncation, readMoreAttributedText.length > 0 {
                    Button {
                        setExpanded(true)
                    } label: {
                        Text(Self.swiftUIAttributedString(from: styledActionText(readMoreAttributedText)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Private Helpers

    private func computeFitResult(width: CGFloat) -> SwiftUITextFitter.FitResult {
        SwiftUITextFitter.shared.fit(
            sourceText: sourceAttributedText,
            width: width,
            lineLimit: effectiveLineLimit,
            position: position,
            ellipsisText: ellipsisAttributedText,
            readMoreText: readMoreAttributedText,
            linkURL: position == .end ? Self.expandURL : nil,
            font: resolvedFont,
            textColor: defaultTextColor,
            alignment: multilineTextAlignment,
            nsAlignment: nsTextAlignment,
            isRTL: isRTL,
            omitNewLineReadMore: position == .newLine
        )
    }

    private func styledActionText(_ actionText: NSAttributedString) -> NSAttributedString {
        TextTruncationEngine.shared.applyingDefaultAttributes(
            to: actionText,
            font: resolvedFont,
            textColor: .systemBlue,
            textAlignment: nsTextAlignment,
            lineBreakMode: .byWordWrapping
        )
    }

    private func setExpanded(_ expanded: Bool) {
        let update = {
            if let externalIsExpanded {
                externalIsExpanded.wrappedValue = expanded
            } else {
                internalIsExpanded = expanded
            }
        }

        if let expandAnimation {
            withAnimation(expandAnimation) {
                update()
            }
        } else {
            update()
        }
    }

    private func handleActionURL(_ url: URL) -> OpenURLAction.Result {
        if url == Self.expandURL {
            setExpanded(true)
            return .handled
        }
        if url == Self.collapseURL {
            setExpanded(false)
            return .handled
        }
        return .systemAction
    }

    /// Converts an `NSAttributedString` into a SwiftUI `AttributedString` while bridging UIKit visual
    /// attributes into SwiftUI's attribute scope so link spans retain explicit colors and fonts.
    static func swiftUIAttributedString(from nsAttributedString: NSAttributedString) -> AttributedString {
        guard nsAttributedString.length > 0 else {
            return AttributedString()
        }

        var attributed = (try? AttributedString(nsAttributedString, including: \.uiKit))
            ?? AttributedString(nsAttributedString.string)

        for run in attributed.runs {
            let range = run.range
            if let uiColor = run.uiKit.foregroundColor {
                attributed[range].foregroundColor = Color(uiColor: uiColor)
            }
            if let uiFont = run.uiKit.font {
                attributed[range].font = Font(uiFont)
            }
            if let bgColor = run.uiKit.backgroundColor {
                attributed[range].backgroundColor = Color(uiColor: bgColor)
            }
            if let underline = run.uiKit.underlineStyle {
                attributed[range].underlineStyle = Text.LineStyle(nsUnderlineStyle: underline)
            }
        }

        return attributed
    }
}

// MARK: - Fluent Configuration Modifiers

public extension ReadMoreText {
    /// Sets the maximum number of lines shown while collapsed (`0` disables truncation).
    func collapsedLineLimit(_ lines: Int) -> ReadMoreText {
        var copy = self
        copy.explicitLineLimit = max(0, lines)
        return copy
    }

    /// Customizes the "Read More" text, with optional color and `UIFont`.
    func readMoreText(
        _ text: String,
        color: Color? = .accentColor,
        font: UIFont? = nil
    ) -> ReadMoreText {
        var copy = self
        var attributes: [NSAttributedString.Key: Any] = [:]
        if let color {
            attributes[.foregroundColor] = UIColor(color)
        }
        if let font {
            attributes[.font] = font
        }
        copy.readMoreAttributedText = NSAttributedString(string: text, attributes: attributes)
        return copy
    }

    /// Customizes the "Read More" text using an `AttributedString`.
    func readMoreText(_ attributedText: AttributedString) -> ReadMoreText {
        var copy = self
        copy.readMoreAttributedText = NSAttributedString(attributedText)
        return copy
    }

    /// Customizes the optional "Read Less" text shown when expanded. Pass `nil` to disable collapsing.
    func readLessText(
        _ text: String?,
        color: Color? = .accentColor,
        font: UIFont? = nil
    ) -> ReadMoreText {
        var copy = self
        guard let text, !text.isEmpty else {
            copy.readLessAttributedText = nil
            return copy
        }
        var attributes: [NSAttributedString.Key: Any] = [:]
        if let color {
            attributes[.foregroundColor] = UIColor(color)
        }
        if let font {
            attributes[.font] = font
        }
        copy.readLessAttributedText = NSAttributedString(string: text, attributes: attributes)
        return copy
    }

    /// Customizes the optional "Read Less" text using an `AttributedString`.
    func readLessText(_ attributedText: AttributedString?) -> ReadMoreText {
        var copy = self
        if let attributedText {
            copy.readLessAttributedText = NSAttributedString(attributedText)
        } else {
            copy.readLessAttributedText = nil
        }
        return copy
    }

    /// Customizes the ellipsis string placed before the "Read More" text.
    func ellipsisText(_ text: String) -> ReadMoreText {
        var copy = self
        copy.ellipsisAttributedText = NSAttributedString(string: text)
        return copy
    }

    /// Customizes the ellipsis using an `AttributedString`.
    func ellipsisText(_ attributedText: AttributedString) -> ReadMoreText {
        var copy = self
        copy.ellipsisAttributedText = NSAttributedString(attributedText)
        return copy
    }

    /// Sets where the "Read More" (and optional "Read Less") action is placed.
    func readMorePosition(_ position: ReadMorePosition) -> ReadMoreText {
        var copy = self
        copy.position = position
        return copy
    }

    /// Sets a fixed `UIFont` used for both TextKit 2 measurement and rendering.
    func textFont(_ font: UIFont) -> ReadMoreText {
        var copy = self
        copy.fontSpec = .fixed(font)
        return copy
    }

    /// Sets a Dynamic Type–aware system text style used for both TextKit 2 measurement and rendering.
    func textStyle(_ style: UIFont.TextStyle, weight: UIFont.Weight = .regular) -> ReadMoreText {
        var copy = self
        copy.fontSpec = .textStyle(style, weight: weight)
        return copy
    }

    /// Sets the default text color for body content.
    func textColor(_ color: Color) -> ReadMoreText {
        var copy = self
        copy.defaultTextColor = UIColor(color)
        return copy
    }

    /// Sets the animation applied when toggling expansion via user interaction. Pass `nil` to disable animation.
    func expandAnimation(_ animation: Animation?) -> ReadMoreText {
        var copy = self
        copy.expandAnimation = animation
        return copy
    }
}

// MARK: - DynamicTypeSize Bridging

private extension DynamicTypeSize {
    var uiContentSizeCategory: UIContentSizeCategory {
        switch self {
        case .xSmall:
            return .extraSmall
        case .small:
            return .small
        case .medium:
            return .medium
        case .large:
            return .large
        case .xLarge:
            return .extraLarge
        case .xxLarge:
            return .extraExtraLarge
        case .xxxLarge:
            return .extraExtraExtraLarge
        case .accessibility1:
            return .accessibilityMedium
        case .accessibility2:
            return .accessibilityLarge
        case .accessibility3:
            return .accessibilityExtraLarge
        case .accessibility4:
            return .accessibilityExtraExtraLarge
        case .accessibility5:
            return .accessibilityExtraExtraExtraLarge
        @unknown default:
            return .large
        }
    }
}
#endif
