# Plan

## Goals

- Grid of top-level icons, grouped like classic System Preferences
- Search that highlights matching icons
- Most of the commonly used settings inside each pane, not all of them
- One folder per pane, so each can be polished on its own
- Native macOS 26+ appearance and SF Symbols

## Architecture

- Swift package, SwiftUI, no sandbox
- `Pane.swift`: id, title, symbol, color, category, search terms, view
- `SearchField.swift`: native toolbar search field
- `Registry.swift`: the one list of panes shown in the grid
- `Helpers/Defaults.swift`: read/write another preferences domain
- `Helpers/InputSettings.swift`: applies pointer and scrolling changes without logging out
- `Helpers/PendingNotice.swift`: banner at the top of a pane while a change still needs a relaunch or logout
- `Helpers/Shell.swift`: run `pmset`, `networksetup`, `scutil`, etc.
- Privileged helper: add only when a pane needs root
- Unbuilt panes show a "Not implemented yet" placeholder
- Icons are colored tiles with SF Symbols, or an app's own icon (Finder); the window grows at launch to fit the whole grid

## Panes

1. Template
   - [x] Dock
2. Defaults-backed
   - [x] General
   - [x] Mission Control (keyboard and mouse shortcuts not yet)
   - [x] Keyboard (modifier keys, shortcuts, and input sources not yet)
   - [x] Mouse
   - [x] Trackpad (tabs, animated gesture preview, More Gestures; untested on a real trackpad)
   - [x] Desktop & Screen Saver (desktop picture and solid colors only; no screen saver yet)
   - [x] Finder (new windows, desktop icons, window bars, extensions, hidden files, search scope, spring-loading; changes need a Finder relaunch)
   - [x] Screenshots (location, format, file names, shadow, floating thumbnail)
3. Public API
   - [x] Sound
   - [x] Displays (arrangement, main display, mirroring, identify, resolution, refresh rate, and brightness; Night Shift and rotation not yet)
   - [x] Energy Saver
   - [x] Date & Time (no manual date and time setting yet)
   - [x] Network (service list, order, and delete; IPv4, DNS, Wi-Fi power, and link details; no Wi-Fi network list, proxies, or VPN yet)
   - [x] Sharing (names, File Sharing, Screen Sharing, Remote Login)
4. Partly built, limited by what macOS allows without Apple's own access
   - [x] Print & Scan (list, default, pause, remove; adding opens Apple's Add Printer window)
   - [x] Bluetooth (read-only state and paired devices with a link to System Settings)
   - [x] Spotlight (indexing per volume and rebuild; no search categories)
   - [x] Users & Groups (list, guest login, login window style; no adding or changing users)
   - [x] Software Update (available updates, check now, automatic update options; no installing)
   - [x] Time Machine (automatic backups, back up now, disks list; no choosing a disk)
   - [x] Accessibility (display options and pointer size; no VoiceOver, Zoom, or the rest)
   - [x] Privacy & Security (read-only status with a link to System Settings)
   - [x] Apple Account (read-only account name with a link to System Settings)
   - [x] Startup Disk (read-only disk details with a link to System Settings)
5. Placeholder for now
   - Notifications
