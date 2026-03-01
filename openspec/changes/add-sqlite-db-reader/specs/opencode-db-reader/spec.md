# Capability: OpenCode DB Reader

## Purpose

Actor-based singleton service that manages a read-only sqlite3 C API connection to the
OpenCode database, executes queries, and returns typed model instances. Located in
`ClaudeIsland/Services/Database/`.

## Requirements

### Requirement: Reader is an actor singleton

`OpenCodeDBReader` SHALL be a Swift `actor` with a `nonisolated(unsafe) static let shared`
singleton instance and a `private init()`.

#### Scenario: Singleton access

- **WHEN** any part of the app accesses `OpenCodeDBReader.shared`
- **THEN** the same actor instance SHALL be returned

#### Scenario: Actor isolation

- **WHEN** multiple callers query the reader concurrently
- **THEN** the actor SHALL serialize access to the underlying sqlite3 connection

### Requirement: Reader uses os.log Logger

The reader SHALL declare a `nonisolated static let logger` using `os.log.Logger` with
subsystem `"com.claudeisland"` and category `"Database"`.

#### Scenario: Log output

- **WHEN** the reader logs events (open, close, errors)
- **THEN** it SHALL use `Self.logger` with appropriate log levels and privacy annotations

### Requirement: Reader opens database in read-only mode

The reader SHALL open the SQLite database at `~/.local/share/opencode/opencode.db`
(expanding the tilde via `FileManager`) using `sqlite3_open_v2` with the
`SQLITE_OPEN_READONLY` flag. No `SQLITE_OPEN_CREATE` flag SHALL be used.

#### Scenario: Database file exists

- **WHEN** `open()` is called and the database file exists
- **THEN** a read-only sqlite3 connection SHALL be established
- **AND** the connection handle SHALL be stored as private actor state

#### Scenario: Database file does not exist

- **WHEN** `open()` is called and the database file does not exist
- **THEN** the method SHALL log a warning and return without crashing
- **AND** subsequent query methods SHALL return empty results

#### Scenario: WAL mode compatibility

- **WHEN** the database is opened while OpenCode is actively writing
- **THEN** reads SHALL succeed without blocking or interfering with writes
  (SQLite WAL mode allows concurrent readers)

### Requirement: Reader provides close and lifecycle management

The reader SHALL provide a `close()` method that calls `sqlite3_close` on the connection
handle and sets it to nil. The reader SHALL also close the connection in `deinit`.

#### Scenario: Explicit close

- **WHEN** `close()` is called
- **THEN** the sqlite3 connection SHALL be closed and the handle set to nil
- **AND** subsequent query methods SHALL return empty results until `open()` is called again

### Requirement: Reader fetches sessions

The reader SHALL provide an `async` method to fetch sessions, returning `[DBSession]`.

#### Scenario: Fetch all sessions for a project

- **WHEN** `sessions(forProjectId:)` is called with a project ID
- **THEN** it SHALL return all `DBSession` rows matching that project ID, ordered by
  `time_updated` descending

#### Scenario: Fetch session by ID

- **WHEN** `session(id:)` is called with a session ID
- **THEN** it SHALL return the matching `DBSession` or nil if not found

#### Scenario: No database connection

- **WHEN** a session query is called with no open connection
- **THEN** it SHALL return an empty array (or nil for single-fetch) without crashing

### Requirement: Reader fetches messages

The reader SHALL provide an `async` method to fetch messages for a session, returning
`[DBMessage]`.

#### Scenario: Fetch messages for a session

- **WHEN** `messages(forSessionId:)` is called with a session ID
- **THEN** it SHALL return all `DBMessage` rows for that session, ordered by
  `time_created` ascending
- **AND** the `data` JSON column SHALL be decoded into `DBMessageData`

#### Scenario: Malformed JSON in data column

- **WHEN** a message row has invalid JSON in its `data` column
- **THEN** the row SHALL be skipped with a warning log, not crash the query

### Requirement: Reader fetches parts

The reader SHALL provide an `async` method to fetch parts for a message, returning
`[DBPart]`.

#### Scenario: Fetch parts for a message

- **WHEN** `parts(forMessageId:)` is called with a message ID
- **THEN** it SHALL return all `DBPart` rows for that message, ordered by
  `time_created` ascending
- **AND** the `data` JSON column SHALL be decoded into `DBPartData`

#### Scenario: Fetch parts for a session

- **WHEN** `parts(forSessionId:)` is called with a session ID
- **THEN** it SHALL return all `DBPart` rows for that session, ordered by
  `time_created` ascending

### Requirement: Reader fetches todos

The reader SHALL provide an `async` method to fetch todos for a session, returning
`[DBTodo]`.

#### Scenario: Fetch todos for a session

- **WHEN** `todos(forSessionId:)` is called with a session ID
- **THEN** it SHALL return all `DBTodo` rows for that session, ordered by `position`
  ascending

### Requirement: Reader fetches projects

The reader SHALL provide an `async` method to fetch projects, returning `[DBProject]`.

#### Scenario: Fetch all projects

- **WHEN** `projects()` is called
- **THEN** it SHALL return all `DBProject` rows

#### Scenario: Fetch project by worktree path

- **WHEN** `project(forWorktree:)` is called with a filesystem path
- **THEN** it SHALL return the matching `DBProject` or nil if not found

### Requirement: Reader uses parameterized queries

All queries SHALL use `sqlite3_bind_text` (or equivalent bind functions) for parameter
values. Query strings SHALL NOT interpolate user-provided values directly.

#### Scenario: Query with parameter

- **WHEN** a query method receives a session ID to filter by
- **THEN** the SQL statement SHALL use `?` placeholders bound via `sqlite3_bind_text`

### Requirement: Internal query helper

The reader SHALL implement a private helper method that handles the common pattern of:
preparing a statement (`sqlite3_prepare_v2`), binding parameters, stepping through
results (`sqlite3_step`), extracting column values (`sqlite3_column_text`,
`sqlite3_column_int`), and finalizing the statement (`sqlite3_finalize`).

#### Scenario: Query execution lifecycle

- **WHEN** any public query method is called
- **THEN** it SHALL prepare the statement, bind parameters, iterate rows, finalize the
  statement, and return typed results
- **AND** the statement SHALL always be finalized, even if an error occurs during stepping

### Requirement: Reader files located in Services/Database

All reader source files SHALL be placed in `ClaudeIsland/Services/Database/`. The reader
actor SHALL be in `OpenCodeDBReader.swift` and models in `OpenCodeDBModels.swift`.

#### Scenario: File organization

- **WHEN** the feature is implemented
- **THEN** new files SHALL exist at `ClaudeIsland/Services/Database/OpenCodeDBReader.swift`
  and `ClaudeIsland/Services/Database/OpenCodeDBModels.swift`
