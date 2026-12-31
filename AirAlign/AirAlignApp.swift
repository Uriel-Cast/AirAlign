// AirAlignApp.swift
// AirAlign — App Entry Point

import SwiftUI
import SwiftData

@main
struct AirAlignApp: App {

    private let container: ModelContainer = {
        do {
            return try ModelContainerFactory.makeProductionContainer()
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if let screen = DebugLaunch.screen {
                DebugScreenHost(screen: screen)
            } else {
                MainTabView()
            }
            #else
            MainTabView()
            #endif
        }
        .modelContainer(container)
    }
}
