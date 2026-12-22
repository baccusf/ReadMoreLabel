#if canImport(SwiftUI)
import SwiftUI
import UIKit

private enum ReadMoreTextFontSpec: Equatable {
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

/// A native SwiftUI text view that truncates overflowing content with an inline (`.end`) or
/// new-line (`.newLine`) "Read More" and optional "Read Less" action powered by TextKit 2.
///
/// Use the default initializers for text-based actions, or attach `.readMoreAction { isExpanded in ... }`
/// to supply a custom SwiftUI `@ViewBuilder` button for `.newLine` placement.
public struct ReadMoreText<ActionLabel: View>: View {
    // MARK: - Constants

    private static var expandURL: URL { URL(string: "readmorelabel://expand")! }
    private static var collapseURL: URL { URL(string: "readmorelabel://collapse")! }
    private static var widthThreshold: CGFloat { 0.5 }

    // MARK: - Environment

    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.multilineTextAlignment) private var multilineTextAlignment
    @Environment(\.lineLimit) private var environmentLineLimit

    // MARK: - State

    @State private var internalIsExpanded: Bool = false
    @State private var measuredWidth: CGFloat = 0
    @State private var isCollapsing: Bool = false
    @State private var collapseToken: Int = 0

    // MARK: - Configuration Properties

    fileprivate let sourceAttributedText: NSAttributedString
    fileprivate let externalIsExpanded: Binding<Bool>?

    fileprivate var explicitLineLimit: Int?
    fileprivate var lineSpacingValue: CGFloat = 0
    fileprivate var readMoreAttributedText: NSAttributedString = .init(
        string: "Read More..",
        attributes: [.foregroundColor: UIColor.systemBlue]
    )
    fileprivate var readLessAttributedText: NSAttributedString?
    fileprivate var ellipsisAttributedText: NSAttributedString = .init(string: "..")
    fileprivate var position: ReadMorePosition = .end
    fileprivate var tapBehavior: ReadMoreTapBehavior = .actionOnly
    fileprivate var fontSpec: ReadMoreTextFontSpec = .textStyle(.body, weight: .regular)
    fileprivate var defaultTextColor: UIColor = .label
    fileprivate var expandAnimation: Animation? = .easeInOut(duration: 0.25)
    fileprivate var customActionLabel: ((Bool) -> ActionLabel)?
    fileprivate var expandedChangeHandler: ((Bool) -> Void)?
    fileprivate var truncationChangeHandler: ((Bool) -> Void)?

    // MARK: - Internal Copy Initializer (for Generic ActionLabel Transform)

    fileprivate init(
        sourceAttributedText: NSAttributedString,
        externalIsExpanded: Binding<Bool>?,
        explicitLineLimit: Int?,
        lineSpacingValue: CGFloat,
        readMoreAttributedText: NSAttributedString,
        readLessAttributedText: NSAttributedString?,
        ellipsisAttributedText: NSAttributedString,
        position: ReadMorePosition,
        tapBehavior: ReadMoreTapBehavior,
        fontSpec: ReadMoreTextFontSpec,
        defaultTextColor: UIColor,
        expandAnimation: Animation?,
        customActionLabel: ((Bool) -> ActionLabel)?,
        expandedChangeHandler: ((Bool) -> Void)?,
        truncationChangeHandler: ((Bool) -> Void)?
    ) {
        self.sourceAttributedText = sourceAttributedText
        self.externalIsExpanded = externalIsExpanded
        self.explicitLineLimit = explicitLineLimit
        self.lineSpacingValue = lineSpacingValue
        self.readMoreAttributedText = readMoreAttributedText
        self.readLessAttributedText = readLessAttributedText
        self.ellipsisAttributedText = ellipsisAttributedText
        self.position = position
        self.tapBehavior = tapBehavior
        self.fontSpec = fontSpec
        self.defaultTextColor = defaultTextColor
        self.expandAnimation = expandAnimation
        self.customActionLabel = customActionLabel
        self.expandedChangeHandler = expandedChangeHandler
        self.truncationChangeHandler = truncationChangeHandler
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
            return .topLeading
        case .center:
            return .top
        case .trailing:
            return .topTrailing
        }
    }

    private var hasReadLess: Bool {
        guard let readLessAttributedText else { return false }
        return readLessAttributedText.length > 0
    }

    private var canCollapse: Bool {
        hasReadLess || customActionLabel != nil
    }

    // MARK: - Body

    public var body: some View {
        let fitResult: SwiftUITextFitter.FitResult? = if sourceAttributedText.length > 0, measuredWidth > 0, effectiveLineLimit > 0 {
            computeFitResult(width: measuredWidth)
        } else {
            nil
        }

        let measuredTruncation: Bool? = if sourceAttributedText.length == 0 || effectiveLineLimit == 0 {
            false
        } else {
            fitResult?.needsTruncation
        }

        contentView(fitResult: fitResult)
            .frame(maxWidth: .infinity, alignment: frameAlignment)
            .contentShape(Rectangle())
            .modifier(
                EntireViewTapModifier(isEnabled: tapBehavior == .entireView) {
                    handleEntireViewTap(needsTruncation: fitResult?.needsTruncation ?? false)
                }
            )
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
            .modifier(
                ValueChangeModifier(value: isExpanded) { newValue in
                    expandedChangeHandler?(newValue)
                }
            )
            .task(id: measuredTruncation) {
                if let measuredTruncation {
                    truncationChangeHandler?(measuredTruncation)
                }
            }
    }

    @ViewBuilder
    private func contentView(fitResult: SwiftUITextFitter.FitResult?) -> some View {
        if sourceAttributedText.length == 0 {
            EmptyView()
        } else if let fitResult {
            switch position {
            case .end:
                endPositionView(result: fitResult)
            case .newLine:
                newLinePositionView(result: fitResult)
            }
        } else {
            let styled = TextTruncationEngine.shared.applyingDefaultAttributes(
                to: sourceAttributedText,
                font: resolvedFont,
                textColor: defaultTextColor,
                textAlignment: nsTextAlignment,
                lineBreakMode: .byWordWrapping,
                lineSpacing: lineSpacingValue
            )
            Text(Self.swiftUIAttributedString(from: styled))
                .lineLimit(effectiveLineLimit == 0 || isExpanded ? nil : effectiveLineLimit)
                .lineSpacing(lineSpacingValue)
                .multilineTextAlignment(multilineTextAlignment)
        }
    }

    @ViewBuilder
    private func endPositionView(result: SwiftUITextFitter.FitResult) -> some View {
        let isShowingExpanded = isExpanded && result.needsTruncation
        // Keep full text rendered while the collapse animation shrinks the clipped height,
        // then swap to the truncated "... Read More" text once the animation finishes.
        let showFullContent = (isShowingExpanded || isCollapsing) && result.needsTruncation
        let displayedText: AttributedString = if showFullContent {
            SwiftUITextFitter.swiftUIAttributedString(
                from: TextTruncationEngine.shared.makeExpandedText(
                    originalText: sourceAttributedText,
                    readLessText: readLessAttributedText,
                    position: .end,
                    readLessAttributeKey: ReadMoreLabel.AttributeKey.isReadLess,
                    readLessLinkURL: hasReadLess ? Self.collapseURL : nil,
                    defaultFont: resolvedFont,
                    defaultTextColor: defaultTextColor,
                    textAlignment: nsTextAlignment,
                    lineSpacing: lineSpacingValue,
                    isRTL: isRTL
                ).attributedText
            )
        } else {
            result.attributedText
        }

        let actionName = isShowingExpanded
            ? (readLessAttributedText?.string ?? "Read Less")
            : readMoreAttributedText.string

        Text(displayedText)
            .lineLimit(showFullContent ? nil : (result.needsTruncation ? effectiveLineLimit : nil))
            .lineSpacing(lineSpacingValue)
            .multilineTextAlignment(multilineTextAlignment)
            .contentTransition(.identity)
            .frame(maxWidth: .infinity, alignment: frameAlignment)
            .fixedSize(horizontal: false, vertical: true)
            .frame(
                maxWidth: .infinity,
                maxHeight: isCollapsing && result.collapsedHeight > 0 ? result.collapsedHeight : nil,
                alignment: frameAlignment
            )
            .clipped()
            .accessibilityAction(named: actionName) {
                if isShowingExpanded {
                    if hasReadLess {
                        setExpanded(false)
                    }
                } else if result.needsTruncation {
                    setExpanded(true)
                }
            }
    }

    @ViewBuilder
    private func newLinePositionView(result: SwiftUITextFitter.FitResult) -> some View {
        let isShowingExpanded = isExpanded && result.needsTruncation
        let showFullContent = (isShowingExpanded || isCollapsing) && result.needsTruncation
        let displayedText: AttributedString = if showFullContent {
            SwiftUITextFitter.swiftUIAttributedString(
                from: TextTruncationEngine.shared.applyingDefaultAttributes(
                    to: sourceAttributedText,
                    font: resolvedFont,
                    textColor: defaultTextColor,
                    textAlignment: nsTextAlignment,
                    lineBreakMode: .byWordWrapping,
                    lineSpacing: lineSpacingValue
                )
            )
        } else {
            result.attributedText
        }

        let showsButton = result.needsTruncation && (
            isShowingExpanded
                ? (customActionLabel != nil || hasReadLess)
                : (customActionLabel != nil || readMoreAttributedText.length > 0)
        )

        VStack(alignment: horizontalAlignment, spacing: 4) {
            Text(displayedText)
                .lineLimit(showFullContent ? nil : (result.needsTruncation ? effectiveLineLimit : nil))
                .lineSpacing(lineSpacingValue)
                .multilineTextAlignment(multilineTextAlignment)
                .contentTransition(.identity)
                .frame(maxWidth: .infinity, alignment: frameAlignment)
                .fixedSize(horizontal: false, vertical: true)
                .frame(
                    maxWidth: .infinity,
                    maxHeight: isCollapsing && result.collapsedHeight > 0 ? result.collapsedHeight : nil,
                    alignment: frameAlignment
                )
                .clipped()

            if showsButton {
                Button {
                    setExpanded(!isShowingExpanded)
                } label: {
                    if let customActionLabel {
                        customActionLabel(isShowingExpanded)
                    } else if isShowingExpanded, let readLessAttributedText {
                        Text(Self.swiftUIAttributedString(from: styledActionText(readLessAttributedText)))
                            .contentTransition(.identity)
                    } else {
                        Text(Self.swiftUIAttributedString(from: styledActionText(readMoreAttributedText)))
                            .contentTransition(.identity)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Private Helpers

    private func computeFitResult(width: CGFloat) -> SwiftUITextFitter.FitResult {
        SwiftUITextFitter.shared.fit(
            sourceText: sourceAttributedText,
            width: width,
            lineLimit: effectiveLineLimit,
            lineSpacing: lineSpacingValue,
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

        collapseToken += 1
        let currentToken = collapseToken

        guard let expandAnimation else {
            isCollapsing = false
            update()
            return
        }

        if expanded {
            isCollapsing = false
            withAnimation(expandAnimation) {
                update()
            }
            return
        }

        // Collapse smoothly: transition both `isCollapsing` and `isExpanded` inside `withAnimation`
        // so full text stays intact while maxHeight animates down to `collapsedHeight`, then swap
        // to the truncated "... Read More" text once the height animation finishes.
        if #available(iOS 17.0, *) {
            withAnimation(expandAnimation, completionCriteria: .logicallyComplete) {
                isCollapsing = true
                update()
            } completion: {
                if collapseToken == currentToken {
                    isCollapsing = false
                }
            }
        } else {
            withAnimation(expandAnimation) {
                isCollapsing = true
                update()
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(280))
                if collapseToken == currentToken {
                    isCollapsing = false
                }
            }
        }
    }

    private func handleEntireViewTap(needsTruncation: Bool) {
        guard needsTruncation else { return }
        if !isExpanded {
            setExpanded(true)
        } else if canCollapse {
            setExpanded(false)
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
        SwiftUITextFitter.swiftUIAttributedString(from: nsAttributedString)
    }
}

// MARK: - Default Initializers

public extension ReadMoreText where ActionLabel == EmptyView {
    /// Creates a `ReadMoreText` view with internal expansion state.
    init(_ text: String) {
        sourceAttributedText = NSAttributedString(string: text)
        externalIsExpanded = nil
        customActionLabel = nil
    }

    /// Creates a `ReadMoreText` view with internal expansion state from an `AttributedString`.
    init(_ attributedText: AttributedString) {
        sourceAttributedText = NSAttributedString(attributedText)
        externalIsExpanded = nil
        customActionLabel = nil
    }

    /// Creates a `ReadMoreText` view whose expansion state is bound to external state.
    init(_ text: String, isExpanded: Binding<Bool>) {
        sourceAttributedText = NSAttributedString(string: text)
        externalIsExpanded = isExpanded
        customActionLabel = nil
    }

    /// Creates a `ReadMoreText` view from an `AttributedString` whose expansion state is bound to external state.
    init(_ attributedText: AttributedString, isExpanded: Binding<Bool>) {
        sourceAttributedText = NSAttributedString(attributedText)
        externalIsExpanded = isExpanded
        customActionLabel = nil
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

    /// Sets vertical spacing (in points) between lines for both measurement and rendering.
    func lineSpacing(_ spacing: CGFloat) -> ReadMoreText {
        var copy = self
        copy.lineSpacingValue = max(0, spacing)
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

    /// Controls whether only the action link/button or the entire text view toggles expansion on tap.
    func tapBehavior(_ behavior: ReadMoreTapBehavior) -> ReadMoreText {
        var copy = self
        copy.tapBehavior = behavior
        return copy
    }

    /// Provides a custom SwiftUI `@ViewBuilder` action button rendered below the text (automatically uses `.newLine` position).
    /// - Parameter label: Builder receiving the current `isExpanded` state (`false` when collapsed, `true` when expanded).
    func readMoreAction<Label: View>(
        @ViewBuilder _ label: @escaping (_ isExpanded: Bool) -> Label
    ) -> ReadMoreText<Label> {
        ReadMoreText<Label>(
            sourceAttributedText: sourceAttributedText,
            externalIsExpanded: externalIsExpanded,
            explicitLineLimit: explicitLineLimit,
            lineSpacingValue: lineSpacingValue,
            readMoreAttributedText: readMoreAttributedText,
            readLessAttributedText: readLessAttributedText,
            ellipsisAttributedText: ellipsisAttributedText,
            position: .newLine,
            tapBehavior: tapBehavior,
            fontSpec: fontSpec,
            defaultTextColor: defaultTextColor,
            expandAnimation: expandAnimation,
            customActionLabel: label,
            expandedChangeHandler: expandedChangeHandler,
            truncationChangeHandler: truncationChangeHandler
        )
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

    /// Adds a callback invoked whenever the expanded state changes.
    func onExpandedChange(_ action: @escaping (_ isExpanded: Bool) -> Void) -> ReadMoreText {
        var copy = self
        copy.expandedChangeHandler = action
        return copy
    }

    /// Adds a callback invoked when truncation is evaluated or changes (e.g., on width or line-limit updates).
    func onTruncationChange(_ action: @escaping (_ isTruncated: Bool) -> Void) -> ReadMoreText {
        var copy = self
        copy.truncationChangeHandler = action
        return copy
    }
}

// MARK: - Private ViewModifiers & Bridging

private struct EntireViewTapModifier: ViewModifier {
    let isEnabled: Bool
    let action: () -> Void

    func body(content: Content) -> some View {
        if isEnabled {
            content.onTapGesture(perform: action)
        } else {
            content
        }
    }
}

private struct ValueChangeModifier<Value: Equatable>: ViewModifier {
    let value: Value
    let action: (Value) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.onChange(of: value) { _, newValue in
                action(newValue)
            }
        } else {
            content.onChange(of: value, perform: action)
        }
    }
}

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
