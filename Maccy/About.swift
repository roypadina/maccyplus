import Cocoa
import LaunchAtLogin
import PadinaDesignSystem
import SwiftUI

// MaccyPlus: custom About window (the standard panel's fixed-height credits box clipped our text).
// MaccyPlus credits lead; upstream Maccy credits stay, smaller, at the bottom.
class About {
  private var window: NSWindow?

  @objc
  func openAbout(_ sender: NSMenuItem?) {
    if window == nil {
      let window = NSWindow(contentViewController: NSHostingController(rootView: AboutView()))
      window.title = "About MaccyPlus"
      window.styleMask = [.titled, .closable]
      window.isReleasedWhenClosed = false
      window.center()
      self.window = window
    }
    // MaccyPlus: forceful, a user action; on macOS 14+ the front app can refuse activate() (window opens behind).
    NSApp.activate(ignoringOtherApps: true)
    window?.makeKeyAndOrderFront(nil)
  }
}

private struct AboutView: View {
  private let info = Bundle.main.infoDictionary ?? [:]

  var body: some View {
    VStack(spacing: 12) {
      Image(nsImage: NSApp.applicationIconImage)
        .resizable()
        .frame(width: 96, height: 96)
        .accessibilityHidden(true)

      VStack(spacing: 2) {
        Text("MaccyPlus").font(PDType.sentence)
        Text("Version \(info["CFBundleShortVersionString"] as? String ?? "") (\(info["CFBundleVersion"] as? String ?? ""))")
          .font(PDType.meta)
          .foregroundStyle(Look.theme.secondaryInk)
        Button("Check for Updates…") { SoftwareUpdater.shared.checkForUpdates() }
          .pdButton(tip: "Check for a new MaccyPlus version").padding(.top, 4)
      }

      VStack(spacing: 8) {
        Text("Made by Roy Padina").font(PDType.title)
        Text("I'm a software engineer from Israel who builds small, focused Mac tools to fix the little annoyances in my own day — then shares them free and open source.")
        Text("If this app saves you time, a coffee on Ko-fi keeps the next one coming. ☕")
      }
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: true)

      HStack {
        Link(destination: URL(string: "https://ko-fi.com/roypadina")!) {
          Text("Support on Ko-fi ☕").frame(minWidth: 140)
        }
        .pdButton(.filled, tip: "Open Ko-fi in the browser")

        Link(destination: URL(string: "https://github.com/roypadina/maccyplus")!) {
          Text("GitHub").frame(minWidth: 70)
        }
        .pdButton(tip: "Open the project page in the browser")
      }

      HStack(spacing: 12) {
        Link("Report an issue", destination: URL(string: "https://github.com/roypadina/maccyplus/issues")!)
        Button("Welcome Guide…") { WelcomeWindow.show() }
          .buttonStyle(.link)
        Button("MaccyPlus Guide") { GuideWindow.showTour() }
          .buttonStyle(.link)
          .help("A short tour of the history, actions, rules and shortcuts")
      }
      .font(PDType.meta)
      .foregroundStyle(Look.theme.accent)

      Divider()

      VStack(spacing: 8) {
        Text("Have an idea, or want to help build it?").font(PDType.title)
        Text("Feature requests and pull requests are welcome. Ko-fi supporters go to the front of the queue.")
          .font(PDType.meta)
          .foregroundStyle(Look.theme.secondaryInk)
          .multilineTextAlignment(.center)
          .fixedSize(horizontal: false, vertical: true)

        HStack {
          Link(destination: URL(string: "https://github.com/roypadina/maccyplus/issues/new?template=feature_request.yml")!) {
            Text("Request a feature").frame(minWidth: 120)
          }
          .pdButton(tip: "Open a feature request on GitHub")

          Link(destination: URL(string: "https://github.com/roypadina/maccyplus/blob/main/CONTRIBUTING.md")!) {
            Text("Contribute").frame(minWidth: 90)
          }
          .pdButton(tip: "How to help build MaccyPlus")
        }
      }

      Divider().padding(.vertical, 4)

      VStack(spacing: 3) {
        Text("Based on [Maccy](https://github.com/p0deje/Maccy) by Alexey Rodionov · [maccy.app](https://maccy.app)")
        Text("Kudos to [Sasha Koss](https://koss.nocorp.me) for help! 🏂")
        Text("Special thank you to Tonia, Anna & Guy! ❤️")
        Text("MaccyPlus © Roy Padina · Maccy © Alexey Rodionov · MIT")
      }
      .font(PDType.small)
      .foregroundStyle(Look.theme.secondaryInk)
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: true)
    }
    .padding(24)
    .frame(width: 380)
    .windowLook()
  }
}

// MaccyPlus: first-launch Welcome window (house style). Kept in this fork-owned file so it needs no new pbxproj entry.
enum WelcomeWindow {
  private static var window: NSWindow?
  static var isShowing: Bool { window?.isVisible == true } // the guide waits for it

  static func show() {
    if window == nil {
      let window = NSWindow(contentViewController: NSHostingController(rootView: WelcomeView { Self.window?.close() }))
      window.title = "Welcome"
      window.styleMask = [.titled, .closable]
      window.isReleasedWhenClosed = false
      window.center()
      Self.window = window
      // Release on close so the next open rebuilds the view and re-reads the Accessibility state.
      Task { @MainActor in
        for await _ in NotificationCenter.default.notifications(named: NSWindow.willCloseNotification, object: window) { break }
        Self.window = nil
      }
    }
    if let window { UsageData.holdUntilClosed(window) }
    // MaccyPlus: forceful, a user action or the user's first launch; on macOS 14+ activate() can be refused (window behind).
    NSApp.activate(ignoringOtherApps: true)
    window?.makeKeyAndOrderFront(nil)
  }
}

struct WelcomeView: View {
  let onDone: () -> Void

  @State private var accessibilityAllowed = Accessibility.allowed
  @State private var welcome = ShortcutWords.welcome
  @State private var iconMissing = ShortcutWords.iconMissing

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(alignment: .top, spacing: 12) {
        Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 56, height: 56).accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 4) {
          Text("Welcome to MaccyPlus").font(PDType.sentence)
          Text("You copy a Jira key, a link or a terminal command, then open, search or tidy it by hand. MaccyPlus keeps your clipboard history and does that next step for you.")
            .foregroundStyle(Look.theme.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
        }
      }

      row("clipboard", "MaccyPlus lives in the menu bar.", welcome)
      row("bolt", "Actions work on what you copy.",
          "Right-click an item to open a Jira key, search a link or unwrap a copied command. Rules and per-action shortcuts live in Settings > Actions.")
      row("hand.raised", "Pasting needs Accessibility.",
          "To paste into the app you are using, allow MaccyPlus in System Settings > Privacy & Security > Accessibility. Copying works without it.")
      row("questionmark.circle", "Icon missing?", iconMissing)

      PDGroup {
        PDLine("Open at Login") {
          LaunchAtLogin.Toggle("Open at Login").labelsHidden().toggleStyle(.switch).controlSize(.mini)
        }
      }

      UsageDataWelcomeToggle()
      SupportBox()

      HStack {
        if !accessibilityAllowed {
          Button("Allow Accessibility…") { Accessibility.check() }
            .pdButton(tip: "Ask macOS to let MaccyPlus paste for you")
        }
        Spacer()
        Button("Done", action: onDone).keyboardShortcut(.defaultAction).pdButton(.filled, tip: "Close this window (↩)")
      }
    }
    .padding(24)
    .frame(width: UsageData.endpoint().isEmpty ? 440 : 510)
    .windowLook()
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
      accessibilityAllowed = Accessibility.allowed  // the user may have granted it in System Settings
    }
    .onReceive(ShortcutWords.changes) { _ in (welcome, iconMissing) = (ShortcutWords.welcome, ShortcutWords.iconMissing) }
  }

  private func row(_ symbol: String, _ title: String, _ detail: String) -> some View {
    HStack(alignment: .top, spacing: 12) {
      PDCircle(.news, icon: PDIcon(symbol))
      VStack(alignment: .leading, spacing: 2) {
        Text(title).font(PDType.title)
        Text(detail).foregroundStyle(Look.theme.secondaryInk).fixedSize(horizontal: false, vertical: true)
      }
    }
  }
}

private struct SupportBox: View {
  var body: some View {
    HStack(spacing: 12) {
      VStack(alignment: .leading, spacing: 2) {
        Text("Free and open source").font(PDType.title)
        Text("If MaccyPlus saves you time, a coffee on Ko-fi keeps the next one coming.")
          .font(PDType.meta).foregroundStyle(Look.theme.secondaryInk).fixedSize(horizontal: false, vertical: true)
      }
      Spacer()
      Link("Support on Ko-fi ☕", destination: URL(string: "https://ko-fi.com/roypadina")!)
        .pdButton(tip: "Open Ko-fi in the browser").fixedSize()
    }
    .padding(12)
    .pdCard()
  }
}

/// The switch with one short line, for the Welcome window. The same in every app.
private struct UsageDataWelcomeToggle: View {
  @State private var on = UsageData.enabled

  private var binding: Binding<Bool> {
    Binding(get: { on }, set: { value in
      on = value
      UsageData.enabled = value
    })
  }

  var body: some View {
    if !UsageData.endpoint().isEmpty {
      PDGroup {
        PDToggle(
          "Share anonymous usage data",
          caption: "Once a day, with a random ID: app and macOS versions, settings, use counts and which of my other apps are installed. Change it later in Settings › General › Share anonymous usage data.",
          isOn: binding
        )
      }
    }
  }
}
