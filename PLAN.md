# Plan

## Goals

- Grid of top-level icons, grouped like classic System Preferences
- Search that highlights matching icons
- Most of the commonly used settings inside each pane, not all of them
- One folder per pane, so each can be polished on its own
- Native macOS 26+ appearance and SF Symbols

## Architecture

- Swift package, SwiftUI, no sandbox
- `Pane.swift`: id, title, symbol, category, search terms, view, System Settings link
- `Registry.swift`: the one list of panes shown in the grid
- `Helpers/Defaults.swift`: read/write another preferences domain
- `Helpers/Shell.swift`: run `pmset`, `networksetup`, `scutil`, etc.
- Privileged helper: add only when a pane needs root
- Unbuilt panes are redirects that open System Settings

## Panes

1. Template
   - [x] Dock
2. Defaults-backed
   - [ ] General
   - [ ] Mission Control
   - [ ] Keyboard
   - [ ] Mouse
   - [ ] Trackpad
   - [ ] Desktop & Screen Saver
3. Public API
   - [ ] Sound
   - [ ] Displays
   - [ ] Energy Saver
   - [ ] Date & Time
   - [ ] Network
   - [ ] Sharing
4. Redirect only
   - Apple Account, Software Update, Users & Groups, Startup Disk, Time Machine

## Shell to-do

- [ ] Verify each redirect ID on macOS 26 and 27
- [ ] Search suggestion opens its pane directly
- [ ] Back/forward history
- [ ] App icon
- [ ] Apply Dock changes without restarting the Dock
