import SwiftUI

// SwiftUI's @State under a second name. In the macOS 27 SDK, @State is a macro whose plugin comes only with Xcode;
// this name reaches the property wrapper behind it, so the Command Line Tools can build the app too.
typealias ViewState = SwiftUI.State
