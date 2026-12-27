<div align="center">

<img src="todoBar/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="104" alt="">

# Lanebar

**What you're doing now, and what's next. In your Mac's menu bar.**

<a href="https://github.com/fndri/lanebar/releases/latest/download/Lanebar.dmg"><img src="docs/download.png" width="216" alt="Download for Mac"></a>&nbsp;&nbsp;<a href="https://fndri.github.io/lanebar/"><img src="docs/try.png" width="216" alt="Try it in your browser"></a>

Free and open source · Apple silicon · macOS 14 or later

<a href="https://fndri.github.io/lanebar/">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/demo-dark.gif">
  <img src="docs/demo-light.gif" width="760" alt="Lanebar's panel under the menu bar. An item is added with Return, completed with Space so that the line beside it falls over and strikes it through, moved to Next with Command-M, and brought back with Command-Z.">
</picture>
</a>

</div>

## Two lists are enough

Most to-do apps end up holding everything you might ever do. Lanebar holds the next few hours.

There are no due dates, priorities, labels or inbox. If you're doing it, it's in **Now**. If you aren't, it's in **Next**. Up to four tabs keep work and home apart.

Open it over any app, even a full-screen one. Close it and you're back where you were typing.

## No checkboxes

Every item has a line standing beside it. Finish the item, and the line falls over and crosses it out. [Knock one over](https://fndri.github.io/lanebar/) in your browser.

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/line-dark.gif">
  <img src="docs/line-light.gif" width="760" alt="Three items are completed one after another. Each time, the line beside the item tips over and runs on through the text as its strikethrough.">
</picture>
</div>

## No mouse needed

| Press | To |
|:--|:--|
| <kbd>return</kbd> | Add an item, then another |
| <kbd>↑</kbd> <kbd>↓</kbd> | Select |
| <kbd>space</kbd> | Complete it, or bring it back |
| <kbd>E</kbd> | Edit |
| <kbd>tab</kbd> | Switch between Now and Next |
| <kbd>⌘</kbd> <kbd>M</kbd> | Move it to the other list |
| <kbd>⌘</kbd> <kbd>Z</kbd> | Undo, up to 50 steps |

<details>
<summary>All shortcuts</summary>

| Press | To |
|:--|:--|
| <kbd>⌥</kbd> <kbd>↑</kbd> / <kbd>⌥</kbd> <kbd>↓</kbd> | Reorder |
| <kbd>⌘</kbd> <kbd>⌫</kbd> | Delete |
| <kbd>⌘</kbd> <kbd>1</kbd> to <kbd>4</kbd> | Go to a tab |
| <kbd>⌘</kbd> <kbd>T</kbd> / <kbd>⌘</kbd> <kbd>W</kbd> | New tab / delete tab |
| <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>Z</kbd> | Redo |
| <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>C</kbd> | Copy the tab as a Markdown checklist |
| <kbd>esc</kbd> | Cancel, or close the panel |

In Settings you can change the shortcuts for complete, move, reorder, delete, new tab and delete tab.

</details>

To open Lanebar from anywhere, right-click its icon, choose **Settings…** and record a shortcut you like.

## Light and dark

<div align="center">
<img src="docs/themes.png" width="760" alt="The same list in Lanebar's light and dark appearance, side by side.">
</div>

It follows your Mac, or stays the way you set it. It's a native app in Swift, SwiftUI and AppKit, under 6 MB.

## Your lists stay on your Mac

There are no accounts, analytics or sync. Everything is in one plain JSON file that only your user account can read:

```
~/Library/Application Support/Lanebar/data.json
```

The only thing Lanebar connects to is GitHub, to look for a new version. It asks before doing that automatically.

## Install

1. [Download Lanebar](https://github.com/fndri/lanebar/releases/latest/download/Lanebar.dmg), open the file and drag Lanebar to **Applications**.
2. Open Lanebar. macOS will block it the first time, so close that message.
3. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**.

You only do this once. Lanebar then updates itself: right-click the icon and choose **Check for Updates…**

**Why does macOS block it?** Apple only clears apps from developers who pay for its yearly program, and Lanebar isn't in it yet. That means Apple hasn't checked this app. If you'd rather not take that on trust, read the code and build it yourself.

<details>
<summary>Build it yourself</summary>

You need a current version of [Xcode](https://developer.apple.com/xcode/). The script builds Lanebar, puts it in `/Applications` and opens it.

```bash
git clone https://github.com/fndri/lanebar.git
cd lanebar
scripts/install.sh
```

</details>

<details>
<summary>Uninstall</summary>

Quit Lanebar and move it to the Trash. To remove your lists too, delete `~/Library/Application Support/Lanebar`.

</details>

## Contributing

Found a bug or something that feels off? [Open an issue](https://github.com/fndri/lanebar/issues). For security problems, see [SECURITY.md](SECURITY.md).

Lanebar stays small on purpose, so please open an issue before building a new feature. [SPEC.md](SPEC.md) describes how everything should behave.

To work on the code, open `todoBar.xcodeproj` (the app's former name) and run the `todoBar` scheme. That builds **Lanebar Dev**, a separate app with a ladybug icon and its own data, so it never touches your real lists. Run the tests with `xcodebuild test -scheme todoBar`.

## License

[MIT](LICENSE). Lanebar uses [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) by Sindre Sorhus (MIT) and [Sparkle](https://sparkle-project.org) ([MIT-style license](https://github.com/sparkle-project/Sparkle/blob/2.x/LICENSE)).
