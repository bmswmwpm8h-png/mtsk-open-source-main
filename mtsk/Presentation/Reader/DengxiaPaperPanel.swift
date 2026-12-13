import SwiftUI

/// 灯下阅读器的「背景」面板：纸张 / 纯色 / 我的图片三栏，每格是一张 3:4 小纸样，
/// 中间一个「文」字用这张纸配套的正文颜色写，选中的描一圈陶土色。
struct DengxiaPaperPanel: View {
    let selected: ReaderThemeOption
    let papers: [ReaderThemeOption]
    let plain: [ReaderThemeOption]
    let imported: [ReaderThemeOption]
    let onSelect: (ReaderThemeOption) -> Void
    let onImport: () -> Void

    enum Tab: String, CaseIterable, Identifiable {
        case paper = "纸张", plain = "纯色", mine = "我的图片"
        var id: String { rawValue }
    }

    @State private var tab: Tab?

    private var currentTab: Tab {
        if let tab { return tab }
        if imported.contains(where: { $0.id == selected.id }) { return .mine }
        if plain.contains(where: { $0.id == selected.id }) { return .plain }
        return .paper
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 4)

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 0) {
                ForEach(Tab.allCases) { item in
                    let on = item == currentTab
                    Button { tab = item } label: {
                        Text(item.rawValue)
                            .appChromeFont(size: 13, weight: on ? .medium : .regular)
                            .foregroundStyle(ReadingChromeStyle.onChrome(on ? 1 : 0.55))
                            .frame(maxWidth: .infinity, minHeight: 30)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(on ? ReadingChromeStyle.onChrome(0.1) : .clear))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(3)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(ReadingChromeStyle.onChrome(0.05)))

            ScrollView(showsIndicators: false) {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(options) { option in
                        swatch(option)
                    }
                    if currentTab == .mine {
                        addTile
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .accessibilityIdentifier("reader.dengxia.paperPanel")
    }

    private var options: [ReaderThemeOption] {
        switch currentTab {
        case .paper: return papers
        case .plain: return plain
        case .mine: return imported
        }
    }

    private func swatch(_ option: ReaderThemeOption) -> some View {
        let on = option.id == selected.id
        return Button { onSelect(option) } label: {
            VStack(spacing: 6) {
                ZStack {
                    option.fallbackBackgroundColor
                    ReaderThemeTextureView(theme: option, isThumbnail: true)
                        .opacity(option.effectiveImageOpacity)
                    Text("文")
                        .dengxiaChromeSerif(size: 20, bold: true)
                        .foregroundStyle(option.textColor)
                }
                .aspectRatio(3 / 4, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.black.opacity(0.1), lineWidth: 0.5))
                .padding(2.5)
                .overlay(alignment: .topLeading) {
                    ReaderWallpaperBadge(isRequired: option.requiresProWallpaper)
                }
                .overlay(RoundedRectangle(cornerRadius: 12.5, style: .continuous)
                    .strokeBorder(on ? InkPaper.accent : .clear, lineWidth: 2))
                .overlay(alignment: .topTrailing) {
                    if on {
                        Image(systemName: "checkmark")
                            .appChromeFont(size: 9, weight: .heavy)
                            .foregroundStyle(.white)
                            .frame(width: 18, height: 18)
                            .background(Circle().fill(InkPaper.accent))
                            .offset(x: -6, y: 6)
                    }
                }
                Text(option.title)
                    .appChromeFont(size: 12, weight: on ? .semibold : .regular)
                    .foregroundStyle(ReadingChromeStyle.onChrome(on ? 1 : 0.66))
                    .lineLimit(1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(option.title)背景")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var addTile: some View {
        Button(action: onImport) {
            VStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(ReadingChromeStyle.onChrome(0.25), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .aspectRatio(3 / 4, contentMode: .fit)
                    .overlay(Image(systemName: "plus").font(.system(size: 18, weight: .light))
                        .foregroundStyle(ReadingChromeStyle.onChrome(0.6)))
                    .padding(2.5)
                    .overlay(alignment: .topLeading) { ReaderWallpaperBadge() }
                Text("添加").appChromeFont(size: 12).foregroundStyle(ReadingChromeStyle.onChrome(0.66))
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("添加背景图片")
    }
}
