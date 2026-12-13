import SwiftUI
import UIKit

struct ReaderPageInfoPreview: View {
    @ObservedObject var preferences: ReaderPreferencesStore
    let theme: ReaderThemeOption
    let viewportInsets: EdgeInsets

    var body: some View {
        Canvas { context, size in
            let reference = UIScreen.main.bounds.size
            let scale = min(size.width / max(reference.width, 1), size.height / max(reference.height, 1))
            let width = reference.width * scale
            let offsetX = (size.width - width) / 2
            let transform = CGAffineTransform(scaleX: scale, y: scale).concatenating(.init(translationX: offsetX, y: 0))
            let page = CGRect(origin: .zero, size: reference).applying(transform)
            let visibility = ReaderPageInfoVisibility(
                showChapterTitle: preferences.showChapterTitle, showChapterProgress: preferences.showChapterProgress,
                showBookProgress: preferences.showBookProgress, showTime: preferences.showTime,
                showBattery: preferences.showBatteryView, showBatteryLevel: preferences.showBatteryLabel,
                headerStyle: .init(fontSize: preferences.headerFontSize, fontWeight: preferences.headerFontWeight)
            )
            let layout = ReaderViewportLayout(
                bounds: CGRect(origin: .zero, size: reference),
                safeAreaInsets: UIEdgeInsets(top: viewportInsets.top, left: viewportInsets.leading,
                                            bottom: viewportInsets.bottom, right: viewportInsets.trailing),
                horizontalPadding: preferences.horizontalPadding, topMargin: preferences.topMargin,
                bottomMargin: preferences.bottomMargin,
                widgetInsets: .init(left: preferences.widgetLeft, right: preferences.widgetRight,
                                    bottom: preferences.widgetBottom, titleLeft: preferences.widgetTitleLeft,
                                    titleTop: preferences.widgetTitleTop),
                visibility: visibility, allowsDoubleColumn: preferences.iPadDoubleCol, fontSize: preferences.fontSize,
                isScroll: preferences.turnPageType == 3
            )
            var clipped = context
            let outline = Path(roundedRect: page, cornerRadius: 5)
            clipped.clip(to: outline)
            clipped.fill(outline, with: .color(theme.fallbackBackgroundColor))

            let body = layout.body.applying(transform)
            let lineHeight = max(4, preferences.fontSize * scale * 1.45)
            for index in 0..<min(12, Int(body.height / lineHeight)) {
                let line = CGRect(x: body.minX, y: body.minY + CGFloat(index) * lineHeight,
                                  width: index % 4 == 3 ? body.width * 0.58 : body.width, height: 2)
                clipped.fill(Path(roundedRect: line, cornerRadius: 1), with: .color(theme.textColor.opacity(0.25)))
            }

            if visibility.showChapterTitle {
                let title = layout.title.applying(transform)
                clipped.draw(Text("章节标题").font(.system(size: max(6, visibility.headerStyle.fontSize * scale)))
                    .foregroundColor(theme.textColor), at: CGPoint(x: title.minX, y: title.midY), anchor: .leading)
            }
            let footer = layout.footer.applying(transform)
            let font = Font.system(size: 6)
            if visibility.showsFooterLeadingItems {
                let fields = [
                    visibility.showTime ? "09:41" : nil,
                    visibility.showBattery ? String(localized: "电池") : nil,
                    visibility.showBatteryLevel ? "80%" : nil
                ].compactMap { $0 }
                clipped.draw(Text(fields.joined(separator: " ")).font(font).foregroundColor(theme.subTextColor),
                             at: CGPoint(x: footer.minX, y: footer.midY), anchor: .leading)
            }
            let progress = [
                visibility.showChapterProgress ? "12/30" : nil,
                visibility.showBookProgress ? "40%" : nil
            ].compactMap { $0 }
            if !progress.isEmpty {
                clipped.draw(Text(progress.joined(separator: " ")).font(font).foregroundColor(theme.subTextColor),
                             at: CGPoint(x: footer.maxX, y: footer.midY), anchor: .trailing)
            }
            context.stroke(outline, with: .color(ReadingChromeStyle.hairline), lineWidth: 1)
        }
        .frame(height: 158)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("页眉页脚预览")
        .accessibilityValue(Text("页眉 \(Int(preferences.widgetTitleTop))，页脚 \(Int(preferences.widgetBottom))"))
        .accessibilityIdentifier("reader.pageInfo.preview")
    }
}
