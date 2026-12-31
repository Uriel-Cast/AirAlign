// AirAlign — App Entry Point

import SwiftUI

@main
struct AirAlignApp: App {
    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if let screen = DebugLaunch.screen {
                DebugScreenHost(screen: screen)
            } else {
                RootView().appServices(.live)
            }
            #else
            RootView().appServices(.live)
            #endif
        }
    }
}
