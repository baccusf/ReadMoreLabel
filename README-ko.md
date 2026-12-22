# ReadMoreLabel

[![CI](https://github.com/baccusf/ReadMoreLabel/actions/workflows/ci.yml/badge.svg)](https://github.com/baccusf/ReadMoreLabel/actions/workflows/ci.yml)
[![Swift](https://img.shields.io/badge/Swift-6.0+-orange.svg)](https://swift.org)
[![iOS](https://img.shields.io/badge/iOS-16.0+-blue.svg)](https://developer.apple.com/ios/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Claude](https://img.shields.io/badge/Built_with-Claude-purple.svg)](https://claude.ai)
[![Codex](https://img.shields.io/badge/Powered_by-Codex-black.svg)](https://github.com/openai/codex)

TextKit 2 공유 코어 엔진을 기반으로 "더보기" 및 선택적 "접기" 기능을 제공하는 **UIKit (`ReadMoreLabel`) & SwiftUI (`ReadMoreText`)** 라이브러리입니다.

[English](README.md) | [日本語](README-ja.md) | **한국어**

## 🆕 v1.0.0 새로운 기능 및 개선 사항

### UIKit & SwiftUI 주요 기능
- **SwiftUI 네이티브 지원 (`ReadMoreText`)**: TextKit 2 코어 엔진을 공유하며 인라인(`.end`), 새 줄(`.newLine`), 커스텀 `@ViewBuilder` 액션 버튼(`.readMoreAction { isExpanded in ... }`) 지원
- **접기 기능 (`readLessText`)**: UIKit `ReadMoreLabel`과 SwiftUI `ReadMoreText` 모두에서 부드러운 펼치기/접기 애니메이션 지원
- **탭 영역 & 줄 간격 제어**: UIKit / SwiftUI 공통으로 `tapBehavior`(`.actionOnly` / `.entireView`) 및 `lineSpacing` 지원
- **UIKit 본문 URL 링크 공존 & 아이콘 첨부**: 본문 내 `.link` URL 탭(`didTapLink` / `onLinkTap`)이 더보기/접기와 자연스럽게 공존하며, `readMoreText` / `readLessText` 내 `NSTextAttachment`(SF Symbols 등) 폭도 정확히 측정
- **SwiftUI 상태 콜백**: `.onExpandedChange` 및 `.onTruncationChange` 모디파이어 추가
- **접근성 & Dynamic Type**: VoiceOver `accessibilityActivate` / 커스텀 액션 및 시스템 글자 크기 변경 자동 반영

### 안정성, 성능 및 개발 환경
- **코어 아키텍처**: `TextTruncationEngine` 분리, 결과 캐싱, Dirty Flag 배치 업데이트, CoreText/TextKit 2 폭 측정, SwiftUI 한글/CJK 줄바꿈 정밀 보정
- **안정성 수정**: 빈 문자열/`nil` 크래시 수정, 레이아웃 전 `setExpanded(true)` 보존, 멀티라인 `\n` 오프셋 수정, 복합 이모지 경계 보호, `NSAttributedString` 부분 스타일 보존, iOS 16–26 `UILabel` `lineSpacing` ObjC 셀렉터 충돌 수정
- **Swift 6.0 & CI**: Swift 6 language mode(`swift-tools-version: 6.0`), 단위 테스트 30종, SwiftLint strict 통과, GitHub Actions CI 및 Swift Package Index 설정

## 🎬 데모

> **참고**: 최고의 경험을 위해 [데모 영상](screenshots/ReadMoreLabel_Demo.mp4)을 다운로드하여 로컬에서 보시거나 아래 스크린샷을 확인해주세요.

[![데모 영상](https://img.shields.io/badge/📹_데모_영상-다운로드_클릭-blue.svg)](screenshots/ReadMoreLabel_Demo.mp4)

## 📱 스크린샷

### SwiftUI 예제
<img src="screenshots/05_swiftui_examples.png" width="300" alt="SwiftUI 예제">

### 애니메이션 예제
<img src="screenshots/01_animation_examples.png" width="300" alt="애니메이션 예제"> <img src="screenshots/02_animation_examples_rtl.png" width="300" alt="RTL 지원이 포함된 애니메이션 예제">

### 테이블 뷰 예제
<img src="screenshots/03_table_view_examples.png" width="300" alt="테이블 뷰 예제"> <img src="screenshots/04_table_view_with_rtl.png" width="300" alt="RTL 지원이 포함된 테이블 뷰">

## ✨ 주요 기능

- **UIKit & SwiftUI 지원**: 하나의 TextKit 2 코어 엔진을 공유하는 `ReadMoreLabel`(`UILabel` 서브클래스) 및 SwiftUI `ReadMoreText` 제공
- **스마트 텍스트 자르기**: 복합 이모지와 한글/CJK 줄바꿈을 포함해 정확한 문자 경계로 자르기 처리
- **유연한 위치 제어**: 마지막 줄 끝 인라인(`.end`) 또는 다음 줄(`.newLine`)에 "더보기"/"접기" 배치
- **커스텀 액션 뷰 & 아이콘**: SwiftUI `.readMoreAction { isExpanded in ... }` 또는 UIKit `NSTextAttachment`(SF Symbols) 지원
- **자연스러운 타이포그래피**: 커스터마이징 가능한 `ellipsisText` (`텍스트.. 더보기..`) 및 `lineSpacing` 지원
- **탭 동작 & 링크 공존**: `.actionOnly` / `.entireView` 탭 모드 선택과 본문 내 `.link` URL 탭 우선 처리
- **RTL & BiDi 지원**: 아랍어, 히브리어 등 RTL 언어 자동 감지 및 양방향(BiDi) 텍스트 처리
- **접기 기능 (`readLessText`)**: 확장 후 다시 접을 수 있는 선택적 "접기" 텍스트와 부드러운 애니메이션
- **접근성 & Dynamic Type**: VoiceOver 액션(`accessibilityActivate` / 커스텀 액션) 및 시스템 글자 크기 변경 자동 대응
- **리스트 스크롤 성능**: 내장 트렁케이션 캐시, 배치 업데이트, `prepareForReuse()`로 부드러운 리스트 스크롤 제공
- **Interface Builder 지원**: `ReadMoreLabel`의 `@IBDesignable` 지원

## 🚀 설치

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

### 수동 설치

1. 저장소 다운로드
2. `Sources/ReadMoreLabel` 폴더(`Core/`, `UIKit/`, `SwiftUI/`)를 Xcode 프로젝트에 드래그

## 📖 사용법

### UIKit 기본 구현 (`ReadMoreLabel`)

```swift
import ReadMoreLabel

class ViewController: UIViewController {
    @IBOutlet weak var readMoreLabel: ReadMoreLabel!

    override func viewDidLoad() {
        super.viewDidLoad()

        // 기본 설정
        readMoreLabel.numberOfLines = 3
        readMoreLabel.lineSpacing = 4
        readMoreLabel.text = "여기에 긴 텍스트 내용을 입력하세요..."

        // "더보기" 및 선택적 "접기" 텍스트 커스터마이징
        let actionAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor.systemBlue,
            .font: UIFont.systemFont(ofSize: 16, weight: .medium)
        ]
        readMoreLabel.readMoreText = NSAttributedString(string: "더보기..", attributes: actionAttributes)
        readMoreLabel.readLessText = NSAttributedString(string: "접기", attributes: actionAttributes)

        // 말줄임표, 위치, 탭 영역 설정
        readMoreLabel.ellipsisText = NSAttributedString(string: "..")
        readMoreLabel.readMorePosition = .end      // .end(인라인) 또는 .newLine
        readMoreLabel.tapBehavior = .actionOnly    // .actionOnly 또는 .entireView

        // 확장 및 링크 이벤트를 위한 델리게이트 설정
        readMoreLabel.delegate = self
    }
}

extension ViewController: ReadMoreLabelDelegate {
    func readMoreLabel(_ label: ReadMoreLabel, didChangeExpandedState isExpanded: Bool) {
        print("레이블 확장됨: \(isExpanded)")

        UIView.animate(withDuration: 0.3) {
            self.view.layoutIfNeeded()
        }
    }

    func readMoreLabel(_ label: ReadMoreLabel, didTapLink url: URL) {
        UIApplication.shared.open(url)
    }
}
```

### UIKit 본문 URL 링크 공존 & SF Symbols 아이콘 첨부

```swift
// 1. 본문 내 .link URL과 .entireView 탭 / readLessText 공존
let attributed = NSMutableAttributedString(
    string: "자세한 문서는 GitHub 저장소에서 확인하세요. 나머지 긴 본문 텍스트가 여기에 이어집니다..."
)
let linkRange = (attributed.string as NSString).range(of: "GitHub 저장소")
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

// 2. readMoreText에 NSTextAttachment(SF Symbols) 아이콘 포함
let action = NSMutableAttributedString(
    string: "자세히 보기 ",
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

### UIKit 프로그래매틱 & 수동 제어

```swift
let readMoreLabel = ReadMoreLabel()
readMoreLabel.numberOfLines = 2
readMoreLabel.text = "긴 텍스트 내용..."
readMoreLabel.translatesAutoresizingMaskIntoConstraints = false

view.addSubview(readMoreLabel)
NSLayoutConstraint.activate([
    readMoreLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
    readMoreLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
    readMoreLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)
])

// 프로그래매틱 제어
readMoreLabel.expand()
readMoreLabel.collapse()
readMoreLabel.setExpanded(true)

if readMoreLabel.isExpanded { print("현재 확장됨") }
if readMoreLabel.isExpandable { print("텍스트가 잘렸으며 확장 가능함") }

// 자르기 비활성화 (일반 UILabel처럼 동작)
readMoreLabel.numberOfLines = 0
```

### SwiftUI 사용법 (`ReadMoreText`)

```swift
import ReadMoreLabel
import SwiftUI

struct ContentView: View {
    @State private var isExpanded = false

    var body: some View {
        // 1. 내부 상태 자동 관리
        ReadMoreText("여기에 긴 텍스트 내용을 입력하세요...")
            .collapsedLineLimit(3)
            .readMoreText("더보기..", color: .blue)
            .readLessText("접기", color: .blue)

        // 2. 외부 바인딩 + 줄 간격 + 전체 영역 탭 + 콜백
        ReadMoreText("여기에 긴 텍스트 내용을 입력하세요...", isExpanded: $isExpanded)
            .collapsedLineLimit(3)
            .lineSpacing(4)
            .readMoreText("더보기..", color: .blue)
            .readLessText("접기", color: .blue)
            .ellipsisText("..")
            .readMorePosition(.end)       // .end 또는 .newLine
            .tapBehavior(.entireView)     // .actionOnly 또는 .entireView
            .expandAnimation(.easeInOut(duration: 0.25))
            .onExpandedChange { expanded in print("확장:", expanded) }
            .onTruncationChange { truncated in print("잘림:", truncated) }

        // 3. 커스텀 @ViewBuilder 액션 버튼 (자동으로 .newLine 적용)
        ReadMoreText("여기에 긴 텍스트 내용을 입력하세요...")
            .collapsedLineLimit(3)
            .readMoreAction { isExpanded in
                Label(
                    isExpanded ? "접기" : "자세히 보기",
                    systemImage: isExpanded ? "chevron.up" : "chevron.down"
                )
                .font(.subheadline.weight(.semibold))
            }
    }
}
```

> `ReadMoreText`는 `AttributedString` 입력(`ReadMoreText(attributedString)`)도 지원하며 부분 스타일과 본문 내 `.link` URL을 그대로 보존합니다.

## 🎨 커스터마이징

### UIKit (`ReadMoreLabel`) 프로퍼티

| 프로퍼티 | 타입 | 설명 | 기본값 |
|----------|------|------|--------|
| `numberOfLines` | `Int` | 축소 시 표시할 줄 수 (`0` = 무제한) | `3` |
| `readMoreText` | `NSAttributedString` | 스타일링/아이콘 첨부 가능한 "더보기" 텍스트 | `"Read More.."` |
| `readLessText` | `NSAttributedString?` | 확장 시 표시할 선택적 "접기" 텍스트 | `nil` |
| `ellipsisText` | `NSAttributedString` | "더보기" 앞의 커스터마이징 가능한 말줄임표 텍스트 | `".."` |
| `readMorePosition` | `ReadMoreLabel.Position` | "더보기" 텍스트 위치 (`.end`, `.newLine`) | `.end` |
| `hitSlop` | `CGFloat` | "더보기"/"접기" 터치 영역 여유 패딩 (pt) | `8` |
| `tapBehavior` | `ReadMoreTapBehavior` | 탭 반응 영역 (`.actionOnly`, `.entireView`) | `.actionOnly` |
| `lineSpacing` | `CGFloat` | 줄 간격 (pt) | `0` |
| `onLinkTap` | `((URL) -> Void)?` | 본문 내 `.link` URL 탭 클로저 | `nil` |
| `isExpanded` | `Bool` | 현재 확장 상태 (읽기/쓰기) | `false` |
| `isExpandable` | `Bool` | 텍스트 확장 가능 여부 (읽기 전용) | `계산됨` |
| `delegate` | `ReadMoreLabelDelegate?` | 확장 및 링크 이벤트 델리게이트 | `nil` |

### UIKit 델리게이트 메서드

```swift
@MainActor
@objc public protocol ReadMoreLabelDelegate: AnyObject {
    @objc optional func readMoreLabel(_ label: ReadMoreLabel, didChangeExpandedState isExpanded: Bool)
    @objc optional func readMoreLabel(_ label: ReadMoreLabel, didTapLink url: URL)
}
```

### SwiftUI (`ReadMoreText`) 모디파이어

| 모디파이어 | 설명 | 기본값 |
|------------|------|--------|
| `.collapsedLineLimit(_:)` | 접힌 상태 최대 줄 수 (`0` = 무제한) | `3` |
| `.lineSpacing(_:)` | 줄 간격 (pt) | `0` |
| `.readMoreText(_:color:font:)` | "더보기" 텍스트 (`String` 또는 `AttributedString`) | `"Read More.."` |
| `.readLessText(_:color:font:)` | 선택적 "접기" 텍스트 (`nil`이면 접기 비활성화) | `nil` |
| `.ellipsisText(_:)` | "더보기" 앞 말줄임표 텍스트 | `".."` |
| `.readMorePosition(_:)` | `.end` (인라인) 또는 `.newLine` | `.end` |
| `.readMoreAction { isExpanded in ... }` | 커스텀 SwiftUI `@ViewBuilder` 액션 버튼 (`.newLine`) | `nil` |
| `.tapBehavior(_:)` | `.actionOnly` 또는 `.entireView` | `.actionOnly` |
| `.textStyle(_:weight:)` / `.textFont(_:)` | Dynamic Type 스타일 또는 고정 `UIFont` | `.body` |
| `.textColor(_:)` | 본문 기본 텍스트 색상 | `.label` |
| `.expandAnimation(_:)` | 펼침/접힘 애니메이션 (`nil`이면 비활성화) | `.easeInOut(duration: 0.25)` |
| `.onExpandedChange(_:)` | 확장 상태 변경 콜백 | `nil` |
| `.onTruncationChange(_:)` | 말줄임 발생 여부 변경 콜백 | `nil` |

## 🌐 RTL 언어 지원

ReadMoreLabel은 아랍어 및 히브리어와 같은 오른쪽에서 왼쪽으로 쓰는 언어를 포괄적으로 지원합니다:

```swift
// 아랍어 RTL 설정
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

- **자동 RTL 감지**: `semanticContentAttribute`, `effectiveUserInterfaceLayoutDirection`, SwiftUI `\.layoutDirection` 자동 감지
- **RTL 인식 텍스트 자르기 & BiDi**: 적절한 유니코드 방향 마커로 양방향 텍스트 정확히 처리
- **터치 영역 보존**: RTL 레이아웃에서도 정확한 터치 감지 유지

## 🔧 고급 사용법

### `UITableView` / `UICollectionView`와 통합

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

### 모범 사례

1. **Auto Layout**: 정확한 폭 측정을 위해 Auto Layout 제약 조건(또는 명시적 `bounds`/`preferredMaxLayoutWidth`) 사용
2. **셀 재사용**: `UITableViewCell` / `UICollectionViewCell`의 `prepareForReuse()`에서 `readMoreLabel.prepareForReuse()` 호출
3. **접근성**: VoiceOver 액션과 Dynamic Type 업데이트 자동 지원
4. **메인 액터 격리**: `ReadMoreLabel`과 `ReadMoreText`는 Swift 6 엄격한 동시성을 위해 `@MainActor`로 격리됨

## 🛠 요구사항

- iOS 16.0+
- Swift 6.0+
- Xcode 16.0+

## 💡 Swift 버전 호환성

ReadMoreLabel은 **Swift 6.0 (`swift-tools-version: 6.0`, Swift 6 language mode)** 을 기준으로 엄격한 동시성(Strict Concurrency) 검사를 통과하도록 작성되었습니다.

- **Swift 5.x / 6.x 앱 호환**: Xcode 16+ 환경의 Swift 5 및 Swift 6 앱 모두에서 문제없이 임포트하여 사용할 수 있습니다.
- **최소 배포 타겟**: iOS 16.0+ (TextKit 2, SwiftUI `onGeometryChange` 지원)

## 📄 라이센스

ReadMoreLabel은 MIT 라이센스 하에 제공됩니다. 자세한 내용은 [LICENSE](LICENSE) 파일을 참조하세요.

## 🤝 기여

ReadMoreLabel은 **Git Flow** 워크플로우를 따릅니다:

1. 저장소 포크
2. `develop`에서 기능 브랜치 생성 (`git checkout develop && git checkout -b feature/amazing-feature`)
3. 단위 테스트를 추가하고 `swiftlint lint --strict` 0 violations 확인
4. Conventional Commits 형식으로 커밋 (`feat:`, `fix:`, `docs:`, `refactor:`, `test:`)
5. 브랜치에 푸시 (`git push origin feature/amazing-feature`)
6. `develop` 브랜치를 대상으로 Pull Request 열기

## 📞 지원

- 버그 신고나 기능 요청은 이슈를 생성해 주세요
- 새 이슈를 생성하기 전에 기존 이슈를 확인해 주세요
- 버그 신고 시 상세한 재현 단계를 제공해 주세요

## 🙏 감사의 말

iOS 개발 커뮤니티를 위해 **AI 페어 프로그래밍**으로 ❤️를 담아 제작되었습니다.

---

**Swift & AI로 제작됨** 🚀
