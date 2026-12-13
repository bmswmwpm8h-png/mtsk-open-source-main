import Foundation

extension SearchBookItem {
    /// 把搜索结果里的字符串换成原生连续 UTF-8，再交给主线程去重/比较/列表渲染。
    ///
    /// iOS 15/16 上 `JSONDecoder` 解出的字符串是惰性桥接的 `NSString`：之后任何比较、哈希、
    /// 规范化都会逐字符走 `CFStringGetCharacterAtIndex`。搜索时主线程要对结果列表反复做
    /// 去重（`SearchResultDeduplicator`）、相等判断（`SearchBookItem.==` 的十几个字段）和
    /// SwiftUI 列表 diff（AttributeGraph），即使只有几十条结果也能把老机型主线程卡到 watchdog
    /// 以 `0x8BADF00D` 杀掉；iOS 17 起 `JSONDecoder` 直接产出原生字符串所以不复现。
    /// 这里在后台聚合点一次性批量转换，后续所有比较都按原生字节走（与目录的
    /// `ChapterItem.withNativeStrings` 同一套修复模式）。
    static func withNativeStrings(_ items: [SearchBookItem]) -> [SearchBookItem] {
        guard !items.isEmpty else { return items }
        var pool = NativeStringPool()
        return items.map { $0.nativeStringNormalized(using: &pool) }
    }

    /// 单条归一化。详情页 ViewModel 在 init 兜底调用：无论 item 来自搜索 / 发现 / 书架哪个入口，
    /// 都先转成原生连续 UTF-8。否则 iOS 15/16 上 `displayDetail` 每次 body 求值都会在
    /// `makeContiguousUTF8` 里逐字符遍历长 foreign 字段（desc），把主线程卡死。
    func withNativeStrings() -> SearchBookItem {
        var pool = NativeStringPool()
        return nativeStringNormalized(using: &pool)
    }

    private func nativeStringNormalized(using pool: inout NativeStringPool) -> SearchBookItem {
        SearchBookItem(
            sourceID: pool.shared(sourceID),
            sourceName: pool.shared(sourceName),
            sourceType: sourceType.map { pool.shared($0) },
            weight: weight,
            bookName: pool.shared(bookName),
            author: author.map { pool.shared($0) },
            detailUrl: pool.shared(detailUrl),
            detailRequestUrl: detailRequestUrl.map { pool.shared($0) },
            url: url.map { pool.shared($0) },
            cover: cover.map { pool.shared($0) },
            desc: desc.map { pool.shared($0) },
            category: category.map { pool.shared($0) },
            status: status.map { pool.shared($0) },
            lastChapterTitle: lastChapterTitle.map { pool.shared($0) },
            wordCount: wordCount.map { pool.shared($0) },
            origins: origins.map { pool.shared($0) },
            infoHtml: infoHtml.map { pool.shared($0) }
        )
    }
}

/// 按原始 UTF-8 字节去重的字符串池，与 `ChapterItem+NativeStrings` 的实现一致：
/// 只改存储表示，不改内容，Unicode 规范等价但字节不同的文本仍分开保存。
private struct NativeStringPool {
    private struct Key: Hashable {
        let text: String

        static func == (lhs: Key, rhs: Key) -> Bool {
            var left = lhs.text
            var right = rhs.text
            return left.withUTF8 { l in
                right.withUTF8 { r in
                    l.count == r.count && (l.isEmpty || memcmp(l.baseAddress!, r.baseAddress!, l.count) == 0)
                }
            }
        }

        func hash(into hasher: inout Hasher) {
            var native = text
            native.withUTF8 { hasher.combine(bytes: UnsafeRawBufferPointer($0)) }
        }
    }

    private var storage: [Key: String] = [:]

    static func native(_ text: String) -> String {
        var native = text
        native.makeContiguousUTF8()
        return native
    }

    mutating func shared(_ text: String) -> String {
        let key = Key(text: Self.native(text))
        if let existing = storage[key] { return existing }
        storage[key] = key.text
        return key.text
    }
}
