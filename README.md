# ReadMoreLabel

[![CI](https://github.com/baccusf/ReadMoreLabel/actions/workflows/ci.yml/badge.svg)](https://github.com/baccusf/ReadMoreLabel/actions/workflows/ci.yml)
[![Swift](https://img.shields.io/badge/Swift-6.0+-orange.svg)](https://swift.org)
[![iOS](https://img.shields.io/badge/iOS-16.0+-blue.svg)](https://developer.apple.com/ios/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Claude](https://img.shields.io/badge/Built_with-Claude-purple.svg)](https://claude.ai)
[![Codex](https://img.shields.io/badge/Powered_by-Codex-black.svg)](https://github.com/openai/codex)

A powerful and flexible **UIKit (`ReadMoreLabel`) & SwiftUI (`ReadMoreText`)** library that provides "Read More" and optional "Read Less" functionality powered by a shared TextKit 2 truncation engine.

[한국어](README-ko.md) | [日本語](README-ja.md) | **English**

## 🆕 What's New in v1.0.0

### UIKit & SwiftUI Highlights
- **Native SwiftUI Support (`ReadMoreText`)**: Shares the TextKit 2 core engine with inline (`.end`), new-line (`.newLine`), and custom `@ViewBuilder` action button (`.readMoreAction { isExpanded in ... }`) support
- **Optional Read Less (`readLessText`)**: Collapsible support for both UIKit `ReadMoreLabel` and SwiftUI `ReadMoreText` with smooth expand/collapse animations
- **Tap Behavior & Line Spacing**: Added `tapBehavior` (`.actionOnly` / `.entireView`) and `lineSpacing` across UIKit and SwiftUI
- **UIKit Embedded URL Links & Icon Attachments**: Embedded `.link` URLs coexist cleanly with Read More / Read Less (`didTapLink` / `onLinkTap`), and `NSTextAttachment` (e.g., SF Symbols) is accurately measured in `readMoreText` / `readLessText`
- **State Callbacks (SwiftUI)**: Added `.onExpandedChange` and `.onTruncationChange` modifiers
- **VoiceOver & Dynamic Type**: Built-in `accessibilityActivate`, custom accessibility actions, and automatic Dynamic Type refresh

### Stability, Performance & Tooling
- **Core Architecture**: Shared `TextTruncationEngine` with bounded truncation caching, coalesced layout updates, CoreText/TextKit 2 suffix measurement, and SwiftUI Hangul/CJK fit verification
- **Stability Fixes**: Fixed empty/nil text crash, pre-layout `setExpanded(true)` preservation, multiline `\n` truncation offsets, composed emoji boundaries, `NSAttributedString` per-range style preservation, and iOS 16–26 `UILabel` `lineSpacing` ObjC selector collision
- **Swift 6.0 & CI**: Swift 6 language mode (`swift-tools-version: 6.0`), 30 unit tests, SwiftLint strict mode, GitHub Actions CI, and Swift Package Index support

## 🎬 Demo

> **Note**: For the best experience, please download and view the [Demo Video](screenshots/ReadMoreLabel_Demo.mp4) locally or check the screenshots below.

[![Demo Video](https://img.shields.io/badge/📹_Demo_Video-Click_to_Download-blue.svg)](screenshots/ReadMoreLabel_Demo.mp4)

## 📱 Screenshots

### SwiftUI Examples
<img src="screenshots/05_swiftui_examples.png" width="300" alt="SwiftUI Examples">

### Animation Examples
<img src="screenshots/01_animation_examples.png" width="300" alt="Animation Examples"> <img src="screenshots/02_animation_examples_rtl.png" width="300" alt="Animation Examples with RTL Support">

### Table View Examples
<img src="screenshots/03_table_view_examples.png" width="300" alt="Table View Examples"> <img src="screenshots/04_table_view_with_rtl.png" width="300" alt="Table View with RTL Support">

## ✨ Features

- **UIKit & SwiftUI**: Drop-in `ReadMoreLabel` (`UILabel` subclass) and native SwiftUI `ReadMoreText` sharing one TextKit 2 core engine
- **Smart Text Truncation**: Accurately calculates line layout and composed character boundaries (including emoji and Hangul/CJK)
- **Flexible Positioning**: Place "Read More" / "Read Less" inline at the end of the last line (`.end`) or on a new line below (`.newLine`)
- **Custom Action Views & Icons**: Use `.readMoreAction { isExpanded in ... }` in SwiftUI or `NSTextAttachment` (SF Symbols) in UIKit
- **Natural Text Flow**: Customizable ellipsis text before "Read More" (`text.. Read More..`) and configurable `lineSpacing`
- **Tap Behavior & Link Coexistence**: Choose `.actionOnly` or `.entireView` tap handling while preserving embedded `.link` URL taps
- **RTL & BiDi Support**: Full Right-to-Left support (Arabic, Hebrew) with automatic layout direction detection and Unicode BiDi handling
- **Optional Read Less (`readLessText`)**: Collapsible text support with smooth expand/collapse animations
- **Accessibility & Dynamic Type**: Built-in VoiceOver actions (`accessibilityActivate` / custom actions) and automatic Dynamic Type scaling
- **List Performance**: Built-in truncation cache, coalesced layout updates, and `prepareForReuse()` for smooth `UITableView`/`UICollectionView`/`LazyVStack` scrolling
- **Interface Builder Support**: `@IBDesignable` support for `ReadMoreLabel`

## 🚀 Installation

### Swift Package Manager

```swift
dependencies: [
    .package(url: "https://github.com/baccusf/ReadMoreLabel.git", from: "1.0.0")
]
```

### CocoaPods

```ruby
pod 'ReadMoreLabel', '~> 1.0.0'
```

### Manual Installation

1. Download the repository
2. Drag the `Sources/ReadMoreLabel` folder (`Core/`, `UIKit/`, `SwiftUI/`) into your Xcode project

## 📖 Usage

### UIKit Basic Implementation (`ReadMoreLabel`)

```swift
import ReadMoreLabel

class ViewController: UIViewController {
    @IBOutlet weak var readMoreLabel: ReadMoreLabel!

    override func viewDidLoad() {
        super.viewDidLoad()

        // Basic configuration
        readMoreLabel.numberOfLines = 3
        readMoreLabel.lineSpacing = 4
        readMoreLabel.text = "Your long text content here..."

        // Custom "Read More" & optional "Read Less" text
        let actionAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor.systemBlue,
            .font: UIFont.systemFont(ofSize: 16, weight: .medium)
        ]
        readMoreLabel.readMoreText = NSAttributedString(string: "Read More..", attributes: actionAttributes)
        readMoreLabel.readLessText = NSAttributedString(string: "Read Less", attributes: actionAttributes)

        // Customize ellipsis, position, and tap behavior
        readMoreLabel.ellipsisText = NSAttributedString(string: "..")
        readMoreLabel.readMorePosition = .end      // .end (inline) or .newLine
        readMoreLabel.tapBehavior = .actionOnly    // .actionOnly or .entireView

        // Set delegate for expansion & link events
        readMoreLabel.delegate = self
    }
}

extension ViewController: ReadMoreLabelDelegate {
    func readMoreLabel(_ label: ReadMoreLabel, didChangeExpandedState isExpanded: Bool) {
        print("Label expanded: \(isExpanded)")

        UIView.animate(withDuration: 0.3) {
            self.view.layoutIfNeeded()
        }
    }

    func readMoreLabel(_ label: ReadMoreLabel, didTapLink url: URL) {
        UIApplication.shared.open(url)
    }
}
```

### UIKit Embedded URL Links & Icon Attachments

```swift
// 1. Embedded .link URL coexisting with .entireView tap & readLessText
let attributed = NSMutableAttributedString(
    string: "Visit GitHub Repository for full documentation. Your long body text continues here..."
)
let linkRange = (attributed.string as NSString).range(of: "GitHub Repository")
attributed.addAttributes([
    .link: URL(string: "https://github.com/baccusf/ReadMoreLabel")!,
    .foregroundColor: UIColor.systemBlue,
    .underlineStyle: NSUnderlineStyle.single.rawValue
], range: linkRange)

readMoreLabel.attributedText = attributed
readMoreLabel.tapBehavior = .entireView
readMoreLabel.onLinkTap = { url in
    UIApplication.shared.open(url)
}

// 2. SF Symbols icon via NSTextAttachment in readMoreText
let action = NSMutableAttributedString(
    string: "See More ",
    attributes: [.foregroundColor: UIColor.systemBlue, .font: UIFont.systemFont(ofSize: 15, weight: .semibold)]
)
if let icon = UIImage(systemName: "chevron.down")?.withTintColor(.systemBlue, renderingMode: .alwaysOriginal) {
    let attachment = NSTextAttachment()
    attachment.image = icon
    attachment.bounds = CGRect(x: 0, y: -2, width: icon.size.width, height: icon.size.height)
    action.append(NSAttributedString(attachment: attachment))
}
readMoreLabel.readMoreText = action
```

### UIKit Programmatic & Manual Control

```swift
let readMoreLabel = ReadMoreLabel()
readMoreLabel.numberOfLines = 2
readMoreLabel.text = "Long text content..."
readMoreLabel.translatesAutoresizingMaskIntoConstraints = false

view.addSubview(readMoreLabel)
NSLayoutConstraint.activate([
    readMoreLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
    readMoreLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
    readMoreLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)
])

// Programmatic control
readMoreLabel.expand()
readMoreLabel.collapse()
readMoreLabel.setExpanded(true)

if readMoreLabel.isExpanded { print("Currently expanded") }
if readMoreLabel.isExpandable { print("Text is truncated and can be expanded") }

// Disable truncation (behaves like standard UILabel)
readMoreLabel.numberOfLines = 0
```

### SwiftUI Usage (`ReadMoreText`)

```swift
import ReadMoreLabel
import SwiftUI

struct ContentView: View {
    @State private var isExpanded = false

    var body: some View {
        // 1. Uncontrolled (internal state)
        ReadMoreText("Your long text content here...")
            .collapsedLineLimit(3)
            .readMoreText("Read More..", color: .blue)
            .readLessText("Read Less", color: .blue)

        // 2. Controlled (external binding + lineSpacing + tap anywhere + callbacks)
        ReadMoreText("Your long text content here...", isExpanded: $isExpanded)
            .collapsedLineLimit(3)
            .lineSpacing(4)
            .readMoreText("Read More..", color: .blue)
            .readLessText("Read Less", color: .blue)
            .ellipsisText("..")
            .readMorePosition(.end)       // .end or .newLine
            .tapBehavior(.entireView)     // .actionOnly or .entireView
            .expandAnimation(.easeInOut(duration: 0.25))
            .onExpandedChange { expanded in print("Expanded:", expanded) }
            .onTruncationChange { truncated in print("Truncated:", truncated) }

        // 3. Custom @ViewBuilder action button (automatically uses .newLine)
        ReadMoreText("Your long text content here...")
            .collapsedLineLimit(3)
            .readMoreAction { isExpanded in
                Label(
                    isExpanded ? "Show Less" : "Read More",
                    systemImage: isExpanded ? "chevron.up" : "chevron.down"
                )
                .font(.subheadline.weight(.semibold))
            }
    }
}
```

> `ReadMoreText` also accepts `AttributedString` (`ReadMoreText(attributedString)`) and preserves per-range styles and embedded `.link` URLs.

## 🎨 Customization

### UIKit (`ReadMoreLabel`) Properties

| Property | Type | Description | Default |
|----------|------|-------------|---------|
| `numberOfLines` | `Int` | Number of lines to show when collapsed (`0` = unlimited) | `3` |
| `readMoreText` | `NSAttributedString` | Customizable "Read More" text with styling/attachments | `"Read More.."` |
| `readLessText` | `NSAttributedString?` | Optional "Read Less" text appended when expanded | `nil` |
| `ellipsisText` | `NSAttributedString` | Customizable ellipsis text before "Read More" | `".."` |
| `readMorePosition` | `ReadMoreLabel.Position` | Position of "Read More" text (`.end`, `.newLine`) | `.end` |
| `hitSlop` | `CGFloat` | Extra touch target padding around interactive text (pt) | `8` |
| `tapBehavior` | `ReadMoreTapBehavior` | Tap trigger region (`.actionOnly`, `.entireView`) | `.actionOnly` |
| `lineSpacing` | `CGFloat` | Extra vertical spacing between lines (pt) | `0` |
| `onLinkTap` | `((URL) -> Void)?` | Closure called when an embedded `.link` URL is tapped | `nil` |
| `isExpanded` | `Bool` | Current expansion state (read/write) | `false` |
| `isExpandable` | `Bool` | Whether text can be expanded (read-only) | `computed` |
| `delegate` | `ReadMoreLabelDelegate?` | Delegate for expansion and link events | `nil` |

### UIKit Delegate Methods

```swift
@MainActor
@objc public protocol ReadMoreLabelDelegate: AnyObject {
    @objc optional func readMoreLabel(_ label: ReadMoreLabel, didChangeExpandedState isExpanded: Bool)
    @objc optional func readMoreLabel(_ label: ReadMoreLabel, didTapLink url: URL)
}
```

### SwiftUI (`ReadMoreText`) Modifiers

| Modifier | Description | Default |
|----------|-------------|---------|
| `.collapsedLineLimit(_:)` | Maximum lines when collapsed (`0` = unlimited) | `3` |
| `.lineSpacing(_:)` | Extra vertical spacing between lines (pt) | `0` |
| `.readMoreText(_:color:font:)` | "Read More" text (`String` or `AttributedString`) | `"Read More.."` |
| `.readLessText(_:color:font:)` | Optional "Read Less" text (`nil` disables collapse) | `nil` |
| `.ellipsisText(_:)` | Ellipsis placed before "Read More" | `".."` |
| `.readMorePosition(_:)` | `.end` (inline) or `.newLine` | `.end` |
| `.readMoreAction { isExpanded in ... }` | Custom SwiftUI `@ViewBuilder` action button (`.newLine`) | `nil` |
| `.tapBehavior(_:)` | `.actionOnly` or `.entireView` | `.actionOnly` |
| `.textStyle(_:weight:)` / `.textFont(_:)` | Dynamic Type text style or fixed `UIFont` | `.body` |
| `.textColor(_:)` | Default body text color | `.label` |
| `.expandAnimation(_:)` | Animation on expand/collapse (`nil` disables animation) | `.easeInOut(duration: 0.25)` |
| `.onExpandedChange(_:)` | Callback invoked when expansion state changes | `nil` |
| `.onTruncationChange(_:)` | Callback invoked when truncation availability changes | `nil` |

## 🌐 RTL Language Support

ReadMoreLabel provides comprehensive support for Right-to-Left languages such as Arabic and Hebrew:

```swift
// Arabic RTL setup
let arabicLabel = ReadMoreLabel()
arabicLabel.semanticContentAttribute = .forceRightToLeft
arabicLabel.textAlignment = .right
arabicLabel.numberOfLines = 3
arabicLabel.text = "هذا نص طويل باللغة العربية يوضح وظائف ReadMoreLabel..."
arabicLabel.readMoreText = NSAttributedString(
    string: "اقرأ المزيد",
    attributes: [.foregroundColor: UIColor.systemBlue]
)
```

- **Automatic RTL Detection**: Detects RTL context from `semanticContentAttribute`, `effectiveUserInterfaceLayoutDirection`, and SwiftUI `\.layoutDirection`
- **RTL-Aware Text Truncation & BiDi**: Accurate truncation positions with proper Unicode directional markers
- **Touch Area Preservation**: Maintains accurate hit-testing in RTL layouts

## 🔧 Advanced Usage

### Integration with `UITableView` / `UICollectionView`

```swift
class ExampleTableViewCell: UITableViewCell {
    private let readMoreLabel: ReadMoreLabel = {
        let label = ReadMoreLabel()
        label.numberOfLines = 3
        label.font = UIFont.systemFont(ofSize: 16)
        label.textColor = .label
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    override func prepareForReuse() {
        super.prepareForReuse()
        readMoreLabel.prepareForReuse()
    }

    func configure(with text: String, isExpanded: Bool, delegate: ReadMoreLabelDelegate?) {
        readMoreLabel.delegate = delegate
        readMoreLabel.text = text
        readMoreLabel.setExpanded(isExpanded)
    }
}

extension ViewController: ReadMoreLabelDelegate {
    func readMoreLabel(_ label: ReadMoreLabel, didChangeExpandedState isExpanded: Bool) {
        let labelCenterInTableView = label.convert(label.center, to: tableView)
        guard let indexPath = tableView.indexPathForRow(at: labelCenterInTableView) else {
            return
        }

        expandedStates[indexPath.row] = isExpanded

        UIView.animate(withDuration: 0.3) {
            self.tableView.beginUpdates()
            self.tableView.endUpdates()
        }
    }
}
```

### Best Practices

1. **Auto Layout**: Always constrain `ReadMoreLabel` width via Auto Layout (or provide explicit bounds/`preferredMaxLayoutWidth`)
2. **Cell Reuse**: Call `readMoreLabel.prepareForReuse()` inside `UITableViewCell.prepareForReuse()` / `UICollectionViewCell.prepareForReuse()`
3. **Accessibility**: VoiceOver actions and Dynamic Type updates work out of the box
4. **Main Actor Isolation**: Both `ReadMoreLabel` and `ReadMoreText` are `@MainActor`-isolated for Swift 6 strict concurrency safety

## 🛠 Requirements

- iOS 16.0+
- Swift 6.0+
- Xcode 16.0+

## 💡 Swift Version Compatibility

ReadMoreLabel is built with **Swift 6.0 (`swift-tools-version: 6.0`, Swift 6 language mode)** and passes strict concurrency checks.

- **Swift 5.x / 6.x App Compatibility**: Can be imported into both Swift 5 and Swift 6 apps in Xcode 16+.
- **Minimum Deployment Target**: iOS 16.0+ (TextKit 2 and SwiftUI `onGeometryChange` support).

## 📄 License

ReadMoreLabel is available under the MIT license. See the [LICENSE](LICENSE) file for more info.

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch from `develop` (`git checkout -b feature/amazing-feature`)
3. Add unit tests and ensure `swiftlint lint --strict` passes with 0 violations
4. Commit your changes using Conventional Commits (`feat:`, `fix:`, `docs:`, `refactor:`, `test:`)
5. Push to the branch (`git push origin feature/amazing-feature`)
6. Open a Pull Request targeting `develop`

## 📞 Support

- Create an issue for bug reports or feature requests
- Check existing issues before creating a new one
- Provide detailed reproduction steps for bug reports

## 🙏 Acknowledgments

Built with ❤️ for the iOS development community using **AI-powered pair programming**.

---

**Made with Swift & AI** 🚀
