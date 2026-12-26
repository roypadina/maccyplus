import Defaults
import KeyboardShortcuts
import PadinaDesignSystem
import SwiftUI
import UniformTypeIdentifiers

struct ActionsSettingsPane: View {
  @Default(.actionRules) private var rules
  @Binding var selection: ActionRule.ID?
  @State private var showingTerminalApps = false

  var body: some View {
    HStack(spacing: 0) {
      list
      detail
    }
    .sheet(isPresented: $showingTerminalApps) {
      TerminalAppsEditor()
    }
  }

  private var list: some View {
    VStack(spacing: 0) {
      List(selection: $selection) {
        ForEach(rules) { rule in
          HStack(spacing: 8) {
            Image(systemName: rule.enabled ? "circle.fill" : "circle")
              .font(.system(size: 9))
              .foregroundStyle(rule.enabled ? Look.theme.accent : Look.theme.secondaryInk)
              .accessibilityLabel(rule.enabled ? "Enabled" : "Disabled")
            Text(rule.name).font(PDType.font(13)).foregroundStyle(Look.theme.ink).lineLimit(1).help(rule.name)
          }
          .pdItem(selected: selection == rule.id)
          .tag(rule.id)
        }
        .onMove { from, to in rules.move(fromOffsets: from, toOffset: to) }
      }
      .listStyle(.plain).scrollContentBackground(.hidden).contentMargins(.vertical, 5, for: .scrollContent)
      PDAddRemove(addTip: "Add Rule", removeTip: "Remove Rule", add: addRule, remove: selection == nil ? nil : { removeSelected() })
      PDBlock {
        Button("Terminal apps…") { showingTerminalApps = true }
          .pdButton(small: true, tip: "")
      }
    }
    .background(Look.theme.soft)
    .clipShape(RoundedRectangle(cornerRadius: PDRadius.inner, style: .continuous))
    .frame(width: 220)
    .padding(.leading, 20).padding(.top, 4).padding(.bottom, 18)
  }

  @ViewBuilder
  private var detail: some View {
    if let binding = selectedBinding {
      RuleEditor(rule: binding)
        .id(binding.wrappedValue.id)
    } else {
      PDEmpty(
        "Select a rule, or add one.",
        text: "Actions run on clipboard values that match a rule — from the popup's right-click menu, a global shortcut, or automatically on copy.",
        icon: "bolt.badge.clock",
        role: .news
      )
      .padding(.horizontal)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  private var selectedBinding: Binding<ActionRule>? {
    guard let id = selection, let index = rules.firstIndex(where: { $0.id == id }) else {
      return nil
    }
    return Binding(
      get: { rules[index] },
      set: { rules[index] = $0 }
    )
  }

  private func addRule() {
    var rule = ActionRule()
    rule.conditions = [RuleCondition(provider: "builtin.kind")]
    rule.actions = [ActionConfig(provider: "builtin.openURL")]
    rules.append(rule)
    selection = rule.id
  }

  private func removeSelected() {
    guard let id = selection else { return }
    rules.removeAll { $0.id == id }
    selection = nil
  }
}

// MARK: - Rule editor

private struct RuleEditor: View {
  @Binding var rule: ActionRule

  var body: some View {
    PDPane {
      PDGroup {
        PDField("Rule name", text: $rule.name)
        PDToggle("Enabled", isOn: $rule.enabled)
      }

      conditions
      actions

      PDGroup {
        PDToggle(
          "Run the default action automatically when a matching value is copied",
          isOn: $rule.autoRunDefault
        )
      }

      PDGroup {
        PDLine(
          "Global shortcut for default action",
          caption: "Runs the first matching rule's default action on the most recently copied item."
        ) {
          KeyboardShortcuts.Recorder(for: .runDefaultAction)
            .accessibilityLabel("Global shortcut for default action")
        }
      }
    }
  }

  private var conditions: some View {
    PDGroup("Conditions") {
      PDBlock {
        Picker("Match Mode", selection: $rule.matchMode) {
          ForEach(MatchMode.allCases) { Text($0.label).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
      }

      ForEach($rule.conditions) { $condition in
        ConditionRow(condition: $condition) {
          rule.conditions.removeAll { $0.id == condition.id }
        }
      }

      PDBlock {
        Button {
          rule.conditions.append(RuleCondition(provider: "builtin.kind"))
        } label: {
          Label("Add Condition", systemImage: "plus")
        }
        .pdButton(small: true, tip: "")
      }
    }
  }

  private var actions: some View {
    PDGroup("Actions", caption: "The top action is the default.") {
      if rule.actions.isEmpty {
        PDNothing("No actions yet.")
      }

      ForEach(rule.actions.indices, id: \.self) { index in
        ActionRow(
          action: $rule.actions[index],
          isDefault: index == 0,
          onMakeDefault: { moveActionToFront(rule.actions[index].id) },
          onDelete: { deleteAction(rule.actions[index].id) }
        )
      }

      PDBlock {
        Button {
          rule.actions.append(ActionConfig(provider: "builtin.openURL"))
        } label: {
          Label("Add Action", systemImage: "plus")
        }
        .pdButton(small: true, tip: "")
      }
    }
  }

  private func moveActionToFront(_ id: ActionConfig.ID) {
    guard let index = rule.actions.firstIndex(where: { $0.id == id }) else { return }
    let item = rule.actions.remove(at: index)
    rule.actions.insert(item, at: 0)
  }

  private func deleteAction(_ id: ActionConfig.ID) {
    rule.actions.removeAll { $0.id == id }
  }
}

// MARK: - Condition row

private struct ConditionRow: View {
  @Binding var condition: RuleCondition
  var onDelete: () -> Void

  private var descriptors: [ProviderDescriptor] {
    ProviderRegistry.shared.descriptors(kind: .condition)
  }

  private var selectedDescriptor: ProviderDescriptor? {
    descriptors.first { $0.id == condition.provider }
  }

  var body: some View {
    PDBlock {
      HStack(spacing: 8) {
        Picker("Condition", selection: $condition.provider) {
          ForEach(descriptors) { d in
            Text(d.name).tag(d.id)
          }
        }
        .labelsHidden()
        .frame(width: 200, alignment: .leading)
        .help(selectedDescriptor?.description ?? "")
        .onChange(of: condition.provider) { _, _ in
          condition.params = .object([:])
        }

        HelpButton(text: selectedDescriptor?.longHelp)

        Spacer(minLength: 0)

        TrashButton(tip: "Remove Condition", action: onDelete)
      }
    }

    if let d = selectedDescriptor {
      ForEach(d.params) { spec in
        paramEditor(spec).padding(.leading, 16)
      }
    }
  }

  @ViewBuilder
  private func paramEditor(_ spec: ParamSpec) -> some View {
    switch spec.kind {
    case .text, .secret:
      PDField(spec.label, text: stringParam($condition.params, spec.key), prompt: spec.placeholder ?? "")
    case .valueKind:
      PDPicker(spec.label, selection: valueKindParam($condition.params, spec.key)) {
        ForEach(ValueKind.allCases) { Text($0.label).tag($0) }
      }
    case .pathType:
      PDPicker(spec.label, selection: stringParam($condition.params, spec.key)) {
        ForEach(PathType.allCases) { Text($0.label).tag($0.rawValue) }
      }
    case .bundleID:
      BundleIDField(title: spec.label, prompt: spec.placeholder, text: stringParam($condition.params, spec.key))
    }
  }

  private func stringParam(_ params: Binding<JSONValue>, _ key: String) -> Binding<String> {
    Binding(
      get: { params.wrappedValue[key]?.stringValue ?? "" },
      set: { newValue in
        var object = params.wrappedValue.objectValue ?? [:]
        object[key] = .string(newValue)
        params.wrappedValue = .object(object)
      }
    )
  }

  private func valueKindParam(_ params: Binding<JSONValue>, _ key: String) -> Binding<ValueKind> {
    Binding(
      get: {
        if let raw = params.wrappedValue[key]?.stringValue, let kind = ValueKind(rawValue: raw) {
          return kind
        }
        return .url
      },
      set: { newValue in
        var object = params.wrappedValue.objectValue ?? [:]
        object[key] = .string(newValue.rawValue)
        params.wrappedValue = .object(object)
      }
    )
  }
}

// MARK: - Action row

private struct ActionRow: View {
  @Binding var action: ActionConfig
  var isDefault: Bool
  var onMakeDefault: () -> Void
  var onDelete: () -> Void

  private var shortcutName: KeyboardShortcuts.Name {
    KeyboardShortcuts.Name("action_\(action.id.uuidString)")
  }

  private var descriptors: [ProviderDescriptor] {
    ProviderRegistry.shared.descriptors(kind: .action)
  }

  private var selectedDescriptor: ProviderDescriptor? {
    descriptors.first { $0.id == action.provider }
  }

  var body: some View {
    PDBlock {
      HStack(spacing: 8) {
        Picker("Action", selection: $action.provider) {
          ForEach(descriptors) { d in
            Text(d.name).tag(d.id)
          }
        }
        .labelsHidden()
        .frame(width: 200, alignment: .leading)
        .help(selectedDescriptor?.description ?? "")
        .onChange(of: action.provider) { _, _ in
          action.params = .object([:])
        }

        HelpButton(text: selectedDescriptor?.longHelp)

        Spacer(minLength: 0)

        if isDefault {
          PDPill("Default", symbol: "star.fill", role: .news)
        } else {
          Button("Make Default", action: onMakeDefault)
            .pdButton(small: true, tip: "")
        }
        TrashButton(tip: "Remove Action", action: onDelete)
      }
    }
    .onAppear { syncRecorder() }

    if let d = selectedDescriptor {
      ForEach(d.params) { spec in
        paramEditor(spec).padding(.leading, 16)
      }
    }

    PDLine("Shortcut", caption: "Runs this action on the current clip, regardless of rules.") {
      KeyboardShortcuts.Recorder(for: shortcutName) { newShortcut in
        action.shortcut = newShortcut.flatMap(ShortcutSpec.format)
        ActionEngine.shared.registerShortcuts()
      }
      .accessibilityLabel("Shortcut")
    }
    .padding(.leading, 16)
  }

  // Push the stored spec into the KeyboardShortcuts store so a freshly opened
  // editor displays the saved value. registerShortcuts() already does this at
  // launch; this just reflects current state for this action's Recorder.
  private func syncRecorder() {
    if let spec = action.shortcut, let parsed = ShortcutSpec.parse(spec) {
      KeyboardShortcuts.setShortcut(parsed, for: shortcutName)
    } else {
      KeyboardShortcuts.setShortcut(nil, for: shortcutName)
    }
  }

  @ViewBuilder
  private func paramEditor(_ spec: ParamSpec) -> some View {
    switch spec.kind {
    case .text:
      PDField(spec.label, text: stringParam($action.params, spec.key), prompt: spec.placeholder ?? "", width: 300)
    case .secret:
      PDField(spec.label, text: secretParam($action.params, spec.key), prompt: spec.placeholder ?? "", secret: true, width: 300)
    case .valueKind:
      PDPicker(spec.label, selection: valueKindParam($action.params, spec.key)) {
        ForEach(ValueKind.allCases) { Text($0.label).tag($0) }
      }
    case .pathType:
      PDPicker(spec.label, selection: stringParam($action.params, spec.key)) {
        ForEach(PathType.allCases) { Text($0.label).tag($0.rawValue) }
      }
    case .bundleID:
      BundleIDField(title: spec.label, prompt: spec.placeholder, text: stringParam($action.params, spec.key))
    }
  }

  private func stringParam(_ params: Binding<JSONValue>, _ key: String) -> Binding<String> {
    Binding(
      get: { params.wrappedValue[key]?.stringValue ?? "" },
      set: { newValue in
        var object = params.wrappedValue.objectValue ?? [:]
        object[key] = .string(newValue)
        params.wrappedValue = .object(object)
      }
    )
  }

  private func valueKindParam(_ params: Binding<JSONValue>, _ key: String) -> Binding<ValueKind> {
    Binding(
      get: {
        if let raw = params.wrappedValue[key]?.stringValue, let kind = ValueKind(rawValue: raw) {
          return kind
        }
        return .url
      },
      set: { newValue in
        var object = params.wrappedValue.objectValue ?? [:]
        object[key] = .string(newValue.rawValue)
        params.wrappedValue = .object(object)
      }
    )
  }

  // The typed secret goes to the Keychain; the rule keeps only a `keychain:<uuid>` reference.
  private func secretParam(_ params: Binding<JSONValue>, _ key: String) -> Binding<String> {
    Binding(
      get: { SecretStore.resolve(params.wrappedValue[key]?.stringValue) ?? "" },
      set: { newValue in
        let stored = params.wrappedValue[key]?.stringValue ?? ""
        let account = stored.hasPrefix(SecretStore.prefix)
          ? String(stored.dropFirst(SecretStore.prefix.count))
          : UUID().uuidString
        SecretStore.write(newValue, account: account)
        stringParam(params, key).wrappedValue = SecretStore.prefix + account
      }
    )
  }
}

// MARK: - Parts of a row

/// ⓘ with what a provider does, in full.
private struct HelpButton: View {
  let text: String?
  @State private var isOpen = false

  var body: some View {
    if let text {
      Button {
        isOpen.toggle()
      } label: {
        Image(systemName: "info.circle")
      }
      .quietButtons()
      .accessibilityLabel("Show Help")
      .popover(isPresented: $isOpen) {
        Text(text)
          .padding()
          .frame(maxWidth: 320)
      }
    }
  }
}

private struct TrashButton: View {
  let tip: String
  let action: () -> Void

  var body: some View {
    Button(action: action) { Image(systemName: "trash") }
      .quietButtons()
      .accessibilityLabel(tip)
      .help(tip)
  }
}

private struct BundleIDField: View {
  let title: String
  let prompt: String?
  @Binding var text: String

  var body: some View {
    PDField(title, text: $text, prompt: prompt ?? "", width: 200) {
      Button("Choose…") {
        if let id = AppPicker.choose() {
          text = id
        }
      }
      .pdButton(small: true, tip: "")
    }
  }
}

// MARK: - Terminal apps editor

struct TerminalAppsEditor: View {
  @Default(.terminalAppBundleIDs) private var bundleIDs
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    PDSetupSheet(
      "Terminal apps",
      text: "Copies from these apps count as coming from a terminal (the “From terminal” condition).",
      scrolls: true
    ) {
      PDGroup {
        if bundleIDs.isEmpty {
          PDNothing("No terminal apps configured.")
        }
        ForEach(bundleIDs, id: \.self) { bundleID in
          PDLine(ActionConfig.appName(for: bundleID)) {
            TrashButton(tip: "Remove App") { bundleIDs.removeAll { $0 == bundleID } }
          }
        }
      }
    } leading: {
      Button {
        if let id = AppPicker.choose(), !bundleIDs.contains(id) {
          bundleIDs.append(id)
        }
      } label: {
        Label("Add…", systemImage: "plus")
      }
      .pdButton(tip: "")
      Button("Reset to Defaults") { bundleIDs = TerminalApps.defaults }
        .pdButton(tip: "")
    } buttons: {
      Button("Done") { dismiss() }
        .keyboardShortcut(.defaultAction)
        .pdButton(.filled, tip: "")
    }
    .frame(width: 440, height: 440)
  }
}

// MARK: - App picker

enum AppPicker {
  @MainActor
  static func choose() -> String? {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.application]
    panel.allowsMultipleSelection = false
    panel.canChooseDirectories = false
    panel.canChooseFiles = true
    panel.directoryURL = URL(fileURLWithPath: "/Applications")
    guard panel.runModal() == .OK,
          let url = panel.url,
          let bundle = Bundle(url: url),
          let id = bundle.bundleIdentifier else {
      return nil
    }
    return id
  }
}
