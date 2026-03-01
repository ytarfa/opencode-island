# Tasks: Add SQLite DB Reader

## 1. Package Configuration

- [x] 1.1 Add `linkerSettings: [.linkedLibrary("sqlite3")]` to the ClaudeIsland executable target in Package.swift
- [x] 1.2 Verify `import SQLite3` compiles successfully with `swift build`

## 2. Database Models

- [x] 2.1 Create `ClaudeIsland/Services/Database/` directory
- [x] 2.2 Create `OpenCodeDBModels.swift` with the standard file header and imports
- [x] 2.3 Implement `DBProject` struct (Sendable) mapping all `project` table columns with optionals for nullable fields
- [x] 2.4 Implement `DBSession` struct (Sendable) mapping all `session` table columns (18 properties including parentId, summary fields, timestamps)
- [x] 2.5 Implement `DBMessage` struct (Sendable) with `id`, `sessionId`, `timeCreated`, `timeUpdated`, and `data: DBMessageData`
- [x] 2.6 Implement `DBMessageData` struct (Sendable, Codable) with CodingKeys for `role`, `time`, `parentID`, `modelID`, `providerID`, `mode`, `agent`, `path`
- [x] 2.7 Implement `DBPart` struct (Sendable) with `id`, `messageId`, `sessionId`, `timeCreated`, `timeUpdated`, and `data: DBPartData`
- [x] 2.8 Implement `DBPartData` struct (Sendable, Codable) with `type`, `callID`, `tool`, `state: DBPartState?` and CodingKeys
- [x] 2.9 Implement `DBPartState` struct (Sendable, Codable) with `status` and `input` properties
- [x] 2.10 Implement `DBTodo` struct (Sendable) with `sessionId`, `position`, `content`, `status`, `priority`

## 3. Database Reader — Core Infrastructure

- [x] 3.1 Create `OpenCodeDBReader.swift` with standard file header, `import Foundation`, `import os.log`, `import SQLite3`
- [x] 3.2 Declare `OpenCodeDBReader` as an `actor` with `static let shared` singleton and `private init()`
- [x] 3.3 Add `nonisolated static let logger = Logger(subsystem: "com.claudeisland", category: "Database")`
- [x] 3.4 Add private `db: OpaquePointer?` property for the sqlite3 connection handle
- [x] 3.5 Implement `open(_ path: String? = nil)` method — resolve default path via FileManager, open with `sqlite3_open_v2` and `SQLITE_OPEN_READONLY`, log result
- [x] 3.6 Implement `close()` method — call `sqlite3_close`, set handle to nil, log
- [x] 3.7 Implement private query helper that handles prepare/bind/step/finalize lifecycle and returns column values per row

## 4. Database Reader — Query Methods

- [x] 4.1 Implement `projects() -> [DBProject]` — fetch all rows from `project` table
- [x] 4.2 Implement `project(forWorktree:) -> DBProject?` — fetch by worktree path with parameterized query
- [x] 4.3 Implement `sessions(forProjectId:) -> [DBSession]` — fetch sessions ordered by `time_updated DESC` with parameterized query
- [x] 4.4 Implement `session(id:) -> DBSession?` — fetch single session by ID with parameterized query
- [x] 4.5 Implement `messages(forSessionId:) -> [DBMessage]` — fetch messages ordered by `time_created ASC`, decode JSON `data` column, skip malformed rows with warning
- [x] 4.6 Implement `parts(forMessageId:) -> [DBPart]` — fetch parts ordered by `time_created ASC`, decode JSON `data` column, skip malformed rows with warning
- [x] 4.7 Implement `parts(forSessionId:) -> [DBPart]` — fetch all parts for a session ordered by `time_created ASC`
- [x] 4.8 Implement `todos(forSessionId:) -> [DBTodo]` — fetch todos ordered by `position ASC` with parameterized query

## 5. Verification

- [x] 5.1 Run `swift build` and verify zero compiler errors and warnings related to the new files
- [x] 5.2 Verify all model structs compile as Sendable without concurrency warnings
