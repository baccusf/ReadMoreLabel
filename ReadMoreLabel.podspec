Pod::Spec.new do |spec|
  spec.name         = "ReadMoreLabel"
  spec.version      = "1.0.0"
  spec.summary      = "An expandable UILabel and SwiftUI ReadMoreText with read more/less functionality using TextKit 2"
  spec.description  = <<-DESC
    ReadMoreLabel provides both a UIKit UILabel subclass (ReadMoreLabel) and a native SwiftUI view (ReadMoreText)
    that share a TextKit 2 truncation engine for expandable/collapsible text.

    Features:
    - UIKit ReadMoreLabel and SwiftUI ReadMoreText sharing a TextKit 2 core engine
    - Customizable "read more", optional "read less", ellipsis, lineSpacing, and tapBehavior (.actionOnly / .entireView)
    - Inline (.end), new-line (.newLine), SwiftUI custom @ViewBuilder actions (.readMoreAction), and UIKit NSTextAttachment icon support
    - Embedded .link URL coexistence with Read More / Read Less actions
    - Full RTL / BiDi, composed emoji, VoiceOver, and Dynamic Type support
    - Built-in truncation caching and coalesced layout updates for smooth list scrolling
    - Interface Builder support with @IBDesignable
    DESC

  spec.homepage     = "https://github.com/baccusf/ReadMoreLabel"
  spec.license      = { :type => "MIT", :file => "LICENSE" }
  spec.author       = { "SeungHo Choi" => "baccusf@gmail.com" }

  spec.platform     = :ios, "16.0"
  spec.ios.deployment_target = "16.0"

  spec.source       = { :git => "https://github.com/baccusf/ReadMoreLabel.git", :tag => "#{spec.version}" }
  spec.source_files = "Sources/ReadMoreLabel/**/*.{swift}"

  spec.frameworks   = "UIKit", "SwiftUI"
  spec.requires_arc = true
  spec.swift_versions = ["5.9", "6.0"]
end