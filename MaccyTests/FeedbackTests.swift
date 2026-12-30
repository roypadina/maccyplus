import AppKit
import Foundation
import Testing
@testable import Maccy

@MainActor
struct FeedbackPromptTests {
  private let day: TimeInterval = 86400
  private let install = Date(timeIntervalSince1970: 1_800_000_000)

  private func may(_ state: FeedbackPromptState, days: Double, uses: Int = 20, other: Date? = nil) -> Bool {
    state.mayAsk(now: install.addingTimeInterval(days * day), installDate: install, uses: uses, otherCardShownAt: other)
  }

  @Test("First ask needs 7 days and 10 uses")
  func firstAskNeedsSevenDaysAndTenUses() {
    let state = FeedbackPromptState()
    #expect(!may(state, days: 6.9))
    #expect(!may(state, days: 8, uses: 9))
    #expect(may(state, days: 7, uses: 10))
  }

  @Test("A sent bug holds the tip card until a new version or 30 days")
  func sentBugHoldsTipAsk() throws {
    var state = FeedbackPromptState()
    #expect(!state.holdsSupportAsk(now: install, appVersion: "2.13.0"))
    state.recordBugSent(now: install, appVersion: "2.13.0")
    #expect(state.holdsSupportAsk(now: install.addingTimeInterval(29 * day), appVersion: "2.13.0"))
    #expect(!state.holdsSupportAsk(now: install.addingTimeInterval(30 * day), appVersion: "2.13.0"))
    #expect(!state.holdsSupportAsk(now: install.addingTimeInterval(day), appVersion: "2.13.1"))
    let decoded = try JSONDecoder().decode(FeedbackPromptState.self, from: JSONEncoder().encode(state))
    #expect(decoded == state)
    #expect(try JSONDecoder().decode(FeedbackPromptState.self, from: Data("{}".utf8)).bugSentAt == nil)
  }

  @Test("60 days between asks, 120 after a report")
  func sixtyDaysBetweenAsksAndQuietAfterAnswers() {
    var state = FeedbackPromptState()
    let shown = install.addingTimeInterval(8 * day)
    state.recordShown(shown)
    state.record(.notNow, now: shown)
    #expect(!may(state, days: 8 + 59))
    #expect(may(state, days: 8 + 60))
    state.record(.report(.bug), now: shown)
    #expect(!may(state, days: 8 + 119))
    #expect(may(state, days: 8 + 120))
  }

  @Test("Never is for good, and an install gets 3 asks")
  func neverIsForeverAndThreeAsksPerInstall() {
    var state = FeedbackPromptState()
    state.record(.never, now: install)
    #expect(!may(state, days: 5000))
    state = FeedbackPromptState()
    for index in 0..<3 { state.recordShown(install.addingTimeInterval(Double(10 + index * 100) * day)) }
    #expect(!may(state, days: 1000))
  }

  @Test("14 days away from the Ko-fi card")
  func fourteenDaysAwayFromTheOtherCard() {
    let other = install.addingTimeInterval(10 * day)
    #expect(!may(FeedbackPromptState(), days: 23.9, other: other))
    #expect(may(FeedbackPromptState(), days: 24, other: other))
  }

  @Test("The GitHub fallback stays short for Hebrew and emoji")
  func gitHubFallbackStaysShort() {
    let app = FeedbackApp(name: "MaccyPlus", slug: "maccyplus", repo: "roypadina/maccyplus", bugField: "description")
    let url = FeedbackClient.githubURL(app, kind: .bug, title: "באג", details: String(repeating: "העתקה 📋 ", count: 600),
                                       diagnostics: ["v1"])
    #expect(url.absoluteString.utf8.count <= 6000)
    #expect(url.absoluteString.contains("description="))
  }

  @Test("The GitHub fallback prefills the template field")
  func gitHubFallbackPrefillsTemplateField() {
    let app = FeedbackApp(name: "MaccyPlus", slug: "maccyplus", repo: "roypadina/maccyplus", bugField: "description")
    let url = FeedbackClient.githubURL(app, kind: .feature, title: "Zoom & Meet", details: "x", diagnostics: ["v1"])
    let items = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
    #expect(items.first { $0.name == "template" }?.value == "feature_request.yml")
    #expect(items.first { $0.name == "title" }?.value == "Zoom & Meet")
    #expect(items.first { $0.name == "problem" }?.value == "x\n\nv1")
  }

  @Test("The bug template has the field the app prefills")
  func bugTemplateHasTheField() throws {
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    let template = try String(contentsOf: root.appendingPathComponent(".github/ISSUE_TEMPLATE/bug_report.yml"), encoding: .utf8)
    #expect(template.contains("id: description"))
  }
}

@MainActor
struct UsageDataTests {
  @Test
  func testWelcomeHoldsUsageChecksAndKeepsOptOut() {
    let defaults = UserDefaults.standard
    let keys = ["usageDataEnabled", "usageDataInstallID", "usageDataCounts", "usageDataSentDay",
              "usageDataLastReport", "usageDataRunning", "usageDataFirstSeen"]
    let saved = keys.map { defaults.object(forKey: $0) }
    let endpoint = UsageData.endpoint
    let blocked = UsageData.blocked
    defer {
      for (key, value) in zip(keys, saved) { defaults.set(value, forKey: key) }
      UsageData.endpoint = endpoint
      UsageData.blocked = blocked
    }
    _ = NSApplication.shared
    let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: true)
    window.isReleasedWhenClosed = false
    UsageData.endpoint = { "http://127.0.0.1:8787" }
    UsageData.blocked = false
    UsageData.enabled = true
    for key in keys.dropFirst() { defaults.removeObject(forKey: key) }
    let now = Date()

    // With no first-seen date, an eligible check starts the grace period and cannot send.
    UsageData.holdUntilClosed(window)
    #expect(UsageData.awaitingWelcome)
    UsageData.sendIfDue(installDate: nil, settings: [:], now: now)
    #expect(defaults.object(forKey: "usageDataFirstSeen") == nil)
    window.close()
    #expect(!UsageData.awaitingWelcome)
    UsageData.sendIfDue(installDate: nil, settings: [:], now: now)
    #expect(defaults.object(forKey: "usageDataFirstSeen") as? Date == now)

    UsageData.holdUntilClosed(window)
    UsageData.enabled = false
    window.close()
    #expect(!UsageData.enabled)
    defaults.removeObject(forKey: "usageDataFirstSeen")
    UsageData.sendIfDue(installDate: nil, settings: [:], now: now)
    #expect(defaults.object(forKey: "usageDataFirstSeen") == nil)
  }

  @Test("Never sends or counts under test")
  func neverSendsUnderTest() {
    #expect(UsageData.blocked)
  }

  /// The report is the whole list of what is ever sent: this pins its keys and the settings snapshot's keys.
  @Test("The report holds only the documented keys")
  func reportHoldsOnlyTheDocumentedKeys() throws {
    let settings = FeedbackPrompt.usageSettings()
    let report = UsageData.report(installDate: Date(timeIntervalSinceNow: -10 * 86400), settings: settings,
                                  counts: ["picks": 3], now: Date())
    #expect(Set(report.keys) == ["app", "install", "day", "version", "build", "os", "arch", "lang",
                                 "installAge", "settings", "counts", "otherApps"])
    #expect(Set(settings.keys) == [
      "launchAtLogin", "autoUpdateChecks", "searchMode", "popupPosition", "pinTo", "menuIcon", "pasteByDefault",
      "removeFormattingByDefault", "showInStatusBar", "showRecentCopyInMenuBar", "clearOnQuit", "storesText",
      "storesImages", "storesFiles", "historySize", "ignoredApps", "ignoreRegexps", "rules", "pluginSources",
      "clearSystemClipboard", "ignoreEvents", "ignoreAllApps", "ignoredTypes", "imageHeight", "previewAuto", "previewDelay",
      "highlightMatch", "showSpecialSymbols", "showSearch", "searchVisibility", "showTitle", "appIcons", "hexSwatch",
      "showFooter", "sortBy", "popupShortcut", "pinShortcut", "deleteShortcut", "previewShortcut", "ruleShortcut",
      "rulesOn", "rulesAutoRun", "actionShortcuts", "pluginsOff", "checkInterval"])
    #expect(report["installAge"] as? String == "8-30")
    #expect(settings.values.allSatisfy { $0.count <= 16 }, "settings carry enums, bools and buckets only")  // the relay's limit
  }

  /// The kit's shared fields (same UsageData.swift in every app; full tests in the other apps' UsageKitTests).
  @Test("Kit: launch counts, Sparkle state, install source")
  func kitFields() {
    #expect(UsageData.launchCounts(wasRunning: false) == ["launches"])
    #expect(UsageData.launchCounts(wasRunning: true) == ["launches", "uncleanExits"])
    #expect(UsageData.updateSettings(info: [:], defaults: UserDefaults(suiteName: "usage-kit-\(UUID().uuidString)")!, sparkle: false)
            == ["updateChecks": "none"])
    #expect(UsageData.installSource(app: URL(fileURLWithPath: "/tmp/X.app"), sandboxed: true, caskrooms: ["/nonexistent"]) == "unknown")
  }

  @Test("Buckets")
  func buckets() {
    #expect(UsageData.bucket(0) == "0")
    #expect(UsageData.bucket(4) == "3-5")
    #expect(UsageData.bucket(50) == "11+")
  }
}

@MainActor
struct FeedbackDraftTests {
  @Test func typedReportComesBackUntilItIsSentOrCleared() throws {
    let suite = "FeedbackDraftTests"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defaults.removePersistentDomain(forName: suite)
    FeedbackDraft.defaults = defaults
    defer {
      FeedbackDraft.defaults = .standard
      defaults.removePersistentDomain(forName: suite)
    }
    let app = FeedbackApp(name: "Test", slug: "test", repo: "roypadina/Test")
    func openedForm() -> FeedbackFormModel {  // what the window does; nothing but the preferences links two of them
      let form = FeedbackFormModel(app: app, kind: .bug)
      form.keepDraft()
      return form
    }

    let typed = openedForm()
    typed.title = "Title"
    typed.details = "שלום 👋\nsecond line"
    typed.includeDiagnostics = false
    typed.includeLog = true
    let back = openedForm()
    #expect([back.title, back.details] == ["Title", "שלום 👋\nsecond line"])
    #expect([back.includeDiagnostics, back.includeLog] == [false, true])

    FeedbackFormModel(app: app, kind: .bug).title = "Picture"
    #expect(FeedbackDraft.stored?.title == "Title", "a form without the window leaves the draft alone")

    back.title = "Newer"
    typed.dropSentDraft()
    #expect(FeedbackDraft.stored?.title == "Newer", "the older report was sent: the newer text stays")
    back.dropSentDraft()
    #expect(FeedbackDraft.stored == nil, "sent")

    back.title = "Again"
    #expect(FeedbackDraft.stored != nil)
    back.title = ""
    back.details = ""
    #expect(FeedbackDraft.stored == nil, "cleared by the user")
    #expect(openedForm().title == "")
  }
}
