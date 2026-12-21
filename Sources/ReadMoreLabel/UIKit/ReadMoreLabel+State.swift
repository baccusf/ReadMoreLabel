import UIKit

extension ReadMoreLabel {
    // MARK: - Public Types

    @objc public enum Position: Int {
        case end = 0
        case newLine = 1

        var corePosition: ReadMorePosition {
            switch self {
            case .end:
                return .end
            case .newLine:
                return .newLine
            }
        }
    }

    public enum AttributeKey {
        public static let isReadMore = NSAttributedString.Key("ReadMoreLabel.isReadMore")
        public static let isReadLess = NSAttributedString.Key("ReadMoreLabel.isReadLess")
    }

    // MARK: - Internal State Types

    enum TextSource: Equatable {
        case empty
        case plain(String)
        case attributed(NSAttributedString)

        var isEmpty: Bool {
            switch self {
            case .empty:
                return true
            case let .plain(string):
                return string.isEmpty
            case let .attributed(attributedString):
                return attributedString.length == 0
            }
        }

        var rawAttributedString: NSAttributedString {
            switch self {
            case .empty:
                return NSAttributedString()
            case let .plain(string):
                return NSAttributedString(string: string)
            case let .attributed(attributedString):
                return attributedString
            }
        }
    }

    /// Composite state management for `ReadMoreLabel`.
    struct State {
        /// Desired expansion state. Stored independently of layout so `setExpanded(true)` before layout is preserved.
        private(set) var desiredExpanded: Bool = false
        /// Whether text layout has been evaluated at least once for the current content.
        private(set) var hasMeasuredLayout: Bool = false
        /// Whether the current text actually overflows `numberOfLines` at the measured width.
        private(set) var needsTruncation: Bool = false

        private(set) var textSource: TextSource = .empty
        private(set) var numberOfLines: Int = 3
        private(set) var internalNumberOfLines: Int = 3

        var readMoreTextRange: NSRange?
        var readLessTextRange: NSRange?
        var lastMeasuredWidth: CGFloat = 0

        // MARK: - Computed Properties

        var isExpandable: Bool {
            guard numberOfLines > 0, !textSource.isEmpty else {
                return false
            }
            return needsTruncation
        }

        /// Effective expanded state:
        /// - Before measurement, reflects `desiredExpanded` if `numberOfLines > 0` and text is non-empty.
        /// - After measurement, `true` only when `desiredExpanded` is `true` and content is expandable.
        var isExpanded: Bool {
            guard desiredExpanded, numberOfLines > 0, !textSource.isEmpty else {
                return false
            }
            if hasMeasuredLayout {
                return needsTruncation
            }
            return true
        }

        // MARK: - Mutating Methods

        @discardableResult
        mutating func updateNumberOfLines(_ newValue: Int) -> Bool {
            let sanitized = max(0, newValue)
            guard sanitized != numberOfLines else {
                return false
            }
            numberOfLines = sanitized
            hasMeasuredLayout = false
            return true
        }

        mutating func updateInternalNumberOfLines(_ lines: Int) {
            internalNumberOfLines = lines
        }

        @discardableResult
        mutating func updateTextSource(_ newSource: TextSource) -> Bool {
            guard textSource != newSource else {
                return false
            }
            textSource = newSource
            hasMeasuredLayout = false
            needsTruncation = false
            readMoreTextRange = nil
            readLessTextRange = nil
            if newSource.isEmpty {
                desiredExpanded = false
            }
            return true
        }

        mutating func recordMeasurement(needsTruncation: Bool, width: CGFloat) {
            hasMeasuredLayout = true
            self.needsTruncation = needsTruncation
            lastMeasuredWidth = width
            if !needsTruncation {
                desiredExpanded = false
            }
        }

        /// Attempts to update expansion state. Returns `true` if the state changed.
        mutating func setExpanded(_ expanded: Bool) -> Bool {
            if expanded {
                guard numberOfLines > 0, !textSource.isEmpty else {
                    return false
                }
                // Only reject expansion when layout has already proven the text does not need truncation.
                if hasMeasuredLayout, !needsTruncation {
                    return false
                }
            }

            let previousEffective = isExpanded
            desiredExpanded = expanded
            return isExpanded != previousEffective
        }

        mutating func resetForReuse() {
            desiredExpanded = false
            hasMeasuredLayout = false
            needsTruncation = false
            readMoreTextRange = nil
            readLessTextRange = nil
            lastMeasuredWidth = 0
        }
    }
}
