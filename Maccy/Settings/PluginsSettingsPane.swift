import Defaults
import PadinaDesignSystem
import SwiftUI
import UniformTypeIdentifiers

/// What the page shows. It outlives a look at another page, so a failed install is still told and the filter stays.
@Observable
final class PluginsPageState {
  var allDescriptors: [ProviderDescriptor] = []
  var marketplaces: [Marketplace] = []
  var failedMarketplaces: [(url: URL, message: String)] = []
  var isRefreshing = false
  var searchText = ""
  var installError: String?
}

struct PluginsSettingsPane: View {
  @Bindable var state: PluginsPageState

  // Persisted local-folder marketplace paths (read for display; mutated via the store).
  @Default(.localMarketplaceFolders) private var localFolderPaths

  @State private var showingAddMarketplace = false
  @State private var newMarketplaceURL = ""
  @State private var addMarketplaceError: String?

  @State private var consentEntry: MarketplaceEntry?
  @State private var consentMarketplaceID: String?
  @State private var consentCapabilities: [Capability] = []

  private let store = MarketplaceStore.shared
  private let registry = ProviderRegistry.shared
  private let capabilities = CapabilityManager.shared

  // MARK: Body

  var body: some View {
    VStack(spacing: 0) {
      searchField
      PDPane {
        builtinGroup
        pluginsGroup
        marketplacesGroup
        availableGroup
        localFoldersGroup
      }
    }
    .task { await reloadEverything() }
    .sheet(isPresented: $showingAddMarketplace) { addMarketplaceSheet }
    .sheet(item: $consentEntry) { entry in
      PluginConsentSheet(
        name: entry.name,
        capabilities: consentCapabilities,
        onCancel: { consentEntry = nil },
        onInstall: confirmConsentAndInstall
      )
    }
    .alert("Install failed", isPresented: Binding(
      get: { state.installError != nil },
      set: { if !$0 { state.installError = nil } }
    )) {
      Button("OK") { state.installError = nil }
    } message: {
      Text(state.installError ?? "")
    }
  }

  // MARK: Search

  private var searchField: some View {
    HStack(spacing: 6) {
      Image(systemName: "magnifyingglass")
        .foregroundStyle(Look.theme.secondaryInk)
        .accessibilityHidden(true)
      TextField(
        "Filter providers by name or description",
        text: $state.searchText,
        prompt: Look.theme.example("Filter providers by name or description")
      )
      .pdField()
      if !state.searchText.isEmpty {
        Button {
          state.searchText = ""
        } label: {
          Image(systemName: "xmark.circle.fill")
        }
        .quietButtons()
        .accessibilityLabel("Clear Filter")
        .help("Clear Filter")
      }
    }
    .padding(.horizontal, 24).padding(.top, 4).padding(.bottom, 10)
  }

  // MARK: Built-in section

  private var builtinGroup: some View {
    PDGroup("Built-in", caption: "Core conditions and actions that ship with MaccyPlus. Always available.") {
      let providers = filtered(Self.builtins(state.allDescriptors))
      if providers.isEmpty {
        PDNothing("No built-in providers match your search.")
      }
      ForEach(providers) { descriptor in
        PDBlock { ProviderRowView(descriptor: descriptor) }
      }
    } trailing: {
      count(Self.builtins(state.allDescriptors).count)
    }
  }

  // MARK: Plugins section (grouped by package)

  private var pluginsGroup: some View {
    PDGroup("Plugins", caption: "Providers supplied by installed plugin packages, grouped by package.") {
      let groups = filteredGroups(Self.groupedPlugins(state.allDescriptors))
      if groups.isEmpty {
        PDNothing("No plugins installed yet. Browse a marketplace below to add some.")
      }
      ForEach(groups, id: \.package.id) { group in
        PackageGroupView(group: group) {
          uninstall(package: group.package)
        }
      }
    } trailing: {
      count(Self.groupedPlugins(state.allDescriptors).count)
    }
  }

  // MARK: Marketplaces section

  private var marketplacesGroup: some View {
    PDGroup("Marketplaces") {
      ForEach(store.registeredMarketplaceURLs(), id: \.absoluteString) { url in
        // A genuinely failing marketplace gets a compact inline warning.
        PDLine(
          url.absoluteString,
          problem: state.failedMarketplaces.first { $0.url == url }?.message ?? "",
          symbol: "globe"
        ) {}
      }
      if store.registeredMarketplaceURLs().isEmpty {
        PDNothing("No marketplaces yet. Add one to browse plugins.")
      }

      PDBlock {
        HStack(spacing: 8) {
          Button {
            Task { await refresh() }
          } label: {
            Label("Refresh", systemImage: "arrow.clockwise")
          }
          .pdButton(small: true, tip: "")
          .disabled(state.isRefreshing)

          Button {
            newMarketplaceURL = ""
            addMarketplaceError = nil
            showingAddMarketplace = true
          } label: {
            Label("Add marketplace…", systemImage: "plus")
          }
          .pdButton(small: true, tip: "")

          if state.isRefreshing {
            ProgressView().controlSize(.small)
          }
        }
      }
    }
  }

  // MARK: Available plugins section

  private var availableGroup: some View {
    PDGroup("Available plugins") {
      let entries = filteredAvailable(availableEntries)
      if entries.isEmpty {
        PDNothing("Refresh a marketplace to see available plugins.")
      }
      ForEach(entries, id: \.entry.id) { row in
        PDBlock {
          HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
              HStack(spacing: 6) {
                Text(row.entry.name)
                  .font(PDType.rowTitle)
                if !row.source.isVerified {
                  UnverifiedPill(
                    help: "This plugin comes from a source MaccyPlus can't verify. Review its requested capabilities before installing."
                  )
                }
              }
              Text(row.entry.description)
                .font(PDType.font(11.5))
                .foregroundStyle(Look.theme.secondaryInk)
                .lineLimit(2)
            }
            .help(row.entry.description)

            Spacer()

            if isInstalled(row.entry.id) {
              PDPill("Installed", symbol: "checkmark", role: .done)
            } else {
              Button("Install") {
                install(entry: row.entry, marketplaceID: row.marketplaceID, source: row.source)
              }
              .pdButton(small: true, tip: "")
            }
          }
        }
      }
    }
  }

  // MARK: Local folders section

  private var localFoldersGroup: some View {
    PDGroup("Local folders (dev)") {
      ForEach(localFolderPaths, id: \.self) { path in
        PDLine(path, symbol: "folder") {
          Button(role: .destructive) {
            removeLocalFolder(path)
          } label: {
            Image(systemName: "trash")
          }
          .quietButtons()
          .accessibilityLabel("Stop Loading Folder")
          .help("Stop loading plugins from this folder")
        }
      }
      if localFolderPaths.isEmpty {
        PDNothing("Add a folder to load plugins from disk during development.")
      }

      PDBlock {
        Button {
          addLocalFolder()
        } label: {
          Label("Add folder…", systemImage: "plus")
        }
        .pdButton(small: true, tip: "")
      }
    }
  }

  private func count(_ count: Int) -> some View {
    Text(verbatim: "\(count)")
      .font(PDType.pill)
      .foregroundStyle(Look.theme.secondaryInk)
  }

  // MARK: - Add-marketplace sheet

  private var addMarketplaceSheet: some View {
    AddMarketplaceSheet(
      url: $newMarketplaceURL,
      problem: addMarketplaceError ?? "",
      onCancel: { showingAddMarketplace = false },
      onAdd: addMarketplace
    )
  }

  // MARK: - Testable logic

  /// True when at least one declared capability has not yet been granted for this plugin.
  /// Pure function so it can be unit-tested without a view instance.
  static func requiresConsent(
    declared: [Capability],
    source: ProviderSource,
    manager: CapabilityManager,
    pluginID: String
  ) -> Bool {
    _ = source  // source is surfaced via the unverified badge; consent keys on capabilities + grants
    guard !declared.isEmpty else { return false }
    return manager.needsConsent(pluginID: pluginID, declared: declared)
  }

  /// A plugin package (install/manage unit) collected from its providers.
  struct PluginPackage: Hashable {
    let id: String
    let name: String
    let source: ProviderSource
    var isVerified: Bool { source.isVerified }
  }

  /// One package header plus its providers (already sorted by name).
  struct PluginGroup: Hashable {
    let package: PluginPackage
    let providers: [ProviderDescriptor]
  }

  /// Core built-ins: providers with no owning package, sorted by name.
  static func builtins(_ descriptors: [ProviderDescriptor]) -> [ProviderDescriptor] {
    descriptors
      .filter { $0.pluginID == nil }
      .sorted { $0.name < $1.name }
  }

  /// Plugin-supplied providers grouped by their owning package.
  /// Packages sorted by name; providers within each package sorted by name.
  /// The package's source/verification is taken from its first provider (all
  /// providers in one package share a source).
  static func groupedPlugins(_ descriptors: [ProviderDescriptor]) -> [PluginGroup] {
    let owned = descriptors.filter { $0.pluginID != nil }
    let byPackage = Dictionary(grouping: owned) { $0.pluginID! }
    return byPackage.values.compactMap { providers -> PluginGroup? in
      guard let first = providers.first else { return nil }
      let package = PluginPackage(
        id: first.pluginID!,
        name: first.pluginName ?? first.pluginID!,
        source: first.source
      )
      return PluginGroup(
        package: package,
        providers: providers.sorted { $0.name < $1.name }
      )
    }
    .sorted { $0.package.name < $1.package.name }
  }

  // MARK: - Derived data

  private struct AvailableRow {
    let entry: MarketplaceEntry
    let marketplaceID: String
    let source: ProviderSource
  }

  private var availableEntries: [AvailableRow] {
    state.marketplaces.flatMap { marketplace in
      marketplace.plugins.map { entry in
        AvailableRow(
          entry: entry,
          marketplaceID: marketplace.id,
          source: .marketplace(marketplace.id)
        )
      }
    }
  }

  private func isInstalled(_ pluginID: String) -> Bool {
    state.allDescriptors.contains { $0.pluginID == pluginID }
  }

  // MARK: - Search filtering

  private func matches(_ descriptor: ProviderDescriptor) -> Bool {
    let query = state.searchText.trimmingCharacters(in: .whitespaces).lowercased()
    guard !query.isEmpty else { return true }
    return descriptor.name.lowercased().contains(query)
      || descriptor.description.lowercased().contains(query)
  }

  private func filtered(_ descriptors: [ProviderDescriptor]) -> [ProviderDescriptor] {
    descriptors.filter(matches)
  }

  private func filteredGroups(_ groups: [PluginGroup]) -> [PluginGroup] {
    let query = state.searchText.trimmingCharacters(in: .whitespaces).lowercased()
    guard !query.isEmpty else { return groups }
    return groups.compactMap { group in
      // Keep a package if its name matches, or any provider matches.
      if group.package.name.lowercased().contains(query) { return group }
      let kept = group.providers.filter(matches)
      return kept.isEmpty ? nil : PluginGroup(package: group.package, providers: kept)
    }
  }

  private func filteredAvailable(_ rows: [AvailableRow]) -> [AvailableRow] {
    let query = state.searchText.trimmingCharacters(in: .whitespaces).lowercased()
    guard !query.isEmpty else { return rows }
    return rows.filter {
      $0.entry.name.lowercased().contains(query)
        || $0.entry.description.lowercased().contains(query)
    }
  }

  // MARK: - Actions

  private func reloadEverything() async {
    reloadDescriptors()
    await refresh()
  }

  private func reloadDescriptors() {
    state.allDescriptors = registry.descriptors()
  }

  private func refresh() async {
    state.isRefreshing = true
    state.failedMarketplaces = []
    defer { state.isRefreshing = false }
    await store.refreshAll()
    var loaded: [Marketplace] = []
    var failures: [(url: URL, message: String)] = []
    for url in store.registeredMarketplaceURLs() {
      do {
        loaded.append(try await MarketplaceResolver.fetchIndex(url))
      } catch {
        failures.append((url, "Couldn't load this marketplace: \(error.localizedDescription)"))
      }
    }
    guard !Task.isCancelled else { return } // the page was left: keep what it showed
    state.marketplaces = loaded
    state.failedMarketplaces = failures
  }

  private func addMarketplace() {
    addMarketplaceError = nil
    let trimmed = newMarketplaceURL.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let url = URL(string: trimmed) else {
      addMarketplaceError = "That doesn't look like a valid URL."
      return
    }
    Task {
      do {
        _ = try await store.addMarketplace(url)
        showingAddMarketplace = false
        await refresh()
      } catch {
        addMarketplaceError = error.localizedDescription
      }
    }
  }

  private func install(entry: MarketplaceEntry, marketplaceID: String, source: ProviderSource) {
    // A previously disabled (uninstalled) package is re-enabled in place — its
    // files are still on disk, so no download or consent prompt is needed.
    if store.disabledPlugins().contains(entry.id) {
      store.enablePlugin(id: entry.id)
      reloadDescriptors()
      return
    }

    let declared = capabilitiesDeclared(by: entry)
    if Self.requiresConsent(
      declared: declared,
      source: source,
      manager: capabilities,
      pluginID: entry.id
    ) {
      // Stable display order — grants persist capabilities in unstable Set order (C3).
      consentCapabilities = declared.sorted { $0.rawValue < $1.rawValue }
      consentMarketplaceID = marketplaceID
      consentEntry = entry  // triggers the .sheet(item:)
    } else {
      performInstall(entry: entry, marketplaceID: marketplaceID)
    }
  }

  private func confirmConsentAndInstall() {
    guard let entry = consentEntry, let marketplaceID = consentMarketplaceID else { return }
    capabilities.grant(consentCapabilities, pluginID: entry.id)
    consentEntry = nil
    performInstall(entry: entry, marketplaceID: marketplaceID)
  }

  private func performInstall(entry: MarketplaceEntry, marketplaceID: String) {
    Task {
      do {
        // store.install reloads providers (with the disabled set applied).
        try await store.install(entry, marketplaceID: marketplaceID)
        reloadDescriptors()
        state.installError = nil
      } catch {
        state.installError = "Install failed: \(error.localizedDescription)"
      }
    }
  }

  /// Uninstalls a package. Bundled packages live in the read-only app bundle and
  /// can't be deleted, so they're disabled (re-enabling reloads them); downloaded
  /// marketplace packages are deleted. Both paths reload providers via the store
  /// (with the disabled set applied). Local packages are managed per-folder in the
  /// Local folders section, so they have no per-package uninstall here.
  private func uninstall(package: PluginPackage) {
    switch package.source {
    case .bundled:
      store.disablePlugin(id: package.id)
    case .marketplace:
      store.remove(pluginID: package.id)
      capabilities.revokeAll(pluginID: package.id)
    case .local, .builtin:
      return
    }
    reloadDescriptors()
  }

  private func addLocalFolder() {
    let panel = NSOpenPanel()
    panel.canChooseFiles = false
    panel.canChooseDirectories = true
    panel.allowsMultipleSelection = false
    guard panel.runModal() == .OK, let url = panel.url else { return }
    store.addLocalFolder(url)
    ActionEngine.shared.reloadRules()
    reloadDescriptors()
  }

  /// Removes a local dev folder; the store reloads providers (disabled set applied).
  private func removeLocalFolder(_ path: String) {
    store.removeLocalFolder(URL(fileURLWithPath: path))
    reloadDescriptors()
  }

  /// Declared capabilities for an entry. The marketplace index doesn't always carry the
  /// capability list; it is read from the already-registered descriptor when present,
  /// otherwise treated as empty (consent will be re-checked at load time).
  private func capabilitiesDeclared(by entry: MarketplaceEntry) -> [Capability] {
    // Prefer the entry's declared capabilities (known BEFORE install, so the consent
    // sheet fires pre-download — even for a network/FS plugin from the verified
    // marketplace). Fall back to the registered descriptor for already-installed plugins.
    if let caps = entry.capabilities { return caps }
    return state.allDescriptors.first { $0.id == entry.id }?.capabilities ?? []
  }
}

// MARK: - Sheets

struct AddMarketplaceSheet: View {
  @Binding var url: String
  let problem: String
  let onCancel: () -> Void
  let onAdd: () -> Void

  var body: some View {
    PDSheet("Add marketplace", text: "Enter the URL of a marketplace.json index.", icon: "globe") {
      VStack(alignment: .leading, spacing: 6) {
        TextField("URL", text: $url, prompt: Look.theme.example("https://example.com/marketplace.json"))
          .labelsHidden()
          .pdField()
        if !problem.isEmpty {
          PDProblem(problem)
        }
      }
    } buttons: {
      Button("Cancel", action: onCancel)
        .keyboardShortcut(.cancelAction)
        .pdButton(tip: "")
      Button("Add", action: onAdd)
        .keyboardShortcut(.defaultAction)
        .pdButton(.filled, tip: "")
        .disabled(url.trimmingCharacters(in: .whitespaces).isEmpty)
    }
    .frame(width: 440)
    .environment(\.pdFloats, .system)
  }
}

struct PluginConsentSheet: View {
  let name: String
  let capabilities: [Capability]
  let onCancel: () -> Void
  let onInstall: () -> Void

  var body: some View {
    PDSheet(
      "\"\(name)\" requests permissions",
      text: "If you install this plugin, it will be able to:",
      icon: "exclamationmark.shield.fill",
      role: .turn
    ) {
      VStack(alignment: .leading, spacing: 6) {
        // Sorted by rawValue: grants store capabilities in unstable Set order (C3),
        // so sorting here keeps the displayed list deterministic.
        ForEach(capabilities.sorted { $0.rawValue < $1.rawValue }, id: \.self) { capability in
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "checkmark.circle")
              .foregroundStyle(Look.theme.tone(.turn).ink)
              .accessibilityHidden(true)
            Text(capability.consentSentence)
              .fixedSize(horizontal: false, vertical: true) // whole: it says what the plugin may do
          }
        }
      }
    } buttons: {
      Button("Cancel", action: onCancel)
        .keyboardShortcut(.cancelAction)
        .pdButton(tip: "")
      Button("Install anyway", action: onInstall)
        .keyboardShortcut(.defaultAction)
        .pdButton(.filled, tip: "")
    }
    .frame(width: 460)
    .environment(\.pdFloats, .system)
  }
}

// MARK: - Pills

private struct UnverifiedPill: View {
  let help: String

  var body: some View {
    PDPill("Unverified source", symbol: "exclamationmark.triangle.fill", role: .turn).help(help)
  }
}

/// Condition or action, and what runs it.
private struct ProviderPills: View {
  let descriptor: ProviderDescriptor

  var body: some View {
    if descriptor.kind == .condition {
      PDPill("Condition", symbol: "line.3.horizontal.decrease", role: .quiet)
    } else {
      PDPill("Action", symbol: "bolt.fill", role: .news)
    }
    Text(engine)
      .font(PDType.small)
      .foregroundStyle(Look.theme.secondaryInk)
  }

  private var engine: String {
    switch descriptor.engine {
    case .native:      return "Native"
    case .declarative: return "Declarative"
    case .javascript:  return "JavaScript"
    }
  }
}

// MARK: - Provider row

/// One provider line: name, Condition/Action pill, engine, secondary
/// description, and an ⓘ popover for longHelp when present.
private struct ProviderRowView: View {
  let descriptor: ProviderDescriptor
  @State private var showingLongHelp = false

  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      HStack(spacing: 6) {
        Text(descriptor.name)
          .font(PDType.rowTitle)
        ProviderPills(descriptor: descriptor)
        if descriptor.longHelp != nil {
          Button {
            showingLongHelp.toggle()
          } label: {
            Image(systemName: "info.circle")
          }
          .quietButtons()
          .accessibilityLabel("Show Help")
          .popover(isPresented: $showingLongHelp) {
            LongHelpPopover(descriptor: descriptor)
          }
        }
      }
      Text(descriptor.description)
        .font(PDType.font(11.5))
        .foregroundStyle(Look.theme.secondaryInk)
        .lineLimit(2)
    }
  }
}

// MARK: - Package group

/// A plugin package header (name + source pill + unverified pill) with its
/// providers listed beneath, plus an Uninstall button for removable sources.
private struct PackageGroupView: View {
  let group: PluginsSettingsPane.PluginGroup
  let onUninstall: () -> Void

  var body: some View {
    PDBlock {
      HStack(spacing: 6) {
        Text(group.package.name)
          .font(PDType.title)
        PDPill(sourceLabel, symbol: "shippingbox", role: .quiet)
        if !group.package.isVerified {
          UnverifiedPill(help: "This plugin comes from a source MaccyPlus can't verify.")
        }
        Spacer()
        if showsUninstall {
          Button(role: .destructive, action: onUninstall) {
            Label("Uninstall", systemImage: "trash")
          }
          .pdButton(small: true, tip: "")
        }
      }
    }

    ForEach(group.providers) { descriptor in
      PDBlock { ProviderRowView(descriptor: descriptor) }
        .padding(.leading, 16)
    }
  }

  // Bundled packages disable in place; marketplace packages delete. Local
  // packages are managed per-folder in the Local folders section.
  private var showsUninstall: Bool {
    switch group.package.source {
    case .bundled, .marketplace: return true
    case .local, .builtin:       return false
    }
  }

  private var sourceLabel: String {
    switch group.package.source {
    case .bundled:     return "Bundled"
    case .marketplace: return "Installed"
    case .local:       return "Local"
    case .builtin:     return "Built-in"
    }
  }
}

// MARK: - Long-help popover

/// Structured popover shown when the user taps ⓘ on a provider row.
/// Renders name, kind/engine, short description, a divider, the full
/// longHelp text, and (if present) a capabilities line — all wrapping naturally.
private struct LongHelpPopover: View {
  let descriptor: ProviderDescriptor

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text(descriptor.name)
        .font(PDType.title)

      HStack(spacing: 6) {
        ProviderPills(descriptor: descriptor)
      }

      Text(descriptor.description)
        .foregroundStyle(Look.theme.secondaryInk)
        .fixedSize(horizontal: false, vertical: true)

      Divider()

      Text(descriptor.longHelp ?? "")
        .fixedSize(horizontal: false, vertical: true)

      if !descriptor.capabilities.isEmpty {
        let names = descriptor.capabilities.map(\.rawValue).sorted().joined(separator: ", ")
        Text("Requires: \(names)")
          .font(PDType.small)
          .foregroundStyle(Look.theme.secondaryInk)
      }
    }
    .font(PDType.font(13))
    .foregroundStyle(Look.theme.ink)
    .frame(width: 340, alignment: .leading)
    .padding(14)
  }
}

#Preview {
  PluginsSettingsPane(state: PluginsPageState())
}
