# AGENTS.md — Claude Island

## Project Overview

Claude Island is a macOS menu bar app (Swift/SwiftUI) that creates Dynamic Island-style
notifications from the MacBook notch for Claude Code CLI sessions. It communicates with
Claude Code via Unix socket hooks, monitors sessions in real-time, and shows tool
approval/denial UI in a notch overlay.

- **Language**: Swift 5 (with Swift 6 tools), default MainActor isolation
- **Platform**: macOS 15+
- **Build system**: Swift Package Manager (SPM)
- **Dependencies**: swift-markdown, Sparkle (auto-update), Mixpanel (analytics)

## Build Commands

```bash
# Debug build
swift build            # or: make build

# Release build (workaround for Swift 6.2.4 SIL PerfInliner crash)
swift build -c release -Xswiftc -Xllvm -Xswiftc -sil-disable-pass=PerfInliner
# or: make release

# Build and assemble .app bundle
make assemble

# Build, assemble, and launch
make run

# Clean all build artifacts
make clean             # removes .build/ and build/
```

## Testing

There are **no tests** in this project. No test targets exist in Package.swift and no
test directories are present. If you add tests, create a test target in Package.swift
and run with:

```bash
swift test                          # Run all tests
swift test --filter TestClassName   # Run a single test class
swift test --filter TestClassName/testMethodName  # Run a single test method
```

## Linting & Formatting

No SwiftLint, SwiftFormat, or other linting tools are configured. Follow the existing
code style conventions documented below.

## Project Structure

```
ClaudeIsland/
  App/           # App lifecycle (AppDelegate, SwiftUI entry point, window management)
  Core/          # Core logic (NotchViewModel, geometry, settings, screen/sound selection)
  Events/        # NSEvent monitoring (mouse, keyboard)
  Models/        # Data models (ChatMessage, SessionEvent, SessionPhase, SessionState)
  Services/      # Business logic
    Chat/        # Chat history management
    Hooks/       # Claude Code hook installation and Unix socket server
    Session/     # Agent file watching, conversation JSONL parsing, interrupt detection
    Shared/      # Process execution, process tree, terminal app detection
    State/       # SessionStore (central state actor), file sync, tool event processing
    Tmux/        # Tmux interaction, session matching, tool approval
    Update/      # Sparkle auto-update user driver
    Window/      # Window finding/focusing, Yabai integration
  UI/
    Components/  # Reusable UI components (buttons, markdown, shapes, spinners)
    Views/       # Main views (chat, instances list, notch header/menu/view)
    Window/      # NSViewController/NSWindow/NSWindowController hosting SwiftUI
  Utilities/     # Helpers (MCP formatting, phase helpers, terminal visibility)
  Resources/     # claude-island-state.py (hook script), entitlements
  Assets.xcassets/
```

## Architecture

- **Unidirectional data flow**: All state mutations go through `SessionStore.process(SessionEvent)`.
  Never mutate session state directly — always emit a `SessionEvent`.
- **Actor-based state**: `SessionStore` is a Swift `actor` for thread-safe access.
- **Singletons**: `SessionStore.shared`, `HookSocketServer.shared`,
  `ScreenSelector.shared`, `SoundSelector.shared`, `ConversationParser.shared`.
- **MVVM**: `NotchViewModel` (ObservableObject) drives SwiftUI views via `@Published`.
- **Event-driven**: Hook events from Claude Code flow through the Unix socket to
  `HookSocketServer`, which emits `SessionEvent`s processed by `SessionStore`.

## Code Style

### File Headers

Every `.swift` file must include a standard header:

```swift
//
//  FileName.swift
//  ClaudeIsland
//
//  Brief description of the file's purpose.
//
```

### Imports

- One import per line, no blank-line grouping between Apple and third-party imports.
- Standard order: Apple frameworks first, then third-party.

```swift
import Combine
import Foundation
import Mixpanel
import os.log
```

### Naming Conventions

| Entity              | Convention  | Example                              |
|---------------------|-------------|--------------------------------------|
| Types/Protocols     | PascalCase  | `SessionStore`, `ChatMessage`        |
| Enum cases          | camelCase   | `SessionPhase.waitingForInput`       |
| Functions/Methods   | camelCase   | `processHookEvent`, `handleMouseDown`|
| Properties/Vars     | camelCase   | `sessionId`, `isHovering`            |
| Constants           | camelCase   | `socketPath`, `syncDebounceNs`       |
| UserDefaults keys   | Nested enum | `private enum Keys { ... }`          |

### Types & Patterns

- **Structs** for data models (`SessionState`, `ChatMessage`, `HookEvent`).
- **Classes** for stateful managers inheriting `ObservableObject`.
- **Actors** for thread-safe shared state (`SessionStore`).
- **Enums** for state machines and discriminated unions (`SessionPhase`, `MessageBlock`,
  `SessionEvent`).
- All models conform to `Sendable`. Use `nonisolated` for cross-isolation access.
- Use `nonisolated(unsafe)` sparingly for Combine subjects that need cross-context access.

### Error Handling

- Prefer `guard` + early return over nested `if` blocks.
- Use `try?` for non-critical failures (JSON encoding, file I/O).
- Use Apple's unified logging via `os.log` `Logger` with privacy annotations:
  ```swift
  Self.logger.debug("Processing: \(String(describing: event), privacy: .public)")
  ```
- No custom error types — the codebase uses optional chaining and guard-based flows.

### Concurrency

- Swift structured concurrency: `async/await`, `Task`, `actor`.
- GCD for low-level socket operations: `DispatchQueue`, `DispatchSource`.
- `NSLock` for fine-grained locking in `HookSocketServer`.
- Combine (`CurrentValueSubject`, `AnyPublisher`) for reactive UI updates.

### Code Organization

Use `// MARK: -` sections to organize code within files:

```swift
// MARK: - Published State
// MARK: - Event Processing
// MARK: - Private
// MARK: - Debug Description
```

### Documentation

- Use `///` doc comments for public/internal APIs.
- Use `//` inline comments for implementation details.

### SwiftUI Views

- Views are in `UI/Views/` and `UI/Components/`.
- Reusable components go in `UI/Components/`.
- Window hosting infrastructure is in `UI/Window/`.

## Key Files

| File | Purpose |
|------|---------|
| `Models/SessionEvent.swift` | All event types that can mutate state |
| `Services/State/SessionStore.swift` | Central state actor — the single source of truth |
| `Models/SessionPhase.swift` | Session lifecycle state machine with transition rules |
| `Models/SessionState.swift` | Complete session state struct |
| `Services/Hooks/HookSocketServer.swift` | Unix socket server receiving Claude Code hooks |
| `Core/NotchViewModel.swift` | Main view model bridging state to SwiftUI |
| `App/ClaudeIslandApp.swift` | SwiftUI @main entry point |

## Compiler Settings

- Swift language mode: `.v5` (set in Package.swift)
- Default isolation: `MainActor` (via `-Xfrontend -default-isolation -Xfrontend MainActor`)
- This means all types are `@MainActor` by default; use `nonisolated` explicitly when needed.
