# todoBar
A macOS 14+ menu bar todo app. Swift + SwiftUI + AppKit (NSStatusItem, NSPanel).
The only external dependency is KeyboardShortcuts. Do not add any other packages.

## Rules
- Never edit .xcodeproj / project.pbxproj directly.
  If a project setting needs to change, tell me and I will do it in Xcode.
- Already configured: LSUIElement = YES, App Sandbox removed,
  minimum deployment macOS 14.0, KeyboardShortcuts package added,
  Unit Testing Bundle target todoBarTests (Swift Testing).
- After every code change, build and make sure there are no compile errors:
  xcodebuild -scheme todoBar -configuration Debug build -quiet
- When a stage is complete, stop so I can run and verify it myself.

## Debugging
- Logging: use os.Logger via `Logger.input` / `Logger.focus` / `Logger.store`
  (todoBar/Utilities/Log.swift; subsystem = bundle id `com.todo.todoBar`). No print().
  Mark dynamic values `privacy: .public` or they show as <private>.
  When you need me to reproduce something, run
  `log stream --predicate 'subsystem == "com.todo.todoBar"' --level debug` yourself,
  tell me exactly what to do, and read the output directly.
- Tests: keyboard/selection/new-row logic lives in TodoStore methods that don't
  depend on views, and is covered by unit tests in todoBarTests (use
  `TodoStore(data:save:)` with a no-op save so tests never touch the real data.json).
  Run `xcodebuild test -scheme todoBar` after logic changes and fix failures
  yourself before handing back.
- Before reporting test results, make sure the test binary was actually rebuilt
  (use a clean build, or check the build log for the todoBarTests link step) —
  incremental builds have skipped relinking it, silently running stale tests.
  If unsure, say so.
- One kind of change at a time: don't mix visual changes with behavior changes
  in the same step.

## Spec
The full product spec is in SPEC.md. Follow it, and do not add features that are not in it.
