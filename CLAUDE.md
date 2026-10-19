# todoBar
A macOS 13+ menu bar todo app. Swift + SwiftUI + AppKit (NSStatusItem, NSPanel).
The only external dependency is KeyboardShortcuts. Do not add any other packages.

## Rules
- Never edit .xcodeproj / project.pbxproj directly.
  If a project setting needs to change, tell me and I will do it in Xcode.
- Already configured: LSUIElement = YES, App Sandbox removed,
  minimum deployment macOS 13.0, KeyboardShortcuts package added.
- After every code change, build and make sure there are no compile errors:
  xcodebuild -scheme todoBar -configuration Debug build -quiet
- When a stage is complete, stop so I can run and verify it myself.

## Spec
The full product spec is in SPEC.md. Follow it, and do not add features that are not in it.
