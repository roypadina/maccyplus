import Combine
import Defaults
import KeyboardShortcuts
import SwiftUI

/// MaccyPlus's side of the guide kit (GuideState.swift + GuideWindow.swift are vendored and identical in every app):
/// the adapter, the pages and their pictures. A change users can see updates this file in the same change: a `news`
/// page stamped NEXT (or, for a feature that has one, an updated stamp of NEXT plus a changed line), every `tour` page that
/// describes it, and the CHANGELOG.
enum GuideApp {
  static let name = "MaccyPlus"
  /// The shared look with the app's accent: the guide window's colours.
  static let theme = Look.theme
  static let releaseNotes = URL(string: "https://github.com/roypadina/maccyplus/releases")!
  static var version: String { SupportPrompt.appVersion }
  /// Other windows the guide waits for: the history popup, Welcome, the Ko-fi and feedback cards.
  static var isBusy: Bool { !AppState.shared.popup.isClosed() || WelcomeWindow.isShowing || SupportPanel.isShowing
    || FeedbackCardPanel.isShowing }
  /// Forceful, as the app's other windows: on macOS 14+ a plain activate() can be refused.
  static func present(_ window: NSWindow) {
    NSApp.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
    if let guide = window as? GuideWindow, !guide.model.isNews { LiveTour.follow(guide) }
  }

  /// A release with Added/Changed entries that deliberately gets no What's New page: set to that version.
  static let reviewedFor = "2.13.3"
  /// A release whose fixes nobody would notice (no line on the `fixes` page): set to that version.
  static let fixesReviewedFor = "2.13.3"

  /// Made anew at every opening: the first page names the shortcuts that are set.
  @MainActor static var tour: [GuidePage] { [
    GuidePage(tour: "history", introduced: "2.12.0",
              title: "Your clipboard, one key away",
              text: ShortcutWords.history,
              picture: "The history popup with a search and a few copied items.", art: .history),
    GuidePage(tour: "actions", introduced: "2.12.0",
              title: "Act on what you copied",
              text: "The Actions list beside the history shows what fits the selected item: open it, search for it, send it on. Press ⌥⌘1 to ⌥⌘9, or click an action.",
              picture: "A copied link selected in the history, with its actions beside it.", art: .actions),
    GuidePage(tour: "rules", introduced: "2.12.0",
              title: "Rules decide what fits",
              text: "In Settings › Actions, a rule matches what you copy, such as a link, a ticket key, a file path, a pattern or the app it came from, and lists the actions for it. The top action is the default.",
              picture: "Two rules in Settings › Actions, each with its condition and actions.", art: .rules),
    GuidePage(tour: "shortcuts", introduced: "2.12.0",
              title: "One key per action",
              text: "Give any action its own global shortcut to run it on your latest copy from any app. A rule can also run its default action by itself whenever a matching value is copied.",
              picture: "Actions with their own shortcuts and the run-automatically switch.", art: .shortcuts),
    GuidePage(tour: "plugins", introduced: "2.12.0",
              title: "Add your own actions",
              text: "Settings › Plugins adds conditions and actions without rebuilding the app: a JSON transform or a small sandboxed script. Plugins you add only change text; they can't reach files or the network.",
              picture: "The plugins list with two plugins switched on.", art: .plugins),
    GuidePage(tour: "agents", introduced: "2.12.0",
              title: "Scripts can leave you values",
              text: "Scripts and AI agents can add, label and read history items with the MaccyPlus history command, so a value they made is waiting at the top of your history.",
              picture: "A terminal adding a labelled item to the history.", art: .agents),
    GuidePage(tour: "menu", introduced: "2.12.0",
              title: "Right-click for the rest",
              text: "Right-click the menu-bar icon for Check for Updates, Settings, About, Report a Bug, Request a Feature and this guide. ⌥-click the icon to pause recording copies.",
              picture: "The menu-bar icon's right-click menu.", art: .menu)
  ] }

  /// What's New pages, one per feature worth showing after an update.
  static let news: [GuidePage] = [
    GuidePage(news: "guide", introduced: "2.12.0",
              title: "New: the MaccyPlus Guide",
              text: "A short guide walks through the history, actions, rules and shortcuts. Open it any time from the bottom of the history, the right-click menu or About.",
              picture: "The first page of the MaccyPlus Guide.", art: .history, guide: "history"),
    GuidePage(news: "look", introduced: "2.14.0",
              title: "A new look",
              text: "The history, its preview and every window have new colours and rounded letters, in light and dark. Settings has its pages in a sidebar, and every option is still there. Search and all shortcuts work as before.",
              picture: "The history popup in light and in dark, side by side.", art: .look, guide: "history"),
    GuidePage(news: "update-choice", introduced: "2.15.0",
              title: "Choose when updates appear",
              text: "Choose when updates appear in Settings › General. Drag the pop-up to move it. Use Later for a reminder.",
              picture: "The MaccyPlus menu.", art: .menu),
    GuidePage(news: "fixes", introduced: "2.13.2", updated: "2.14.1", changed: "Lists the fixes in this update",
              title: "Fixes in this update",
              text: "The Guide and Welcome name the shortcuts you have set. A report you typed but did not send is back after a quit, an update or a crash.",
              picture: "The history popup with a search and a few copied items.", art: .history)
  ]
}

/// The sentences that name a shortcut: always the one that is set now, and whole without one.
@MainActor
enum ShortcutWords {
  static var history: String {
    let open = key(.popup).map { "Press \($0) or click" } ?? "Click"
    let (plain, option) = Defaults[.pasteByDefault] ? ("pastes", "copies") : ("copies", "pastes")
    let rest = key(.pin).map { "Return \(plain) the item, ⌥Return \(option) it, and \($0) pins it to the top." }
      ?? "Return \(plain) the item, and ⌥Return \(option) it."
    return "\(open) the menu-bar icon, then type to search. \(rest)"
  }

  static var welcome: String {
    let open = key(.popup).map { " or press \($0)" } ?? ""
    return "Click its icon\(open) to open your history. Type to search, then press Return to \(Defaults[.pasteByDefault] ? "paste" : "copy") an item."
  }

  static var iconMissing: String {
    let open = key(.popup).map { "Press \($0), or open" } ?? "Open"
    return "\(open) MaccyPlus again from Applications. Turn the icon back on in Settings > Appearance > Show menu icon."
  }

  /// Upstream's tooltip names upstream's default, in every language; ours is another one.
  static func ownDefault(_ tooltip: String) -> String {
    tooltip.replacingOccurrences(of: "⇧⌘C", with: KeyboardShortcuts.Name.popup.initialShortcut?.description ?? "")
  }

  /// A setting changed; shortcuts and "Paste automatically" are both kept in the user defaults.
  static var changes: some Publisher<Notification, Never> {
    NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification).receive(on: DispatchQueue.main)
  }

  private static func key(_ name: KeyboardShortcuts.Name) -> String? { KeyboardShortcuts.Shortcut(name: name)?.description }
}

/// Gives an open tour the shortcuts of now. The kit's pages are fixed once made, so the window gets a new model. Its
/// page stays in step with the window's own model, which the arrow keys turn.
@MainActor
final class LiveTour {
  private static var current: LiveTour?
  static func follow(_ window: GuideWindow) { current = LiveTour(window) }

  private weak var window: GuideWindow?
  private var pages: [GuidePage]
  private var changes: AnyCancellable?
  private var links: [AnyCancellable] = []

  init(_ window: GuideWindow) {
    (self.window, pages) = (window, window.model.pages)
    changes = ShortcutWords.changes.sink { [weak self] _ in self?.refresh() }
  }

  private func refresh() {
    let now = GuideApp.tour
    guard let window, now != pages, let host = window.contentViewController as? NSHostingController<GuideView> else { return }
    pages = now
    let keys = window.model, live = GuideModel(pages: now, labels: keys.labels)
    live.page = keys.page
    links = [link(keys, to: live), link(live, to: keys)]
    host.rootView = GuideView(model: live) { [weak window] in window?.closeByUser() }
  }

  /// One turn later: a published value is told before it is stored.
  private func link(_ from: GuideModel, to other: GuideModel) -> AnyCancellable {
    from.$page.receive(on: DispatchQueue.main).sink { _ in
      if other.page != from.page { other.go(to: from.page) }
    }
  }
}

/// One picture per page; a What's New page adds its case here and its view in `GuidePicture`.
enum GuideArt: CaseIterable { case history, actions, rules, shortcuts, plugins, agents, menu, look }

/// One page's picture. Drawn mocks with made-up, fixed data: the app's real panes read the user's own history and
/// rules, which must never show in a picture.
struct GuidePicture: View {
  let art: GuideArt

  var body: some View {
    switch art {
    case .history: history
    case .actions: actions
    case .rules: rules
    case .shortcuts: shortcuts
    case .plugins: plugins
    case .agents: agents
    case .menu: menu
    case .look: look
    }
  }

  private func card<C: View>(width: CGFloat = 300, @ViewBuilder _ content: () -> C) -> some View {
    VStack(alignment: .leading, spacing: 0, content: content)
      .frame(width: width)
      .fontDesign(.rounded)
      .background(Look.theme.window, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Look.theme.stroke))
      .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
  }

  private func row(_ icon: String?, _ text: String, key: String? = nil, selected: Bool = false, pinned: Bool = false) -> some View {
    HStack(spacing: 8) {
      if let icon { Image(systemName: icon).frame(width: 16).foregroundStyle(Look.quietInk(selected)) }
      Text(text).lineLimit(1)
      Spacer(minLength: 4)
      if pinned { Image(systemName: "pin.fill").font(.caption).foregroundStyle(Look.quietInk(selected)) }
      if let key { Text(key).font(.callout.monospaced()).foregroundStyle(Look.quietInk(selected)) }
    }
    .font(.callout)
    .foregroundStyle(Look.ink(selected))
    .padding(.horizontal, 8).padding(.vertical, 5)
    .background(selected ? Look.theme.accent : .clear, in: RoundedRectangle(cornerRadius: 5))
  }

  private func search(_ text: String) -> some View {
    HStack(spacing: 6) {
      Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
      Text(text)
      Spacer()
    }
    .font(.callout)
    .padding(6)
    .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
    .padding(8)
  }

  private var historyList: some View {
    VStack(spacing: 2) {
      row("doc.text", "Meeting notes for Thursday", key: "⌘1", pinned: true)
      row("link", "https://example.com/report.pdf", key: "⌘2", selected: true)
      row("doc.text", "ABC-123", key: "⌘3")
      row("terminal", "git status --short", key: "⌘4")
    }
    .padding([.horizontal, .bottom], 6)
  }

  private var history: some View {
    card(width: 320) {
      search("rep")
      historyList
    }
  }

  /// The popup on its real background, once per appearance.
  private var look: some View {
    HStack(spacing: 14) {
      ForEach([ColorScheme.light, .dark], id: \.self) { scheme in
        VStack(spacing: 0) {
          search("type to search…")
          VStack(spacing: 2) {
            row("doc.text", "Meeting notes", key: "⌘1", pinned: true)
            row("link", "example.com", key: "⌘2", selected: true)
            row("terminal", "git status", key: "⌘3")
            row("doc.text", "ABC-123", key: "⌘4")
          }
          .padding([.horizontal, .bottom], 6)
        }
        .frame(width: 215)
        .background(PopupBackground(header: 44))
        .clipShape(.rect(cornerRadius: Popup.cornerRadius + Popup.horizontalPadding, style: .continuous))
        .popupLook()
        .environment(\.colorScheme, scheme)
        .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
      }
    }
  }

  private var actions: some View {
    HStack(alignment: .top, spacing: 10) {
      card(width: 270) { historyList.padding(.top, 6) }
      card(width: 190) {
        Text("Actions").font(.caption.weight(.semibold)).foregroundStyle(.secondary).padding([.horizontal, .top], 8)
        VStack(spacing: 2) {
          row("safari", "Open as URL", key: "⌥⌘1", selected: true)
          row("magnifyingglass", "Web search", key: "⌥⌘2")
          row("iphone", "Send to ntfy", key: "⌥⌘3")
        }
        .padding(6)
      }
    }
  }

  private func ruleBox(_ name: String, _ condition: String, _ actions: [String]) -> some View {
    VStack(alignment: .leading, spacing: 6) {
      Text(name).font(.headline)
      Label(condition, systemImage: "line.3.horizontal.decrease.circle").font(.callout).foregroundStyle(.secondary)
      ForEach(actions, id: \.self) { action in
        Label(action, systemImage: "bolt").font(.callout)
      }
    }
    .padding(10)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
  }

  private var rules: some View {
    card(width: 420) {
      VStack(spacing: 8) {
        ruleBox("Open ticket", "Matches the pattern [A-Z]+-[0-9]+", ["Web search: example.com/browse/{query}"])
        ruleBox("Reveal paths in Finder", "Copied value is a file or folder path", ["Reveal in Finder", "Open file"])
      }
      .padding(10)
    }
  }

  private func keycap(_ text: String) -> some View {
    Text(text).font(.callout.monospaced())
      .padding(.horizontal, 8).padding(.vertical, 3)
      .background(.background, in: RoundedRectangle(cornerRadius: 5))
      .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.separator))
  }

  private var shortcuts: some View {
    card(width: 420) {
      VStack(alignment: .leading, spacing: 10) {
        HStack { Label("Web search", systemImage: "bolt"); Spacer(); Text("Shortcut:").foregroundStyle(.secondary); keycap("⌃⌥⌘J") }
        HStack { Label("Reveal in Finder", systemImage: "bolt"); Spacer(); Text("Shortcut:").foregroundStyle(.secondary); keycap("⌃⌥⌘F") }
        Divider()
        Toggle("Run the default action automatically when a matching value is copied", isOn: .constant(true))
          .toggleStyle(.switch).controlSize(.small)
      }
      .font(.callout)
      .padding(12)
    }
  }

  private func plugin(_ name: String, _ kind: String, _ icon: String) -> some View {
    HStack(spacing: 10) {
      Image(systemName: icon).font(.title3).frame(width: 24).foregroundStyle(.tint)
      VStack(alignment: .leading, spacing: 1) {
        Text(name)
        Text(kind).font(.caption).foregroundStyle(.secondary)
      }
      Spacer()
      Toggle("", isOn: .constant(true)).toggleStyle(.switch).controlSize(.small).labelsHidden()
    }
    .font(.callout)
  }

  private var plugins: some View {
    card(width: 380) {
      VStack(alignment: .leading, spacing: 10) {
        Text("Plugins").font(.headline)
        plugin("Strip tracking parameters", "Declarative · action", "curlybraces")
        plugin("Title Case", "JavaScript · action", "chevron.left.forwardslash.chevron.right")
        plugin("Looks like an order number", "JavaScript · condition", "chevron.left.forwardslash.chevron.right")
      }
      .padding(12)
    }
  }

  private var agents: some View {
    card(width: 440) {
      VStack(alignment: .leading, spacing: 4) {
        Text("$ printf 'SELECT 1;' | MaccyPlus history add \\")
        Text("    --label \"orders-debug\" --note \"DataGrip → dev\"")
        Text("$ MaccyPlus history list --label orders-debug").padding(.top, 6)
      }
      .font(.callout.monospaced())
      .padding(12)
    }
  }

  private var menu: some View {
    VStack(alignment: .trailing, spacing: 6) {
      Image(nsImage: MenuIcon.maccy.image)
        .padding(.horizontal, 10).padding(.vertical, 4)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
      card(width: 230) {
        VStack(alignment: .leading, spacing: 2) {
          row(nil, "Check for Updates…")
          Divider().padding(.vertical, 2)
          row(nil, "Settings…", key: "⌘,")
          row(nil, "About MaccyPlus")
          row(nil, "Report a Bug…")
          row(nil, "Request a Feature…")
          row(nil, "MaccyPlus Guide", selected: true)
          row(nil, "What's New in MaccyPlus")
          Divider().padding(.vertical, 2)
          row(nil, "Quit MaccyPlus", key: "⌘Q")
        }
        .padding(6)
      }
    }
    .scaleEffect(0.85) // the whole menu fits the picture
  }
}
