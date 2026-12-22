# ReadMoreLabel

[![CI](https://github.com/baccusf/ReadMoreLabel/actions/workflows/ci.yml/badge.svg)](https://github.com/baccusf/ReadMoreLabel/actions/workflows/ci.yml)
[![Swift](https://img.shields.io/badge/Swift-6.0+-orange.svg)](https://swift.org)
[![iOS](https://img.shields.io/badge/iOS-16.0+-blue.svg)](https://developer.apple.com/ios/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Claude](https://img.shields.io/badge/Built_with-Claude-purple.svg)](https://claude.ai)
[![Codex](https://img.shields.io/badge/Powered_by-Codex-black.svg)](https://github.com/openai/codex)

TextKit 2 共有コアエンジンをベースに「続きを読む」およびオプションの「閉じる」機能を提供する **UIKit (`ReadMoreLabel`) & SwiftUI (`ReadMoreText`)** ライブラリです。

[한국어](README-ko.md) | [English](README.md) | **日本語**

## 🆕 v1.0.0 新機能・改善点

### UIKit & SwiftUI 主な機能
- **SwiftUI ネイティブサポート (`ReadMoreText`)**: TextKit 2 コアエンジンを共有し、インライン(`.end`)・改行(`.newLine`)・カスタム `@ViewBuilder` アクションボタン(`.readMoreAction { isExpanded in ... }`) に対応
- **折りたたみ機能 (`readLessText`)**: UIKit `ReadMoreLabel` と SwiftUI `ReadMoreText` の両方でスムーズな展開/折りたたみアニメーションに対応
- **タップ範囲・行間制御**: UIKit / SwiftUI 共通で `tapBehavior`（`.actionOnly` / `.entireView`）および `lineSpacing` に対応
- **UIKit 本文 URL リンク共存 & アイコン添付**: 本文中の `.link` URL タップ（`didTapLink` / `onLinkTap`）と続きを読む/閉じるが自然に共存し、`readMoreText` / `readLessText` 内の `NSTextAttachment`（SF Symbols 等）幅も正確に計測
- **SwiftUI 状態コールバック**: `.onExpandedChange` および `.onTruncationChange` モディファイアを追加
- **アクセシビリティ & Dynamic Type**: VoiceOver `accessibilityActivate`・カスタムアクションおよびシステム文字サイズ変更への自動対応

### 安定性・パフォーマンス・ツール
- **コアアーキテクチャ**: `TextTruncationEngine` 分離、キャッシュ導入、バッチ更新、CoreText/TextKit 2 幅計測、SwiftUI CJK 改行精度補正
- **安定性修正**: 空文字/`nil` クラッシュ修正、レイアウト前の `setExpanded(true)` 保持、改行(`\n`)マルチラインオフセット修正、絵文字境界保護、`NSAttributedString` 部分スタイル保持、iOS 16–26 `UILabel` `lineSpacing` ObjC セレクタ衝突修正
- **Swift 6.0 & CI**: Swift 6 language mode（`swift-tools-version: 6.0`）、30 件のユニットテスト、SwiftLint strict 準拠、GitHub Actions CI および Swift Package Index 対応

## 🎬 デモ

> **注意**: 最適な体験のために、[デモ動画](screenshots/ReadMoreLabel_Demo.mp4)をダウンロードしてローカルで表示するか、以下のスクリーンショットをご確認ください。

[![デモ動画](https://img.shields.io/badge/📹_デモ動画-ダウンロードクリック-blue.svg)](screenshots/ReadMoreLabel_Demo.mp4)

## 📱 スクリーンショット

### SwiftUI 例
<img src="screenshots/05_swiftui_examples.png" width="300" alt="SwiftUI例">

### アニメーション例
<img src="screenshots/01_animation_examples.png" width="300" alt="アニメーション例"> <img src="screenshots/02_animation_examples_rtl.png" width="300" alt="RTL対応アニメーション例">

### テーブルビュー例
<img src="screenshots/03_table_view_examples.png" width="300" alt="テーブルビュー例"> <img src="screenshots/04_table_view_with_rtl.png" width="300" alt="RTL対応テーブルビュー">

## ✨ 主な機能

- **UIKit & SwiftUI 対応**: 同一の TextKit 2 コアエンジンを共有する `ReadMoreLabel`（`UILabel` サブクラス）と SwiftUI `ReadMoreText` を提供
- **スマートテキスト切り取り**: 絵文字や日本語/韓国語/CJK の改行を含め、正確な文字境界で切り取り計算
- **柔軟な位置制御**: 最終行末尾のインライン（`.end`）または次の行（`.newLine`）に「続きを読む」/「閉じる」を配置
- **カスタムアクションビュー & アイコン**: SwiftUI の `.readMoreAction { isExpanded in ... }` や UIKit の `NSTextAttachment`（SF Symbols）に対応
- **自然なタイポグラフィ**: カスタマイズ可能な `ellipsisText`（`テキスト.. 続きを読む..`）および `lineSpacing` に対応
- **タップ動作 & リンク共存**: `.actionOnly` / `.entireView` の切り替えと本文内 `.link` URL タップの優先処理
- **RTL & BiDi サポート**: アラビア語・ヘブライ語などの RTL 自動検出と双方向テキスト処理
- **折りたたみ機能 (`readLessText`)**: 展開後に再度折りたためるオプションテキストとスムーズなアニメーション
- **アクセシビリティ & Dynamic Type**: VoiceOver アクションおよび Dynamic Type 自動更新に対応
- **リストパフォーマンス**: 切り取りキャッシュ、バッチ更新、`prepareForReuse()` により滑らかなスクロールを実現
- **Interface Builder サポート**: `ReadMoreLabel` の `@IBDesignable` 対応

## 🚀 インストール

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

### 手動インストール

1. リポジトリをダウンロード
2. `Sources/ReadMoreLabel` フォルダ（`Core/`, `UIKit/`, `SwiftUI/`）を Xcode プロジェクトにドラッグ

## 📖 使い方

### UIKit 基本実装 (`ReadMoreLabel`)

```swift
import ReadMoreLabel

class ViewController: UIViewController {
    @IBOutlet weak var readMoreLabel: ReadMoreLabel!

    override func viewDidLoad() {
        super.viewDidLoad()

        // 基本設定
        readMoreLabel.numberOfLines = 3
        readMoreLabel.lineSpacing = 4
        readMoreLabel.text = "ここに長いテキストコンテンツを入力..."

        // 「続きを読む」およびオプションの「閉じる」テキストのカスタマイズ
        let actionAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor.systemBlue,
            .font: UIFont.systemFont(ofSize: 16, weight: .medium)
        ]
        readMoreLabel.readMoreText = NSAttributedString(string: "続きを読む..", attributes: actionAttributes)
        readMoreLabel.readLessText = NSAttributedString(string: "閉じる", attributes: actionAttributes)

        // 省略記号・位置・タップ範囲の設定
        readMoreLabel.ellipsisText = NSAttributedString(string: "..")
        readMoreLabel.readMorePosition = .end      // .end（インライン）または .newLine
        readMoreLabel.tapBehavior = .actionOnly    // .actionOnly または .entireView

        // 展開・リンクイベント用のデリゲート設定
        readMoreLabel.delegate = self
    }
}

extension ViewController: ReadMoreLabelDelegate {
    func readMoreLabel(_ label: ReadMoreLabel, didChangeExpandedState isExpanded: Bool) {
        print("ラベルが展開されました: \(isExpanded)")

        UIView.animate(withDuration: 0.3) {
            self.view.layoutIfNeeded()
        }
    }

    func readMoreLabel(_ label: ReadMoreLabel, didTapLink url: URL) {
        UIApplication.shared.open(url)
    }
}
```

### UIKit 本文 URL リンク共存 & SF Symbols アイコン添付

```swift
// 1. 本文内 .link URL と .entireView タップ / readLessText の共存
let attributed = NSMutableAttributedString(
    string: "詳細は GitHub リポジトリ をご覧ください。長い本文テキストがここに続きます..."
)
let linkRange = (attributed.string as NSString).range(of: "GitHub リポジトリ")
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

// 2. readMoreText に NSTextAttachment（SF Symbols）アイコンを含める
let action = NSMutableAttributedString(
    string: "もっと見る ",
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

### UIKit プログラマティック & 手動制御

```swift
let readMoreLabel = ReadMoreLabel()
readMoreLabel.numberOfLines = 2
readMoreLabel.text = "長いテキストコンテンツ..."
readMoreLabel.translatesAutoresizingMaskIntoConstraints = false

view.addSubview(readMoreLabel)
NSLayoutConstraint.activate([
    readMoreLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
    readMoreLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
    readMoreLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)
])

// プログラマティック制御
readMoreLabel.expand()
readMoreLabel.collapse()
readMoreLabel.setExpanded(true)

if readMoreLabel.isExpanded { print("現在展開中") }
if readMoreLabel.isExpandable { print("テキストが切り取られており、展開可能") }

// 切り取りを無効化（通常の UILabel と同様に動作）
readMoreLabel.numberOfLines = 0
```

### SwiftUI 使用法 (`ReadMoreText`)

```swift
import ReadMoreLabel
import SwiftUI

struct ContentView: View {
    @State private var isExpanded = false

    var body: some View {
        // 1. 内部状態で自動管理
        ReadMoreText("ここに長いテキストコンテンツを入力...")
            .collapsedLineLimit(3)
            .readMoreText("続きを読む..", color: .blue)
            .readLessText("閉じる", color: .blue)

        // 2. 外部バインディング + 行間 + 全体タップ + コールバック
        ReadMoreText("ここに長いテキストコンテンツを入力...", isExpanded: $isExpanded)
            .collapsedLineLimit(3)
            .lineSpacing(4)
            .readMoreText("続きを読む..", color: .blue)
            .readLessText("閉じる", color: .blue)
            .ellipsisText("..")
            .readMorePosition(.end)       // .end または .newLine
            .tapBehavior(.entireView)     // .actionOnly または .entireView
            .expandAnimation(.easeInOut(duration: 0.25))
            .onExpandedChange { expanded in print("展開:", expanded) }
            .onTruncationChange { truncated in print("切り取り:", truncated) }

        // 3. カスタム @ViewBuilder アクションボタン（自動で .newLine を適用）
        ReadMoreText("ここに長いテキストコンテンツを入力...")
            .collapsedLineLimit(3)
            .readMoreAction { isExpanded in
                Label(
                    isExpanded ? "閉じる" : "詳しく見る",
                    systemImage: isExpanded ? "chevron.up" : "chevron.down"
                )
                .font(.subheadline.weight(.semibold))
            }
    }
}
```

> `ReadMoreText` は `AttributedString`（`ReadMoreText(attributedString)`）にも対応しており、部分スタイルや本文内 `.link` URL をそのまま保持します。

## 🎨 カスタマイズ

### UIKit (`ReadMoreLabel`) プロパティ

| プロパティ | 型 | 説明 | デフォルト |
|-----------|-----|------|----------|
| `numberOfLines` | `Int` | 折りたたみ時に表示する行数（`0` = 無制限） | `3` |
| `readMoreText` | `NSAttributedString` | スタイリング/アイコン添付可能な「続きを読む」テキスト | `"Read More.."` |
| `readLessText` | `NSAttributedString?` | 展開時に表示するオプションの「閉じる」テキスト | `nil` |
| `ellipsisText` | `NSAttributedString` | 「続きを読む」前のカスタマイズ可能な省略記号テキスト | `".."` |
| `readMorePosition` | `ReadMoreLabel.Position` | 「続きを読む」テキストの位置（`.end`, `.newLine`） | `.end` |
| `hitSlop` | `CGFloat` | 「続きを読む」/「閉じる」のタップ領域パディング (pt) | `8` |
| `tapBehavior` | `ReadMoreTapBehavior` | タップ反応範囲（`.actionOnly`, `.entireView`） | `.actionOnly` |
| `lineSpacing` | `CGFloat` | 行間スペース (pt) | `0` |
| `onLinkTap` | `((URL) -> Void)?` | 本文内 `.link` URL タップ時のクロージャ | `nil` |
| `isExpanded` | `Bool` | 現在の展開状態（読み書き可能） | `false` |
| `isExpandable` | `Bool` | テキストが展開可能かどうか（読み取り専用） | `計算済み` |
| `delegate` | `ReadMoreLabelDelegate?` | 展開・リンクイベント用デリゲート | `nil` |

### UIKit デリゲートメソッド

```swift
@MainActor
@objc public protocol ReadMoreLabelDelegate: AnyObject {
    @objc optional func readMoreLabel(_ label: ReadMoreLabel, didChangeExpandedState isExpanded: Bool)
    @objc optional func readMoreLabel(_ label: ReadMoreLabel, didTapLink url: URL)
}
```

### SwiftUI (`ReadMoreText`) モディファイア

| モディファイア | 説明 | デフォルト |
|--------------|------|----------|
| `.collapsedLineLimit(_:)` | 折りたたみ時の最大行数（`0` = 無制限） | `3` |
| `.lineSpacing(_:)` | 行間スペース (pt) | `0` |
| `.readMoreText(_:color:font:)` | 「続きを読む」テキスト（`String` / `AttributedString`） | `"Read More.."` |
| `.readLessText(_:color:font:)` | オプションの「閉じる」テキスト（`nil` で無効） | `nil` |
| `.ellipsisText(_:)` | 「続きを読む」前の省略記号 | `".."` |
| `.readMorePosition(_:)` | `.end`（インライン）または `.newLine` | `.end` |
| `.readMoreAction { isExpanded in ... }` | カスタム SwiftUI `@ViewBuilder` アクションボタン（`.newLine`） | `nil` |
| `.tapBehavior(_:)` | `.actionOnly` または `.entireView` | `.actionOnly` |
| `.textStyle(_:weight:)` / `.textFont(_:)` | Dynamic Type スタイルまたは固定 `UIFont` | `.body` |
| `.textColor(_:)` | 本文のデフォルトテキストカラー | `.label` |
| `.expandAnimation(_:)` | 展開/折りたたみアニメーション（`nil` で無効） | `.easeInOut(duration: 0.25)` |
| `.onExpandedChange(_:)` | 展開状態変更コールバック | `nil` |
| `.onTruncationChange(_:)` | 切り取り発生状態変更コールバック | `nil` |

## 🌐 RTL 言語サポート

ReadMoreLabel はアラビア語やヘブライ語などの右から左に書く言語を包括的にサポートします：

```swift
// アラビア語 RTL 設定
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

- **自動 RTL 検出**: `semanticContentAttribute`、`effectiveUserInterfaceLayoutDirection`、SwiftUI `\.layoutDirection` を自動検出
- **RTL 対応切り取り & BiDi**: 適切な Unicode 方向マーカーによる双方向テキスト処理
- **タッチエリア保持**: RTL レイアウトでも正確なタップ判定を維持

## 🔧 高度な使用法

### `UITableView` / `UICollectionView` との統合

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

### ベストプラクティス

1. **Auto Layout**: 正確な幅計算のため、Auto Layout 制約（または明示的な `bounds`/`preferredMaxLayoutWidth`）を使用してください
2. **セル再利用**: `UITableViewCell` / `UICollectionViewCell` の `prepareForReuse()` 内で `readMoreLabel.prepareForReuse()` を呼び出してください
3. **アクセシビリティ**: VoiceOver アクションと Dynamic Type 更新を自動サポートします
4. **メインアクター分離**: `ReadMoreLabel` と `ReadMoreText` は Swift 6 Strict Concurrency に対応した `@MainActor` 分離です

## 🛠 要件

- iOS 16.0+
- Swift 6.0+
- Xcode 16.0+

## 💡 Swift バージョン互換性

ReadMoreLabel は **Swift 6.0（`swift-tools-version: 6.0`、Swift 6 language mode）** に準拠して Strict Concurrency チェックを通過しています。

- **Swift 5.x / 6.x アプリ互換**: Xcode 16+ 環境の Swift 5 および Swift 6 アプリの両方で問題なく利用できます。
- **最小デプロイターゲット**: iOS 16.0+（TextKit 2、SwiftUI `onGeometryChange` 対応）

## 📄 ライセンス

ReadMoreLabel は MIT ライセンスの下で提供されています。詳細は [LICENSE](LICENSE) ファイルを参照してください。

## 🤝 コントリビューション

ReadMoreLabel は **Git Flow** ワークフローに従います：

1. リポジトリをフォーク
2. `develop` から機能ブランチを作成（`git checkout develop && git checkout -b feature/amazing-feature`）
3. ユニットテストを追加し、`swiftlint lint --strict` が 0 violations であることを確認
4. Conventional Commits 形式でコミット（`feat:`, `fix:`, `docs:`, `refactor:`, `test:`）
5. ブランチにプッシュ（`git push origin feature/amazing-feature`）
6. `develop` ブランチをターゲットに Pull Request を作成

## 📞 サポート

- バグ報告や機能リクエストは issue を作成してください
- 新しい issue を作成する前に既存の issue を確認してください
- バグ報告時は詳細な再現手順を提供してください

## 🙏 謝辞

iOS 開発コミュニティのために **AI ペアプログラミング**で ❤️ を込めて制作されました。

---

**Swift & AI で作成** 🚀
