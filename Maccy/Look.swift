import PadinaDesignSystem
import SwiftUI

// MaccyPlus: the shared look (PadinaDesignSystem). Upstream's views only name what is here, so merging upstream stays easy.
// Row height, spacing and the number of rows are upstream's and stay: the list is dense on purpose.
enum Look {
  static let theme = PDTheme()

  /// The selected row is filled with the accent; its words, its bolt and its shortcut turn with it.
  static func ink(_ selected: Bool) -> Color { selected ? theme.onAccent : theme.ink }
  static func quietInk(_ selected: Bool) -> Color { selected ? theme.onAccent : theme.secondaryInk }

  /// A label on a row (the session that left the value).
  static func pill(_ selected: Bool) -> Color { selected ? theme.onAccent : theme.accentPale }
  /// The number of a row in a multiple selection.
  static func badge(_ selected: Bool) -> Color { selected ? theme.onAccent : theme.secondaryInk }
  static func badgeInk(_ selected: Bool) -> Color { selected ? theme.accent : theme.window }

  /// Switches and prominent buttons in Settings: the system writes white on them, too weak on the pale dark-mode accent.
  static let controls = Color(nsColor: NSColor(name: nil) {
    $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
      ? NSColor(srgbRed: 0.27, green: 0.49, blue: 0.75, alpha: 1)  // #457DBF
      : NSColor(srgbRed: 0.18, green: 0.40, blue: 0.66, alpha: 1)  // #2F66A8, the accent
  })
}

/// Behind the history popup: the shared header's colours at the search field, melting into the window colour under it.
struct PopupBackground: View {
  /// The header's height; 0 while the search field is hidden.
  var header: CGFloat
  @Environment(\.colorSchemeContrast) private var contrast

  var body: some View {
    Look.theme.window.overlay(alignment: .top) {
      LinearGradient(colors: [Look.theme.heroTop, Look.theme.heroBottom, Look.theme.window], startPoint: .top, endPoint: .bottom)
        .frame(height: header > 0 ? header + 18 : 0)
    }
    .overlay { // the edge, so a white popup stands out on a white page; the corners are FloatingPanel's
      RoundedRectangle(cornerRadius: Popup.cornerRadius + Popup.horizontalPadding, style: .continuous)
        .strokeBorder(contrast == .increased ? Look.theme.ink : Look.theme.stroke)
    }
  }
}

extension View {
  /// The root of the history popup.
  func popupLook() -> some View {
    fontDesign(.rounded).tint(Look.theme.accent).foregroundStyle(Look.theme.ink)
  }

  /// The root of a window (About, Welcome, the item editor).
  func windowLook() -> some View {
    popupLook().background(Look.theme.window).environment(\.pdFloats, .system)
  }

  /// A Settings pane: type and accent, the rest is the system's.
  func settingsLook() -> some View {
    fontDesign(.rounded).tint(Look.controls)
  }

  /// Borderless buttons in Settings stay grey: they would take the pane's tint, too dark for words in dark mode.
  func quietButtons() -> some View {
    buttonStyle(.borderless).tint(.secondary)
  }
}
