//
//  CultivationApp.swift
//  Cultivation
//
//  Created by Anting Li on 2026/1/7.
//

import SwiftUI
import UIKit

@main
struct CultivationApp: App {
    @UIApplicationDelegateAdaptor(CultivationAppDelegate.self) private var appDelegate
    let phoneSync = PhoneSyncManager.shared

    init() {
        _ = PhoneSyncManager.shared
        WechatShareService.shared.configureIfNeeded()
    }
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    _ = WechatShareService.shared.handleOpenURL(url)
                }
                .environment(phoneSync.cultivationState)
        }
    }
}

final class CultivationAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        WechatShareService.shared.configureIfNeeded()
        return true
    }

    func application(
        _ app: UIApplication,
        open url: URL,
        options: [UIApplication.OpenURLOptionsKey: Any] = [:]
    ) -> Bool {
        WechatShareService.shared.handleOpenURL(url)
    }

    func application(
        _ application: UIApplication,
        continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void
    ) -> Bool {
        WechatShareService.shared.handleUniversalLink(userActivity)
    }
}
