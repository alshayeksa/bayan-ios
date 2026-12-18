import Foundation
import SQLite3

/// A thin, throwing wrapper over SQLite. Connections are opened in serialized
/// mode, so one instance may be used from several threads.
final class SQLiteDatabase {
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    enum Value {
        case int(Int)
        case text(String)
    }

    struct Row {
        fileprivate let statement: OpaquePointer

        func int(_ column: Int32) -> Int { Int(sqlite3_column_int64(statement, column)) }

        func text(_ column: Int32) -> String {
            sqlite3_column_text(statement, column).map { String(cString: $0) } ?? ""
        }

        func blob(_ column: Int32) -> Data {
            guard let bytes = sqlite3_column_blob(statement, column) else { return Data() }
            return Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, column)))
        }
    }

    private let handle: OpaquePointer

    /// - Parameter immutable: for files inside the app bundle, which never change.
    init(url: URL, immutable: Bool) throws {
        var connection: OpaquePointer?
        let path = immutable ? url.absoluteString + "?immutable=1" : url.path
        let access = immutable ? SQLITE_OPEN_READONLY | SQLITE_OPEN_URI : SQLITE_OPEN_READWRITE
        let status = sqlite3_open_v2(path, &connection, access | SQLITE_OPEN_FULLMUTEX, nil)
        guard status == SQLITE_OK, let connection else {
            let message = connection.map { String(cString: sqlite3_errmsg($0)) } ?? "cannot open database"
            sqlite3_close_v2(connection)
            throw Failure(message: message)
        }
        handle = connection
    }

    deinit { sqlite3_close_v2(handle) }

    func query<T>(_ sql: String, _ values: [Value] = [], row: (Row) throws -> T) throws -> [T] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw lastFailure
        }
        defer { sqlite3_finalize(statement) }

        // Tells SQLite to copy bound strings before this call returns.
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (index, value) in values.enumerated() {
            let position = Int32(index + 1)
            let status: Int32
            switch value {
            case .int(let number): status = sqlite3_bind_int64(statement, position, Int64(number))
            case .text(let text): status = sqlite3_bind_text(statement, position, text, -1, transient)
            }
            guard status == SQLITE_OK else { throw lastFailure }
        }

        var rows: [T] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: rows.append(try row(Row(statement: statement)))
            case SQLITE_DONE: return rows
            default: throw lastFailure
            }
        }
    }

    private var lastFailure: Failure { Failure(message: String(cString: sqlite3_errmsg(handle))) }
}
