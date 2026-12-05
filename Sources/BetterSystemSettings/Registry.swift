// Every icon in the grid. Give a pane `content` (see Panes/Dock) to implement it.
let allPanes: [Pane] = [
    // Personal
    .general,
    .desktop,
    .dock,
    .finder,
    .missionControl,
    .spotlight,
    Pane(id: "notifications", title: "Notifications", symbol: "bell.badge.fill", color: .red, category: .personal,
         searchTerms: ["Alerts", "Banners", "Do Not Disturb"]),
    .privacySecurity,

    // Hardware
    .displays,
    .energy,
    .keyboard,
    .mouse,
    .trackpad,
    .printers,
    .sound,

    // Internet & Wireless
    .appleAccount,
    .network,
    .bluetooth,
    .sharing,

    // System
    .users,
    .dateTime,
    .softwareUpdate,
    .timeMachine,
    .accessibility,
    .screenshots,
    .startupDisk,
]
