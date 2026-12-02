# MacAltTab

> **Made using Gemini 4 Neon** · Open Source ([MIT License](LICENSE))

A native macOS window & app switcher built in Swift with **Command+Tab** (`⌘⇥`) and **Option+Tab** (`⌥⇥`) switching and all features unlocked (no trial, no paywall).

## Features
- **Command+Tab (`⌘⇥`) & Option+Tab (`⌥⇥`)** fast app and window switching with Most Recently Used ordering
- **5 Independent Shortcut Profiles** (all unlocked):
  - `⌘⇥` — All windows across all apps & Spaces
  - `⌥⇥` — All windows across all apps & Spaces
  - `⌘\`` — Active app's windows only
  - `⌃⇥` — Active Space & screen only
  - `⌥⇧Space` — Quick Search mode
- **Live Fuzzy Search** across app names and window titles (`/` or `⌘F` while open)
- **3 Appearance Styles** (all unlocked, switchable live with `1`, `2`, `3`):
  - **Thumbnails** with **Auto-Sized Thumbnails** (aspect-ratio-aware responsive grid)
  - **App Icons** (macOS Command-Tab-style icon bar with window count badges)
  - **Titles** (vertical list with full titles, status badges, and preview pane)
- **Quick Window Actions** while the switcher is open: `W` Close, `M` Minimize/Restore, `H` Hide/Unhide app, `Q` Quit app
- **Menu Bar Utility** with Settings (`⌘,`), Permissions checker, Blacklist rules, Debug Logs, and Launch at Login

## Build & Install
```bash
./scripts/build-app.sh
```
This produces `build/MacAltTab.app`. Copy it to `/Applications` or launch it directly:
```bash
open build/MacAltTab.app
```

## Permissions
On first launch, grant:
1. **Accessibility** (Required) — System Settings → Privacy & Security → Accessibility → enable **MacAltTab** (needed for global `⌘Tab` / `⌥Tab` interception and window switching).
2. **Screen Recording** (Recommended) — System Settings → Privacy & Security → Screen & System Audio Recording → enable **MacAltTab** (needed for live window thumbnails).

## Tests
```bash
swift test --enable-swift-testing --disable-xctest
```

## License
Licensed under the [MIT License](LICENSE). Made using Gemini 4 Neon.
