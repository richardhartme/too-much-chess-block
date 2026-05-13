# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

TooMuchChessBlock is a macOS menu bar app that fetches and displays a player's recent chess.com games. It targets macOS 26.3+, built with Xcode 26.5. No test targets or Swift packages are configured.

## Build & Run

```bash
xcodebuild -project TooMuchChessBlock.xcodeproj -scheme TooMuchChessBlock -configuration Debug build
```

Primary development is via Xcode (Cmd+R). The app runs as a menu bar agent — no Dock icon.

## Architecture

### Entry point
`TooMuchChessBlockApp.swift` — `@main` App using `MenuBarExtra` with `.menu` style. `AppDelegate` sets `NSApp.setActivationPolicy(.accessory)` via `applicationWillFinishLaunching` (calling it in `App.init()` crashes because `NSApp` is nil at that point).

The menu bar icon is a custom SVG asset (`KingIcon`) loaded as an `NSImage` with its size explicitly set to 18×18pt — SwiftUI's `.frame()` modifier alone does not resize SVG assets for menu bar use.

### Data layer
`ChessService.swift` — `@MainActor @Observable` class. Fetches from the chess.com public API in two steps:
1. `GET /pub/player/{username}/games/archives` → takes the last archive URL
2. `GET` that URL → decodes all games, counts today's, keeps the last 10 (reversed) for display

The username is a module-level constant `chessUsername` at the top of `ChessService.swift`.

All requests include a `User-Agent: TooMuchChessBlock/1.0` header (chess.com may return 403 without one). The decoder uses `.convertFromSnakeCase` for `end_time` → `endTime` and `time_class` → `timeClass`.

### View
`ContentView.swift` — shows a today-game count header, then up to 10 game rows (win=green, loss=red, draw=default), then a Quit button. The `.task` modifier on the Quit button (which is always rendered) triggers `service.fetch()` each time the menu opens.

### Sandbox & networking
`TooMuchChessBlock.entitlements` grants `com.apple.security.app-sandbox` and `com.apple.security.network.client`. The entitlements file is referenced via `CODE_SIGN_ENTITLEMENTS` in the target build settings in `project.pbxproj`.
