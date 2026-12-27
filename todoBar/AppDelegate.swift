import AppKit
import KeyboardShortcuts
import Sparkle
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var store: TodoStore!
    private let shortcutStore: ShortcutStore
    private var panelController: TodoPanelController!
    #if !DEBUG
    private var updaterController: SPUStandardUpdaterController!
    #endif
    private lazy var settingsWindowController = SettingsWindowController(shortcutStore: shortcutStore)

    override init() {
        shortcutStore = ShortcutStore()
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        Appearance.saved().apply()

        store = TodoStore()
        panelController = TodoPanelController(store: store, shortcutStore: shortcutStore) { [weak self] in
            self?.settingsWindowController.window?.isVisible == true
        }

        // A development build must never replace itself with a release.
        #if !DEBUG
        updaterController = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        #endif

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            #if DEBUG
            let image = NSImage(systemSymbolName: "ladybug", accessibilityDescription: "Lanebar Dev")
            #else
            let image: NSImage? = .todoBarGlyph
            #endif
            image?.isTemplate = true
            button.image = image
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        KeyboardShortcuts.onKeyUp(for: .togglePanel) { [weak self] in
            guard let self, let button = self.statusItem.button else { return }
            self.panelController.toggle(relativeTo: button)
        }
    }

    /// Also when Sparkle relaunches the app or the user logs out.
    func applicationWillTerminate(_ notification: Notification) {
        store.resetForPanelClose()
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseUp {
            showMenu(for: sender, event: event)
        } else {
            panelController.toggle(relativeTo: sender)
        }
    }

    private func showMenu(for button: NSStatusBarButton, event: NSEvent) {
        let menu = NSMenu()

        if store.isReadOnly {
            let retryItem = NSMenuItem(title: "⚠︎ Couldn't load data — Retry", action: #selector(retryLoad), keyEquivalent: "")
            retryItem.target = self
            menu.addItem(retryItem)
            menu.addItem(.separator())
        } else if store.saveFailed {
            let retryItem = NSMenuItem(title: "⚠︎ Couldn't save — Retry", action: #selector(retrySave), keyEquivalent: "")
            retryItem.target = self
            menu.addItem(retryItem)
            menu.addItem(.separator())
        } else if store.startedFreshFromCorrupt {
            let noticeItem = NSMenuItem(title: "Started a new list — old file kept as .corrupt", action: nil, keyEquivalent: "")
            noticeItem.isEnabled = false
            menu.addItem(noticeItem)
            menu.addItem(.separator())
            store.startedFreshFromCorrupt = false
        }

        let clearCompletedItem = NSMenuItem(title: "Clear completed", action: #selector(clearCompleted), keyEquivalent: "")
        clearCompletedItem.target = self
        clearCompletedItem.isEnabled = store.hasCompletedItems(tabIndex: store.activeTabIndex)
        menu.addItem(clearCompletedItem)

        let versionItem = NSMenuItem(title: "Lanebar v\(Self.appVersion)", action: nil, keyEquivalent: "")
        versionItem.isEnabled = false
        menu.addItem(versionItem)

        #if !DEBUG
        let updateItem = NSMenuItem(
            title: "Check for Updates…", action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)), keyEquivalent: ""
        )
        updateItem.target = updaterController
        menu.addItem(updateItem)
        #endif

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: "")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "")
        quitItem.target = self
        menu.addItem(quitItem)

        NSMenu.popUpContextMenu(menu, with: event, for: button)
    }

    private static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    }

    @objc private func clearCompleted() {
        withAnimation(Theme.removal) { store.clearCompleted(tabIndex: store.activeTabIndex) }
    }

    @objc private func retryLoad() {
        store.apply(PersistenceManager.load())
    }

    @objc private func retrySave() {
        store.retrySave()
    }

    @objc private func openSettings() {
        // The panel stays open: Settings goes beside it. Clicks in Settings aren't "outside" clicks —
        // that monitor is global, so it only sees other apps' clicks.
        NSApp.activate(ignoringOtherApps: true)
        settingsWindowController.show(besidePanel: panelController.openPanelFrame)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
