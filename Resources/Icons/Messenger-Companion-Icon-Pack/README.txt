Messenger Companion — application icon assets

AppIcon.icns: ready-to-copy macOS ICNS container (PNG-backed sizes 16–1024).
AppIcon.iconset/: standard iconutil-compatible source directory with Retina variants.
Messenger-Companion-AppIcon-1024.png: original 1024 × 1024 RGBA source.

Suggested integration: copy AppIcon.icns to Contents/Resources/AppIcon.icns and keep CFBundleIconFile=AppIcon in Info.plist.
For regeneration on macOS: iconutil -c icns AppIcon.iconset -o AppIcon.icns
