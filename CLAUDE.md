# Lanebar
Called todoBar until 0.0.9; the repo folder, project, scheme, targets and Swift module
still have that name, and so does the Debug product (todoBar.app).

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
- Debug and Release are separate apps so development never touches my real data:
  - Debug: bundle id io.github.jinyoo1021.Lanebar.dev, display name "Lanebar Dev",
    data in ~/Library/Application Support/Lanebar Dev/, ladybug menu bar icon.
  - Release: bundle id io.github.jinyoo1021.Lanebar, display name "Lanebar",
    data in ~/Library/Application Support/Lanebar/ (my real data).
  Only ever run Debug while developing or reproducing bugs. Building Release is
  fine (e.g. to check its Info.plist), but never launch a Release
  build, and never read, write or delete anything in the real Lanebar/ folder
  or the io.github.jinyoo1021.Lanebar defaults, nor in the old todoBar/ folder or the
  io.github.jinyoo1021.todoBar and com.todo.todoBar defaults (my backup from the old name).
  The data folder comes from `#if DEBUG` in PersistenceManager — keep it decided there only.

## Debugging
- Logging: use os.Logger via `Logger.input` / `Logger.focus` / `Logger.store`
  (todoBar/Utilities/Log.swift; subsystem = bundle id, `io.github.jinyoo1021.Lanebar.dev` in Debug). No print().
  Mark dynamic values `privacy: .public` or they show as <private>.
  Log errors with `Logger.<category>.failure("what failed", error)`: the full error in
  Debug, only its domain and code in Release (a full error can carry the user's home path).
  Never log todo text or keystrokes as `.public`.
  When you need me to reproduce something, run
  `log stream --predicate 'subsystem == "io.github.jinyoo1021.Lanebar.dev"' --level debug` yourself,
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

## Installing my real copy
- `scripts/install.sh` (run by me, never by Claude) builds Release into build/,
  quits the running app, replaces only /Applications/Lanebar.app (and removes the old
  /Applications/todoBar.app) and relaunches it.
- It refuses to run with uncommitted changes, so the installed app always matches a commit.
  If the build fails, the installed app is left untouched.
- To update: commit, then run `scripts/install.sh` from any directory.

## data.json format
- From now on the Release app holds my real data.
- Any change to the data.json structure (renamed or removed fields, changed types)
  must include a migration from the previous format, a bump of `AppData.version`,
  and a test that loads an old-format file without losing anything.
- Never ship a format change that makes an existing data.json fail to decode.

## Spec
The full product spec is in SPEC.md. Follow it, and do not add features that are not in it.

## Later
- Distribution will be via npm (how exactly is not decided yet). When we get there:
  - Check code signing requirements for running on other Macs
    (signing, notarization, Gatekeeper/quarantine).
  - Avoid postinstall scripts where possible.
  - Publish with npm provenance.
- Right before public release: a local update check in the right-click menu.
  - Embed only the commit hash in the binary, never an absolute path.
  - install.sh stores the repo path in the app's preferences.
  - The menu compares that repo's latest main commit with the embedded hash and
    offers "Update available — Install", which runs install.sh detached.
