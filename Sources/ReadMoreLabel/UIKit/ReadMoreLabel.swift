import UIKit

/// Delegate receiving user-driven expansion and link interaction events from `ReadMoreLabel`.
@MainActor
@objc public protocol ReadMoreLabelDelegate: AnyObject {
    /// Called when the user toggles the label's expanded state via tap or VoiceOver.
    @objc optional func readMoreLabel(_ label: ReadMoreLabel, didChangeExpandedState isExpanded: Bool)

    /// Called when the user taps an embedded `.link` URL inside the label's attributed text.
    @objc optional func readMoreLabel(_ label: ReadMoreLabel, didTapLink url: URL)
}

/// UILabel with "Read More" (and optional "Read Less") functionality for truncated text using TextKit 2.
@MainActor
@objc @IBDesignable
public class ReadMoreLabel: UILabel {
    // MARK: - Constants

    private static let defaultSpaceBetweenEllipsisAndReadMore: String = " "
    private static let newLineCharacter: String = "\n"
    private static let widthChangeThreshold: CGFloat = 0.25

    // MARK: - Public Properties

    @objc public weak var delegate: ReadMoreLabelDelegate?

    @objc public var isExpanded: Bool {
        get {
            state.isExpanded
        }
        set {
            setExpanded(newValue, notifyDelegate: false)
        }
    }

    @objc public var isExpandable: Bool {
        ensureMeasurementIfPossible()
        return state.isExpandable
    }

    @objc public var readMoreText: NSAttributedString = .init(string: "Read More..") {
        didSet {
            guard readMoreText != oldValue else { return }
            scheduleDisplayUpdate()
        }
    }

    /// Optional "Read Less" text appended when expanded. When `nil`, tapping does not collapse the label.
    @objc public var readLessText: NSAttributedString? {
        didSet {
            guard readLessText != oldValue else { return }
            scheduleDisplayUpdate()
        }
    }

    @objc public var ellipsisText: NSAttributedString = .init(string: "..") {
        didSet {
            guard ellipsisText != oldValue else { return }
            scheduleDisplayUpdate()
        }
    }

    @objc public var readMorePosition: Position = .end {
        didSet {
            guard readMorePosition != oldValue else { return }
            scheduleDisplayUpdate()
        }
    }

    /// Additional touch padding (in points) around the "Read More" / "Read Less" text for easier tapping.
    @objc public var hitSlop: CGFloat = 8

    /// Controls whether tapping anywhere on the label toggles expansion or only the action text.
    public var tapBehavior: ReadMoreTapBehavior = .actionOnly

    /// Extra vertical spacing (in points) between lines when no explicit paragraph style is set on the text.
    /// Intentionally non-`@objc` because `UILabel` defines an internal ObjC `lineSpacing` selector on iOS 16–26.
    public var lineSpacing: CGFloat = 0 {
        didSet {
            let sanitized = max(0, lineSpacing)
            if lineSpacing != sanitized {
                lineSpacing = sanitized
            }
            guard lineSpacing != oldValue else { return }
            scheduleDisplayUpdate()
        }
    }

    /// Optional closure invoked when the user taps a `.link` URL inside the label's attributed text.
    public var onLinkTap: ((URL) -> Void)?

    // MARK: - Private Properties

    private var state = State()
    private let engine = TextTruncationEngine.shared
    private var tapGestureRecognizer: UITapGestureRecognizer?
    private var needsDisplayUpdate: Bool = false
    /// Preserves the user-configured base font/color because `UILabel.setAttributedText(_:)`
    /// overwrites `super.font` and `super.textColor` with the attributes at index 0.
    private var configuredFont: UIFont?
    private var configuredTextColor: UIColor?
    private var isApplyingDisplayText: Bool = false

    private var lineFragmentPadding: CGFloat {
        0.0
    }

    private var isRTL: Bool {
        semanticContentAttribute == .forceRightToLeft ||
            (semanticContentAttribute == .unspecified &&
                effectiveUserInterfaceLayoutDirection == .rightToLeft)
    }

    private var effectiveLayoutWidth: CGFloat {
        if bounds.width > 0 {
            return bounds.width
        }
        if preferredMaxLayoutWidth > 0 {
            return preferredMaxLayoutWidth
        }
        return 0
    }

    private var hasReadLessText: Bool {
        guard let readLessText else { return false }
        return readLessText.length > 0
    }

    private var isInteractive: Bool {
        state.isExpandable && (!state.isExpanded || hasReadLessText)
    }

    // MARK: - UILabel Overrides

    override public var bounds: CGRect {
        didSet {
            if abs(bounds.width - oldValue.width) > Self.widthChangeThreshold {
                scheduleDisplayUpdate()
            }
        }
    }

    override public var preferredMaxLayoutWidth: CGFloat {
        didSet {
            if abs(preferredMaxLayoutWidth - oldValue) > Self.widthChangeThreshold {
                scheduleDisplayUpdate()
            }
        }
    }

    override public var numberOfLines: Int {
        get {
            state.numberOfLines
        }
        set {
            guard state.updateNumberOfLines(newValue) else { return }
            if !state.isExpanded {
                setInternalNumberOfLines(newValue)
            }
            scheduleDisplayUpdate()
        }
    }

    override public var lineBreakMode: NSLineBreakMode {
        didSet {
            guard lineBreakMode != oldValue else { return }
            scheduleDisplayUpdate()
        }
    }

    override public var font: UIFont! {
        didSet {
            guard !isApplyingDisplayText else { return }
            configuredFont = font
            guard font != oldValue else { return }
            scheduleDisplayUpdate()
        }
    }

    override public var textColor: UIColor! {
        didSet {
            guard !isApplyingDisplayText else { return }
            configuredTextColor = textColor
            guard textColor != oldValue else { return }
            scheduleDisplayUpdate()
        }
    }

    override public var textAlignment: NSTextAlignment {
        didSet {
            guard textAlignment != oldValue else { return }
            scheduleDisplayUpdate()
        }
    }

    override public var semanticContentAttribute: UISemanticContentAttribute {
        didSet {
            guard semanticContentAttribute != oldValue else { return }
            scheduleDisplayUpdate()
        }
    }

    override public var text: String? {
        didSet {
            let source: TextSource = (text?.isEmpty == false) ? .plain(text!) : .empty
            applyNewTextSource(source)
        }
    }

    override public var attributedText: NSAttributedString? {
        get {
            super.attributedText
        }
        set {
            let source: TextSource = if let newValue, newValue.length > 0 {
                .attributed(NSAttributedString(attributedString: newValue))
            } else {
                .empty
            }
            applyNewTextSource(source)
        }
    }

    override public var intrinsicContentSize: CGSize {
        ensureMeasurementIfPossible()
        return super.intrinsicContentSize
    }

    // MARK: - Accessibility Overrides

    override public var accessibilityTraits: UIAccessibilityTraits {
        get {
            var traits = super.accessibilityTraits
            if isInteractive {
                traits.insert(.button)
            }
            return traits
        }
        set {
            super.accessibilityTraits = newValue
        }
    }

    override public var accessibilityCustomActions: [UIAccessibilityCustomAction]? {
        get {
            if let explicit = super.accessibilityCustomActions, !explicit.isEmpty {
                return explicit
            }
            guard isInteractive else { return nil }

            let actionTitle: String
            if state.isExpanded, let readLess = readLessText?.string, !readLess.isEmpty {
                actionTitle = readLess
            } else {
                actionTitle = readMoreText.string.isEmpty ? "Read More" : readMoreText.string
            }

            let action = UIAccessibilityCustomAction(name: actionTitle) { [weak self] _ in
                self?.toggleExpansionFromAccessibility() ?? false
            }
            return [action]
        }
        set {
            super.accessibilityCustomActions = newValue
        }
    }

    override public func accessibilityActivate() -> Bool {
        if toggleExpansionFromAccessibility() {
            return true
        }
        return super.accessibilityActivate()
    }

    // MARK: - Initialization

    override public init(frame: CGRect) {
        super.init(frame: frame)
        setupLabel()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupLabel()
    }

    // MARK: - Layout & Lifecycle

    override public func layoutSubviews() {
        let width = effectiveLayoutWidth
        let widthChanged = abs(width - state.lastMeasuredWidth) > Self.widthChangeThreshold
        if width > 0, needsDisplayUpdate || widthChanged {
            let changed = updateDisplay(forWidth: width)
            if changed {
                invalidateIntrinsicContentSize()
            }
        }
        super.layoutSubviews()
    }

    override public func sizeThatFits(_ size: CGSize) -> CGSize {
        let targetWidth: CGFloat = if size.width > 0, size.width.isFinite {
            size.width
        } else {
            effectiveLayoutWidth
        }

        guard targetWidth > 0, !state.textSource.isEmpty else {
            return super.sizeThatFits(size)
        }

        if abs(targetWidth - effectiveLayoutWidth) <= Self.widthChangeThreshold {
            updateDisplay(forWidth: targetWidth)
            return super.sizeThatFits(size)
        }

        // Measuring for a hypothetical width without mutating current rendered state.
        let request = makeTruncationRequest(forWidth: targetWidth)
        let result = engine.truncate(request)
        if state.desiredExpanded, result.needsTruncation {
            let expanded = engine.makeExpandedText(
                originalText: state.textSource.rawAttributedString,
                readLessText: readLessText,
                position: readMorePosition.corePosition,
                spaceBetween: Self.defaultSpaceBetweenEllipsisAndReadMore,
                newLineCharacter: Self.newLineCharacter,
                readLessAttributeKey: AttributeKey.isReadLess,
                defaultFont: resolvedFont,
                defaultTextColor: resolvedTextColor,
                textAlignment: textAlignment,
                lineBreakMode: lineBreakMode,
                lineSpacing: lineSpacing,
                isRTL: isRTL
            )
            return engine.measureSize(
                of: expanded.attributedText,
                maxWidth: targetWidth,
                maximumNumberOfLines: 0,
                lineFragmentPadding: lineFragmentPadding,
                lineBreakMode: lineBreakMode
            )
        }

        let maxLines = state.numberOfLines == 0
            ? 0
            : (result.needsTruncation ? (readMorePosition == .newLine ? state.numberOfLines + 1 : state.numberOfLines) : state.numberOfLines)
        return engine.measureSize(
            of: result.attributedText,
            maxWidth: targetWidth,
            maximumNumberOfLines: maxLines,
            lineFragmentPadding: lineFragmentPadding,
            lineBreakMode: lineBreakMode
        )
    }

    override public func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if #unavailable(iOS 17.0) {
            if traitCollection.preferredContentSizeCategory != previousTraitCollection?.preferredContentSizeCategory ||
                traitCollection.layoutDirection != previousTraitCollection?.layoutDirection
            {
                scheduleDisplayUpdate()
            }
        }
    }

    // MARK: - Public Interface

    /// Programmatically expands the label if its text is expandable.
    public func expand() {
        setExpanded(true)
    }

    /// Programmatically collapses the label to `numberOfLines`.
    public func collapse() {
        setExpanded(false)
    }

    /// Programmatically sets the label's expanded state without notifying `delegate`.
    public func setExpanded(_ expanded: Bool) {
        setExpanded(expanded, notifyDelegate: false)
    }

    /// Resets transient expansion and layout measurement state when reusing the label inside a cell.
    public func prepareForReuse() {
        state.resetForReuse()
        scheduleDisplayUpdate()
    }

}

// MARK: - Private Implementation & Display Pipeline

private extension ReadMoreLabel {
    var resolvedFont: UIFont {
        configuredFont ?? super.font ?? UIFont.preferredFont(forTextStyle: .body)
    }

    var resolvedTextColor: UIColor? {
        configuredTextColor ?? super.textColor
    }

    func setDisplayedAttributedText(_ attributedText: NSAttributedString?) {
        isApplyingDisplayText = true
        super.attributedText = attributedText
        isApplyingDisplayText = false
    }

    private func setupLabel() {
        setInternalNumberOfLines(state.numberOfLines)
        super.lineBreakMode = .byWordWrapping
        isUserInteractionEnabled = true
        setupTapGesture()
        registerTraitObservers()
    }

    private func registerTraitObservers() {
        if #available(iOS 17.0, *) {
            registerForTraitChanges(
                [UITraitPreferredContentSizeCategory.self, UITraitLayoutDirection.self]
            ) { (self: ReadMoreLabel, _) in
                self.scheduleDisplayUpdate()
            }
        }
    }

    private func setupTapGesture() {
        if let existingGesture = tapGestureRecognizer {
            removeGestureRecognizer(existingGesture)
        }

        let tapGesture = UITapGestureRecognizer(target: self, action: #selector(handleTapGesture(_:)))
        tapGestureRecognizer = tapGesture
        addGestureRecognizer(tapGesture)
    }

    private func applyNewTextSource(_ source: TextSource) {
        let changed = state.updateTextSource(source)

        if source.isEmpty {
            setDisplayedAttributedText(nil)
            setInternalNumberOfLines(state.numberOfLines)
            needsDisplayUpdate = false
            invalidateIntrinsicContentSize()
            setNeedsLayout()
            return
        }

        if effectiveLayoutWidth <= 0 {
            // Keep UILabel's backing attributedText populated before the first layout pass.
            setDisplayedAttributedText(source.rawAttributedString)
        }

        if changed || needsDisplayUpdate {
            scheduleDisplayUpdate()
        }
    }

    private func setExpanded(_ expanded: Bool, notifyDelegate: Bool) {
        // Ensure we know whether content is expandable if a valid layout width is already available.
        if expanded, effectiveLayoutWidth > 0, !state.hasMeasuredLayout {
            updateDisplay(forWidth: effectiveLayoutWidth)
        }

        guard state.setExpanded(expanded) else {
            return
        }

        if effectiveLayoutWidth > 0 {
            updateDisplay(forWidth: effectiveLayoutWidth)
            invalidateIntrinsicContentSize()
            setNeedsLayout()
        } else {
            scheduleDisplayUpdate()
        }

        if notifyDelegate {
            delegate?.readMoreLabel?(self, didChangeExpandedState: state.isExpanded)
        }
    }

    private func toggleExpansionFromAccessibility() -> Bool {
        ensureMeasurementIfPossible()
        if !state.isExpanded, state.isExpandable {
            setExpanded(true, notifyDelegate: true)
            return true
        }
        if state.isExpanded, hasReadLessText, state.isExpandable {
            setExpanded(false, notifyDelegate: true)
            return true
        }
        return false
    }

    private func scheduleDisplayUpdate() {
        needsDisplayUpdate = true
        invalidateIntrinsicContentSize()
        setNeedsLayout()
    }

    private func ensureMeasurementIfPossible() {
        let width = effectiveLayoutWidth
        guard width > 0 else { return }
        if needsDisplayUpdate || abs(width - state.lastMeasuredWidth) > Self.widthChangeThreshold {
            updateDisplay(forWidth: width)
        }
    }

    private func setInternalNumberOfLines(_ lines: Int) {
        state.updateInternalNumberOfLines(lines)
        if super.numberOfLines != lines {
            super.numberOfLines = lines
        }
    }

    private func makeTruncationRequest(forWidth width: CGFloat) -> TextTruncationRequest {
        TextTruncationRequest(
            originalText: state.textSource.rawAttributedString,
            containerWidth: width,
            numberOfLines: state.numberOfLines,
            position: readMorePosition.corePosition,
            ellipsisText: ellipsisText,
            readMoreText: readMoreText,
            spaceBetween: Self.defaultSpaceBetweenEllipsisAndReadMore,
            newLineCharacter: Self.newLineCharacter,
            readMoreAttributeKey: AttributeKey.isReadMore,
            defaultFont: resolvedFont,
            defaultTextColor: resolvedTextColor,
            textAlignment: textAlignment,
            lineBreakMode: lineBreakMode,
            lineFragmentPadding: lineFragmentPadding,
            lineSpacing: lineSpacing,
            isRTL: isRTL
        )
    }

    /// Recomputes and applies the displayed attributed text for `width`. Returns `true` if rendered output changed.
    @discardableResult
    private func updateDisplay(forWidth width: CGFloat) -> Bool {
        needsDisplayUpdate = false

        guard width > 0, !state.textSource.isEmpty else {
            let wasNonEmpty = (super.attributedText?.length ?? 0) > 0
            if state.textSource.isEmpty, wasNonEmpty {
                setDisplayedAttributedText(nil)
                state.readMoreTextRange = nil
                state.readLessTextRange = nil
                return true
            }
            return false
        }

        let previousAttributedText = super.attributedText
        let previousLines = super.numberOfLines

        // Unlimited lines behaves identically to standard UILabel.
        if state.numberOfLines == 0 {
            let styledText = engine.applyingDefaultAttributes(
                to: state.textSource.rawAttributedString,
                font: resolvedFont,
                textColor: resolvedTextColor,
                textAlignment: textAlignment,
                lineBreakMode: lineBreakMode,
                lineSpacing: lineSpacing
            )
            state.recordMeasurement(needsTruncation: false, width: width)
            state.readMoreTextRange = nil
            state.readLessTextRange = nil
            setDisplayedAttributedText(styledText)
            setInternalNumberOfLines(0)
            return previousAttributedText != styledText || previousLines != 0
        }

        let request = makeTruncationRequest(forWidth: width)
        let truncationResult = engine.truncate(request)
        state.recordMeasurement(needsTruncation: truncationResult.needsTruncation, width: width)

        if state.isExpanded, truncationResult.needsTruncation {
            let expanded = engine.makeExpandedText(
                originalText: state.textSource.rawAttributedString,
                readLessText: readLessText,
                position: readMorePosition.corePosition,
                spaceBetween: Self.defaultSpaceBetweenEllipsisAndReadMore,
                newLineCharacter: Self.newLineCharacter,
                readLessAttributeKey: AttributeKey.isReadLess,
                defaultFont: resolvedFont,
                defaultTextColor: resolvedTextColor,
                textAlignment: textAlignment,
                lineBreakMode: lineBreakMode,
                lineSpacing: lineSpacing,
                isRTL: isRTL
            )
            state.readMoreTextRange = nil
            state.readLessTextRange = expanded.readLessRange
            setDisplayedAttributedText(expanded.attributedText)
            setInternalNumberOfLines(0)
            return previousAttributedText != expanded.attributedText || previousLines != 0
        }

        switch truncationResult {
        case let .noTruncationNeeded(styledText):
            state.readMoreTextRange = nil
            state.readLessTextRange = nil
            setDisplayedAttributedText(styledText)
            setInternalNumberOfLines(state.numberOfLines)
            return previousAttributedText != styledText || previousLines != state.numberOfLines

        case let .truncated(finalText, readMoreRange, displayedLineCount):
            state.readMoreTextRange = readMoreRange
            state.readLessTextRange = nil
            setDisplayedAttributedText(finalText)
            setInternalNumberOfLines(displayedLineCount)
            return previousAttributedText != finalText || previousLines != displayedLineCount
        }
    }

    // MARK: - Gesture Handling

    @objc func handleTapGesture(_ gesture: UITapGestureRecognizer) {
        handleTap(at: gesture.location(in: self))
    }
}

extension ReadMoreLabel {
    @discardableResult
    func handleTap(at location: CGPoint) -> ReadMoreHitTarget {
        ensureMeasurementIfPossible()

        guard let currentAttributedText = super.attributedText,
              currentAttributedText.length > 0, bounds.width > 0
        else {
            return .none
        }

        let hitTarget = engine.hitTest(
            at: location,
            in: currentAttributedText,
            containerSize: bounds.size,
            readMoreRange: state.readMoreTextRange,
            readLessRange: state.readLessTextRange,
            readMoreAttributeKey: AttributeKey.isReadMore,
            readLessAttributeKey: AttributeKey.isReadLess,
            lineFragmentPadding: lineFragmentPadding,
            lineBreakMode: lineBreakMode,
            hitSlop: hitSlop
        )

        switch hitTarget {
        case let .link(url):
            onLinkTap?(url)
            delegate?.readMoreLabel?(self, didTapLink: url)
        case .readMore:
            setExpanded(true, notifyDelegate: true)
        case .readLess:
            setExpanded(false, notifyDelegate: true)
        case .none:
            if tapBehavior == .entireView {
                _ = toggleExpansionFromAccessibility()
            }
        }

        return hitTarget
    }
}
