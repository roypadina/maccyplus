import AppKit
import Defaults
import KeyboardShortcuts
import SwiftUI
import XCTest
@testable import Maccy

/// The app's guide pages (template: copy once, then fix the source path below) against the kit's rules: ids, stamps, copy lengths, pictures, the one-line source form the
/// release script reads, and text that fits its block.
@MainActor
final class GuideContentTests: XCTestCase {
    private var all: [GuidePage] { GuideApp.tour + GuideApp.news }

    func test_lists() {
        XCTAssertFalse(GuideApp.tour.isEmpty)
        XCTAssertLessThanOrEqual(GuideApp.news.count, 12)
        XCTAssertTrue(GuideApp.tour.allSatisfy { $0.list == .tour })
        XCTAssertTrue(GuideApp.news.allSatisfy { $0.list == .news })
        XCTAssertEqual(Set(GuideApp.tour.map(\.id)).count, GuideApp.tour.count)
        XCTAssertEqual(Set(GuideApp.news.map(\.id)).count, GuideApp.news.count)
        let tourIDs = Set(GuideApp.tour.map(\.id))
        XCTAssertTrue(GuideApp.news.allSatisfy { $0.guide.map(tourIDs.contains) ?? true }, "Show in Guide points at a tour page")
        XCTAssertEqual(Set(all.map(\.art)), Set(GuideArt.allCases), "every picture is used")
        XCTAssertNotNil(GuideVersion(GuideApp.reviewedFor))
    }

    func test_stampsAndCopy() {
        for page in all {
            for stamp in [page.introduced] + (page.updated.map { [$0] } ?? []) {
                XCTAssertTrue(stamp == "NEXT" || GuideVersion(stamp) != nil, "\(page.id): \(stamp)")
            }
            if let intro = GuideVersion(page.introduced), let updated = page.updated.flatMap(GuideVersion.init) {
                XCTAssertLessThanOrEqual(intro, updated, page.id)
            }
            XCTAssertEqual(page.changed != nil, page.updated != nil, "\(page.id): changed exactly when updated")
            XCTAssertLessThanOrEqual(page.title.count, 40, page.id)
            XCTAssertLessThanOrEqual(page.text.count, 240, page.id)
            XCTAssertLessThanOrEqual(page.changed?.count ?? 0, 90, page.id)
            XCTAssertFalse(page.picture.isEmpty, page.id)
        }
    }

    /// Each page opens with its list label, id and stamps on one line, as the release script greps them.
    func test_sourceForm() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Maccy/GuideContent.swift")
        let source = try String(contentsOf: file, encoding: .utf8)
        let line = try NSRegularExpression(pattern: #"GuidePage\((tour|news): "([^"]+)", introduced: "[^"]+"(, updated: "[^"]+")?"#)
        let ids = line.matches(in: source, range: NSRange(source.startIndex..., in: source)).map {
            String(source[Range($0.range(at: 2), in: source)!])
        }
        XCTAssertEqual(ids, all.map(\.id))
        XCTAssertTrue(source.contains("static let reviewedFor = \"\(GuideApp.reviewedFor)\""))
    }

    /// The text block fits the space the window leaves (news pages measured with their badge and changed line).
    func test_textFits() {
        for page in all {
            let label = page.list == .news ? GuidePageLabel(badge: "Updated in 0.10.0", changed: page.changed) : GuidePageLabel(badge: "Updated")
            let view = NSHostingView(rootView: GuideText(page: page, label: label, isNews: page.list == .news)
                .frame(width: GuideText.area.width, alignment: .leading))
            XCTAssertLessThanOrEqual(view.fittingSize.height, GuideText.area.height, page.id)
        }
        // and the check can fail: a made-up page far over the copy limits does not fit
        let long = GuidePage(news: "too-long", introduced: "0.1.0", title: "A title", text: String(repeating: "Far too many words here. ", count: 30),
                             picture: "x", art: GuideArt.allCases[0], guide: GuideApp.tour[0].id)
        let view = NSHostingView(rootView: GuideText(page: long, label: GuidePageLabel(badge: "New in 0.1.0"), isNews: true)
            .frame(width: GuideText.area.width, alignment: .leading))
        XCTAssertGreaterThan(view.fittingSize.height, GuideText.area.height)
    }

    /// Runs with these shortcuts, then puts back what was set.
    private func with(popup: KeyboardShortcuts.Shortcut?, pin: KeyboardShortcuts.Shortcut?, paste: Bool = false, _ body: () throws -> Void) rethrows {
        let old = (KeyboardShortcuts.getShortcut(for: .popup), KeyboardShortcuts.getShortcut(for: .pin), Defaults[.pasteByDefault])
        defer {
            KeyboardShortcuts.setShortcut(old.0, for: .popup)
            KeyboardShortcuts.setShortcut(old.1, for: .pin)
            Defaults[.pasteByDefault] = old.2
        }
        KeyboardShortcuts.setShortcut(popup, for: .popup)
        KeyboardShortcuts.setShortcut(pin, for: .pin)
        Defaults[.pasteByDefault] = paste
        try body()
    }

    func test_guideAndWelcomeNameTheShortcutsThatAreSet() {
        with(popup: .init(.f5, modifiers: [.control, .shift]), pin: .init(.f6, modifiers: [.command]), paste: true) {
            XCTAssertEqual(GuideApp.tour[0].text, "Press ⌃⇧F5 or click the menu-bar icon, then type to search. Return pastes the item, ⌥Return copies it, and ⌘F6 pins it to the top.")
            XCTAssertEqual(ShortcutWords.welcome, "Click its icon or press ⌃⇧F5 to open your history. Type to search, then press Return to paste an item.")
            XCTAssertTrue(ShortcutWords.iconMissing.hasPrefix("Press ⌃⇧F5, or open MaccyPlus again"))
            test_stampsAndCopy()
            test_textFits()
        }
        with(popup: nil, pin: nil) {
            XCTAssertEqual(GuideApp.tour[0].text, "Click the menu-bar icon, then type to search. Return copies the item, and ⌥Return pastes it.")
            XCTAssertEqual(ShortcutWords.welcome, "Click its icon to open your history. Type to search, then press Return to copy an item.")
            XCTAssertTrue(ShortcutWords.iconMissing.hasPrefix("Open MaccyPlus again"))
        }
    }

    /// An open tour takes the new shortcut, stays on its page, and the arrow keys and buttons still turn the same page.
    func test_anOpenTourFollowsAChangedShortcut() throws {
        func turn(_ window: GuideWindow, _ code: UInt16) {
            window.keyDown(with: NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
                                                  characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: code)!)
        }
        func settle() { RunLoop.main.run(until: Date().addingTimeInterval(0.3)) }
        func shown(_ window: GuideWindow) throws -> GuideModel {
            try XCTUnwrap(window.contentViewController as? NSHostingController<GuideView>).rootView.model
        }
        try with(popup: .init(.f5, modifiers: [.control]), pin: nil) {
            let window = GuideWindow.make(pages: GuideApp.tour)
            LiveTour.follow(window)
            window.model.go(to: 1)
            KeyboardShortcuts.setShortcut(.init(.f7, modifiers: [.control]), for: .popup)
            settle()
            XCTAssertTrue(try shown(window).pages[0].text.hasPrefix("Press ⌃F7 or click"))
            XCTAssertEqual(try shown(window).page, 1)
            turn(window, 124)
            turn(window, 124)
            settle()
            XCTAssertEqual(try shown(window).page, 3)
            try shown(window).back()
            settle()
            turn(window, 123)
            settle()
            XCTAssertEqual(try shown(window).page, 1)
            KeyboardShortcuts.setShortcut(nil, for: .popup)
            settle()
            XCTAssertTrue(try shown(window).pages[0].text.hasPrefix("Click the menu-bar icon"))
            XCTAssertEqual(try shown(window).page, 1)
        }
    }

    /// Settings › General: the Open tooltip names MaccyPlus's own default in every language.
    func test_openTooltipNamesOurDefault() throws {
        var languages = 0
        for language in Bundle.main.localizations {
            guard let folder = Bundle.main.path(forResource: language, ofType: "lproj"), let bundle = Bundle(path: folder) else { continue }
            let text = ShortcutWords.ownDefault(bundle.localizedString(forKey: "OpenTooltip", value: "", table: "GeneralSettings"))
            XCTAssertFalse(text.contains("⇧⌘C"), language)
            languages += text.contains("⌥⌘C") ? 1 : 0
        }
        XCTAssertGreaterThan(languages, 30)
    }

    private func store(seen: String? = nil) -> GuideStore {
        let s = GuideStore(UserDefaults(suiteName: "guide-content-\(UUID().uuidString)")!)
        s.newsSeenVersion = seen
        return s
    }

    /// Pilot check 2: a dry upgrade with a real page stamped 0.1.1 over a user who saw 0.1.0.
    func test_dryUpgrade_realPage() {
        let s = store(seen: "0.1.0")
        let page = GuidePage(news: "dry-run", introduced: "0.1.1", title: "Try it", text: "Made up.", picture: "A picture.",
                             art: GuideArt.allCases[0], guide: GuideApp.tour[0].id)
        XCTAssertEqual(GuideSchedule.plan(s, news: [page], current: "0.1.1", existingInstall: false, quietLaunch: false),
                       .news(GuideBatch(pages: [page], from: "0.1.0", through: "0.1.1")))
        XCTAssertEqual(GuideSchedule.pendingNews(s, news: [page], current: "0.1.1").pages, [page])  // menu badge on
        XCTAssertEqual(GuideSchedule.badge(page, seen: "0.1.0").text, "New in 0.1.1")
    }
}
