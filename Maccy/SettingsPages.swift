import AppKit
import Defaults
import KeyboardShortcuts
import LaunchAtLogin
import PadinaDesignSystem
import SwiftUI
import UniformTypeIdentifiers

// MaccyPlus: the Settings window and the new look of upstream's five pages (General, Storage, Appearance, Ignore, Advanced).
// Upstream's own files in Settings/ stay exactly as upstream ships them, so merges stay easy, but no window shows them. When a merge
// changes one, `SettingsPagesTests` fails: bring the change over here, then update its fingerprint there. Actions and Plugins are ours.

enum SettingsWindow {
  private static var window: NSWindow?

  static func show() {
    let window = window ?? PDSettingsWindow.make(SettingsRoot(), width: 1010, height: 680, resizesWidth: true, autosave: "SettingsWindow")
    self.window = window
    // Forceful: every caller is a user action; on macOS 14+ activate() is a request the front app can refuse.
    NSApp.activate(ignoringOtherApps: true)
    if !window.isVisible { UsageData.count("settingsOpened") }  // not a re-focus
    window.makeKeyAndOrderFront(nil)
    window.orderFrontRegardless()
  }
}

struct SettingsRoot: View {
  @State private var page: String
  // The sidebar builds a page anew each time it opens; what these two had open outlives a look at another page.
  @State private var rule: ActionRule.ID?
  @State private var plugins = PluginsPageState()

  init(page: String = "", rule: ActionRule.ID? = nil) {
    _page = State(initialValue: page)
    _rule = State(initialValue: rule)
  }

  var body: some View {
    PDSettings([
      PDSettingsPage(words("Title", "GeneralSettings"), symbol: "gearshape") { GeneralPage() },
      PDSettingsPage(words("Title", "StorageSettings"), symbol: "externaldrive") { StoragePage() },
      PDSettingsPage(words("Title", "AppearanceSettings"), symbol: "paintpalette") { AppearancePage() },
      PDSettingsPage(words("Title", "IgnoreSettings"), symbol: "nosign") { IgnorePage() },
      PDSettingsPage(words("Title", "AdvancedSettings"), symbol: "gearshape.2") { AdvancedPage() },
      PDSettingsPage("Actions", symbol: "bolt") { ActionsSettingsPane(selection: $rule) },
      PDSettingsPage("Plugins", symbol: "puzzlepiece.extension") { PluginsSettingsPane(state: plugins) }
    ], selection: $page)
    .fontDesign(.rounded)
    .environment(\.pdTheme, Look.theme)
  }
}

// MARK: - Parts

private func words(_ key: String, _ table: String) -> String { NSLocalizedString(key, tableName: table, comment: "") }

/// A setting's name: upstream's labels end in a colon, a line here does not.
private func name(_ key: String, _ table: String) -> String {
  words(key, table).trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: ":：")))
}

/// A switch on a stored setting.
private struct DefaultsSwitch: View {
  let title: String
  @Default private var isOn: Bool

  init(_ title: String, _ key: Defaults.Key<Bool>) {
    self.title = title
    _isOn = Default(key)
  }

  var body: some View { PDToggle(title, isOn: $isOn) }
}

/// Explaining words that are always whole: the package's own captions fold behind "More", which is English in every language.
private struct Note: View {
  let text: String
  var code = false

  init(_ text: String, code: Bool = false) { (self.text, self.code) = (text, code) }

  var body: some View {
    Text(verbatim: text)
      .font(code ? .system(size: 11, design: .monospaced) : PDType.font(11.5))
      .fontDesign(code ? nil : .rounded)
      .foregroundStyle(Look.theme.secondaryInk)
      .fixedSize(horizontal: false, vertical: true)
  }
}

/// A number to type or to step. Saved on Return, or when the field loses the focus, and only inside its range.
private struct NumberLine<Extra: View>: View {
  let title: String
  let range: ClosedRange<Int>
  @Binding var value: Int
  @ViewBuilder var extra: () -> Extra

  private var formatter: NumberFormatter {
    let formatter = NumberFormatter()
    formatter.minimum = range.lowerBound as NSNumber
    formatter.maximum = range.upperBound as NSNumber
    return formatter
  }

  var body: some View {
    PDLine(title) {
      HStack(spacing: 6) {
        extra()
        TextField("", value: $value, formatter: formatter)
          .pdField(width: 80)
          .accessibilityLabel(title)
        Stepper("", value: $value, in: range)
          .labelsHidden()
          .accessibilityLabel(title)
      }
    }
  }
}

/// + and − under a list. macOS's own names of the two symbols, so there are no words to translate.
private func addRemove<More: View>(add: @escaping () -> Void, remove: (() -> Void)?, @ViewBuilder more: () -> More) -> some View {
  func name(_ symbol: String) -> String {
    let name = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.accessibilityDescription ?? ""
    return name.prefix(1).localizedUppercase + name.dropFirst()
  }
  return PDAddRemove(addTip: name("plus"), removeTip: name("minus"), add: add, remove: remove, more: more)
}

// MARK: - General

private struct GeneralPage: View {
  private let table = "GeneralSettings"
  private let notificationsURL = URL(
    string: "x-apple.systempreferences:com.apple.preference.notifications?id=\(Bundle.main.bundleIdentifier ?? "")"
  )

  @Default(.searchMode) private var searchMode
  // Read, so the sentence about the modifiers follows the two switches.
  @Default(.pasteByDefault) private var pasteByDefault
  @Default(.removeFormattingByDefault) private var removeFormattingByDefault

  @State private var updater = SoftwareUpdater.shared
  @State private var usageData = UsageData.enabled

  var body: some View {
    PDPane {
      PDGroup {
        PDLine(words("LaunchAtLogin", table)) {
          LaunchAtLogin.Toggle(words("LaunchAtLogin", table)).labelsHidden().toggleStyle(.switch).controlSize(.mini)
        }
        PDToggle(words("CheckForUpdates", table), isOn: $updater.automaticallyChecksForUpdates)
        PDBlock {
          Button("MaccyPlus Guide") { GuideWindow.showTour() }
            .pdButton(small: true, tip: "A short tour of the history, actions, rules and shortcuts")
        }
        if !UsageData.endpoint().isEmpty { // builds without a relay send nothing, so no switch either
          PDToggle("Share anonymous usage data", isOn: $usageData)
            .onChange(of: usageData) { _, isOn in UsageData.enabled = isOn }
            .onAppear { usageData = UsageData.enabled }
          PDBlock {
            Note("Once a day: app version, macOS version, how the app was installed, its update settings, which settings are on "
              + "and counts such as picks from history, launches and Settings opened, "
              + "with a random ID that isn't tied to you or your Mac. Never what you copied, rule or plugin names, "
              + "or the apps you use or ignore; only which of my other apps are installed. Turning this off deletes the ID.")
          }
        }
      }

      PDGroup {
        shortcut("Open", .popup) { newShortcut in
          if newShortcut == nil {
            // No shortcut is recorded. Remove keys monitor
            AppState.shared.popup.deinitEventsMonitor()
          } else {
            // User is using shortcut. Ensure keys monitor is initialized
            AppState.shared.popup.initEventsMonitor()
          }
        }
        shortcut("Pin", .pin)
        shortcut("Delete", .delete)
        shortcut("ShowPreview", .togglePreview)
      }

      PDGroup {
        PDPicker(name("Search", table), selection: $searchMode) {
          ForEach(Search.Mode.allCases) { mode in
            Text(mode.description)
          }
        }
      }

      PDGroup(name("Behavior", table)) {
        PDToggle(words("PasteAutomatically", table), isOn: $pasteByDefault)
        PDToggle(words("PasteWithoutFormatting", table), isOn: $removeFormattingByDefault)
        PDBlock {
          Note(String(
            format: words("Modifiers", table),
            HistoryItemAction.copy.modifierFlags.description,
            HistoryItemAction.paste.modifierFlags.description,
            HistoryItemAction.pasteWithoutFormatting.modifierFlags.description
          ))
        }
      }

      if let notificationsURL {
        PDGroup {
          PDBlock { Link(words("NotificationsAndSounds", table), destination: notificationsURL).foregroundStyle(Look.theme.accent) }
        }
      }
    }
  }

  private func shortcut(
    _ key: String,
    _ shortcut: KeyboardShortcuts.Name,
    onChange: ((KeyboardShortcuts.Shortcut?) -> Void)? = nil
  ) -> some View {
    PDLine(name(key, table)) {
      KeyboardShortcuts.Recorder(for: shortcut, onChange: onChange)
        .accessibilityLabel(name(key, table))
    }
    .help(ShortcutWords.ownDefault(words("\(key)Tooltip", table)))
  }
}

// MARK: - Storage

private struct StoragePage: View {
  private let table = "StorageSettings"

  @Default(.size) private var size
  @Default(.sortBy) private var sortBy

  @State private var viewModel = StorageSettingsPane.ViewModel()
  @State private var storageSize = Storage.shared.size

  var body: some View {
    PDPane {
      PDGroup(name("Save", table)) {
        PDToggle(words("Files", table), isOn: $viewModel.saveFiles)
        PDToggle(words("Images", table), isOn: $viewModel.saveImages)
        PDToggle(words("Text", table), isOn: $viewModel.saveText)
        PDBlock { Note(words("SaveDescription", table)) }
      }

      PDGroup {
        NumberLine(title: name("Size", table), range: 1...999, value: $size) {
          Text(storageSize)
            .foregroundStyle(Look.theme.secondaryInk)
            .help(words("CurrentSizeTooltip", table))
            .onAppear { storageSize = Storage.shared.size }
        }
        .help(words("SizeTooltip", table))

        PDPicker(name("SortBy", table), selection: $sortBy) {
          ForEach(Sorter.By.allCases) { mode in
            Text(mode.description)
          }
        }
        .help(words("SortByTooltip", table))
      }
    }
  }
}

// MARK: - Appearance

private struct AppearancePage: View {
  private let table = "AppearanceSettings"

  @Default(.popupPosition) private var popupAt
  @Default(.popupScreen) private var popupScreen
  @Default(.pinTo) private var pinTo
  @Default(.imageMaxHeight) private var imageHeight
  @Default(.openPreviewAutomatically) private var openPreviewAutomatically
  @Default(.previewDelay) private var previewDelay
  @Default(.highlightMatch) private var highlightMatch
  @Default(.menuIcon) private var menuIcon
  @Default(.showInStatusBar) private var showInStatusBar
  @Default(.showSearch) private var showSearch
  @Default(.searchVisibility) private var searchVisibility
  @Default(.showFooter) private var showFooter
  @Default(.windowPosition) private var windowPosition

  @State private var screens = NSScreen.screens

  var body: some View {
    PDPane {
      PDGroup {
        PDLine(name("PopupAt", table)) {
          HStack(spacing: 6) {
            if popupAt == .lastPosition {
              Button {
                _windowPosition.reset()
              } label: {
                Image(systemName: "arrow.uturn.backward")
              }
              .pdButton(small: true, tip: words("PopupAtLastLocationReset", table))
              .accessibilityLabel(words("PopupAtLastLocationReset", table))
              .disabled(windowPosition == _windowPosition.defaultValue)
            }
            positionPicker.labelsHidden()
          }
        }
        .help(words("PopupAtTooltip", table))

        PDPicker(name("PinTo", table), selection: $pinTo) {
          ForEach(PinsPosition.allCases) { position in
            Text(position.description)
          }
        }
        .help(words("PinToTooltip", table))

        NumberLine(title: name("ImageHeight", table), range: 1...200, value: $imageHeight) {}
          .help(words("ImageHeightTooltip", table))

        PDToggle(words("OpenPreviewAutomatically", table), isOn: $openPreviewAutomatically)

        NumberLine(title: name("PreviewDelay", table), range: 200...100_000, value: $previewDelay) {}
          .help(words("PreviewDelayTooltip", table))
          .disabled(!openPreviewAutomatically)

        PDPicker(name("HighlightMatches", table), selection: $highlightMatch) {
          ForEach(HighlightMatch.allCases) { match in
            Text(match.description)
          }
        }
        .help(words("HighlightMatchesTooltip", table))
      }

      PDGroup {
        DefaultsSwitch(words("ShowSpecialSymbols", table), .showSpecialSymbols)
          .help(words("ShowSpecialSymbolsTooltip", table))

        switchAndPicker(words("ShowMenuIcon", table), isOn: $showInStatusBar, selection: $menuIcon) {
          ForEach(MenuIcon.allCases) { icon in
            Image(nsImage: icon.image)
          }
        }

        DefaultsSwitch(words("ShowRecentCopyInMenuBar", table), .showRecentCopyInMenuBar)

        switchAndPicker(words("ShowSearchField", table), isOn: $showSearch, selection: $searchVisibility) {
          ForEach(SearchVisibility.allCases) { type in
            Text(type.description)
          }
        }

        DefaultsSwitch(words("ShowTitleBeforeSearchField", table), .showTitle)
        DefaultsSwitch(words("ShowApplicationIcons", table), .showApplicationIcons)
        DefaultsSwitch(words("ShowHexColorSwatch", table), .showHexColorSwatch)
          .help(words("ShowHexColorSwatchTooltip", table))

        PDToggle(words("ShowFooter", table), isOn: $showFooter)
        if !showFooter {
          PDBlock { Note(words("OpenPreferencesWarning", table)) }
        }
      }
    }
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
      screens = NSScreen.screens
    }
  }

  /// The chosen screen is a menu of its own inside this one: without its own words the closed pop-up would show both, one in the other.
  @ViewBuilder
  private var positionPicker: some View {
    if #available(macOS 15, *) {
      Picker(selection: $popupAt) {
        positions
      } label: {
        Text(name("PopupAt", table))
      } currentValueLabel: {
        Text(title(of: popupAt))
      }
    } else {
      Picker(name("PopupAt", table), selection: $popupAt) { positions }
    }
  }

  private var positions: some View {
    ForEach(PopupPosition.allCases) { position in
      if hasScreen(position) {
        screenPicker(for: position)
      } else {
        Text(position.description)
      }
    }
  }

  private func hasScreen(_ position: PopupPosition) -> Bool {
    (position == .center || position == .lastPosition) && screens.count > 1
  }

  private func title(of position: PopupPosition) -> String {
    popupAt == position && hasScreen(position)
      ? "\(position.description) (\(labelForScreen(index: popupScreen)))"
      : position.description
  }

  /// A switch whose kind is chosen in a pop-up beside it, off while the switch is.
  private func switchAndPicker<Value: Hashable, Options: View>(
    _ title: String,
    isOn: Binding<Bool>,
    selection: Binding<Value>,
    @ViewBuilder options: () -> Options
  ) -> some View {
    PDLine(title) {
      HStack(spacing: 8) {
        Picker(title, selection: selection, content: options)
          .labelsHidden()
          .disabled(!isOn.wrappedValue)
        Toggle(title, isOn: isOn).labelsHidden().toggleStyle(.switch).controlSize(.mini)
      }
    }
  }

  @ViewBuilder
  private func screenPicker(for position: PopupPosition) -> some View {
    let screenBinding: Binding<Int> = Binding {
      return popupScreen
    } set: {
      popupScreen = $0
      popupAt = position
    }

    Picker(selection: screenBinding) {
      Text(labelForScreen(index: 0))
        .tag(0)

      ForEach(screens.indices, id: \.self) { index in
        Text(labelForScreen(index: index + 1))
          .tag(index + 1)
      }
    } label: {
      Text(title(of: position))
    }
  }

  private func labelForScreen(index screenIndex: Int) -> String {
    screenIndex == 0 ? words("ActiveScreen", table) : screens[screenIndex - 1].localizedName
  }
}

// MARK: - Ignore

/// Upstream's three tabs, one under another: the sidebar lists them.
private struct IgnorePage: View {
  var body: some View {
    PDPane {
      IgnoredApplications()
      IgnoredPasteboardTypes()
      IgnoredRegexps()
    }
  }
}

private struct IgnoredApplications: View {
  private let table = "IgnoreSettings"
  @Default(.ignoredApps) private var ignoredApps

  @State private var isAdding = false
  @State private var selection: String?

  var body: some View {
    PDGroup(words("ApplicationsTab", table)) {
      List(selection: $selection) {
        ForEach(ignoredApps) { app in
          row(app).pdItem(selected: selection == app)
        }
      }
      .pdItems(count: ignoredApps.count)
      .onDeleteCommand { remove(selection) }

      addRemove(add: { isAdding = true }, remove: selection == nil ? nil : { remove(selection) }) {}
        .fileDialogDefaultDirectory(URL(string: "/Applications"))
        .fileImporter(isPresented: $isAdding, allowedContentTypes: [.application]) { result in
          switch result {
          case .success(let appUrl):
            // Sandbox only allows reading apps outside /Applications
            // (e.g. ~/Applications) through the security-scoped URL.
            let isAccessing = appUrl.startAccessingSecurityScopedResource()
            defer {
              if isAccessing {
                appUrl.stopAccessingSecurityScopedResource()
              }
            }

            if let bundle = Bundle(path: appUrl.path),
               let bundleIdentifier = bundle.bundleIdentifier,
               !ignoredApps.contains(bundleIdentifier) {
              ignoredApps.append(bundleIdentifier)
            }
          case .failure(let error):
            print("Failed to select application: \(error)")
          }
        }

      DefaultsSwitch(words("IgnoredAllAppsExceptListed", table), .ignoreAllAppsExceptListed)
      PDBlock { Note(words("IgnoredAppsDescription", table)) }
    }
  }

  @ViewBuilder
  private func row(_ app: String) -> some View {
    HStack(spacing: 8) {
      if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) {
        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(width: 24, height: 24)
        Text(NSWorkspace.shared.applicationName(url: url))
      } else {
        Image(systemName: "questionmark.circle").imageScale(.large).frame(width: 24)
        Text(app)
      }
    }
  }

  private func remove(_ app: String?) {
    guard let app else { return }

    ignoredApps.removeAll(where: { $0 == app })
    selection = nil
  }
}

private struct IgnoredPasteboardTypes: View {
  private let table = "IgnoreSettings"
  @Default(.ignoredPasteboardTypes) private var ignoredPasteboardTypes

  var body: some View {
    PDGroup(words("PasteboardTypesTab", table)) {
      EditableRows(
        rows: ignoredPasteboardTypes.sorted(),
        new: "xxx.yyy.zzz",
        add: { ignoredPasteboardTypes.insert($0) },
        remove: { ignoredPasteboardTypes.remove($0) }
      ) {
        Spacer()
        Button(words("IgnoredPasteboardTypesReset", table)) { Defaults.reset(.ignoredPasteboardTypes) }
          .pdButton(small: true, tip: "")
      }
      PDBlock { Note(words("IgnoredPasteboardTypesDescription", table)) }
    }
  }
}

private struct IgnoredRegexps: View {
  private let table = "IgnoreSettings"
  @Default(.ignoreRegexp) private var ignoredRegexps

  var body: some View {
    PDGroup(words("RegexpTab", table)) {
      EditableRows(
        rows: ignoredRegexps,
        new: "^[a-zA-Z0-9]{50}$",
        add: { ignoredRegexps.append($0) },
        remove: { regexp in ignoredRegexps.removeAll(where: { $0 == regexp }) }
      ) {}
      PDBlock { Note(words("IgnoredRegexpsDescription", table)) }
    }
  }
}

/// What is typed in a row and not kept yet.
struct RowEdit {
  let row: String
  let text: String

  /// What Return puts in the place of `row`; nil keeps it: nothing was typed in this row, or it is the same or empty.
  func replacement(for row: String) -> String? {
    self.row == row && text != row && !text.isEmpty ? text : nil
  }
}

/// A list whose rows are typed in: Return keeps the change. + adds `new` and starts typing in it.
private struct EditableRows<More: View>: View {
  let rows: [String]
  let new: String
  let add: (String) -> Void
  let remove: (String) -> Void
  @ViewBuilder var more: () -> More

  @FocusState private var focus: String?
  @State private var edit: RowEdit?
  @State private var selection: String?

  var body: some View {
    ScrollViewReader { reader in
      List(selection: $selection) {
        ForEach(rows) { row in
          TextField("", text: Binding(
            get: { edit?.row == row ? edit?.text ?? row : row },
            set: { edit = RowEdit(row: row, text: $0) }
          ))
            .textFieldStyle(.plain)
            .onSubmit {
              if let text = edit?.replacement(for: row) {
                remove(row)
                add(text)
              }
              edit = nil
            }
            .focused($focus, equals: row)
            .pdItem(selected: selection == row, rowHeight: 28)
        }
      }
      .pdItems(count: rows.count, rowHeight: 28, most: 10)
      .onDeleteCommand { removeSelected() }
      .onChange(of: focus) { _, row in
        if row != edit?.row { edit = nil } // left without Return: not kept
      }

      addRemove(add: {
        add(new)
        reader.scrollTo(new)
        focus = new
      }, remove: selection == nil ? nil : { removeSelected() }, more: more)
    }
  }

  private func removeSelected() {
    guard let row = selection else { return }

    remove(row)
    selection = nil
  }
}

// MARK: - Advanced

/// Upstream's Terminal commands, for MaccyPlus's own settings.
enum TurnOffCommand {
  static func text(_ key: String, in bundle: Bundle = .main) -> String {
    let app = Bundle.main.bundleIdentifier ?? ""
    var lines = bundle.localizedString(forKey: key, value: nil, table: "AdvancedSettings")
      .replacingOccurrences(of: "org.p0deje.Maccy", with: app)
      .components(separatedBy: "\n")
    if key == "TurnOffNextShellScript" { // by itself it does nothing: Clipboard looks at it only while ignoreEvents is on
      lines.insert("defaults write \(app) ignoreEvents true", at: 1)
    }
    return lines.joined(separator: "\n")
  }
}

private struct AdvancedPage: View {
  private let table = "AdvancedSettings"

  var body: some View {
    PDPane {
      PDGroup {
        DefaultsSwitch(words("TurnOff", table), .ignoreEvents)
        PDBlock {
          VStack(alignment: .leading, spacing: 8) {
            Note(words("TurnOffDescription", table))
            Note(TurnOffCommand.text("TurnOffShellScript"), code: true)
            Note(words("TurnOffViaMenuIconDescription", table))
            Note(TurnOffCommand.text("TurnOffNextShellScript"), code: true)
          }
        }
      }

      PDGroup {
        DefaultsSwitch(words("ClearHistoryOnQuit", table), .clearOnQuit)
          .help(words("ClearHistoryOnQuitTooltip", table))
        DefaultsSwitch(words("ClearSystemClipboard", table), .clearSystemClipboard)
          .help(words("ClearSystemClipboardTooltip", table))
      }
    }
  }
}
