import CryptoKit
import Foundation

/// Brings over what a reader saved in the previous (React Native) version of the
/// app, which shares this app's bundle identifier and therefore its container:
/// bookmarks and preferences from its SQLite file, the khatmah from AsyncStorage.
///
/// Runs once, before the stores are created. The old files are left untouched.
enum LegacyImport {
    private static let doneKey = "legacy_import_done"

    @MainActor
    static func runIfNeeded(settings: AppSettings, defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: doneKey) else { return }
        importDatabase(into: settings)
        importKhatmah()
        // Decoded page fonts of the old version; this one reads them in place.
        try? FileManager.default.removeItem(at: .cachesDirectory.appending(path: "qcf-fonts"))
        defaults.set(true, forKey: doneKey)
    }

    @MainActor
    private static func importDatabase(into settings: AppSettings) {
        let url = URL.documentsDirectory.appending(path: "SQLite/quran-search.db")
        guard FileManager.default.fileExists(atPath: url.path),
              let database = try? SQLiteDatabase(url: url, immutable: false) else { return }

        if !BookmarkStore.file.exists {
            let rows = try? database.query(
                "SELECT verse_key, page_number, created_at FROM bookmarks ORDER BY created_at DESC"
            ) { row -> Bookmark? in
                guard let verse = VerseKey(row.text(0)) else { return nil }
                return Bookmark(
                    verse: verse,
                    // Early versions stored some verses one page off.
                    page: ContentStore.shared.pageNumber(of: verse) ?? QuranIndex.clampPage(row.int(1)),
                    createdAt: Date(timeIntervalSince1970: Double(row.int(2)) / 1000)
                )
            }
            if let bookmarks = rows?.compactMap({ $0 }), !bookmarks.isEmpty { BookmarkStore.file.save(bookmarks) }
        }

        let pairs = (try? database.query("SELECT key, value FROM app_state") { ($0.text(0), $0.text(1)) }) ?? []
        let values = Dictionary(pairs, uniquingKeysWith: { _, last in last })
        if let page = values["last_page"].flatMap(Int.init) { settings.lastPage = QuranIndex.clampPage(page) }
        if let reciter = values["selected_reciter"] { settings.reciter = .find(reciter) }
        if let theme = values["reader_container_theme"].flatMap(ReadingTheme.init) { settings.theme = theme }
        if let speed = values["landscape_auto_scroll_speed"].flatMap(AutoScrollSpeed.init) {
            settings.scrollSpeed = speed
        }
    }

    @MainActor
    private static func importKhatmah() {
        guard !KhatmahStore.file.exists,
              let json = asyncStorageValue(forKey: "@quranapp/khatmah-state"),
              let state = try? JSONDecoder().decode(KhatmahState.self, from: Data(json.utf8)) else { return }
        KhatmahStore.file.save(state)
    }

    /// AsyncStorage keeps short values inside its manifest and longer ones in a
    /// file named after the MD5 of the key.
    private static func asyncStorageValue(forKey key: String) -> String? {
        guard let bundleID = Bundle.main.bundleIdentifier else { return nil }
        let folder = URL.applicationSupportDirectory.appending(path: "\(bundleID)/RCTAsyncLocalStorage_V1")
        guard let data = try? Data(contentsOf: folder.appending(path: "manifest.json")),
              let manifest = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entry = manifest[key] else { return nil }
        if let inline = entry as? String { return inline }
        let name = Insecure.MD5.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return try? String(contentsOf: folder.appending(path: name), encoding: .utf8)
    }
}
