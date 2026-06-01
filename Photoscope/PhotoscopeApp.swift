//
//  PhotoscopeApp.swift
//  Photoscope
//

import SwiftUI

@main
struct PhotoscopeApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .tint(PhotoscopeTheme.accent)
        }
        .defaultSize(width: 1440, height: 860)
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: true))
        .commands {
            // Suppress File ▸ New (we handle import ourselves)
            CommandGroup(replacing: .newItem) { }
        }
    }
}
