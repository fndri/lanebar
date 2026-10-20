# todoBar Spec

A macOS menu bar todo app in Swift + SwiftUI. Target macOS 13+.
The only allowed external dependency is KeyboardShortcuts (sindresorhus).
Lightweight and simple is the top priority.

## Menu bar behavior
- No Dock icon (LSUIElement, already set).
- Left click: toggle the main todo panel only. Nothing else.
- Right click: an NSMenu with, in order:
  - "Clear completed" — removes all completed items from both lanes of the
    current tab, no confirmation. Disabled when the current tab has no
    completed items.
  - "todoBar v<version>" — disabled/grey, version read from
    CFBundleShortVersionString.
  - a separator
  - "Settings…"
  - a separator
  - "Quit"
  No "Launch at Login" here (it lives in Settings instead), and no
  "Reset list" or "Check for updates" items.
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
- Toggle panel (global): unset by default (⌃⌥Space conflicts with macOS's
  "Select next source in Input menu"). The user sets it in Settings;
  clicking the menu bar icon always works regardless.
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
- A "General" section above the Shortcuts list, with a "Launch at Login"
  checkbox (via SMAppService).
- A "Shortcuts" section with a recorder for every action above.
  Use KeyboardShortcuts.Recorder for the global shortcut.
  For in-app shortcuts, build a custom recorder, store bindings in UserDefaults,
  and handle them with an NSEvent local monitor.
  Warn on duplicate bindings, and include a "Restore Defaults" button.
- Do not add any other settings.
- Layout: General section first, then one "Shortcuts" list, action name on
  the left and its recorder on the right, grouped into:
  - Global: toggle panel
  - Items: add, move selection up/down, switch lane focus, move to other
    lane, toggle complete, edit, delete, reorder up/down
  - Tabs: ⌘1–⌘4, previous/next tab
  - Other: copy as Markdown, close panel
  A "Restore Defaults" button sits at the bottom.
- Recorder behavior (in-app shortcuts): clicking a recorder shows
  "Press shortcut…" and captures the next key combo. While recording, Esc
  cancels recording only — it must not close any window or trigger any
  action. Plain keys with no modifiers are allowed (defaults already use
  Space, E, arrows, Tab). A duplicate binding shows an inline warning next
  to both conflicting rows and is not saved until resolved. An action can
  be cleared (left unbound) with a small "×" button.
- Whether a binding fires while a text field is being edited depends on the
  binding itself, not the action: a binding with no Cmd/Ctrl/Option (plain
  keys, Shift+key, arrows, Tab, Space, Return, Esc) only fires when no text
  field is active, except for the handful that must still work inside one
  (↑/↓ out of the add-item field, Tab, Return for Add Item, and Esc). A
  binding that includes Cmd/Ctrl/Option always fires. This makes rebinding
  safe — e.g. rebinding Delete to a plain letter won't eat that letter while
  typing a new item.
- Changes take effect immediately, no restart, and are stored in
  UserDefaults. The panel's keyDown monitor reads bindings from the
  shortcut store instead of hardcoded values; default behavior is
  unchanged until something is customized.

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
