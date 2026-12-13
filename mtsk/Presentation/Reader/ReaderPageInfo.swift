//
//  ReaderPageInfo.swift
//  mtsk
//
//  页内信息（章节标题 / 章节页进度 / 全书百分比 / 时间 / 电池 / 电量）的唯一可见性契约。
//
//  背景：这套开关此前只接到 SwiftUI 外层的 compactStatusOverlay，UIKit 阅读内核
//  （MTSKReadPageViewController）自己又无条件画了一套标题/时间/电池/页数/百分比，
//  于是分页模式下两套页内信息同时渲染。这里把可见性收敛成一份配置，由 SwiftUI
//  表层一路传到阅读内核，两个渲染层共用同一份真相。
//

import Foundation
import UIKit

/// 页眉字号与字重独立于章首大标题；共享给布局和实际绘制。
public struct ReaderPageHeaderStyle: Equatable, Sendable {
    public static let fontSizeRange: ClosedRange<Double> = 10...24
    public static let fontWeightRange: ClosedRange<Double> = -3...5
    public let fontSize: Double
    public let fontWeight: Double

    public init(fontSize: Double = 12, fontWeight: Double = 0) {
        self.fontSize = fontSize.isFinite ? min(max(fontSize, 10), 24) : 12
        self.fontWeight = fontWeight.isFinite ? min(max(fontWeight, -3), 5) : 0
    }

    public var font: UIFont {
        .systemFont(ofSize: fontSize, weight: ReaderFontWeightResolver.uiFontWeight(for: fontWeight))
    }

    var height: CGFloat { max(ReaderPageLayout.titleHeight, ceil(font.lineHeight)) }
}

/// 页内信息可见性。六个开关与「设置 → 页内信息」一一对应。
public struct ReaderPageInfoVisibility: Equatable, Sendable {
    public var showChapterTitle: Bool
    public var showChapterProgress: Bool
    public var showBookProgress: Bool
    public var showTime: Bool
    public var showBattery: Bool
    public var showBatteryLevel: Bool
    public var headerStyle: ReaderPageHeaderStyle

    public init(
        showChapterTitle: Bool = true,
        showChapterProgress: Bool = true,
        showBookProgress: Bool = true,
        showTime: Bool = true,
        showBattery: Bool = true,
        showBatteryLevel: Bool = true,
        headerStyle: ReaderPageHeaderStyle = ReaderPageHeaderStyle()
    ) {
        self.showChapterTitle = showChapterTitle
        self.showChapterProgress = showChapterProgress
        self.showBookProgress = showBookProgress
        self.showTime = showTime
        self.showBattery = showBattery
        self.showBatteryLevel = showBatteryLevel
        self.headerStyle = headerStyle
    }

    /// 页脚左侧（时间 / 电池图标 / 电量）是否有任何一项要显示。
    public var showsFooterLeadingItems: Bool {
        showTime || showBattery || showBatteryLevel
    }

    /// 页脚右侧（章节页进度 / 全书百分比）是否有任何一项要显示。
    public var showsFooterProgress: Bool {
        showChapterProgress || showBookProgress
    }

    /// 页脚整体是否有内容。全关时整个 footer 不占位、不渲染。
    public var showsFooter: Bool {
        showsFooterLeadingItems || showsFooterProgress
    }
}

/// 页内挂件的位置契约。
///
/// 五个值与「排版 → 挂件边距」一一对应，非负值为**相对页面边缘的绝对距离**。
/// 纵向负值表示从安全基准向页面边缘移动（页眉上移、页脚下移），不改变旧非负值的位置。
/// 与 `topMargin` / `bottomMargin`（正文留白）是两套独立设置——香色闺阁的
/// `plist_paibanKeyInfo.plist` 把它们列为各自可调的项（下边距/左边距/右边距/
/// 标题左边距/标题上边距）。因此页脚位置不能由 `bottomMargin` 推导：
/// Phone 预设两者恰好接近，iPad 预设（bottomMargin 60 / widgetBottom 16）会差 26pt。
public struct ReaderPageWidgetInsets: Equatable, Sendable {
    /// 页脚左边距。
    public var left: CGFloat
    /// 页脚右边距。
    public var right: CGFloat
    /// 页脚底边距；负值从安全基准向下移动。
    public var bottom: CGFloat
    /// 顶部章节标题左边距。
    public var titleLeft: CGFloat
    /// 顶部章节标题上边距；负值从安全基准向上移动。
    public var titleTop: CGFloat

    public init(
        left: CGFloat = 20,
        right: CGFloat = 20,
        bottom: CGFloat = 13,
        titleLeft: CGFloat = 20,
        titleTop: CGFloat = 20
    ) {
        self.left = left
        self.right = right
        self.bottom = bottom
        self.titleLeft = titleLeft
        self.titleTop = titleTop
    }
}

/// Shared dimensions for the chapter title and its separation from the body.
enum ReaderPageLayout {
    static let titleHeight: CGFloat = 16
    static let titleToBodySpacing: CGFloat = 8
}

/// 页内信息里随时间变化的部分：时钟与电量。
///
/// 由 SwiftUI 表层作为唯一来源下发——阅读内核不再自己起 timer，也不再自己读
/// `UIDevice`，否则两套刷新机制会同时存在，且内核拿不到
/// `batteryLevelDidChangeNotification`。
public struct ReaderPageInfoSnapshot: Equatable, Sendable {
    /// 已格式化的时间文案，例："15:53"。
    public var clockText: String
    /// 电量 0...1；`nil` 表示未知（模拟器、或监控尚未生效）。未知时不渲染电池
    /// 图标与百分比——显示一个假的 0% 比不显示更容易误导。
    public var batteryLevel: Float?

    public init(clockText: String, batteryLevel: Float?) {
        self.clockText = clockText
        self.batteryLevel = batteryLevel
    }
}

/// 页内信息的归属层。
///
/// 分页 / 仿真 / 上下平移模式由 UIKit 阅读页负责页内信息——标题与页脚挂在纸张上，
/// 翻页时随纸一起运动；连续滚动模式的固定页眉、页脚由 SwiftUI 外层接管。
/// 两者互斥，避免同一份信息被渲染两遍。
enum ReaderPageInfoOwner {
    /// 连续滚动模式（turnPageType == 3）的固定页眉、页脚由 SwiftUI 接管。
    static func usesSwiftUIStatusOverlay(turnPageType: Int) -> Bool {
        turnPageType == 3
    }

    /// 分页模式（0: 左右平移 / 1: 仿真 / 2: 上下平移）由 UIKit 阅读页负责。
    static func usesUIKitPageChrome(turnPageType: Int) -> Bool {
        !usesSwiftUIStatusOverlay(turnPageType: turnPageType)
    }
}

/// 页内信息文案合成。抽成纯函数以便单测覆盖开关组合。
enum ReaderPageInfoText {
    /// 章节页进度与全书进度之间的分隔符。
    static let separator = " · "

    /// 页脚右侧进度文案。
    ///
    /// 两个开关都关闭时返回空串——这里**不做任何兜底回退**。此前
    /// `progressDisplayText` 在空串时强制回落成 `chapterPageProgressText`，
    /// 导致「显示章节页进度」关掉后页数依然出现。
    static func progress(
        chapterPageText: String,
        bookProgressText: String,
        visibility: ReaderPageInfoVisibility
    ) -> String {
        var parts: [String] = []
        if visibility.showChapterProgress, !chapterPageText.isEmpty {
            parts.append(chapterPageText)
        }
        if visibility.showBookProgress, !bookProgressText.isEmpty {
            parts.append(bookProgressText)
        }
        return parts.joined(separator: separator)
    }

    /// 章节页进度文案，例："6/32"。
    static func chapterPage(pageIndex: Int, totalPages: Int) -> String {
        "\(max(pageIndex + 1, 1))/\(max(totalPages, 1))"
    }

    /// 电量文案，例："86%"。
    static func batteryLevel(_ level: Float) -> String {
        "\(Int(max(0, min(1, level)) * 100))%"
    }

    /// 全书百分比文案，例："83.7%"。
    ///
    /// 只按「这一页自己」的坐标算：所在章节 + 章内页序 + 本章总页数 + 全书章节数。
    /// 不能改成传一个「当前页格式化好的字符串」——阅读容器会为转场预加载目标页，
    /// 那串值还停留在源页，于是正在翻出来的那一页上「7/32」配的是上一页的百分比
    /// （跨章翻页时差异尤其明显）。按各自的 page model 计算，预加载页与相邻章页
    /// 天然正确。
    static func bookProgress(
        chapterIndex: Int,
        pageIndex: Int,
        totalPages: Int,
        chapterCount: Int
    ) -> String {
        let completedChapters = Double(max(chapterIndex, 0))
        let currentChapterRatio = Double(max(pageIndex + 1, 1)) / Double(max(totalPages, 1))
        let ratio = (completedChapters + currentChapterRatio) / Double(max(chapterCount, 1))
        return ratio.formatted(.percent.precision(.fractionLength(1)))
    }

    /// 时间文案，例："15:53"。与 SwiftUI 外层状态栏保持同一格式。
    ///
    /// 格式固定、只在主线程使用，因此复用同一个 formatter——它现在会被 SwiftUI
    /// 每次 body 求值读到（构造下发快照），不适合每次现建一个。
    private static let clockFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    static func clock(_ date: Date) -> String {
        clockFormatter.string(from: date)
    }
}
