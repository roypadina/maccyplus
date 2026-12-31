import AppKit
import OSLog
import Sparkle

@MainActor enum SoftwareUpdater {
    static let notice = UpdateNotice(
        name: "MaccyPlus", theme: Look.theme,
        releaseNotes: URL(string: "https://github.com/roypadina/maccyplus/blob/main/CHANGELOG.md")!,
        isBusy: { GuideWindow.isShowing || GuideApp.isBusy },
        makeWay: { SupportPrompt.makeWay() },
        userCheck: { updater in AppState.shared.popup.close(); updater.checkForUpdates() })
    static let controller: SPUStandardUpdaterController = {
        let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: presenter, userDriverDelegate: presenter)
        notice.bind(controller.updater)
        return controller
    }()

    static func check() {
        if notice.offeredVersion != nil { notice.showWhatsNew() } else { notice.checkForUpdates() }
    }

    static var menuTitle: String {
        notice.offeredVersion.map { String(localized: "Install Update \($0)…") } ?? String(localized: "Check for Updates…")
    }

    static var canCheck: Bool { notice.canCheck }

    private static let presenter = Presenter()
    private static var presentingUpdate = false

    private final class Presenter: NSObject, SPUUpdaterDelegate, @preconcurrency SPUStandardUserDriverDelegate {
        func updater(_ updater: SPUUpdater, shouldProceedWithUpdate item: SUAppcastItem, updateCheck: SPUUpdateCheck) throws {
            try MainActor.assumeIsolated {
                try notice.updater(updater, shouldProceedWithUpdate: item, updateCheck: updateCheck)
            }
        }

        func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: Error) {
            MainActor.assumeIsolated { notice.updaterDidNotFindUpdate(updater, error: error) }
        }

        func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
            MainActor.assumeIsolated { notice.updater(updater, didFinishUpdateCycleFor: updateCheck, error: error) }
        }

        func updater(_ updater: SPUUpdater, userDidMake choice: SPUUserUpdateChoice, forUpdate item: SUAppcastItem, state: SPUUserUpdateState) {
            MainActor.assumeIsolated { notice.updater(updater, userDidMake: choice, forUpdate: item, state: state) }
        }

        var supportsGentleScheduledUpdateReminders: Bool { true }

        func standardUserDriverWillHandleShowingUpdate(_ handle: Bool, forUpdate item: SUAppcastItem, state: SPUUserUpdateState) {
            MainActor.assumeIsolated {
                notice.standardUserDriverWillHandleShowingUpdate(handle, forUpdate: item, state: state)
                guard handle else { return }
                presentingUpdate = true
                AppState.shared.popup.close()
                SupportPrompt.makeWay()
                NSApp.setActivationPolicy(.regular)
                if state.userInitiated {
                    NSApp.activate(ignoringOtherApps: true)
                    keepUpdateWindowFront()
                } else {
                    NSApp.activate()
                }
            }
        }

        func standardUserDriverWillShowReleaseNotesText(_ original: NSAttributedString, forUpdate item: SUAppcastItem,
                                                        withBundleDisplayVersion installed: String, bundleVersion: String) -> NSAttributedString? {
            guard let notes = item.itemDescription else { return nil }
            return UpdateNotice.releaseNotes(notes, newerThan: installed, upTo: item.displayVersionString)
        }

        func standardUserDriverWillFinishUpdateSession() {
            MainActor.assumeIsolated {
                guard presentingUpdate else { return }
                presentingUpdate = false
                DispatchQueue.main.async {
                    if !NSApp.windows.contains(where: { $0.isVisible && $0.canBecomeMain }) {
                        NSApp.setActivationPolicy(.accessory)
                    }
                }
            }
        }
    }
}

/// shortcut: ~0.5 s after the .accessory → .regular switch macOS hands activation back to the previous app (traced in
/// PullPing). Take it back once, within 1.5 s, and only if there was no click or key press anywhere since (asked of the
/// window server when activation goes, so no event monitor can lose the race); drop when macOS stops.
@MainActor private func keepUpdateWindowFront() {
  let shown = Date()
  var done = false
  let observer = NotificationCenter.default.addObserver(
    forName: NSApplication.didResignActiveNotification, object: nil, queue: .main
  ) { _ in
    MainActor.assumeIsolated {
      let elapsed = Date().timeIntervalSince(shown)
      let input = [CGEventType.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown]
        .map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }.min() ?? 0
      // update session already over (.accessory again): stay out
      guard !done, elapsed < 1.5, input > elapsed, NSApp.activationPolicy() == .regular else { return }
      done = true
      activationLog.notice(
        "keepFront: took activation back from \(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "-", privacy: .public) \(Int(elapsed * 1000)) ms after the update window"
      )
      NSApp.activate(ignoringOtherApps: true)
    }
  }
  DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { NotificationCenter.default.removeObserver(observer) }
}

private let activationLog = Logger(subsystem: "com.royp.MaccyPlus", category: "activation")
