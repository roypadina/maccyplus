import Defaults
import KeyboardShortcuts
import Sparkle
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
  nonisolated static let isTesting = CommandLine.arguments.contains("enable-testing")
  var panel: FloatingPanel<ContentView>!

  @objc
  private lazy var statusItem: NSStatusItem = {
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    statusItem.behavior = .removalAllowed
    statusItem.button?.action = #selector(performStatusItemClick)
    statusItem.button?.sendAction(on: [.leftMouseDown, .rightMouseUp]) // MaccyPlus: right-click menu
    statusItem.button?.image = Defaults[.menuIcon].image
    statusItem.button?.imagePosition = .imageLeft
    statusItem.button?.target = self
    return statusItem
  }()

  // Base accessibility label for the status item; kept separate from the optional
  // dynamic `title` (recent copy text) so VoiceOver always announces something
  // meaningful even when that preference is off or the app is disabled.
  private func updateStatusItemAccessibilityLabel() {
    var accessibilityLabel = NSLocalizedString("status_item_accessibility_label", comment: "")
    if isStatusItemDisabled {
      accessibilityLabel += " — \(NSLocalizedString("status_item_disabled_accessibility_suffix", comment: ""))"
    }
    statusItem.button?.setAccessibilityLabel(accessibilityLabel)
  }

  private var isStatusItemDisabled: Bool {
    Defaults[.ignoreEvents] || Defaults[.enabledPasteboardTypes].isEmpty
  }

  private var statusItemVisibilityObserver: NSKeyValueObservation?

  func applicationWillFinishLaunching(_ notification: Notification) { // swiftlint:disable:this function_body_length
    #if DEBUG
    if Self.isTesting {
      SPUUpdater(hostBundle: Bundle.main,
                 applicationBundle: Bundle.main,
                 userDriver: SPUStandardUserDriver(hostBundle: Bundle.main, delegate: nil),
                 delegate: nil)
      .automaticallyChecksForUpdates = false
      // Start from a clean slate for the isolated testing preferences.
      UserDefaults.standard.removePersistentDomain(forName: Defaults.Keys.testingSuiteName)
    }
    #endif

    // Bridge FloatingPanel via AppDelegate.
    AppState.shared.appDelegate = self

    Clipboard.shared.onNewCopy { History.shared.add($0) }
    Clipboard.shared.onNewCopy { ActionEngine.shared.handleNewCopy($0) }
    Clipboard.shared.start()

    KeyboardShortcuts.onKeyDown(for: .runDefaultAction) {
      ActionEngine.shared.runDefaultActionForCurrent()
    }

    // Wire per-action shortcuts so they're live at launch.
    ActionEngine.shared.registerShortcuts()

    // Live-reload rules when a headless CLI process (ActionsCLI) mutates them.
    DistributedNotificationCenter.default().addObserver(
      forName: .init(ActionsCLI.rulesChangedNotification), object: nil, queue: .main) { _ in
        MainActor.assumeIsolated { ActionEngine.shared.reloadRules() }
    }

    // Agent clipboard-history API: a `MaccyPlus history …` CLI process posts a request id.
    DistributedNotificationCenter.default().addObserver(
      forName: .init(HistoryAPI.requestNotification), object: nil, queue: .main) { notification in
        let reqID = notification.object as? String
        MainActor.assumeIsolated { HistoryAPI.handleRequestNotification(reqID) }
    }

    Task {
      for await _ in Defaults.updates(.clipboardCheckInterval, initial: false) {
        Clipboard.shared.restart()
      }
    }

    statusItemVisibilityObserver = observe(\.statusItem.isVisible, options: .new) { _, change in
      if let newValue = change.newValue, Defaults[.showInStatusBar] != newValue {
        Defaults[.showInStatusBar] = newValue
      }
    }

    Task {
      for await value in Defaults.updates(.showInStatusBar) {
        statusItem.isVisible = value
      }
    }

    Task {
      for await value in Defaults.updates(.menuIcon, initial: false) {
        statusItem.button?.image = value.image
      }
    }

    synchronizeMenuIconText()
    Task {
      for await value in Defaults.updates(.showRecentCopyInMenuBar) {
        if value {
          statusItem.button?.title = AppState.shared.menuIconText
        } else {
          statusItem.button?.title = ""
        }
      }
    }

    updateStatusItemAccessibilityLabel()

    Task {
      for await _ in Defaults.updates(.ignoreEvents) {
        statusItem.button?.appearsDisabled = isStatusItemDisabled
        updateStatusItemAccessibilityLabel()
      }
    }

    Task {
      for await _ in Defaults.updates(.enabledPasteboardTypes) {
        statusItem.button?.appearsDisabled = isStatusItemDisabled
        updateStatusItemAccessibilityLabel()
      }
    }
  }

  func applicationDidFinishLaunching(_ aNotification: Notification) {
    let quietLaunch = GuideLauncher.launchedAtLogin // MaccyPlus guide: read while launching
    let existingInstall = UserDefaults.standard.bool(forKey: "didShowWelcome") // before Welcome writes it
    migrateUserDefaults()
    if !AppDelegate.isTesting { _ = SoftwareUpdater.controller }
    disableUnusedGlobalHotkeys()

    // MaccyPlus: a window of ours opening (Settings, About, Guide, an update) closes the history popup right away.
    NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { note in
      guard let window = note.object as? NSWindow, window.canBecomeMain, window.sheetParent == nil else { return }
      MainActor.assumeIsolated {
        // not while the popup is busy with its own sheet, a drag or the pinned-item editor
        if !AppState.shared.suppressPopupAutoClose, !AppState.shared.popup.isClosed() { AppState.shared.popup.close() }
      }
    }

    // Welcome needs the relay before feedback reporting is set up.
    if !AppDelegate.isTesting { UsageData.endpoint = { FeedbackWindow.app.endpoint } }

    // MaccyPlus: first-launch Welcome window; its button asks for Accessibility, so no prompt at launch.
    if !AppDelegate.isTesting, !UserDefaults.standard.bool(forKey: "didShowWelcome") {
      UserDefaults.standard.set(true, forKey: "didShowWelcome")
      WelcomeWindow.show()
    }
    if !AppDelegate.isTesting { SupportPrompt.setUp() } // MaccyPlus: Ko-fi support card
    if !AppDelegate.isTesting { FeedbackPrompt.setUp() } // MaccyPlus: bug/feature reports, usage data, feedback card
    if !AppDelegate.isTesting { GuideLauncher.start(existingInstall: existingInstall, quietLaunch: quietLaunch) } // MaccyPlus

    panel = FloatingPanel(
      contentRect: NSRect(origin: .zero, size: Defaults[.windowSize]),
      identifier: Bundle.main.bundleIdentifier ?? "org.p0deje.Maccy",
      statusBarButton: statusItem.button,
      onClose: { AppState.shared.popup.reset() }
    ) {
      ContentView()
    }
  }

  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    panel.toggle(height: AppState.shared.popup.height)
    GuideLauncher.userOpenedApp() // MaccyPlus: opens what a login launch held back, once the popup closes
    return true
  }

  func applicationWillTerminate(_ notification: Notification) {
    if Defaults[.clearOnQuit] {
      AppState.shared.history.clear()
    }
  }

  private func ensureMigration(key: String, _ action: () -> Void) {
    if Defaults[.migrations][key] != true {
      action()
      Defaults[.migrations][key] = true
    }
  }

  @MainActor
  private func migrateUserDefaults() {
    ensureMigration(key: "2024-07-01-version-2") {
      // Start 2.x from scratch.
      Defaults.reset(.migrations)

      // Inverse hide* configuration keys.
      Defaults[.showFooter] = !UserDefaults.standard.bool(forKey: "hideFooter")
      Defaults[.showSearch] = !UserDefaults.standard.bool(forKey: "hideSearch")
      Defaults[.showTitle] = !UserDefaults.standard.bool(forKey: "hideTitle")
      UserDefaults.standard.removeObject(forKey: "hideFooter")
      UserDefaults.standard.removeObject(forKey: "hideSearch")
      UserDefaults.standard.removeObject(forKey: "hideTitle")
    }

    ensureMigration(key: "2025-07-04-add-jpeg-heic") {
      var types = Defaults[.enabledPasteboardTypes]
      if !types.isDisjoint(with: StorageType.images.types) {
        types.formUnion(StorageType.images.types)
      }
      Defaults[.enabledPasteboardTypes] = types
    }

    ensureMigration(key: "2026-08-12-cleanup-orphaned-history-item-contents") {
      _ = try? Storage.shared.cleanupOrphanedContents()
    }

    ensureMigration(key: "2026-08-31-sanitize-history-item-titles") {
      _ = try? Storage.shared.sanitizeTitles()
    }

    ensureMigration(key: "2026-09-15-remove-unpersistable-contents") {
      _ = try? Storage.shared.removeUnpersistableContents()
    }

    // The following defaults are not used in Maccy 2.x
    // and should be removed in 3.x.
    // - LaunchAtLogin__hasMigrated
    // - avoidTakingFocus
    // - saratovSeparator
    // - maxMenuItemLength
    // - maxMenuItems
  }

  @objc
  private func performStatusItemClick() {
    let modifierFlags = (NSApp.currentEvent?.modifierFlags ?? [])
      .union(NSEvent.modifierFlags)
      .intersection(.deviceIndependentFlagsMask)

    // MaccyPlus: right-click or control-click opens the menu; left-click is unchanged.
    if NSApp.currentEvent?.type == .rightMouseUp || modifierFlags.contains(.control) {
      showStatusMenu()
      return
    }

    if modifierFlags.contains(.option) {
      Defaults[.ignoreEvents].toggle()

      if modifierFlags.contains(.shift) {
        Defaults[.ignoreOnlyNextEvent] = Defaults[.ignoreEvents]
      }

      return
    }

    panel.toggle(height: AppState.shared.popup.height, at: .statusItem)
  }

  private func showStatusMenu() {
    guard let button = statusItem.button else { return }
    let menu = NSMenu()
    menu.autoenablesItems = false
    func item(_ title: String, _ action: Selector, key: String = "") {
      let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
      item.target = self
      menu.addItem(item)
    }
    if SupportPanel.isShowing { // the Ko-fi card is mouse-only; same three answers here
      menu.addItem(.sectionHeader(title: "Support MaccyPlus"))
      for (tag, title) in ["Tip a Coffee on Ko-fi ☕", "Ask Me in 2 Weeks", "Don't Ask Again"].enumerated() {
        item(title, #selector(statusMenuSupportAnswer(_:)))
        menu.items.last?.tag = tag
      }
      menu.addItem(.separator())
    }
    if FeedbackCardPanel.isShowing { // the feedback card is mouse-only; same four answers here
      menu.addItem(.sectionHeader(title: "Feedback for MaccyPlus"))
      for (tag, title) in ["Report a Bug…", "Request a Feature…", "Not Now", "Don't Ask Again"].enumerated() {
        item(title, #selector(statusMenuFeedbackAnswer(_:)))
        menu.items.last?.tag = tag
      }
      menu.addItem(.separator())
    }
    item(SoftwareUpdater.menuTitle, #selector(statusMenuCheckForUpdates))
    menu.items.last?.isEnabled = SoftwareUpdater.canCheck
    menu.addItem(.separator())
    item("Settings…", #selector(statusMenuSettings), key: ",")
    item("About MaccyPlus", #selector(statusMenuAbout))
    item("Show Support Prompt Now", #selector(statusMenuSupportPreview)) // ⌥ swaps it in for About; never recorded
    menu.items.last?.isAlternate = true
    menu.items.last?.keyEquivalentModifierMask = .option
    item(FeedbackKind.bug.menuTitle, #selector(statusMenuReportBug))
    item("Show Feedback Prompt Now", #selector(statusMenuFeedbackPreview)) // ⌥ swaps it in for Report a Bug; never recorded
    menu.items.last?.isAlternate = true
    menu.items.last?.keyEquivalentModifierMask = .option
    item(FeedbackKind.feature.menuTitle, #selector(statusMenuRequestFeature))
    item("MaccyPlus Guide", #selector(statusMenuGuide))
    item("Show All What's New Pages", #selector(statusMenuAllNews)) // ⌥: unreleased pages too, for review
    menu.items.last?.isAlternate = true
    menu.items.last?.keyEquivalentModifierMask = .option
    if GuideLauncher.hasNews {
      item("What's New in MaccyPlus", #selector(statusMenuNews))
      if GuideLauncher.hasPendingNews { menu.items.last?.badge = NSMenuItemBadge(string: "New") } // after a login launch
    }
    menu.addItem(.separator())
    item("Quit MaccyPlus", #selector(NSApplication.terminate(_:)), key: "q")
    menu.items.last?.target = NSApp
    menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 5), in: button)
  }

  @objc private func statusMenuCheckForUpdates() { SoftwareUpdater.check() }
  @objc private func statusMenuSettings() { AppState.shared.openPreferences() }
  @objc private func statusMenuAbout() { AppState.shared.openAbout() }
  @objc private func statusMenuSupportPreview() { SupportPrompt.present(record: false) }
  @objc private func statusMenuReportBug() { FeedbackWindow.show(.bug) }
  @objc private func statusMenuRequestFeature() { FeedbackWindow.show(.feature) }
  @objc private func statusMenuFeedbackPreview() { FeedbackPrompt.present(record: false) }
  @objc private func statusMenuFeedbackAnswer(_ sender: NSMenuItem) {
    FeedbackCardPanel.answer([FeedbackPromptState.Answer.report(.bug), .report(.feature), .notNow, .never][sender.tag])
  }
  @objc private func statusMenuGuide() { GuideWindow.showTour() }
  @objc private func statusMenuNews() { GuideWindow.showNews() }
  @objc private func statusMenuAllNews() { GuideWindow.showAllNews() }
  @objc private func statusMenuSupportAnswer(_ sender: NSMenuItem) {
    SupportPanel.respond([SupportPromptState.Answer.support, .snooze, .never][sender.tag])
    SupportPanel.close()
  }

  private func synchronizeMenuIconText() {
    _ = withObservationTracking {
      AppState.shared.menuIconText
    } onChange: {
      DispatchQueue.main.async {
        if Defaults[.showRecentCopyInMenuBar] {
          self.statusItem.button?.title = AppState.shared.menuIconText
        }
        self.synchronizeMenuIconText()
      }
    }
  }

  private func disableUnusedGlobalHotkeys() {
    let names: [KeyboardShortcuts.Name] = [.delete, .pin, .togglePreview]
    KeyboardShortcuts.disable(names)

    NotificationCenter.default.addObserver(
      forName: Notification.Name("KeyboardShortcuts_shortcutByNameDidChange"),
      object: nil,
      queue: nil
    ) { notification in
      guard let name = notification.userInfo?["name"] as? KeyboardShortcuts.Name,
            names.contains(name) else { return }
      MainActor.assumeIsolated {
        KeyboardShortcuts.disable(name)
      }
    }
  }
}
