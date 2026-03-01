# Design: Add SQLite DB Reader

## Context

ClaudeIsland needs read-only access to OpenCode's SQLite database (`~/.local/share/opencode/opencode.db`) to surface session metadata, conversation history, and project information. The database uses WAL journaling and is actively written to by OpenCode. This service introduces the first database access in the codebase.

## Goals

- Provide typed, read-only access to OpenCode session data (projects, sessions, messages, parts, todos)
- Follow existing codebase patterns (actor singleton, `os.log`, `Sendable` models)
- Zero third-party dependencies — use the macOS system sqlite3 C API
- Graceful degradation when the database doesn't exist or is inaccessible

## Non-Goals

- Writing to the database — this is strictly read-only
- Real-time change observation (no file watching or polling of the DB)
- Accessing `permission`, `session_share`, or `control_account` tables
- Caching or in-memory indexing of query results
- Providing UI components — this is a data layer only

## Decisions

### D1: Use the sqlite3 C API directly via `import SQLite3`

**Why**: macOS ships sqlite3 as a system library. Swift can import it directly via the `SQLite3` module (available since the macOS SDK includes the C module map). This avoids adding a third-party dependency like GRDB or SQLite.swift. The access pattern is simple — a handful of read-only queries returning typed models — so the ergonomic cost of the C API is minimal. A private helper method will encapsulate the prepare/bind/step/finalize lifecycle to keep query methods clean.

**Trade-off**: More boilerplate than GRDB, but no dependency management, no version compatibility concerns, and the codebase already has zero database dependencies.

### D2: Actor-based singleton following the `ProcessExecutor` pattern

**Why**: The codebase consistently uses `actor` + `nonisolated(unsafe) static let shared` for thread-safe services. `OpenCodeDBReader` will follow this exact pattern. The actor provides isolation for the sqlite3 connection pointer (`OpaquePointer?`), ensuring no concurrent access issues. Since the project uses `MainActor` default isolation, the actor must be explicitly declared with `nonisolated` where needed.

### D3: Open the database with `SQLITE_OPEN_READONLY`

**Why**: We only read data. Opening read-only ensures we cannot accidentally modify OpenCode's database. It also communicates intent clearly in the code. WAL mode allows concurrent readers, so our reads won't block OpenCode's writes.

### D4: Two files in `Services/Database/`

**Why**: Separation of concerns — models are pure data types, the reader is the service with behavior. This mirrors patterns elsewhere in the codebase (e.g., `Models/` vs `Services/`). However, since these models are specific to the database service (not shared app models), they live alongside the reader rather than in the top-level `Models/` directory.

| File | Contents |
|------|----------|
| `OpenCodeDBModels.swift` | `DBProject`, `DBSession`, `DBMessage`, `DBMessageData`, `DBPart`, `DBPartData`, `DBPartState`, `DBTodo` — all `Sendable` structs |
| `OpenCodeDBReader.swift` | `OpenCodeDBReader` actor with connection management and query methods |

### D5: JSON decoding for `message.data` and `part.data` columns

**Why**: The `message` and `part` tables store rich structured data in JSON text columns. Rather than passing raw JSON strings to consumers, the reader decodes them into typed Swift structs (`DBMessageData`, `DBPartData`) using `JSONDecoder`. This provides compile-time safety and clean APIs for consumers.

**Error handling**: Rows with malformed JSON are skipped with a warning log rather than failing the entire query. This follows the codebase's `try?` pattern for non-critical failures — a single corrupted row shouldn't prevent reading the rest.

### D6: Parameterized queries with `sqlite3_bind_text`

**Why**: All queries that accept user-provided values (session IDs, project IDs, worktree paths) use parameterized binding rather than string interpolation. This prevents SQL injection and is the standard practice for sqlite3 C API usage.

### D7: Default database path with override capability

**Why**: The default path `~/.local/share/opencode/opencode.db` is resolved at runtime via `FileManager.default.homeDirectoryForCurrentUser`. The `open()` method accepts an optional path parameter to allow overriding for different configurations. If the file doesn't exist at the resolved path, `open()` logs a warning and returns without error — consumers check connection state via query methods returning empty results.

### D8: Connection lifecycle — explicit open/close

**Why**: Rather than auto-opening on first query, the reader uses explicit `open()` and `close()` methods. This gives the app control over when the database connection is established (e.g., during app startup or when first needed) and ensures `sqlite3_close` is called during teardown. Query methods that find no active connection return empty results rather than throwing — this supports graceful degradation.

## Risks and Trade-offs

| Risk | Mitigation |
|------|------------|
| OpenCode changes its schema | Models are simple structs — easy to update. JSON decoding ignores unknown keys. Column mismatches produce nil values, not crashes. |
| Database file doesn't exist | `open()` gracefully handles missing files. Query methods return empty results when no connection is active. |
| Large result sets from queries | Not mitigated in v1. If needed later, add `LIMIT`/`OFFSET` support to query methods. Current table sizes (189 sessions, ~3K messages) are small enough for full fetches. |
| C API memory management | The private query helper strictly follows prepare → bind → step → finalize lifecycle. Connection close is explicit. No raw pointers escape the actor. |
| WAL locking conflicts | Read-only + WAL mode allows unlimited concurrent readers. No risk of blocking OpenCode writes. |
