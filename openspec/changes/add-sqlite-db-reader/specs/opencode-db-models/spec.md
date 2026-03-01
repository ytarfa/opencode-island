# Capability: OpenCode DB Models

## Purpose

Typed Swift model structs representing the OpenCode SQLite database schema. Covers the
`project`, `session`, `message`, `part`, and `todo` tables, including JSON-decoded
sub-structures for the `message.data` and `part.data` columns.

## Requirements

### Requirement: Project model maps the project table

A `DBProject` struct SHALL represent rows from the `project` table with properties for
`id` (String), `worktree` (String), `name` (String?), `iconUrl` (String?),
`iconColor` (String?), `timeCreated` (String), `timeUpdated` (String),
`timeInitialized` (String?), `sandboxes` (String?), and `commands` (String?).

#### Scenario: Project row decoded from query

- **WHEN** a row is read from the `project` table
- **THEN** all columns SHALL be mapped to the corresponding `DBProject` properties
- **AND** nullable columns SHALL map to Swift optionals

### Requirement: Session model maps the session table

A `DBSession` struct SHALL represent rows from the `session` table with properties for
`id` (String), `projectId` (String), `parentId` (String?), `slug` (String?),
`directory` (String?), `title` (String?), `version` (String?), `shareUrl` (String?),
`summaryAdditions` (Int?), `summaryDeletions` (Int?), `summaryFiles` (Int?),
`summaryDiffs` (String?), `revert` (String?), `permission` (String?),
`timeCreated` (String), `timeUpdated` (String), `timeCompacting` (String?),
`timeArchived` (String?).

#### Scenario: Session row decoded from query

- **WHEN** a row is read from the `session` table
- **THEN** all columns SHALL be mapped to the corresponding `DBSession` properties
- **AND** nullable columns SHALL map to Swift optionals

#### Scenario: Session with parent relationship

- **WHEN** a session row has a non-null `parent_id`
- **THEN** `parentId` SHALL contain the ID of the parent session (subagent pattern)

### Requirement: Message model maps the message table

A `DBMessage` struct SHALL represent rows from the `message` table with properties for
`id` (String), `sessionId` (String), `timeCreated` (String), `timeUpdated` (String),
and `data` (DBMessageData).

#### Scenario: Message row decoded from query

- **WHEN** a row is read from the `message` table
- **THEN** the `id`, `session_id`, `time_created`, `time_updated` columns SHALL be mapped
  to typed properties
- **AND** the `data` JSON column SHALL be decoded into a `DBMessageData` struct

### Requirement: MessageData model decodes the message data JSON

A `DBMessageData` struct SHALL decode the JSON stored in `message.data` with properties
for `role` (String — "user" or "assistant"), `time` (String?), `parentID` (String?),
`modelID` (String?), `providerID` (String?), `mode` (String?), `agent` (String?),
and `path` (String?).

#### Scenario: Message data JSON decoded

- **WHEN** the `data` column of a message row contains valid JSON
- **THEN** it SHALL be decoded into a `DBMessageData` struct via `JSONDecoder`
- **AND** missing optional keys SHALL result in nil values without decode failure

#### Scenario: Unknown keys in message data JSON

- **WHEN** the `data` column contains keys not defined in `DBMessageData`
- **THEN** decoding SHALL succeed, ignoring unknown keys

### Requirement: Part model maps the part table

A `DBPart` struct SHALL represent rows from the `part` table with properties for
`id` (String), `messageId` (String), `sessionId` (String), `timeCreated` (String),
`timeUpdated` (String), and `data` (DBPartData).

#### Scenario: Part row decoded from query

- **WHEN** a row is read from the `part` table
- **THEN** all columns SHALL be mapped to the corresponding `DBPart` properties
- **AND** the `data` JSON column SHALL be decoded into a `DBPartData` struct

### Requirement: PartData model decodes the part data JSON

A `DBPartData` struct SHALL decode the JSON stored in `part.data` with properties for
`type` (String — e.g., "text", "tool"), `callID` (String?), `tool` (String?),
and `state` (DBPartState?).

A `DBPartState` struct SHALL decode the nested `state` object with properties for
`status` (String? — e.g., "pending", "running", "completed") and `input` (String?).

#### Scenario: Part data JSON with tool call

- **WHEN** the `data` column contains a tool-type part
- **THEN** `type` SHALL be "tool", `callID` and `tool` SHALL be populated, and `state`
  SHALL contain the tool execution status

#### Scenario: Part data JSON with text content

- **WHEN** the `data` column contains a text-type part
- **THEN** `type` SHALL be "text" and tool-specific fields SHALL be nil

#### Scenario: Unknown keys in part data JSON

- **WHEN** the `data` column contains keys not defined in `DBPartData` or `DBPartState`
- **THEN** decoding SHALL succeed, ignoring unknown keys

### Requirement: Todo model maps the todo table

A `DBTodo` struct SHALL represent rows from the `todo` table with properties for
`sessionId` (String), `position` (Int), `content` (String), `status` (String),
and `priority` (String).

#### Scenario: Todo row decoded from query

- **WHEN** a row is read from the `todo` table
- **THEN** all columns SHALL be mapped to the corresponding `DBTodo` properties
- **AND** the composite primary key (`session_id`, `position`) SHALL both be captured

### Requirement: All models conform to Sendable

All model structs (`DBProject`, `DBSession`, `DBMessage`, `DBMessageData`, `DBPart`,
`DBPartData`, `DBPartState`, `DBTodo`) SHALL conform to `Sendable`.

#### Scenario: Models used across isolation boundaries

- **WHEN** a model instance is passed from the database reader actor to a MainActor context
- **THEN** no concurrency warnings SHALL be emitted by the compiler

### Requirement: All JSON-decoded models conform to Codable

All JSON sub-structures (`DBMessageData`, `DBPartData`, `DBPartState`) SHALL conform to
`Codable` and use `CodingKeys` enums to map between JSON snake_case/camelCase keys and
Swift property names where they differ.

#### Scenario: CodingKeys map JSON fields

- **WHEN** a JSON column uses camelCase keys (e.g., `parentID`, `modelID`, `providerID`)
- **THEN** the `CodingKeys` enum SHALL map them to the corresponding Swift property names

#### Scenario: Decode with JSONDecoder

- **WHEN** a raw JSON `Data` value is passed to `JSONDecoder().decode()`
- **THEN** the model SHALL decode successfully for valid JSON matching the expected schema
