import Foundation

extension BookDetailModel {
    /// 把详情页模型的字符串换成原生连续 UTF-8 再交给 SwiftUI 渲染。
    ///
    /// 与 `SearchBookItem.withNativeStrings` 同一根因：iOS 15/16 的 `JSONDecoder` 解出的是
    /// 惰性桥接 `NSString`，详情页的 `desc` / `infoHtml` / `tocHtml` 往往是大段文本，
    /// SwiftUI 布局时逐字符走 `CFStringGetCharacterAtIndex`，主线程会被卡住数秒
    /// （诊断栈里的 `String.components(separatedBy:)` + `CFStringCreateWithCharactersNoCopy`）。
    /// 只改存储表示，不改内容。
    func withNativeStrings() -> BookDetailModel {
        BookDetailModel(
            sourceID: Self.native(sourceID),
            sourceName: Self.native(sourceName),
            title: Self.native(title),
            bookName: bookName.map(Self.native),
            author: author.map(Self.native),
            cover: cover.map(Self.native),
            desc: desc.map(Self.native),
            category: category.map(Self.native),
            status: status.map(Self.native),
            lastChapterTitle: lastChapterTitle.map(Self.native),
            updateTime: updateTime.map(Self.native),
            chapterListUrl: chapterListUrl.map(Self.native),
            url: url.map(Self.native),
            infoHtml: infoHtml.map(Self.native),
            tocHtml: tocHtml.map(Self.native)
        )
    }

    private static func native(_ text: String) -> String {
        var native = text
        native.makeContiguousUTF8()
        return native
    }
}
