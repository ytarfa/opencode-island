//
//  OpenCodeDBModels.swift
//  ClaudeIsland
//
//  Typed Swift model structs for the OpenCode SQLite database schema.
//  Covers: project, session, message, part, and todo tables.
//

import Foundation

// MARK: - Project

/// Represents a row from the `project` table.
struct DBProject: Sendable {
    let id: String
    let worktree: String
    let vcs: String?
    let name: String?
    let iconUrl: String?
    let iconColor: String?
    let timeCreated: Int64
    let timeUpdated: Int64
    let timeInitialized: Int64?
    let sandboxes: String
    let commands: String?
}

// MARK: - Session

/// Represents a row from the `session` table.
struct DBSession: Sendable {
    let id: String
    let projectId: String
    let parentId: String?
    let slug: String
    let directory: String
    let title: String
    let version: String
    let shareUrl: String?
    let summaryAdditions: Int64?
    let summaryDeletions: Int64?
    let summaryFiles: Int64?
    let summaryDiffs: String?
    let revert: String?
    let permission: String?
    let timeCreated: Int64
    let timeUpdated: Int64
    let timeCompacting: Int64?
    let timeArchived: Int64?
}

// MARK: - Message

/// Represents a row from the `message` table.
struct DBMessage: Sendable {
    let id: String
    let sessionId: String
    let timeCreated: Int64
    let timeUpdated: Int64
    let data: DBMessageData?
}

/// Decoded JSON from the `message.data` column.
nonisolated struct DBMessageData: Sendable, Codable {
    let role: String?
    let time: DBTimestamp?
    let parentID: String?
    let modelID: String?
    let providerID: String?
    let mode: String?
    let agent: String?
    let path: DBPath?

    nonisolated struct DBTimestamp: Sendable, Codable {
        let created: Int64?
    }

    nonisolated struct DBPath: Sendable, Codable {
        let cwd: String?
        let root: String?
    }

    private enum CodingKeys: String, CodingKey {
        case role, time, parentID, modelID, providerID, mode, agent, path
    }
}

// MARK: - Part

/// Represents a row from the `part` table.
struct DBPart: Sendable {
    let id: String
    let messageId: String
    let sessionId: String
    let timeCreated: Int64
    let timeUpdated: Int64
    let data: DBPartData?
}

/// Decoded JSON from the `part.data` column.
nonisolated struct DBPartData: Sendable, Codable {
    let type: String?
    let callID: String?
    let tool: String?
    let state: DBPartState?

    private enum CodingKeys: String, CodingKey {
        case type, callID, tool, state
    }
}

/// Decoded state object within `part.data.state`.
nonisolated struct DBPartState: Sendable, Codable {
    let status: String?
    let input: DBAnyCodable?
    let output: DBAnyCodable?
    let title: String?

    private enum CodingKeys: String, CodingKey {
        case status, input, output, title
    }
}

/// A type-erased Codable wrapper for arbitrary JSON values.
/// Used for `part.data.state.input` and `part.data.state.output` which can be
/// objects, arrays, strings, numbers, or null.
nonisolated struct DBAnyCodable: Sendable, Codable {
    let value: DBAnyCodableValue

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            value = .null
        } else if let string = try? container.decode(String.self) {
            value = .string(string)
        } else if let int = try? container.decode(Int64.self) {
            value = .int(int)
        } else if let double = try? container.decode(Double.self) {
            value = .double(double)
        } else if let bool = try? container.decode(Bool.self) {
            value = .bool(bool)
        } else if let dict = try? container.decode([String: DBAnyCodable].self) {
            value = .object(dict)
        } else if let array = try? container.decode([DBAnyCodable].self) {
            value = .array(array)
        } else {
            value = .null
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case .null:
            try container.encodeNil()
        case .string(let s):
            try container.encode(s)
        case .int(let i):
            try container.encode(i)
        case .double(let d):
            try container.encode(d)
        case .bool(let b):
            try container.encode(b)
        case .object(let dict):
            try container.encode(dict)
        case .array(let arr):
            try container.encode(arr)
        }
    }
}

/// The underlying value types for `DBAnyCodable`.
nonisolated enum DBAnyCodableValue: Sendable {
    case null
    case string(String)
    case int(Int64)
    case double(Double)
    case bool(Bool)
    case object([String: DBAnyCodable])
    case array([DBAnyCodable])
}

// MARK: - Todo

/// Represents a row from the `todo` table.
struct DBTodo: Sendable {
    let sessionId: String
    let position: Int64
    let content: String
    let status: String
    let priority: String
    let timeCreated: Int64
    let timeUpdated: Int64
}
