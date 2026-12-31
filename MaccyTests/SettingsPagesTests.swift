import CryptoKit
import Foundation
import Testing
@testable import Maccy

@MainActor
struct SettingsPagesTests {
  // Upstream's own Settings pages are kept as upstream ships them, but MaccyPlus shows SettingsPages.swift instead. One of them changed
  // (an upstream merge): bring the change over to SettingsPages.swift, then put the new fingerprint here.
  @Test(arguments: [
    ("GeneralSettingsPane", "b8aab3aae131dd7a"),
    ("StorageSettingsPane", "5aa57e081d2dab42"),
    ("AppearanceSettingsPane", "f94f868cd06f93ea"),
    ("IgnoreSettingsPane", "eebb02e93a9ea212"),
    ("AdvancedSettingsPane", "86bed237733b00c0"),
    ("IgnoreSettingsPane/IgnoreApplicationsSettingsView", "07d4489c997d5d6e"),
    ("IgnoreSettingsPane/IgnorePasteboardTypesSettingsView", "04ab0ce810790395"),
    ("IgnoreSettingsPane/IgnoreRegexpsSettingsView", "7c14936c6392f45a")
  ])
  func upstreamPageIsTheOneBroughtOver(page: String, fingerprint: String) throws {
    let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent("Maccy/Settings/\(page).swift")
    // A signed local test host is sandboxed and cannot read the sources; CI's is not.
    guard ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] == nil else { return }
    let hash = SHA256.hash(data: try Data(contentsOf: file)).map { String(format: "%02x", $0) }.joined()
    #expect(hash.hasPrefix(fingerprint))
  }

  // The sidebar tells its pages apart by their names.
  @Test func pageNamesDifferInEveryLanguage() throws {
    for language in Bundle.main.localizations where language != "Base" {
      let bundle = try #require(Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)))
      let titles = ["General", "Storage", "Appearance", "Ignore", "Advanced"].map {
        bundle.localizedString(forKey: "Title", value: nil, table: "\($0)Settings")
      } + ["Actions", "Plugins"]
      #expect(Set(titles).count == titles.count, "\(language): \(titles)")
    }
  }

  // Return in a row of the Ignore lists.
  @Test func onlyAChangedRowIsReplaced() {
    #expect(RowEdit(row: "a", text: "b").replacement(for: "a") == "b")
    #expect(RowEdit(row: "a", text: "a").replacement(for: "a") == nil)
    #expect(RowEdit(row: "a", text: "").replacement(for: "a") == nil)
    #expect(RowEdit(row: "a", text: "b").replacement(for: "c") == nil) // typed in another row
  }

  @Test func turnOffCommandsAreForThisAppInEveryLanguage() throws {
    let app = try #require(Bundle.main.bundleIdentifier)
    for language in Bundle.main.localizations where language != "Base" {
      let bundle = try #require(Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)))
      func commands(_ key: String) -> [String] {
        TurnOffCommand.text(key, in: bundle).components(separatedBy: "\n")
          .map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.hasPrefix("defaults") }
      }
      #expect(commands("TurnOffShellScript") == [
        "defaults write \(app) ignoreEvents true", "defaults write \(app) ignoreEvents false"
      ], "\(language)")
      #expect(commands("TurnOffNextShellScript") == [
        "defaults write \(app) ignoreOnlyNextEvent true", "defaults write \(app) ignoreEvents true"
      ], "\(language)")
    }
  }
}
