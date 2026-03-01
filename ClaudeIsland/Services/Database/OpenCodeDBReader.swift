//
//  OpenCodeDBReader.swift
//  ClaudeIsland
//
//  Actor-based singleton service for reading the OpenCode SQLite database.
//  Provides typed query methods for sessions, messages, parts, todos, and projects.
//

import Foundation
import os.log
import SQLite3

// MARK: - OpenCodeDBReader

/// Read-only SQLite reader for the OpenCode database (`opencode.db`).
///
/// Opens the database in `SQLITE_OPEN_READONLY` mode and provides typed query methods
/// that return model structs from `OpenCodeDBModels.swift`. All access is serialized
/// through actor isolation. Gracefully degrades when the database file does not exist
/// or a connection is not open.
actor OpenCodeDBReader {

    // MARK: - Singleton

    static let shared = OpenCodeDBReader()

    // MARK: - Logger

    nonisolated static let logger = Logger(
        subsystem: "com.claudeisland",
        category: "Database"
    )

    // MARK: - State

    private var db: OpaquePointer?

    /// The default path to the OpenCode database file.
    nonisolated static let defaultPath: String = {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return "\(home)/.local/share/opencode/opencode.db"
    }()

    // MARK: - Initialization

    private init() {}

    // MARK: - Connection Lifecycle

    /// Opens the database at the given path (or the default location) in read-only mode.
    ///
    /// - Parameter path: Optional override for the database file path.
    ///   Defaults to `~/.local/share/opencode/opencode.db`.
    func open(_ path: String? = nil) {
        let resolvedPath = path ?? Self.defaultPath

        guard FileManager.default.fileExists(atPath: resolvedPath) else {
            Self.logger.warning(
                "Database file not found at \(resolvedPath, privacy: .public)"
            )
            return
        }

        if db != nil {
            close()
        }

        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
        let result = sqlite3_open_v2(resolvedPath, &db, flags, nil)

        if result == SQLITE_OK {
            Self.logger.info(
                "Opened database at \(resolvedPath, privacy: .public)"
            )
        } else {
            let errorMessage = String(cString: sqlite3_errmsg(db))
            Self.logger.error(
                "Failed to open database: \(errorMessage, privacy: .public)"
            )
            sqlite3_close(db)
            db = nil
        }
    }

    /// Closes the database connection if one is open.
    func close() {
        guard let db else { return }
        sqlite3_close(db)
        self.db = nil
        Self.logger.info("Closed database connection")
    }

    // MARK: - Project Queries

    /// Fetches all projects from the `project` table.
    func projects() -> [DBProject] {
        let sql = "SELECT id, worktree, vcs, name, icon_url, icon_color, time_created, time_updated, time_initialized, sandboxes, commands FROM project"
        return query(sql: sql, bind: { _ in }) { stmt in
            DBProject(
                id: columnText(stmt, 0),
                worktree: columnText(stmt, 1),
                vcs: columnOptionalText(stmt, 2),
                name: columnOptionalText(stmt, 3),
                iconUrl: columnOptionalText(stmt, 4),
                iconColor: columnOptionalText(stmt, 5),
                timeCreated: sqlite3_column_int64(stmt, 6),
                timeUpdated: sqlite3_column_int64(stmt, 7),
                timeInitialized: columnOptionalInt64(stmt, 8),
                sandboxes: columnText(stmt, 9),
                commands: columnOptionalText(stmt, 10)
            )
        }
    }

    /// Fetches a single project by its worktree path.
    func project(forWorktree worktree: String) -> DBProject? {
        let sql = "SELECT id, worktree, vcs, name, icon_url, icon_color, time_created, time_updated, time_initialized, sandboxes, commands FROM project WHERE worktree = ?1"
        let results: [DBProject] = query(sql: sql, bind: { stmt in
            sqlite3_bind_text(stmt, 1, worktree, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        }) { stmt in
            DBProject(
                id: columnText(stmt, 0),
                worktree: columnText(stmt, 1),
                vcs: columnOptionalText(stmt, 2),
                name: columnOptionalText(stmt, 3),
                iconUrl: columnOptionalText(stmt, 4),
                iconColor: columnOptionalText(stmt, 5),
                timeCreated: sqlite3_column_int64(stmt, 6),
                timeUpdated: sqlite3_column_int64(stmt, 7),
                timeInitialized: columnOptionalInt64(stmt, 8),
                sandboxes: columnText(stmt, 9),
                commands: columnOptionalText(stmt, 10)
            )
        }
        return results.first
    }

    // MARK: - Session Queries

    /// Fetches sessions for a given project, ordered by most recently updated first.
    func sessions(forProjectId projectId: String) -> [DBSession] {
        let sql = """
            SELECT id, project_id, parent_id, slug, directory, title, version, share_url,
                   summary_additions, summary_deletions, summary_files, summary_diffs,
                   revert, permission, time_created, time_updated, time_compacting, time_archived
            FROM session WHERE project_id = ?1 ORDER BY time_updated DESC
            """
        return query(sql: sql, bind: { stmt in
            sqlite3_bind_text(stmt, 1, projectId, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        }) { stmt in
            self.readSession(stmt)
        }
    }

    /// Fetches a single session by its ID.
    func session(id: String) -> DBSession? {
        let sql = """
            SELECT id, project_id, parent_id, slug, directory, title, version, share_url,
                   summary_additions, summary_deletions, summary_files, summary_diffs,
                   revert, permission, time_created, time_updated, time_compacting, time_archived
            FROM session WHERE id = ?1
            """
        let results: [DBSession] = query(sql: sql, bind: { stmt in
            sqlite3_bind_text(stmt, 1, id, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        }) { stmt in
            self.readSession(stmt)
        }
        return results.first
    }

    // MARK: - Message Queries

    /// Fetches messages for a session, ordered chronologically.
    func messages(forSessionId sessionId: String) -> [DBMessage] {
        let sql = "SELECT id, session_id, time_created, time_updated, data FROM message WHERE session_id = ?1 ORDER BY time_created ASC"
        return query(sql: sql, bind: { stmt in
            sqlite3_bind_text(stmt, 1, sessionId, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        }) { stmt in
            let dataJson = columnOptionalText(stmt, 4)
            let messageData = self.decodeJSON(DBMessageData.self, from: dataJson, context: "message")
            return DBMessage(
                id: columnText(stmt, 0),
                sessionId: columnText(stmt, 1),
                timeCreated: sqlite3_column_int64(stmt, 2),
                timeUpdated: sqlite3_column_int64(stmt, 3),
                data: messageData
            )
        }
    }

    // MARK: - Part Queries

    /// Fetches parts for a specific message, ordered chronologically.
    func parts(forMessageId messageId: String) -> [DBPart] {
        let sql = "SELECT id, message_id, session_id, time_created, time_updated, data FROM part WHERE message_id = ?1 ORDER BY time_created ASC"
        return query(sql: sql, bind: { stmt in
            sqlite3_bind_text(stmt, 1, messageId, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        }) { stmt in
            self.readPart(stmt)
        }
    }

    /// Fetches all parts for a session, ordered chronologically.
    func parts(forSessionId sessionId: String) -> [DBPart] {
        let sql = "SELECT id, message_id, session_id, time_created, time_updated, data FROM part WHERE session_id = ?1 ORDER BY time_created ASC"
        return query(sql: sql, bind: { stmt in
            sqlite3_bind_text(stmt, 1, sessionId, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        }) { stmt in
            self.readPart(stmt)
        }
    }

    // MARK: - Todo Queries

    /// Fetches todos for a session, ordered by position.
    func todos(forSessionId sessionId: String) -> [DBTodo] {
        let sql = "SELECT session_id, position, content, status, priority, time_created, time_updated FROM todo WHERE session_id = ?1 ORDER BY position ASC"
        return query(sql: sql, bind: { stmt in
            sqlite3_bind_text(stmt, 1, sessionId, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        }) { stmt in
            DBTodo(
                sessionId: columnText(stmt, 0),
                position: sqlite3_column_int64(stmt, 1),
                content: columnText(stmt, 2),
                status: columnText(stmt, 3),
                priority: columnText(stmt, 4),
                timeCreated: sqlite3_column_int64(stmt, 5),
                timeUpdated: sqlite3_column_int64(stmt, 6)
            )
        }
    }

    // MARK: - Private Helpers

    /// Executes a SQL query and maps each result row using the provided closure.
    ///
    /// Handles the full sqlite3 lifecycle: prepare → bind → step → finalize.
    /// Returns an empty array if the database is not open or the query fails.
    private func query<T>(
        sql: String,
        bind: (OpaquePointer) -> Void,
        map: (OpaquePointer) -> T
    ) -> [T] {
        guard let db else {
            Self.logger.debug("Query skipped — database not open")
            return []
        }

        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            let errorMessage = String(cString: sqlite3_errmsg(db))
            Self.logger.error(
                "Failed to prepare statement: \(errorMessage, privacy: .public)"
            )
            return []
        }
        defer { sqlite3_finalize(stmt) }

        bind(stmt!)

        var results: [T] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            results.append(map(stmt!))
        }
        return results
    }

    /// Reads a session row from the current statement position.
    private func readSession(_ stmt: OpaquePointer) -> DBSession {
        DBSession(
            id: columnText(stmt, 0),
            projectId: columnText(stmt, 1),
            parentId: columnOptionalText(stmt, 2),
            slug: columnText(stmt, 3),
            directory: columnText(stmt, 4),
            title: columnText(stmt, 5),
            version: columnText(stmt, 6),
            shareUrl: columnOptionalText(stmt, 7),
            summaryAdditions: columnOptionalInt64(stmt, 8),
            summaryDeletions: columnOptionalInt64(stmt, 9),
            summaryFiles: columnOptionalInt64(stmt, 10),
            summaryDiffs: columnOptionalText(stmt, 11),
            revert: columnOptionalText(stmt, 12),
            permission: columnOptionalText(stmt, 13),
            timeCreated: sqlite3_column_int64(stmt, 14),
            timeUpdated: sqlite3_column_int64(stmt, 15),
            timeCompacting: columnOptionalInt64(stmt, 16),
            timeArchived: columnOptionalInt64(stmt, 17)
        )
    }

    /// Reads a part row from the current statement position.
    private func readPart(_ stmt: OpaquePointer) -> DBPart {
        let dataJson = columnOptionalText(stmt, 5)
        let partData = decodeJSON(DBPartData.self, from: dataJson, context: "part")
        return DBPart(
            id: columnText(stmt, 0),
            messageId: columnText(stmt, 1),
            sessionId: columnText(stmt, 2),
            timeCreated: sqlite3_column_int64(stmt, 3),
            timeUpdated: sqlite3_column_int64(stmt, 4),
            data: partData
        )
    }

    /// Decodes a JSON string into the given Codable type, returning nil on failure.
    private nonisolated func decodeJSON<T: Decodable>(
        _ type: T.Type,
        from json: String?,
        context: String
    ) -> T? {
        guard let json, let data = json.data(using: .utf8) else { return nil }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            Self.logger.warning(
                "Failed to decode \(context, privacy: .public) JSON: \(error.localizedDescription, privacy: .public)"
            )
            return nil
        }
    }

    // MARK: - Column Helpers

    /// Reads a non-null text column value, returning an empty string if null.
    private nonisolated func columnText(_ stmt: OpaquePointer?, _ index: Int32) -> String {
        guard let cString = sqlite3_column_text(stmt, index) else { return "" }
        return String(cString: cString)
    }

    /// Reads an optional text column value, returning nil if the column is null.
    private nonisolated func columnOptionalText(_ stmt: OpaquePointer?, _ index: Int32) -> String? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL else { return nil }
        guard let cString = sqlite3_column_text(stmt, index) else { return nil }
        return String(cString: cString)
    }

    /// Reads an optional Int64 column value, returning nil if the column is null.
    private nonisolated func columnOptionalInt64(_ stmt: OpaquePointer?, _ index: Int32) -> Int64? {
        guard sqlite3_column_type(stmt, index) != SQLITE_NULL else { return nil }
        return sqlite3_column_int64(stmt, index)
    }
}
