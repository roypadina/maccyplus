import AppKit
import Foundation
import PadinaDesignSystem
import SwiftUI
import Testing
import XCTest
@testable import Maccy

@MainActor
struct SupportPromptTests {
  private let day = SupportPromptState.day
  private let install = Date(timeIntervalSince1970: 1_794_528_000)  // 2026-11-13

  private func mayAsk(_ state: SupportPromptState, day dayCount: Double, pastes: Int = 80,
                      version: String = "2.11.0") -> Bool {
    state.mayAsk(now: install.addingTimeInterval(dayCount * day), installDate: install, pastes: pastes,
                 appVersion: version)
  }

  @Test("First ask needs 7 days and more than 60 pastes, never at 60 or below")
  func firstAskNeedsSevenDaysAndMoreThan60Pastes() {
    let state = SupportPromptState()
    #expect(!mayAsk(state, day: 6.9))
    #expect(!mayAsk(state, day: 30, pastes: 60))
    #expect(!mayAsk(state, day: 365, pastes: 0))
    #expect(mayAsk(state, day: 7, pastes: 61))
  }

  @Test("Snooze hides the card for 14 days")
  func snoozeHidesFourteenDays() {
    var state = SupportPromptState()
    state.record(.snooze, now: install.addingTimeInterval(10 * day), appVersion: "2.11.0")
    #expect(!mayAsk(state, day: 23.9))
    #expect(mayAsk(state, day: 24))
  }

  @Test("A tip keeps it quiet for 180 days")
  func supportQuietFor180Days() {
    var state = SupportPromptState()
    state.record(.support, now: install.addingTimeInterval(10 * day), appVersion: "2.11.0")
    #expect(!mayAsk(state, day: 189))
    #expect(mayAsk(state, day: 190))
  }

  @Test("Never lasts until the next major version and 90 days")
  func neverLastsUntilNextMajorAndNinetyDays() {
    var state = SupportPromptState()
    state.record(.never, now: install.addingTimeInterval(10 * day), appVersion: "2.11.0")
    #expect(!mayAsk(state, day: 300, version: "2.12.0"), "a feature release must not undo 'never'")
    #expect(!mayAsk(state, day: 50, version: "3.0.0"), "a major release within 90 days must not undo it")
    #expect(mayAsk(state, day: 100, version: "3.0.0"))
  }

  @Test("At most 3 asks per rolling 365 days")
  func atMostThreeAsksPerRolling365Days() {
    var state = SupportPromptState()
    for dayCount in [10.0, 40, 70] { state.recordShown(install.addingTimeInterval(dayCount * day)) }
    #expect(!mayAsk(state, day: 300))
    #expect(mayAsk(state, day: 376), "the first ask has rolled out of the window")
  }

  @Test("A card cut off by a quit counts as a snooze")
  func shownButNeverAnswered() {
    var state = SupportPromptState()
    state.recordShown(install.addingTimeInterval(10 * day))
    #expect(!mayAsk(state, day: 10.1))
    #expect(mayAsk(state, day: 24))
  }

  @Test("Old or partial state decodes without wiping the rest")
  func oldStateDecodes() throws {
    let empty = try JSONDecoder().decode(SupportPromptState.self, from: Data("{}".utf8))
    #expect(empty == SupportPromptState())

    var saved = SupportPromptState()
    saved.record(.snooze, now: install, appVersion: "2.11.0")
    var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(saved)) as? [String: Any])
    json["futureKey"] = 1
    let decoded = try JSONDecoder().decode(SupportPromptState.self,
                                           from: JSONSerialization.data(withJSONObject: json))
    #expect(decoded == saved, "an unknown key must not wipe the known ones")
  }
}

/// Look.swift: every pair of colours the popup draws words with, in light, dark and Increase Contrast.
@MainActor
struct LookTests {
  @Test("Words are readable on every row, selected or not")
  func contrast() {
    let theme = Look.theme
    #expect(theme.contrastProblems() == [])
    for appearance in PDContrast.appearances {
      for selected in [false, true] {
        let row = selected ? theme.accent : theme.window
        #expect(PDContrast.ratio(Look.ink(selected), row, appearance) >= 4.5)
        #expect(PDContrast.ratio(Look.quietInk(selected), row, appearance) >= 4.5)
        #expect(PDContrast.ratio(theme.accent, Look.pill(selected), appearance) >= 4.5)
        #expect(PDContrast.ratio(Look.badgeInk(selected), Look.badge(selected), appearance) >= 4.5)
      }
    }
  }
}

@MainActor
final class PromptPlacementTests: XCTestCase {
    func testDisplayChangeKeepsDraggedCardReachableAndRemovalUsesTheNewDefault() throws {
        _ = NSApplication.shared
        let primary = NSRect(x: -22_000, y: -20_000, width: 1000, height: 800)
        let external = primary.offsetBy(dx: 1000, dy: 0)
        var displays = [PopupMove.Display(id: 1, frame: primary, visibleFrame: primary),
                        PopupMove.Display(id: 2, frame: external, visibleFrame: external)]
        let move = PopupMove(displays: { displays })
        let panel = MovablePromptPanel(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.contentView = NSView()
        defer { panel.stopMoving(); panel.close() }

        let size = NSSize(width: 300, height: 200)
        panel.place(size: size, insets: .init(), visibleFrame: external, move: move, fallback: { displays.first?.visibleFrame })
        let start = NSPoint(x: panel.frame.midX, y: panel.frame.midY)
        let end = NSPoint(x: start.x - 100, y: start.y - 100)
        for (index, pair) in [(NSEvent.EventType.leftMouseDown, start), (.leftMouseDragged, end), (.leftMouseUp, end)].enumerated() {
            let event = try XCTUnwrap(NSEvent.mouseEvent(with: pair.0, location: panel.convertPoint(fromScreen: pair.1),
                modifierFlags: [], timestamp: Double(index), windowNumber: panel.windowNumber, context: nil,
                eventNumber: index, clickCount: 1, pressure: 1))
            panel.sendEvent(event)
        }
        XCTAssertTrue(move.hasPlacement)
        XCTAssertEqual(panel.frame.maxY, external.maxY - 100, accuracy: 1)

        let reduced = external.insetBy(dx: 0, dy: 150)
        displays[1] = .init(id: 2, frame: external, visibleFrame: reduced)
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        XCTAssertEqual(panel.frame.maxY, reduced.maxY, accuracy: 1)
        XCTAssertTrue(move.hasPlacement)

        displays.removeLast()
        NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
        XCTAssertEqual(panel.frame, NSRect(x: primary.maxX - size.width, y: primary.maxY - size.height,
                                          width: size.width, height: size.height))
        XCTAssertFalse(move.hasPlacement)
        XCTAssertFalse(panel.isVisible)
        XCTAssertFalse(panel.isKeyWindow)
    }
}
