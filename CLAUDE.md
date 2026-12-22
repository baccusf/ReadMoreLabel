# ReadMoreLabel Architecture & Development Guide

## Overview
`ReadMoreLabel` is a Swift 6.0 / iOS 16.0+ library providing expandable & collapsible text for both **UIKit** (`ReadMoreLabel`) and **SwiftUI** (`ReadMoreText`), backed by a shared **TextKit 2** core engine.

## Directory Structure

```text
Sources/ReadMoreLabel/
├── Core/
│   ├── ReadMoreConfiguration.swift       # ReadMorePosition, ReadMoreTapBehavior, TextTruncationRequest/Result
│   ├── TextTruncationEngine.swift        # Shared TextKit 2 truncation and CoreText/TextKit 2 width measurement
│   ├── TextTruncationEngine+HitTesting.swift # Vertical-centering-aware hit testing (links + actions + hitSlop)
│   └── TruncationCache.swift             # Bounded NSCache for layout results
├── UIKit/
│   ├── ReadMoreLabel.swift           # UILabel subclass (coalesced layout, VoiceOver, Dynamic Type, links, readLess)
│   └── ReadMoreLabel+State.swift     # TextSource, State (desiredExpanded separated from measurement)
└── SwiftUI/
    ├── ReadMoreText.swift            # Generic ReadMoreText<ActionLabel: View> with fluent modifiers
    └── SwiftUITextFitter.swift       # SwiftUI Text layout verifier & narrowed binary search with reused UIHostingController
```

## Key Architectural Decisions

### 1. Shared TextKit 2 Core (`Core/TextTruncationEngine`)
- Uses **TextKit 2** (`NSTextContentStorage`, `NSTextLayoutManager`, `NSTextContainer`) with `NSParagraphStyle.LineBreakStrategy` (`[.pushOut, .hangulWordPriority]`) and CoreText (`CTLineCreateWithAttributedString`) for fast single-line suffix measurement.
- Preserves existing per-range `NSAttributedString` attributes (`.font`, `.foregroundColor`, `.paragraphStyle`, `.link`) instead of overwriting them.
- Uses paragraph-relative `lineFragment.characterRange.location` subtraction for accurate multiline `\n` offsets and `NSString.rangeOfComposedCharacterSequence(at:)` for emoji-safe boundaries.
- Vertical-centering-aware hit testing supports `.readMore`, `.readLess`, embedded `.link(URL)` (priority over expand), and configurable `hitSlop`.

### 2. UIKit `ReadMoreLabel`
- Coalesces rapid property mutations (`text`, `font`, `readMoreText`, etc.) via a dirty flag (`needsDisplayUpdate`) resolved lazily in `layoutSubviews()`, `intrinsicContentSize`, `sizeThatFits(_:)`, and `isExpandable`.
- Stores `configuredFont` and `configuredTextColor` separately so `UILabel.setAttributedText(_:)` cannot overwrite the base styling with index-0 attributes.
- Stores `desiredExpanded` independently from `hasMeasuredLayout` so `setExpanded(true)` before layout (`bounds.width == 0`) is preserved.
- Supports `readLessText`, `tapBehavior` (`.actionOnly` / `.entireView`), `lineSpacing` (kept non-`@objc` to avoid colliding with `UILabel`'s private ObjC `lineSpacing` selector on iOS 16–26), `onLinkTap` / `ReadMoreLabelDelegate.readMoreLabel(_:didTapLink:)`, `prepareForReuse()`, VoiceOver (`accessibilityActivate` + custom actions), and Dynamic Type.

### 3. SwiftUI `ReadMoreText<ActionLabel: View>`
- Supports uncontrolled (`@State`) and controlled (`@Binding<Bool>`) expansion for both `String` and `AttributedString`.
- Uses `onGeometryChange(for: CGFloat.self)` (0.5pt threshold) for container width measurement.
- Uses `SwiftUITextFitter` (reused `UIHostingController`, single clamped-height measurement, narrowed binary search, and `NSCache`) so Hangul/CJK line-breaking differences between TextKit 2 and SwiftUI `Text` never clip the inline "Read More" link.
- Supports `.end` (via `OpenURLAction` interception, forwarding regular URLs via `.systemAction`) and `.newLine` (native `Button` or custom `@ViewBuilder` via `.readMoreAction { isExpanded in ... }`).
- Supports `.lineSpacing(_:)`, `.tapBehavior(_:)`, `.onExpandedChange(_:)`, `.onTruncationChange(_:)`.

## Building & Testing

- **Requirements**: iOS 16.0+, Swift 6.0+ (`swift-tools-version: 6.0`, Swift 6 language mode), Xcode 16.0+
- **Run unit tests**:
  ```bash
  xcodebuild test \
    -scheme ReadMoreLabel \
    -destination 'platform=iOS Simulator,name=iPhone 16'
  ```
- **Build Example app**:
  ```bash
  xcodebuild build \
    -project Example/ReadMoreLabelExample.xcodeproj \
    -scheme ReadMoreLabelExample \
    -destination 'platform=iOS Simulator,name=iPhone 16'
  ```

## Coding Conventions
- Follow Swift 6 strict concurrency (`@MainActor` for UIKit/SwiftUI/engine types, `Sendable` value types).
- Keep `Core` decoupled from `UILabel` and `SwiftUI` views.
- Add regression tests in `Tests/ReadMoreLabelTests/` for every layout, RTL, emoji, link, or SwiftUI rendering edge case.
