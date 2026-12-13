//
//  MTSKBatteryIndicatorView.swift
//  mtsk
//
//  页脚电池图标。与 SwiftUI 外层状态栏的 batteryIndicator 保持同一视觉规格：
//  18×8 圆角外框 + 内填充 + 1.5×4 电极。阅读内核需要自己画一份，才能在分页模式
//  下让「显示电池」（图标）与「显示电池电量」（百分比）成为两个独立开关。
//

import UIKit

final class MTSKBatteryIndicatorView: UIView {
    /// 与 SwiftUI 版本一致的图标尺寸（含电极）。
    static let indicatorSize = CGSize(width: 20, height: 8)

    private enum Metrics {
        static let bodySize = CGSize(width: 18, height: 8)
        static let bodyCornerRadius: CGFloat = 1.5
        static let borderWidth: CGFloat = 0.8
        static let fillInset: CGFloat = 1
        static let fillCornerRadius: CGFloat = 0.8
        static let nubSize = CGSize(width: 1.5, height: 4)
        static let nubSpacing: CGFloat = 0.5
    }

    /// 0...1。负值（电量未知）按 0 处理。
    var level: Float = 0 {
        didSet {
            guard oldValue != level else { return }
            setNeedsLayout()
        }
    }

    var tint: UIColor = .secondaryLabel {
        didSet { applyTint() }
    }

    private let bodyView = UIView()
    private let fillView = UIView()
    private let nubView = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupUI()
    }

    override var intrinsicContentSize: CGSize {
        Self.indicatorSize
    }

    private func setupUI() {
        isAccessibilityElement = false
        isUserInteractionEnabled = false
        backgroundColor = .clear

        bodyView.layer.cornerRadius = Metrics.bodyCornerRadius
        bodyView.layer.borderWidth = Metrics.borderWidth
        bodyView.backgroundColor = .clear
        addSubview(bodyView)

        fillView.layer.cornerRadius = Metrics.fillCornerRadius
        bodyView.addSubview(fillView)

        nubView.layer.cornerRadius = 0.5
        addSubview(nubView)

        applyTint()
    }

    private func applyTint() {
        bodyView.layer.borderColor = tint.cgColor
        fillView.backgroundColor = tint
        nubView.backgroundColor = tint
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        bodyView.frame = CGRect(origin: .zero, size: Metrics.bodySize)
        nubView.frame = CGRect(
            x: Metrics.bodySize.width + Metrics.nubSpacing,
            y: (Metrics.bodySize.height - Metrics.nubSize.height) / 2,
            width: Metrics.nubSize.width,
            height: Metrics.nubSize.height
        )

        let clamped = max(0, min(1, level))
        let availableWidth = Metrics.bodySize.width - Metrics.fillInset * 2
        // 与 SwiftUI 版本一致：最低保留 1.5pt 填充，避免低电量时图标看起来是空的。
        let fillWidth = max(1.5, availableWidth * CGFloat(clamped))
        fillView.frame = CGRect(
            x: Metrics.fillInset,
            y: Metrics.fillInset,
            width: fillWidth,
            height: Metrics.bodySize.height - Metrics.fillInset * 2
        )
    }
}
