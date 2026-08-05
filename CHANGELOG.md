# Changelog

All notable changes to ClipFlow will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.4.0] — 2026-08-05

### Added
- **Text recognition on screenshots.** Vision runs on device — nothing about a
  screenshot leaves the Mac.
  - `⌘⇧2` selects a region and puts its *text* on the clipboard, no image
    involved.
  - Images entering the history are recognised in the background, so
    **screenshots become searchable by what they say**: type "invoice" and the
    capture containing it comes up.
  - "Copy text" in an image's context menu and in the preview pane, with an
    on-demand pass for images whose first attempt found nothing.
  - Rows carrying recognised text show a `text.viewfinder` marker.
- On first launch after updating, images already in the history are recognised
  in the background so search covers all of it, not just what arrives from now
  on.

### Changed
- The panel surface is Liquid Glass rather than a visual-effect blur. A blur
  takes its light/dark cue from the appearance, which made the panel either a
  pale slab over a dark terminal or a grey one over a light window depending on
  which way it was pinned; glass refracts what is actually behind it.
- Filter chips are solid shapes with a `matchedGeometryEffect` pill instead of
  individual glass capsules. Glass cannot sample glass, so stacking them on the
  now-glass panel was both against Apple's guidance and expensive enough to make
  switching filters stutter.

## [1.2.2] — 2026-08-04

### Changed
- The panel follows the system appearance again instead of being pinned to dark.
  Forcing dark fixed the glare against dark wallpapers but made it a grey slab
  with washed-out text over light content, which is where it gets used most.
- Surface tints are built on `.primary` rather than fixed white alphas, so
  separators, hover and selection invert with the appearance instead of
  disappearing under a light one. Title and preview text are back at full
  contrast, and the active filter chip stays white on its tint in both modes.

## [1.2.1] — 2026-08-04

### Fixed
- **Clicking an item copied it but no longer pasted.** `CGEvent.post` is dropped
  silently without Accessibility permission, so the item reached the clipboard
  and nothing else happened — indistinguishable from the feature being broken.
  ClipFlow now checks `AXIsProcessTrusted()` before injecting ⌘V and explains
  what to do instead of failing quietly, and asks for the permission at launch
  the same way it already did for Screen Recording.
- Paste now returns focus to the app that was frontmost when the panel opened,
  rather than assuming `.nonactivatingPanel` left it untouched. A paste landing
  in the wrong window is worse than one that takes 70ms longer.

## [1.2.0] — 2026-08-03

### Fixed
- **Accessibility and Screen Recording permissions broke on every update.** The
  app was signed ad-hoc, which makes its designated requirement the binary's
  cdhash — so every rebuild produced an app TCC treated as a different one. The
  permission stopped applying while the checkbox stayed ticked in System
  Settings, which is why it had to be toggled off and on by hand. Builds now
  prefer a stable signing identity (`CLIPFLOW_SIGN_IDENTITY`, falling back to an
  Apple Development certificate from the keychain), so the requirement is based
  on the certificate and permissions survive updates. `--deep` was dropped too;
  Apple deprecated it.
- **`install.sh` left the old instance running.** Quitting via AppleScript fails
  silently for an `LSUIElement` app without Automation permission, so the
  install looked fine while the previous binary kept running — new builds simply
  never appeared. It now verifies the process is gone and terminates it if not.

### Changed
- The panel now always renders in dark appearance, like Spotlight and Raycast.
  In light mode the HUD material was a milky white slab that clashed badly
  against dark wallpapers and terminals.
- Toned down the rows: the selection is a soft neutral wash instead of a
  saturated accent fill, hover has its own lighter step, and title text no
  longer sits at full contrast. Active filter chips use a muted tint.
- All UI text now follows the Mac's language — Spanish when the system is set to
  Spanish, English otherwise. This covers the panel, the menu bar and
  Preferences, replacing the mix of hardcoded English and Spanish strings.

## [1.1.0] — 2026-08-02

Liquid Glass redesign for macOS 26 Tahoe.

### Fixed
- **Moving the mouse over the list made it scroll away.** Hovering a row set the
  selection, and the selection observer re-centred the scroll view on that row —
  which slid a *different* row under the stationary pointer, firing another hover.
  Auto-scroll is now driven only by keyboard navigation, and hover-to-select is
  ignored unless the pointer actually moved (`NSEvent.mouseLocation` delta check),
  so rows sliding under a still cursor no longer hijack the selection.
- The panel no longer resizes between 500pt and 820pt when the selection appears
  or disappears; the preview pane is always laid out, so the window stops jumping.

### Changed
- **Minimum requirement is now macOS 26 Tahoe** (was macOS 14).
- Redesigned the history panel with Liquid Glass: glass filter chips that morph
  between states (`GlassEffectContainer` + `glassEffectID`), soft scroll edge
  effects (`scrollEdgeEffectStyle`), and Tahoe-radius rounded corners.
- The panel is now borderless and transparent — no titlebar chrome, no 32pt
  spacer. `Esc` or a click outside closes it.
- Larger Spotlight-style search field, restyled rows with type badges, and a
  keyboard-hint footer.
- Empty and no-results states now use `ContentUnavailableView` instead of a
  blank list.

### Performance
- Thumbnails are decoded once through ImageIO at the size they're displayed and
  cached in an `NSCache`, instead of re-reading the full PNG off disk on every
  redraw.
- `RelativeDateTimeFormatter` is instantiated once per process rather than once
  per row, per render.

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
