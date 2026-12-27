<div align="center">

<img src="todoBar/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="104" alt="">

# Lanebar

**Two short lists in your Mac's menu bar: what you're doing now, and what's next.**

[Install](#install) · [Shortcuts](#shortcuts) · [Privacy](#privacy)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/demo-dark.gif">
  <img src="docs/demo-light.gif" width="760" alt="Lanebar's panel under the menu bar. An item is added with Return, completed with Space so that the line beside it falls over and strikes it through, moved to Next with Command-M, and brought back with Command-Z.">
</picture>

</div>

## Why Lanebar

Most to-do apps want to be where you plan your life. Lanebar is for the next few hours.

- **Now and Next, nothing else.** No due dates, priorities or inbox to tidy. If you aren't doing it now, it's next.
- **Your hands stay on the keyboard.** Add, complete, move, reorder and undo without the mouse. Close the panel and you're back in the app you came from.
- **A line instead of a checkbox.** Finish something and the line beside it falls over and crosses it out.
- **Up to four tabs.** Enough to keep work and home apart, too few to get lost in.
- **Small and native.** Swift, SwiftUI and AppKit, under 6 MB. It works over full-screen apps and follows light and dark mode.

## Install

Lanebar needs a Mac with Apple silicon (M1 or later) and macOS 14 or later. There is no ready-made download yet, so you build it yourself with a current version of [Xcode](https://developer.apple.com/xcode/):

```bash
git clone https://github.com/fndri/lanebar.git
cd lanebar
scripts/install.sh
```

The script builds the app, puts it in `/Applications` and opens it. Look for the icon in your menu bar.

Then right-click the icon and choose **Settings…** to pick a shortcut that opens Lanebar from anywhere, and to have it start at login.

**Update:** run `git pull`, then `scripts/install.sh` again. Your lists are kept.

**Uninstall:** quit Lanebar and move it to the Trash. To remove your lists too, delete the [data folder](#privacy).

## Shortcuts

| Items | |
|:--|:--|
| <kbd>return</kbd> | Add an item. Keep typing and pressing it to add more |
| <kbd>↑</kbd> <kbd>↓</kbd> | Select |
| <kbd>space</kbd> | Complete, or bring back * |
| <kbd>E</kbd> | Edit |
| <kbd>⌘</kbd> <kbd>M</kbd> | Move to the other list * |
| <kbd>⌥</kbd> <kbd>↑</kbd> / <kbd>⌥</kbd> <kbd>↓</kbd> | Reorder * |
| <kbd>⌘</kbd> <kbd>⌫</kbd> | Delete * |

| Lists and tabs | |
|:--|:--|
| <kbd>tab</kbd> | Switch between Now and Next |
| <kbd>⌘</kbd> <kbd>1</kbd> to <kbd>4</kbd> | Go to a tab |
| <kbd>⌘</kbd> <kbd>T</kbd> / <kbd>⌘</kbd> <kbd>W</kbd> | New tab / delete tab * |

| Everything else | |
|:--|:--|
| <kbd>⌘</kbd> <kbd>Z</kbd> / <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>Z</kbd> | Undo / redo, up to 50 steps |
| <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>C</kbd> | Copy the tab as a Markdown checklist |
| <kbd>esc</kbd> | Cancel, or close the panel |

\* You can change these in Settings.

## Privacy

Your lists never leave your Mac. There are no accounts, analytics or sync.

The only thing Lanebar connects to is GitHub, to look for a new version. It asks before doing that automatically, and you can check yourself by right-clicking the icon and choosing **Check for Updates…**

Everything is in one plain JSON file that only your user account can read:

```
~/Library/Application Support/Lanebar/data.json
```

Back it up or move it like any other file. If it ever gets damaged, Lanebar sets it aside as `data.json.corrupt-<time>` and starts a new list instead of overwriting it.

## Development

Open `todoBar.xcodeproj` (the app's former name), choose the `todoBar` scheme and run it. Debug builds are a separate app, **Lanebar Dev**, with a ladybug icon and its own data, so they never touch your real lists.

```bash
xcodebuild test -scheme todoBar
```

[SPEC.md](SPEC.md) describes how everything should behave. Found a bug? [Open an issue](https://github.com/fndri/lanebar/issues). For security problems, see [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE). Global shortcuts use [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) by Sindre Sorhus, also MIT. Updates use [Sparkle](https://sparkle-project.org), under its [own MIT-style license](https://github.com/sparkle-project/Sparkle/blob/2.x/LICENSE).
