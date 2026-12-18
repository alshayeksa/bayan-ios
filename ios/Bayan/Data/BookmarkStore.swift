import Foundation
import Observation

struct Bookmark: Codable, Identifiable, Hashable {
    let verse: VerseKey
    let page: Int
    let createdAt: Date
    var id: VerseKey { verse }
    var reference: VerseReference { VerseReference(verse: verse, page: page) }
}

@MainActor
@Observable
final class BookmarkStore {
    static let file = JSONFile<[Bookmark]>(name: "bookmarks.json")

    /// Newest first.
    private(set) var items: [Bookmark]

    init() { items = Self.file.load() ?? [] }

    func contains(_ verse: VerseKey) -> Bool { items.contains { $0.verse == verse } }

    func add(_ reference: VerseReference) {
        items.removeAll { $0.verse == reference.verse }
        items.insert(Bookmark(verse: reference.verse, page: reference.page, createdAt: Date()), at: 0)
        Self.file.save(items)
    }

    func remove(_ verse: VerseKey) {
        items.removeAll { $0.verse == verse }
        Self.file.save(items)
    }
}
