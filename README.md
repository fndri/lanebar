# Lanebar

A small to-do list in your Mac's menu bar. Click the icon (or press your own
global shortcut) and a panel drops down with two lists, **Now** and **Next**,
in up to four tabs. Everything works from the keyboard, and every change can
be undone with ⌘Z.

- Add with Return, move between lists with Tab, complete with Space,
  edit with E, delete with ⌘⌫, undo with ⌘Z / ⇧⌘Z
- Move an item to the other list with ⌘M, reorder with ⌥↑ / ⌥↓
- Tabs: ⌘1–⌘4 to switch, ⌘T new, ⌘W delete
- Copy the current tab as a Markdown checklist with ⇧⌘C
- Shortcuts can be changed in Settings; light, dark or system appearance

Requires macOS 14 or later.

## Privacy

Lanebar is offline-only. It makes no network connections and has no
analytics, accounts or sync. Your list never leaves your Mac.

## Where your data is stored

One plain JSON file, readable only by your user account:

```
~/Library/Application Support/Lanebar/data.json
```

Back it up or move it like any other file. If the file is ever damaged,
Lanebar keeps the old copy next to it (`data.json.corrupt-<time>`) and starts
a new list; it never overwrites a file it couldn't read.

## Build from source

1. Install a current version of Xcode.
2. Clone this repository and open `todoBar.xcodeproj`.
3. Choose the `todoBar` scheme (the app's former name) and build (⌘B) or run (⌘R).

The only dependency, [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts),
is fetched automatically by Swift Package Manager.

Debug builds are a separate app ("Lanebar Dev", ladybug icon) with their own
data folder, `~/Library/Application Support/Lanebar Dev/`, so development
never touches your real list.

## License

MIT, see [LICENSE](LICENSE). KeyboardShortcuts is © Sindre Sorhus, MIT licensed.
