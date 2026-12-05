// Every icon in the grid. Give a pane `content` (see Panes/Dock) to implement it.
let allPanes: [Pane] = [
    // Personal
    Pane(id: "general", title: "General", symbol: "gearshape.fill", color: .gray, category: .personal,
         searchTerms: ["Appearance", "Dark mode", "Accent color", "Scroll bars"]),
    Pane(id: "desktop", title: "Desktop & Screen Saver", symbol: "photo.fill", color: .cyan, category: .personal,
         searchTerms: ["Wallpaper", "Screen saver"]),
    .dock,
    Pane(id: "mission-control", title: "Mission Control", symbol: "rectangle.3.group.fill", color: .purple, category: .personal,
         searchTerms: ["Spaces", "Hot corners", "Exposé"]),
    Pane(id: "spotlight", title: "Spotlight", symbol: "magnifyingglass", color: .blue, category: .personal,
         searchTerms: ["Search results"]),
    Pane(id: "notifications", title: "Notifications", symbol: "bell.badge.fill", color: .red, category: .personal,
         searchTerms: ["Alerts", "Banners", "Do Not Disturb"]),

    // Hardware
    Pane(id: "displays", title: "Displays", symbol: "display", color: .blue, category: .hardware,
         searchTerms: ["Resolution", "Brightness", "Arrangement", "Night Shift"]),
    Pane(id: "energy", title: "Energy Saver", symbol: "bolt.fill", color: .green, category: .hardware,
         searchTerms: ["Sleep", "Battery", "Wake"]),
    Pane(id: "keyboard", title: "Keyboard", symbol: "keyboard.fill", color: .gray, category: .hardware,
         searchTerms: ["Key repeat", "Shortcuts", "Modifier keys", "Input sources"]),
    Pane(id: "mouse", title: "Mouse", symbol: "computermouse.fill", color: .teal, category: .hardware,
         searchTerms: ["Tracking speed", "Scroll direction", "Double-click"]),
    Pane(id: "trackpad", title: "Trackpad", symbol: "hand.point.up.left.fill", color: .mint, category: .hardware,
         searchTerms: ["Tap to click", "Gestures", "Scroll direction"]),
    Pane(id: "printers", title: "Print & Scan", symbol: "printer.fill", color: .brown, category: .hardware,
         searchTerms: ["Printers", "Scanners"]),
    Pane(id: "sound", title: "Sound", symbol: "speaker.wave.2.fill", color: .pink, category: .hardware,
         searchTerms: ["Volume", "Output", "Input", "Alert sound"]),

    // Internet & Wireless
    Pane(id: "apple-account", title: "Apple Account", symbol: "person.crop.circle.fill", color: .gray, category: .internet,
         searchTerms: ["iCloud", "Apple ID"]),
    Pane(id: "network", title: "Network", symbol: "network", color: .blue, category: .internet,
         searchTerms: ["Wi-Fi", "Ethernet", "DNS", "IP address", "VPN"]),
    Pane(id: "bluetooth", title: "Bluetooth", symbol: "dot.radiowaves.left.and.right", color: .indigo, category: .internet),
    Pane(id: "sharing", title: "Sharing", symbol: "folder.fill.badge.person.crop", color: .orange, category: .internet,
         searchTerms: ["Computer name", "Hostname", "File sharing", "Screen sharing", "Remote login"]),

    // System
    Pane(id: "users", title: "Users & Groups", symbol: "person.2.fill", color: .blue, category: .system,
         searchTerms: ["Accounts", "Login items"]),
    Pane(id: "date-time", title: "Date & Time", symbol: "clock.fill", color: .orange, category: .system,
         searchTerms: ["Time zone", "Time server", "NTP", "24-hour"]),
    Pane(id: "software-update", title: "Software Update", symbol: "arrow.triangle.2.circlepath", color: .gray, category: .system),
    Pane(id: "time-machine", title: "Time Machine", symbol: "clock.arrow.circlepath", color: .teal, category: .system,
         searchTerms: ["Backup"]),
    Pane(id: "accessibility", title: "Accessibility", symbol: "accessibility", color: .blue, category: .system,
         searchTerms: ["Zoom", "VoiceOver", "Reduce motion"]),
    Pane(id: "startup-disk", title: "Startup Disk", symbol: "internaldrive.fill", color: .gray, category: .system),
]
