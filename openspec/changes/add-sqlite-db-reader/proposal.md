# Proposal: Add SQLite DB Reader

## Why

Claude Island currently has no awareness of OpenCode session data. OpenCode stores rich
session information — titles, slugs, message counts, tool usage, timestamps, project
associations — in a local SQLite database (`~/.local/share/opencode/opencode.db`). By
reading this database, Claude Island can display session metadata, show conversation
history, and correlate hook events with persisted session records, enabling a richer UI
without switching to the OpenCode CLI.

## What Changes

A new read-only SQLite service will be added to ClaudeIsland that:

- Opens and queries the OpenCode SQLite database using the macOS system C sqlite3 API
  (no third-party dependency)
- Provides typed Swift models for the database tables: `session`, `message`, `part`,
  `todo`, and `project`
- Decodes the JSON `data` columns in `message` and `part` tables into structured Swift
  types
- Exposes async query methods for fetching sessions, messages, parts, todos, and projects
- Follows the existing actor-singleton service pattern

The service is strictly **read-only**. WAL mode compatibility ensures reads don't
interfere with OpenCode's active writes. Graceful degradation when the database file
doesn't exist.

## Capabilities

### New

- **opencode-db-models**: Typed Swift model structs for the OpenCode database schema,
  covering the `project`, `session`, `message`, `part`, and `todo` tables, including
  JSON-decoded sub-structures for `message.data` and `part.data`.
- **opencode-db-reader**: Actor-based singleton service that manages the sqlite3 C API
  connection, executes read-only queries, and returns typed model instances.

### Modified

- **spm-package-definition**: Package.swift needs `-lsqlite3` linker flag added to the
  target's `linkerSettings`.

## Impact

- **New files**: ~3-4 files in `ClaudeIsland/Services/Database/` (models, reader service)
- **Dependencies**: macOS system sqlite3 C library only. Add `-lsqlite3` to Package.swift
  linker settings.
- **Tables included**: `project`, `session`, `message`, `part`, `todo`
- **Tables excluded**: `permission`, `session_share`, `control_account`
- **Risk**: Low. Read-only access, no schema modifications, WAL-safe concurrent reads.
- **Architecture**: Follows existing actor + singleton pattern. No changes to event
  pipeline or existing services.
