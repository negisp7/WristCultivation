//
//  CultivationApp.swift
//  Cultivation Watch App
//
//  Created by Anting Li on 2026/1/7.
//

import SwiftUI
import WatchKit

@main
struct Cultivation_Watch_AppApp: App {
    @Environment(\.scenePhase) private var scenePhase
    
    init() {
        _ = WatchSyncManager.shared
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                WKExtension.shared().isAutorotating = true
            }
        }
    }
}
