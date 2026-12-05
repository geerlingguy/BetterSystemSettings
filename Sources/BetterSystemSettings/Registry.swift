// Every icon in the grid. Give a pane `content` (see Panes/Dock) to implement it.
let allPanes: [Pane] = [
    // Personal
    .general,
    .desktop,
    .dock,
    .missionControl,
    .spotlight,
    Pane(id: "notifications", title: "Notifications", symbol: "bell.badge.fill", color: .red, category: .personal,
         searchTerms: ["Alerts", "Banners", "Do Not Disturb"]),
    Pane(id: "privacy-security", title: "Privacy & Security", symbol: "hand.raised.fill", color: .blue, category: .personal),

    // Hardware
    .displays,
    .energy,
    .keyboard,
    .mouse,
    .trackpad,
    .printers,
    .sound,

    // Internet & Wireless
    Pane(id: "apple-account", title: "Apple Account", symbol: "person.crop.circle.fill", color: .gray, category: .internet,
         searchTerms: ["iCloud", "Apple ID"]),
    .network,
    .bluetooth,
    .sharing,

    // System
    .users,
    .dateTime,
    .softwareUpdate,
    .timeMachine,
    .accessibility,
    Pane(id: "startup-disk", title: "Startup Disk", symbol: "internaldrive.fill", color: .gray, category: .system),
]
