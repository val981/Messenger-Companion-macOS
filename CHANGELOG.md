# Changelog

All notable changes to Messenger Companion are listed here.
Earlier versions are documented in [GitHub Releases](https://github.com/val981/Messenger-Companion-macOS/releases).

## [2.5.0] - 2026-12-24

### Added
- SHA-256 checksum of the DMG, published in `SHA256SUMS.txt` and in the release notes of each release.
- Dock badge showing the number of unread conversations (can be turned off in Settings > Notifications).
- Native macOS notifications for new messages: sender name as title, message preview as body, sound and grouping by conversation. Clicking a notification opens the conversation.
- Notifications use the Messenger Companion icon.
- Language choice for the app: System, French or English.
- Shortcut to the account language page on Facebook, in Settings > General.
- Messages-only view: the Facebook header is hidden on message pages.
- "Go to messages" menu item (Shift+Command+M).
- Close button in the About window.

### Changed
- The application and the DMG are signed with a Developer ID certificate and notarized by Apple (`notariser.sh`).
- Messenger now opens through facebook.com/messages, since messenger.com redirects there. After a login, the app returns to the messages instead of staying on the Facebook feed.
- The settings window is now a real macOS window (Command+,) with General, Notifications, Data and About tabs. It no longer reopens in a loop when closed.
- Clearing browsing data now asks for confirmation.
- "Open in Safari" buttons on the error screens open the current Messenger address.
- The release notes and packaging scripts now state macOS 15 as the minimum version.

### Fixed
- Attachments: clicking the attach icon opened no file picker.
- Voice messages: the microphone permission was only granted to messenger.com and not to facebook.com.
- The "Retry" button did nothing when the very first load had failed.
- The loading indicator no longer stays frozen.
- Keyboard shortcuts (Command+R, Command+[ and Command+]) were declared several times.
- The About window now always shows the application icon.
- Logs no longer contain full Facebook verification URLs.
- A compilation error in `build_app.sh` now stops the script with its message.
- `package_dmg.sh` no longer fails when Pillow is missing.

### Removed
- The "Clear cookies on quit" setting, which had no effect.
