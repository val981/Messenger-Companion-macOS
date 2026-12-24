# Messenger Companion

**Just Messenger. Nothing else.**

Messenger Companion is a native macOS alternative to Meta's discontinued Messenger Desktop application.

The idea is simple: bring Messenger back to the Mac as a dedicated, lightweight desktop app.

No additional ads. No tracking. No analytics. No independent data collection. Just Messenger.
And no Electron ! It's made with WebKit.

## Features

- Native macOS application
- Persistent Messenger session
- Send and receive messages, photos and documents
- Native macOS notifications: sender name, message preview, sound, grouped by conversation
- Messages only: the Facebook header is hidden on message pages
- Voice messages
- Notification badge in MacOS dock
- External links open in your browser
- Dedicated settings window (⌘,) with General, Notifications, Data and About tabs
- Choose the language of the app (Messenger itself is displayed in your Facebook account language)

## Requirements

- macOS 15 Sequoia or later
- Apple Silicon only (arm64)
- Intel Macs are not supported

## Some Screenshots

 Login Page
<img width="1728" height="1060" alt="image" src="https://github.com/user-attachments/assets/ba43ff16-d534-4a06-b4fd-52ed482e3bff" />
Messenger homepage
<img width="1728" height="1056" alt="image" src="https://github.com/user-attachments/assets/77195a8e-c3fe-4328-ad85-48eda3527a7d" />
Settings

<img width="518" height="387" alt="image" src="https://github.com/user-attachments/assets/7114b6e7-40cf-40ea-afd4-438727260463" /> <img width="519" height="472" alt="image" src="https://github.com/user-attachments/assets/37d7302e-57b7-43f3-b458-cf9656c7d3a1" />

Add a file to message
<img width="1728" height="1057" alt="image" src="https://github.com/user-attachments/assets/44d356a1-c310-4226-9afe-af0b0369b2fd" />



## Known issues

- Right-click downloads are currently not working.
- Conversations may occasionally get stuck loading.
- Voice message playback may stop before the end (Webkit issue, same on Safari)
- Video calls are not supported.
- Compatibility with macOS Sequoia 15 has not yet been verified on physical hardware. Feedback is welcome.


## Installation

1. Download the latest DMG from [GitHub Releases](https://github.com/val981/Messenger-Companion-macOS/releases).
2. Open the DMG.
3. Drag Messenger Companion into Applications.
4. Launch the app.

The application is signed with an Apple Developer ID certificate and notarized by Apple, so it opens normally on first launch. The DMG contains the application and a Readme.

## Verify your download

Each release publishes the SHA-256 checksum of the DMG (in `SHA256SUMS.txt` and in the release notes). To check your download:

```bash
shasum -a 256 Messenger-Companion-2.5.0.dmg
```

The result must match the published checksum.

## Privacy

Messenger Companion does not introduce its own advertising, analytics or tracking, and does not operate an independent data collection service.

Messenger itself remains a Meta service. Your use of Messenger is still subject to Meta's privacy practices and terms.

## Feedback

This is an independent community project. Bug reports, suggestions and compatibility feedback are welcome through [GitHub Issues](https://github.com/val981/Messenger-Companion-macOS/issues).

## Disclaimer

Messenger Companion is not affiliated with, endorsed by or sponsored by Meta Platforms, Inc.
