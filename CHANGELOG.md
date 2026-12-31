# Changelog

All notable changes to MaccyPlus are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [2.15.0] - 2026-12-31

### Added
- Choose when a pop-up tells you about a new version: when it is out, once a week or never. The menu and Settings always show it, with the changes of every version you missed.
- Move update pop-ups or ask to be reminded later.

## [2.14.1] - 2026-12-30

### Added
- Added a switch for anonymous usage data to the Welcome window.

### Changed
- Use the MaccyPlus name in the history window, VoiceOver, Shortcuts and translated interface text.

### Fixed
- A bug report or feature request you have typed but not sent is back when you open the window again after a quit, an update or a crash. It is kept only on this Mac.
- The Guide and Welcome name the shortcuts you have set, also while they are open. Before, they always said ⌥⌘C and ⌥P. The tooltip of the Open shortcut in Settings › General names the right default.

## [2.14.0] - 2026-12-27

### Changed
- **A new look** for the history popup, preview and windows, in light and dark. The popup is no longer see-through. Row height, search and every shortcut are the same.
- Settings is one window with a sidebar. Every setting and value stays.

### Fixed
- Settings › Ignore: pressing Return in a row you did not change keeps its text. Before, it was replaced with an empty or earlier text.
- Settings › Advanced: the Terminal commands that turn MaccyPlus off now change MaccyPlus's own settings, and the one for only the next copy works by itself. Before, they named another app's settings.
- The Guide and What's New windows use the app's colours again, and the example text in the feedback form's title field is light again.

## [2.13.4] - 2026-12-25

### Fixed
- Maintenance release: small internal fixes, nothing changes in how you use the app.

## [2.13.3] - 2026-12-22

### Changed
- Usage data (when on) also says how the app was installed (Homebrew or download), Sparkle's update settings, launches and whether the last run quit normally, how often Settings, the Guide and What's New are opened, and the rest of your settings as on/off, choices or counts (never what you copied, shortcut keys, rule or plugin names). README › Usage data lists every field.

### Fixed
- The Ko-fi card no longer appears right after an action shortcut that only beeped (for example, no rule matched).
- The Ko-fi and feedback cards stay away while "Paste automatically" is on but MaccyPlus has no Accessibility permission, so a paste that did not happen is never followed by a card.

## [2.13.2] - 2026-12-15

### Changed
- The Ko-fi card closes by itself when a call starts (it asks again in 2 weeks), so it never sits over a call.
- What's New now ends with a "Fixes in this update" page that lists the bug fixes of each release, starting with the fixes from 2.13.1.

## [2.13.1] - 2026-12-14

### Fixed
- Any window opened from the history popup (Settings, About, Guide, an update) now closes the popup right away instead of leaving it open until you click elsewhere.

### Changed
- The daily usage report also says which of my other apps are installed on the same Mac (app names from a fixed list, nothing else), so I can see which apps are used together.

## [2.13.0] - 2026-12-12

### Added
- **Report a Bug…** and **Request a Feature…** in the menu-bar icon's right-click menu: write it in the app and it becomes a GitHub issue, no GitHub account needed. You choose whether to include the app and Mac details (versions, Accessibility, Paste automatically on/off, number of rules).
- Now and then, at the same quiet moment as the Ko-fi card, a small card asks whether anything is broken or missing. "Don't Ask Again" stops it for good.
- Anonymous usage data, sent once a day (app and macOS version, which settings are on, counts such as picks from history). Turn it off in Settings › General › Share anonymous usage data. Details in the README.

### Changed
- After you send a bug report, the Ko-fi card waits until the next version or 30 days.
- Tipped on Ko-fi? Add your Ko-fi name to a feature request and it goes to the front of the queue.

## [2.12.1] - 2026-12-10

### Changed
- What's New after updates is always on; the Settings switch is gone.

### Fixed
- After the Guide or What's New opens by itself, the support card stays away for a day, also across a relaunch.

## [2.12.0] - 2026-12-07

### Added
- The MaccyPlus Guide: a short paged tour of the history, actions, rules, shortcuts and plugins. It opens once on a fresh install, after the Welcome window; open it any time from the bottom of the history popup, the menu-bar icon's right-click menu, About or Settings › General. Skip closes it on any page.
- What's New after updates: when an update brings new features, a short What's New window shows them, once. A launch at login opens nothing; the right-click menu marks "What's New in MaccyPlus" as New until you open it. Turn it off in Settings › General › Show What's New after updates.
- Check for Updates… and MaccyPlus Guide at the bottom of the history popup.
- Indonesian translation (from Maccy 2.8.0).

### Changed
- The Ko-fi card's receipt shows since when it counts ("Since" the day you installed 2.11.0) instead of today's date, and the card stays away for up to a day after the Guide or What's New opened by itself.

### Fixed
- A pinned item that has no free shortcut key no longer runs on an unrelated key press (from Maccy 2.8.0).

## [2.11.2] - 2026-11-15

### Fixed
- No longer takes focus back from another app you clicked into right after opening a window.

## [2.11.1] - 2026-11-15

### Fixed
- On macOS 14 and later, Settings, About and the Welcome window come to the front instead of opening behind the app you were using.
- Check for Updates… brings the update window to the front.

## [2.11.0] - 2026-11-14

### Added
- Ko-fi support card: about 20 seconds after you pick an item from the history (copy or paste), or a rule action finishes, a small receipt card may ask for a tip. It waits until 7 days after you install or update to this version, and until more than 60 picks from the history. It asks at most 3 times a year, only when you used the Mac in the last 10 seconds and are not typing, and never while the history popup, a MaccyPlus window, an update prompt or a menu is open, the screen is locked or the microphone is in use. "Ask me in 2 weeks" snoozes it. "Nope, don't ask again" keeps it quiet until the next major version, and for at least 90 days. A card still open when you open the history popup, a MaccyPlus window or an update prompt, or when the Mac sleeps or locks, closes and counts as a snooze; one left unanswered for 5 minutes, or 2 minutes without input, fades and counts as a snooze too. The card never takes keyboard focus, and the same three choices head the right-click menu while it shows, for keyboard and VoiceOver users. Hold ⌥ in the right-click menu for "Show Support Prompt Now" to preview it. The pick and rule-action counts (since this version) stay on your Mac, in the app's preferences; nothing is sent.

## [2.10.4] - 2026-11-04

### Added
- Right-click (or Control-click) the menu-bar icon for a menu: **Check for Updates…** (or **Install Update X.Y.Z…** once one is found), Settings, About and Quit.

## [2.10.3] - 2026-11-04

### Changed
- MaccyPlus now checks for updates once a day by itself and asks before installing one; tick "Automatically download and install updates" in that prompt to skip the question next time. Turn the daily check off in Settings > General.
- **Check for Updates…** moved from Settings > General to the About window.

### Fixed
- The daily update check only ran while the Settings window was open.

## [2.10.2] - 2026-11-04

### Security
- In-app updates are now checked against a signing key as well as the code signature. A tampered or swapped download is refused.

## [2.10.1] - 2026-10-31

### Fixed
- Opening a rule with a password field (such as Send to ntfy) in Settings > Actions no longer quits MaccyPlus.
- A "Value kind" condition left on its default now matches URLs, as the editor shows. Before, such a rule never matched, so its actions were missing from the popup.

## [2.10.0] - 2026-10-30

### Added
- A Welcome window on first launch explains the menu bar icon, Actions and Accessibility, with an "Open at Login" switch and an "Allow Accessibility…" button. Open it again from About > Welcome Guide….
- VoiceOver can now run a row's actions from the history list, and every icon-only button, pop-up menu and rule status in the Actions and Plugins settings has a spoken name.

### Changed
- Row actions now use ⌥⌘1 to ⌥⌘9 instead of ⌃1 to ⌃9, which macOS reserves for switching Desktops.
- MaccyPlus no longer asks for Accessibility at every launch. It asks from the Welcome window or when you first paste.
- The "Unverified source" warning, the plugin chips and marketplace errors are easier to read.
- Actions settings use title case ("Default", "Add Condition", "Make Default", "Reset to Defaults"), the two new Settings tabs use outline icons, and the rule list shows a larger enabled dot.

### Fixed
- Right-clicking a history row with no matching actions no longer shows a menu that only says "No matching actions".

## [2.9.1] - 2026-10-27

### Fixed
- Send to ntfy: no more Keychain password prompts for the saved password after every update. MaccyPlus now saves and reads it through macOS's `security` tool, which every version can use without a prompt. If you saw the prompt before, click **Always Allow** once.

## [2.9.0] - 2026-10-25

### Added
- **Send to ntfy** action: sends the copied text, file or image to an [ntfy](https://ntfy.sh) topic, on ntfy.sh or your own server. Optional title and tags; username + password, or an access token, for protected topics. Files and images arrive as attachments. The password is kept in your Keychain, never in the settings file.

### Changed
- Synced with upstream Maccy (October 2026): Swift 6, macOS 27 fixes, more accurate text recognition in images, image size in the preview, a crash fix when a watched app updates.

## [2.8.3] - 2026-10-23

### Added
- About: request a feature / contribute. Two new buttons in the About window open the feature-request form and CONTRIBUTING.md; Ko-fi supporters' requests go to the front of the queue.

## [2.8.2] - 2026-10-23

### Changed
- Source builds sign ad hoc by default ("Sign to Run Locally"): no personal signing identity is needed to build MaccyPlus. Release builds can still pass `MACCYPLUS_SIGN_IDENTITY` to `Scripts/build-release.sh`.
- Added `Scripts/build-release.sh` (universal build + zip) and a "Build from source" section in the README.

## [2.8.1] - 2026-10-23

### Changed
- Universal build: now runs on Intel Macs as well as Apple Silicon (Sparkle and its helpers included).
- README rewritten around what MaccyPlus adds over Maccy, with screenshots, badges and macOS 15+ first-launch steps (Open Anyway).
- Internal planning docs are no longer tracked in the repo.

## [2.8.0] - 2026-10-07

### Added
- Agent clipboard API: `MaccyPlus history list|get|add|update|pin|unpin|top|copy|delete` lets AI agents leave values in history with a label and a note, and manage items like the user can.
- History items show an agent-set label chip; the note appears on hover and in the preview; search matches labels and notes.
- Claude Code plugin [`maccyplus-clipboard`](https://github.com/roypadina/padina-claude-code-plugins/tree/main/maccyplus-clipboard) teaches Claude to use it.

## [2.7.3] - 2026-10-03

### Changed
- New About window: everything fits, MaccyPlus credits and Ko-fi up front, links point to the MaccyPlus fork; original Maccy credits kept below.

## [2.7.2] - 2026-10-03

### Changed
- About panel keeps the original Maccy credits first; MaccyPlus credits and Ko-fi link follow below.

## [2.7.1] - 2026-10-03

### Added
- About panel credits the author and links to Ko-fi and GitHub; README Ko-fi support section.

## [2.7.0] - 2026-10-02

### Changed
- Synced with upstream Maccy 2.7.1.
- New and updated translations.

### Added
- Copy text from images (OCR button in preview), image dimensions in preview, HEX color swatches, toggle to open the preview automatically.
- Liquid Glass app icon, native text view for long text, VoiceOver improvements.

### Fixed
- macOS 26 hang on titles containing U+FFFC.
- Crash copying the bottom-most pinned item at full capacity.
- Wrong selection after deleting the first unpinned item; orphaned history content.
- Popup stays on the active screen and above Chrome autofill; minimum popup height of 3 items.

## [2.6.10] - 2026-09-15

### Fixed
- Editing or deleting an action left its keyboard shortcut registered system-wide (beep on press, key combination blocked for future actions). Rule reloads now clear those leftovers.

## [2.6.9] - 2026-09-15

### Added
- Condition **Path type** (`builtin.pathType`): matches only files or only folders (the copied path is checked on disk; a missing path matches neither). Pair it with the file-path kind condition to split one path rule into a file rule and a folder rule.

## [2.6.8] - 2026-09-15

### Added
- Built-in action **Open file**: copy a local path and open it; a file opens in its default app, a folder in Finder. Accepts absolute and `~/` paths, `file://` URLs and copied Finder items.

### Changed
- Sandbox exception for read-only filesystem access (`com.apple.security.temporary-exception.files.absolute-path.read-only = /`), needed to open files. No write access is granted.

## [2.6.7] - 2026-08-28

### Added
- Built-in action **Reveal in Finder** (`builtin.revealInFinder`): copy a local path and reveal it; a folder path opens that folder, a file path opens its folder with the file selected. Accepts `/abs`, `~/rel`, `file://` URLs and copied Finder items. macOS shows a one-time "wants to control Finder" prompt.

## [2.6.6] - 2026-06-26

### Changed
- Refined the "+" app-icon badge: smaller, cleaner corner accent.

## [2.6.5] - 2026-06-26

### Changed
- Polished the "+" app icon (clean centered badge); added a "+" to the menu-bar glyphs.

## [2.6.4] - 2026-06-26

### Added
- Headless CLI for managing plugins and local folders, so agents can build and register plugins without the GUI.

### Changed
- Rebrand to MaccyPlus (plugin ids `com.maccyplus.*`) with a new "+" app icon.

## [2.6.3] - 2026-06-25

### Added
- Plugin system: declarative and JavaScript clipboard conditions/actions, install/uninstall from the official marketplace.

### Changed
- Faster popup.

## [2.6.2] - 2026-06-23

### Added
- **Fix keyboard layout (EN ⇄ HE)** clipboard action: re-maps text typed in the wrong active layout between US-QWERTY and Israeli SI-1452; direction is auto-detected. Manual trigger only (rule or per-action shortcut).

## [2.6.1] - 2026-06-20

First release as Maccy Actions, a fork of Maccy.

### Added
- Rule-based Actions engine: rules (conditions) lead to actions (open URL/app, web search, transform, run Shortcut, send to phone).
- LAN clipboard sync to Android.
- Unwrap soft-wrapped terminal commands (automatic on char-wrap, ⌘⇧U for word-wrap).
- Per-action keyboard shortcuts; editable terminal-app list.
- Headless CLI to configure rules and actions.

### Notes
- Ad-hoc signed, not notarized: first launch needs right-click → Open (or clearing quarantine).

[Unreleased]: https://github.com/roypadina/maccyplus/compare/v2.7.3...HEAD
[2.7.3]: https://github.com/roypadina/maccyplus/compare/v2.7.2...v2.7.3
[2.7.2]: https://github.com/roypadina/maccyplus/compare/v2.7.1...v2.7.2
[2.7.1]: https://github.com/roypadina/maccyplus/compare/v2.7.0...v2.7.1
[2.7.0]: https://github.com/roypadina/maccyplus/compare/v2.6.10...v2.7.0
[2.6.10]: https://github.com/roypadina/maccyplus/compare/v2.6.9...v2.6.10
[2.6.9]: https://github.com/roypadina/maccyplus/compare/v2.6.8...v2.6.9
[2.6.8]: https://github.com/roypadina/maccyplus/compare/v2.6.7...v2.6.8
[2.6.7]: https://github.com/roypadina/maccyplus/compare/v2.6.6...v2.6.7
[2.6.6]: https://github.com/roypadina/maccyplus/compare/v2.6.5...v2.6.6
[2.6.5]: https://github.com/roypadina/maccyplus/compare/v2.6.4...v2.6.5
[2.6.4]: https://github.com/roypadina/maccyplus/compare/v2.6.3...v2.6.4
[2.6.3]: https://github.com/roypadina/maccyplus/compare/v2.6.2...v2.6.3
[2.6.2]: https://github.com/roypadina/maccyplus/compare/v2.6.1...v2.6.2
[2.6.1]: https://github.com/roypadina/maccyplus/releases/tag/v2.6.1
