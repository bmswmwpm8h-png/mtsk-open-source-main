import Foundation

enum ReaderBookmarkController {
    static func makeEntry(
        bookID: String,
        bookTitle: String,
        chapterURL: String,
        chapterTitle: String,
        pageIndex: Int
    ) -> BookmarkEntry {
        BookmarkEntry(
            bookID: bookID,
            bookTitle: bookTitle,
            chapterURL: chapterURL,
            chapterTitle: chapterTitle,
            pageIndex: pageIndex,
            createdAt: Date(),
            updatedAt: Date()
        )
    }
}
