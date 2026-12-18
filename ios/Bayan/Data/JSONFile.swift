import Foundation
import os

/// One Codable value kept in Application Support, where the system never purges
/// it and backups include it.
struct JSONFile<Value: Codable> {
    let name: String

    private var url: URL { URL.applicationSupportDirectory.appending(path: name) }

    var exists: Bool { FileManager.default.fileExists(atPath: url.path) }

    func load() -> Value? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }

    func save(_ value: Value) {
        do {
            try FileManager.default.createDirectory(
                at: .applicationSupportDirectory, withIntermediateDirectories: true
            )
            try JSONEncoder().encode(value).write(to: url, options: .atomic)
        } catch {
            Logger(subsystem: "org.quranwaqf", category: "storage")
                .error("saving \(name, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
