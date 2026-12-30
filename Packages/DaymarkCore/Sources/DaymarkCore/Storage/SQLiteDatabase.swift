import Foundation
import SQLite3

public enum SQLiteError: Error, LocalizedError, Equatable {
    case openFailed(String)
    case prepareFailed(String)
    case stepFailed(String)
    case invalidColumn(String)

    public var errorDescription: String? {
        switch self {
        case .openFailed(let msg): return "SQLite open failed: \(msg)"
        case .prepareFailed(let msg): return "SQLite prepare failed: \(msg)"
        case .stepFailed(let msg): return "SQLite step failed: \(msg)"
        case .invalidColumn(let msg): return "SQLite invalid column: \(msg)"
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
    private let statement: OpaquePointer

    init(statement: OpaquePointer) {
        self.statement = statement
    }

    func text(_ index: Int32) throws -> String {
        guard let cStr = sqlite3_column_text(statement, index) else {
            throw SQLiteError.invalidColumn("Expected non-null text at column \(index)")
        }
        return String(cString: cStr)
    }

    func optionalText(_ index: Int32) -> String? {
        guard sqlite3_column_type(statement, index) != SQLITE_NULL,
              let cStr = sqlite3_column_text(statement, index) else {
            return nil
        }
        return String(cString: cStr)
    }

    func integer(_ index: Int32) -> Int {
        Int(sqlite3_column_int64(statement, index))
    }

    func optionalInteger(_ index: Int32) -> Int? {
        guard sqlite3_column_type(statement, index) != SQLITE_NULL else { return nil }
        return Int(sqlite3_column_int64(statement, index))
    }

    func double(_ index: Int32) -> Double {
        sqlite3_column_double(statement, index)
    }

    func optionalDouble(_ index: Int32) -> Double? {
        guard sqlite3_column_type(statement, index) != SQLITE_NULL else { return nil }
        return sqlite3_column_double(statement, index)
    }

    func bool(_ index: Int32) -> Bool {
        sqlite3_column_int64(statement, index) != 0
    }
}

final class SQLiteDatabase: @unchecked Sendable {
    private var db: OpaquePointer?
    private let lock = NSRecursiveLock()
    private var transactionDepth = 0
    private static let transientDestructor = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

    init(path: String) throws {
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        let result = sqlite3_open_v2(path, &handle, flags, nil)
        guard result == SQLITE_OK, let opened = handle else {
            let msg = handle.flatMap { String(cString: sqlite3_errmsg($0)) } ?? "code \(result)"
            if let handle { sqlite3_close(handle) }
            throw SQLiteError.openFailed(msg)
        }
        self.db = opened
        sqlite3_busy_timeout(opened, 5000)

        try execute("PRAGMA foreign_keys = ON;")
        if path != ":memory:" {
            try execute("PRAGMA journal_mode = WAL;")
        }
    }

    deinit {
        lock.lock()
        if let db {
            sqlite3_close(db)
            self.db = nil
        }
        lock.unlock()
    }

    func userVersion() throws -> Int {
        let rows = try query("PRAGMA user_version;") { $0.integer(0) }
        return rows.first ?? 0
    }

    func setUserVersion(_ version: Int) throws {
        try execute("PRAGMA user_version = \(version);")
    }

    func inTransaction<T>(_ body: () throws -> T) throws -> T {
        lock.lock()
        defer { lock.unlock() }

        let depth = transactionDepth
        if depth == 0 {
            try execute("BEGIN IMMEDIATE;")
        } else {
            try execute("SAVEPOINT daymark_sp_\(depth);")
        }
        transactionDepth += 1

        do {
            let result = try body()
            transactionDepth -= 1
            if depth == 0 {
                try execute("COMMIT;")
            } else {
                try execute("RELEASE SAVEPOINT daymark_sp_\(depth);")
            }
            return result
        } catch {
            transactionDepth -= 1
            if depth == 0 {
                try? execute("ROLLBACK;")
            } else {
                try? execute("ROLLBACK TO SAVEPOINT daymark_sp_\(depth);")
                try? execute("RELEASE SAVEPOINT daymark_sp_\(depth);")
            }
            throw error
        }
    }

    func execute(_ sql: String, bindings: [SQLiteValue] = []) throws {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { throw SQLiteError.openFailed("Database closed") }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let compiled = stmt else {
            throw SQLiteError.prepareFailed(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(compiled) }

        try bind(bindings, to: compiled, db: db)
        let stepResult = sqlite3_step(compiled)
        guard stepResult == SQLITE_DONE || stepResult == SQLITE_ROW else {
            throw SQLiteError.stepFailed(String(cString: sqlite3_errmsg(db)))
        }
    }

    func query<T>(
        _ sql: String,
        bindings: [SQLiteValue] = [],
        mapRow: (SQLiteRow) throws -> T
    ) throws -> [T] {
        lock.lock()
        defer { lock.unlock() }
        guard let db else { throw SQLiteError.openFailed("Database closed") }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let compiled = stmt else {
            throw SQLiteError.prepareFailed(String(cString: sqlite3_errmsg(db)))
        }
        defer { sqlite3_finalize(compiled) }

        try bind(bindings, to: compiled, db: db)
        var results: [T] = []
        while true {
            let stepResult = sqlite3_step(compiled)
            if stepResult == SQLITE_ROW {
                results.append(try mapRow(SQLiteRow(statement: compiled)))
            } else if stepResult == SQLITE_DONE {
                break
            } else {
                throw SQLiteError.stepFailed(String(cString: sqlite3_errmsg(db)))
            }
        }
        return results
    }

    private func bind(_ values: [SQLiteValue], to stmt: OpaquePointer, db: OpaquePointer) throws {
        for (idx, value) in values.enumerated() {
            let paramIndex = Int32(idx + 1)
            let code: Int32
            switch value {
            case .text(let s):
                code = sqlite3_bind_text(stmt, paramIndex, s, -1, Self.transientDestructor)
            case .integer(let i):
                code = sqlite3_bind_int64(stmt, paramIndex, i)
            case .real(let d):
                code = sqlite3_bind_double(stmt, paramIndex, d)
            case .null:
                code = sqlite3_bind_null(stmt, paramIndex)
            }
            if code != SQLITE_OK {
                throw SQLiteError.prepareFailed(String(cString: sqlite3_errmsg(db)))
            }
        }
    }
}
