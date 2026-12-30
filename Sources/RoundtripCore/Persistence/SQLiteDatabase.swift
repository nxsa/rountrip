import CSQLite
import Foundation

public enum SQLiteDatabaseError: Error, LocalizedError {
    case openFailed(String)
    case prepareFailed(String)
    case bindFailed(String)
    case stepFailed(String)

    public var errorDescription: String? {
        switch self {
        case .openFailed(let message): "Could not open database: \(message)"
        case .prepareFailed(let message): "Could not prepare database statement: \(message)"
        case .bindFailed(let message): "Could not bind database value: \(message)"
        case .stepFailed(let message): "Database operation failed: \(message)"
        }
    }
}

enum SQLiteValue {
    case text(String)
    case integer(Int64)
    case real(Double)
    case null
}

struct SQLiteRow {
    let statement: OpaquePointer

    func text(at index: Int32) -> String? {
        guard let value = sqlite3_column_text(statement, index) else { return nil }
        return String(cString: value)
    }

    func integer(at index: Int32) -> Int64 {
        sqlite3_column_int64(statement, index)
    }

    func real(at index: Int32) -> Double {
        sqlite3_column_double(statement, index)
    }
}

final class SQLiteDatabase {
    private var handle: OpaquePointer?

    init(url: URL, readOnly: Bool = false) throws {
        if !readOnly {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
        }

        var openedDatabase: OpaquePointer?
        let result = url.path.withCString { path in
            sqlite3_open_v2(
                path,
                &openedDatabase,
                (readOnly ? SQLITE_OPEN_READONLY : SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE) | SQLITE_OPEN_FULLMUTEX,
                nil
            )
        }

        guard result == SQLITE_OK, let openedDatabase else {
            let message = openedDatabase.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown error"
            if let openedDatabase { sqlite3_close(openedDatabase) }
            throw SQLiteDatabaseError.openFailed(message)
        }

        handle = openedDatabase
        try execute("PRAGMA foreign_keys = ON")
        try execute("PRAGMA busy_timeout = 5000")
    }

    deinit {
        if let handle {
            sqlite3_close(handle)
        }
    }

    @discardableResult
    func execute(_ sql: String, values: [SQLiteValue] = []) throws -> Int32 {
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        try bind(values, to: statement)

        var result = sqlite3_step(statement)
        while result == SQLITE_ROW {
            result = sqlite3_step(statement)
        }
        guard result == SQLITE_DONE else {
            throw SQLiteDatabaseError.stepFailed(message())
        }
        return sqlite3_changes(handle)
    }

    func query(
        _ sql: String,
        values: [SQLiteValue] = [],
        rowHandler: (SQLiteRow) throws -> Void
    ) throws {
        let statement = try prepare(sql)
        defer { sqlite3_finalize(statement) }
        try bind(values, to: statement)

        while true {
            let result = sqlite3_step(statement)
            switch result {
            case SQLITE_ROW:
                try rowHandler(SQLiteRow(statement: statement))
            case SQLITE_DONE:
                return
            default:
                throw SQLiteDatabaseError.stepFailed(message())
            }
        }
    }

    func transaction(_ body: () throws -> Void) throws {
        try execute("BEGIN IMMEDIATE TRANSACTION")
        do {
            try body()
            try execute("COMMIT")
        } catch {
            _ = try? execute("ROLLBACK")
            throw error
        }
    }

    private func prepare(_ sql: String) throws -> OpaquePointer {
        guard let handle else {
            throw SQLiteDatabaseError.prepareFailed("database is closed")
        }

        var statement: OpaquePointer?
        let result = sqlite3_prepare_v2(handle, sql, -1, &statement, nil)
        guard result == SQLITE_OK, let statement else {
            throw SQLiteDatabaseError.prepareFailed(message())
        }
        return statement
    }

    private func bind(_ values: [SQLiteValue], to statement: OpaquePointer) throws {
        for (offset, value) in values.enumerated() {
            let index = Int32(offset + 1)
            let result: Int32

            switch value {
            case .text(let value):
                result = value.withCString { pointer in
                    sqlite3_bind_text(statement, index, pointer, -1, sqliteTransient)
                }
            case .integer(let value):
                result = sqlite3_bind_int64(statement, index, value)
            case .real(let value):
                result = sqlite3_bind_double(statement, index, value)
            case .null:
                result = sqlite3_bind_null(statement, index)
            }

            guard result == SQLITE_OK else {
                throw SQLiteDatabaseError.bindFailed(message())
            }
        }
    }

    private func message() -> String {
        guard let handle else { return "database is closed" }
        return String(cString: sqlite3_errmsg(handle))
    }
}

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
