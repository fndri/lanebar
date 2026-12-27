# Lanebar Spec

A macOS menu bar todo app in Swift + SwiftUI. Target macOS 14+ on Apple silicon.
The only allowed external dependencies are KeyboardShortcuts (sindresorhus)
and Sparkle (updates).
Lightweight and simple is the top priority.

## Menu bar behavior
- No Dock icon (LSUIElement, already set).
- Left click: toggle the main todo panel only. Nothing else.
- Right click: an NSMenu with, in order:
  - Only after a load problem (see "Storage"), at the top with a separator
    below: "⚠︎ Couldn't load data — Retry" while data.json can't be read,
    or "⚠︎ Couldn't save — Retry" after a save failed, or, once, a
    disabled "Started a new list — old file kept as .corrupt".
  - "Clear completed" — removes all completed items from both lanes of the
    current tab, no confirmation. Disabled when the current tab has no
    completed items.
  - "Lanebar v<version>" — disabled/grey, version read from
    CFBundleShortVersionString.
  - "Check for Updates…" — see "Updates". Not in Debug builds.
  - a separator
  - "Settings…"
  - a separator
  - "Quit"
  No "Launch at Login" here (it lives in Settings instead), and no
  "Reset list" item.
- Implement the todo panel with NSStatusItem + NSPanel (do NOT use MenuBarExtra).
  It must appear over full-screen apps: collectionBehavior should include
  .canJoinAllSpaces and .fullScreenAuxiliary.
  Clicking outside the panel closes it. On open: nothing is selected, the
  focused lane is Now, and no row is in edit mode — see "Adding items" below
  for what Enter does from this state.
- Focus returns to the previous app (like Spotlight/Raycast): when the panel
  opens, Lanebar remembers the frontmost app (unless it's Lanebar itself).
  When the panel closes via Esc, the global shortcut or the menu bar icon and
  Lanebar is still the active app, that app is reactivated so it gets
  keyboard focus back. Nothing happens when the panel closed because another
  app was clicked (it's already active), when the remembered app has quit or
  there wasn't one, or while the Settings window is open (Lanebar stays in
  front).
- Background: solid, #F7F8F5 in light mode and #121212 in dark mode, so text
  contrast is the same on any wallpaper. It follows the light/dark appearance
  (the system's, unless set to Light or Dark in Settings). 12pt corner radius
  and a 0.5pt edge in the rule color.
- Menu bar icon: a template image drawn in code — a standing line beside an
  item, and a fallen line below it. (Debug builds use a ladybug.)

## Visual design
- All colors and sizes live in one file, Theme.swift, so they can be tweaked
  in one place.
- Panel width 320pt; the tabs, rules and lane counts are inset 12pt.
- Panel height fits its content:
  - Grows as items are added and shrinks as they're removed or cleared. It
    also updates when switching tabs, opening a new row, and editing an item
    whose text wraps to more lines.
  - Minimum: tab bar + both lane counts + their "Add to…" rows.
  - Maximum: ~70% of the screen's visible height; beyond that the lanes
    scroll inside the panel.
  - The top edge stays anchored under the menu bar icon; only the bottom
    edge moves.
  - When a lane scrolls, the row being typed in stays visible: opening a
    new row (Enter, "Add to…", or empty space) wherever it's inserted, each
    next row in continuous entry, and an item edit (E). If an edited row
    wraps taller than the lane, the caret's line stays visible. Keyboard
    selection scrolls the selected row into view. Scrolling is the minimum
    needed (not always to the bottom), never moves keyboard focus, and
    causes no "Publishing changes from within view updates" warnings.
  - Keep the native List; its content height is measured (not a hand-rolled
    list for intrinsic sizing). Resizing must not cause "Publishing changes
    from within view updates" warnings or move keyboard focus.
- Colors (light / dark):
  - Ink #151C19 / #F7F8F5: item text and the active tab.
  - Accent #126047 / #8FD6BA: the focused lane's count, name, lines and
    "+". Never used to fill a selection.
  - Muted #5C6761 / #A3AFA8: inactive tabs, the unfocused lane, done items
    and their lines, the "×" and "Add to…" text.
  - The other lane's lines and "+" #7F8C85 / #909D96. Rules #E1E5E0 / #303030.
    Selection #EAEEEA / #262626.
  - The app's accent color (text cursor, Settings controls, dialogs) is
    #126047 / #2A8A68. macOS uses it when the user's own accent color is
    Multicolor.

## Structure
- Up to 4 tabs (folders). Adding is disabled when there are 4.
  Tabs can be added, renamed, and deleted.
  - A row of tabs, 13pt, in a 28pt high bar with the rule right at its bottom.
    They are equally wide (96pt, or an equal share of the width once that no
    longer fits), but a name that needs more takes the room shorter ones can
    spare. Each shows, centered, the tab's name and its unfinished-item count
    (12pt, hidden at 0). The active tab is semibold ink with a 2pt accent line as
    wide as the tab under it, lying on the rule; the line slides to the new tab
    on a switch (at once with Reduce Motion). Inactive ones are medium muted;
    there is no fill. Only when the names don't all fit are the
    longest truncated. A "+" sits at the right edge while
    there are fewer than 4 tabs. No app-name header and no gear icon.
  - The tab being renamed is a text field on the selection color, as wide as the
    tab, its text centered.
  - New Tab (⌘T) does the same as clicking "+" and does nothing at 4 tabs.
    Like any click elsewhere, it first ends an open new row (saved if it
    has text, discarded if empty) or item edit (saved).
  - A new tab is named "Untitled" and immediately enters rename mode with
    the whole name selected, so typing replaces it. Return saves the typed
    name (blank → stays "Untitled"). Esc, clicking elsewhere, or closing the
    panel keeps "Untitled". In every case rename mode ends — no lingering
    cursor in the tab.
  - Right-click a tab shows a context menu with "Rename" and "Delete".
    Decision: rename is reached only through this menu — there is no
    double-click rename (stacking a
    double-tap gesture next to the single-tap "switch tab" gesture delayed
    every single click). Renaming is inline; Enter commits, Esc cancels
    (same rule as item editing: Esc while renaming must not close the panel).
    Clicking elsewhere also cancels (keeps the previous name).
  - Delete Tab (⌘W) does the same as "Delete" in the tab context menu,
    on the current tab. Like any click elsewhere, it first ends an open new
    row (saved if it has text, discarded if empty) or item edit (saved),
    and a rename keeps the old name. On the last remaining tab ⌘W does
    nothing at all (the panel stays open). Only in the panel: ⌘W in the
    Settings window still closes Settings.
  - Deleting a tab that has items asks for confirmation first; deleting an
    empty tab needs no confirmation. The dialog reads: title
    Delete "<tab name>"?, message "This tab has <n> items. You can undo
    with ⌘Z." (n counts every item in both lanes, done or not; "1 item"
    when singular). In the confirmation dialog Delete is
    the default button: Return confirms, Esc cancels. Those keys belong to
    the dialog only (never reach the panel's shortcuts), and the panel
    stays open after either choice. If the panel closes while the dialog is
    open (outside click, hotkey, icon), that counts as Cancel: the dialog
    is dismissed and doesn't come back on the next open. The last remaining tab cannot be
    deleted (Delete is disabled).
  - An empty name on commit is not allowed: revert to the previous name.
  - Switching tabs clears the selection, cancels any inline edit or
    in-progress new row, and focuses the Now lane.
- Each tab has two lanes, Now and Next, stacked vertically (Now on top, Next below),
  with a 1pt rule under the tabs and between the lanes.
- New items are added to the currently focused lane — see "Adding items".
- Completed items are just shown struck through. No automatic deletion.

## Lane count and name
- A 42pt column on the left of each lane, 8pt from its rows: its
  number of unfinished items
  (34pt medium; three digits shrink to fit) above its name, "Now" /
  "Next" (13pt semibold), both centered in the column. It stays put while the lane's items scroll.
- Only the focused lane's count, name and the lines beside its open items are
  in the accent color; the other lane's are grey. They change together whenever
  the focused lane does (Tab, a click, ⌘M, switching tabs). This is the only
  indicator of which lane Enter will add to.

## Rows
- Item text: 15pt regular in both lanes. Wraps, never
  truncates. No dividers between rows. Row minimum height 24pt, no space in between.
- No checkbox. A short line (3pt thick, 15pt long) stands beside each
  open item and is the button that completes it. Its click target is 23pt
  wide and as tall as the row. While the pointer is over an open item's line,
  it leans slightly to show it can be clicked; a fallen line never leans.
- Completing an item: the line falls over from its foot until it lies flat at
  the strikethrough's height and turns muted, then runs on through the text as
  its strikethrough (every wrapped line). The two are one continuous stroke:
  same height, thickness and color, no seam. The text turns muted at once.
  Uncompleting plays it backwards. The same happens however it was completed
  (click, Space, undo/redo). With Reduce Motion on, it changes at once.
- Deleting an item ("×", ⌘⌫) or Clear completed: the row fades while the rows
  below close the gap, 0.2s. At once with Reduce Motion on.
- Selection: a subtle neutral rounded-rect fill (6pt radius).
  The text keeps its weight. Never the accent color.
- Only one item is selected in the whole panel at a time. Whenever the
  focused lane changes (Tab, clicking into the other lane, opening a new
  row there, ⌘M following the moved item), the lane being left loses its
  selection.
- Text fields (new row, item edit) have no background, border or focus
  ring: the text blends into the row, in both modes.
- The new row looks like a normal row being typed into: the same standing
  line (not clickable), and its text starts at exactly the same x as item text.
- The delete ("×") button only shows on hover or while the row is selected.
  Its space is always kept free, so showing it never re-wraps the text.
- Clicking anywhere on a row (not just the text) selects it; the line and
  delete button keep their own separate click targets.

## Adding items
There is no always-visible input field. Instead:
- Empty lane: a "+ Add to Now" / "+ Add to Next" row ("+" in the color of that lane's lines) shows
  at the top of that lane. Clicking it starts a new row there.
- Non-empty lane: no input row is shown.
- New Item (default Enter) with an item selected → inserts a new empty row
  directly below it, in edit mode.
- New Item with nothing selected → inserts a new empty row at the bottom of
  the focused lane, in edit mode.
- On panel open: nothing is selected, focused lane is Now, so New Item adds
  to the bottom of Now. Tab still switches the focused lane.
- Clicking empty space in a lane below its last item → new row at the
  bottom of that lane. That space is an invisible 32pt strip under the
  last item, no taller.
- Continuous entry: New Item on a new row that has text saves it and
  immediately opens another new row directly below it, still in edit mode.
  New Item on an EMPTY new row ends entry, removes that empty row, and
  selects the last item that was saved in that session (if any).
- An empty new row is discarded on New Item, Esc, or losing focus. Esc on a
  new row that has text also discards it (same rule as cancelling an item
  edit).

## Clicking elsewhere while editing
- Clicking anywhere else in the panel while a new row or an item edit is
  open first ends it: an empty new row is discarded, a new row with text is
  saved, an item edit is saved. (Esc and ↑/↓ still cancel instead.)
- Committing an item edit with EMPTY text (Return or clicking elsewhere)
  deletes the item. It is one undo step: ⌘Z brings the item back with its
  original text. Esc and ↑/↓ still cancel the edit, keeping the original
  text. (Tab rename is different: blank keeps the previous name.)
- Closing the panel (clicking outside it, the global hotkey, or the menu
  bar icon) applies the same rule first: a new row with text is saved, an
  empty one discarded, an item edit saved, and a tab rename keeps the old
  name. (Esc keeps its own rules: it cancels the entry, and only closes
  the panel when nothing is being edited.)
- Then the click does its own action on the FIRST click — selects that item,
  switches the focused lane, or opens a new row there. Never a second click.
- Every click in a lane sets the focused lane to that lane.

## Esc / Return routing
- Esc and Return go to the active text field first (tab rename, new row,
  item edit). Only when nothing is being edited does Esc close the panel.
- Korean (and other) IME composition: New Item never acts while the field
  has marked/uncommitted text (NSTextView.hasMarkedText()) — composition
  must finish first.
- E still starts editing the selected item's text; all other shortcuts are
  unchanged.

## Keyboard (defaults; only those marked * can be customized in Settings)
- Toggle panel (global)*: unset by default (⌃⌥Space conflicts with macOS's
  "Select next source in Input menu"). The user sets it in Settings;
  clicking the menu bar icon always works regardless.
- New item: Enter (see "Adding items" for exactly what this does depending
  on selection and whether a new row is already open)
- Move selection up/down: ↑ / ↓
  (Decision: ↑/↓ while editing an item cancels the edit, discarding the
  change, and moves the selection. This is intentional.)
- Switch lane focus (Now ↔ Next): Tab. An open new row is ended first:
  saved if it has text, discarded if empty.
- Move selected item to the other lane*: ⌘M
- Move selected item up/down within its lane*: ⌥↑ / ⌥↓ (never while a text
  field is being edited — there ⌥↑/⌥↓ keep moving the text cursor)
- Toggle complete*: Space
- Edit: E
- Delete*: ⌘⌫
- Switch tab: ⌘1–⌘4
- New tab*: ⌘T
- Delete tab*: ⌘W (see "Structure"; undoable like the context menu Delete)
- Undo / Redo: ⌘Z / ⇧⌘Z (see "Undo / Redo")
- Copy current tab as Markdown: ⌘⇧C
  (format: "## Now" followed by - [ ] / - [x] items, then "## Next")
- Close panel: Esc

## Undo / Redo
- ⌘Z undoes, ⇧⌘Z redoes. Fixed, shown read-only in Settings.
- Undoable: add, delete, edit text, toggle complete, move to other lane,
  reorder, Clear completed, new tab, rename tab, delete tab. Switching tabs
  is not undoable.
- In memory only: the last 50 actions, gone on quit.
- Snapshot-based: before each undoable change a copy of the whole data is
  kept; undo/redo puts a copy back. No per-action inverse operations.
- While a text field is being edited, ⌘Z / ⇧⌘Z belong to that field
  (normal text undo), not the app.
- After undo/redo, the affected tab is shown and the affected item selected
  (when it still exists).
- Undo/redo is saved to data.json like any other change.

## Settings window (Right click → Settings…, a separate regular window)
- Opening Settings doesn't close the panel. If the panel is open, Settings
  is placed beside it (left of it if there's room, else right) so they
  don't overlap; a Settings window that's already showing isn't moved.
  Clicks inside Settings don't count as outside clicks, so the panel stays
  open while Settings is used; clicks in other apps still close it.
  While a shortcut is being recorded, keys go only to the recorder, never
  to the panel.
- A standard macOS settings window with toolbar tabs. It always opens on
  General (the last tab isn't remembered); choosing Settings… while it's
  already showing just brings it forward:
  - General (gearshape icon): a "Launch at Login" checkbox (via SMAppService;
    it always shows the real state, re-read when shown and after each change),
    and "Appearance": a segmented picker System / Light / Dark (default
    System). It applies immediately to the panel and the Settings window
    and is stored in UserDefaults.
  - Shortcuts (keyboard icon): the shortcut list, with a "Restore Defaults"
    button at the bottom.
- Do not add any other settings.
- Shortcut list: action name on the left, its binding on the right, in
  collapsible groups (DisclosureGroup), all expanded by default:
  - Global: toggle panel
  - Items: new item, move selection up/down, switch lane focus, move to
    other lane, toggle complete, edit, delete, reorder up/down
  - Tabs: ⌘1–⌘4, new tab, delete tab
  - Other: undo, redo, copy as Markdown, close panel
- Only the actions marked * under "Keyboard" are customizable. Every other
  shortcut is fixed: shown greyed out and read-only (no recorder, no clear
  button). Saved customizations for actions that are now fixed are removed
  on launch, so those actions use their defaults.
- Use KeyboardShortcuts.Recorder for the global shortcut.
  For in-app shortcuts, build a custom recorder, store bindings in UserDefaults,
  and handle them in the panel with an AppKit local keyDown monitor
  (NSEvent.addLocalMonitorForEvents), scoped to the panel window, installed
  when the panel opens and removed when it closes. Handled keys are swallowed
  so the List doesn't also act on them. Not SwiftUI .onKeyPress: its handler
  runs inside a view update, so store changes made there are flagged as
  "Publishing changes from within view updates".
- Recorder behavior (in-app shortcuts): clicking a recorder shows
  "Press shortcut…" and captures the next key combo. While recording, Esc
  cancels recording only — it must not close any window or trigger any
  action. Plain keys with no modifiers are allowed (defaults already use
  Space, arrows). A customizable action can be cleared (left unbound) with
  a small "×" button.
- Conflicts: recording a combo already used by any shortcut in the app
  (customizable or fixed, including the global toggle) is rejected — the
  recording is cancelled, the old binding stays, and the conflicting row
  flashes red for ~1.5 s. If that row's group is collapsed, it is expanded
  first so the flash is visible. Same for the global toggle's recorder.
- Whether a binding fires while a text field is being edited depends on the
  binding itself, not the action: a binding with no Cmd/Ctrl/Option (plain
  keys, Shift+key, arrows, Tab, Space, Return, Esc) only fires when no text
  field is active, except for the handful that must still work inside one
  (↑/↓ out of a row's edit field, Tab, Return for New Item, and Esc). A
  binding that includes Cmd/Ctrl/Option always fires, except Move Item
  Up/Down, which never fires while a text field is being edited. This makes rebinding
  safe — e.g. rebinding Delete to a plain letter won't eat that letter while
  typing a new item.
- Changes take effect immediately, no restart, and are stored in
  UserDefaults. The panel's key handler reads bindings from the
  shortcut store instead of hardcoded values; default behavior is
  unchanged until something is customized.

## Storage
- A single file: ~/Library/Application Support/Lanebar/data.json.
- The app was called todoBar before. On the first launch, if there is no data.json
  yet, the one in ~/Library/Application Support/todoBar/ is copied (and left in
  place); if it's there but can't be copied, nothing is saved until Retry works.
  Settings (shortcuts, appearance) are copied once from the old bundle id.
  Save immediately on every change.
- Owner-only: the data folder is 0700 and data.json 0600 (files from older
  versions are tightened on launch).
- The last active tab index is persisted too — the one piece of UI state
  worth remembering across restarts.
- Loading data.json:
  - Missing → default data (one "Main" tab), saved.
  - Can't be read (permissions, lock, I/O error) → a few quick retries. If
    it still fails, nothing is created or saved: the panel is read-only
    (no edits, nothing saved) and the right-click menu shows
    "⚠︎ Couldn't load data — Retry". Saving stays off until a load succeeds.
  - Read but can't be decoded (corrupt) → renamed to
    data.json.corrupt-<time> and a new list is started and saved; the
    right-click menu says so once. If it can't be renamed, it's treated as
    unreadable, so it is never overwritten.
  - No backups.
- Saving: if writing data.json fails (disk full, permissions…), the change
  stays in the panel and the right-click menu shows "⚠︎ Couldn't save —
  Retry". Retry (or any later change) saves the current data again; the
  item disappears once a save succeeds.

## Updates
- Sparkle, with its standard windows. The feed is appcast.xml on the latest GitHub
  release. Updates must carry a valid EdDSA signature.
- Whether to check automatically is asked once, by Sparkle, on the second launch.
  "Check for Updates…" always works.
- This is the app's only network connection. No system profile is sent.
- Debug builds never check, so they can't replace themselves with a release.

## Stages
Do not build everything at once. Stop after each stage so I can run it in Xcode:
1. Left click on menu bar icon → NSPanel, Now/Next lanes for a single tab,
   add/complete/delete, JSON storage
2. Right-click menu (Settings window as an empty shell, Launch at Login, Quit)
3. All keyboard controls (hardcoded defaults)
4. Tabs (max 4)
5. Global shortcut + Markdown copy
6. Shortcut customization in Settings (switch the shortcuts from stages 3 and 5
   to read from settings)
