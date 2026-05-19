# Changelog

All notable changes to ClipFlow will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] — 2026-05-19

Initial public release.

### Added
- Clipboard history (text, images, links, files, colors) up to 100 items
- Pin items to keep them past the 100-item rotation
- Live search and type filters (text / images / links / files)
- Global hotkey `⌃⌘V` to toggle the history panel
- Screenshot wrappers for `⌘⇧3/4/5` that save to `~/Desktop/Screenshots/` *and* the clipboard
- Native `NSPanel` with `.nonactivatingPanel` so the panel doesn't steal focus from the underlying app
- Single-click paste with synthetic `⌘V` injection (Maccy-style, via `CGEvent` on `.cgSessionEventTap`)
- Menubar icon with quick actions
- Preferences window with remappable shortcuts and launch-at-login toggle
- Universal binary (Apple Silicon + Intel)
- `grant-permissions.sh` helper script for TCC + native shortcut setup
- Privacy filter for `org.nspasteboard.ConcealedType` (passwords from 1Password, Bitwarden, etc.)
