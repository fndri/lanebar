# todoBar Spec

A macOS menu bar todo app in Swift + SwiftUI. Target macOS 13+.
The only allowed external dependency is KeyboardShortcuts (sindresorhus).
Lightweight and simple is the top priority.

## Menu bar behavior
- No Dock icon (LSUIElement, already set).
- Left click: toggle the main todo panel only. Nothing else.
- Right click: an NSMenu with "Settings…", "Launch at Login" (checkmark toggle,
  via SMAppService), a separator, and "Quit".
- Implement the todo panel with NSStatusItem + NSPanel (do NOT use MenuBarExtra).
  It must appear over full-screen apps: collectionBehavior should include
  .canJoinAllSpaces and .fullScreenAuxiliary.
  Clicking outside the panel closes it. When opened, the input field is focused
  immediately.

## Structure
- Up to 4 tabs (folders). Adding is disabled when there are 4.
  Tabs can be added, renamed, and deleted.
  - A compact tab bar sits at the top of the panel, above the Now lane.
  - A "+" button at the end of the tab bar adds a tab; it is hidden or
    disabled when there are 4 tabs. A new tab is named "Untitled" and
    immediately enters rename mode.
  - Double-click a tab to rename it inline. Enter commits, Esc cancels
    (same rule as item editing: Esc while renaming must not close the panel).
  - Right-click a tab shows a context menu with "Rename" and "Delete".
  - Deleting a tab that has items asks for confirmation first; deleting an
    empty tab needs no confirmation. The last remaining tab cannot be
    deleted (Delete is disabled).
  - An empty name on commit is not allowed: revert to the previous name.
  - Switching tabs clears the selection, cancels any inline edit, and
    focuses the Now input field.
- Each tab has two lanes, Now and Ltr, stacked vertically (Now on top, Ltr below).
- New items are added to the currently focused lane.
- Completed items are just shown as checked. No automatic deletion.

## Keyboard (every shortcut is customizable in Settings; these are the defaults)
- Toggle panel (global): ⌃⌥Space
- Add item: Enter (in the input field)
- Move selection up/down: ↑ / ↓
- Switch lane focus (Now ↔ Ltr): Tab
- Move selected item to the other lane: ⌘M
- Move selected item up/down within its lane: ⌘↑ / ⌘↓
- Toggle complete: Space
- Edit: E
- Delete: ⌘⌫
- Switch tab: ⌘1–⌘4, previous/next tab: ⌘[ / ⌘]
- Copy current tab as Markdown: ⌘⇧C
  (format: "## Now" followed by - [ ] / - [x] items, then "## Ltr")
- Close panel: Esc

## Settings window (Right click → Settings…, a separate regular window)
- A "Shortcuts" section with a recorder for every action above.
  Use KeyboardShortcuts.Recorder for the global shortcut.
  For in-app shortcuts, build a custom recorder, store bindings in UserDefaults,
  and handle them with an NSEvent local monitor.
  Warn on duplicate bindings, and include a "Restore Defaults" button.
- Do not add any other settings.

## Storage
- A single file: ~/Library/Application Support/todoBar/data.json.
  Save immediately on every change.
- The last active tab index is persisted too — the one piece of UI state
  worth remembering across restarts.

## Stages
Do not build everything at once. Stop after each stage so I can run it in Xcode:
1. Left click on menu bar icon → NSPanel, Now/Ltr lanes for a single tab,
   add/complete/delete, JSON storage
2. Right-click menu (Settings window as an empty shell, Launch at Login, Quit)
3. All keyboard controls (hardcoded defaults)
4. Tabs (max 4)
5. Global shortcut + Markdown copy
6. Shortcut customization in Settings (switch the shortcuts from stages 3 and 5
   to read from settings)
