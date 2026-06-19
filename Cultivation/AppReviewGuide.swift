import Foundation
import StoreKit
import UIKit

enum AppReviewGuide {
    static let appID = "6758002661"

    static var writeReviewURL: URL? {
        URL(string: "itms-apps://itunes.apple.com/app/id\(appID)?action=write-review")
    }

    static var webWriteReviewURL: URL? {
        URL(string: "https://apps.apple.com/app/id\(appID)?action=write-review")
    }

    @MainActor
    static func requestNativeReviewIfPossible() {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }) else {
            return
        }

        SKStoreReviewController.requestReview(in: scene)
    }

    @MainActor
    static func openWriteReviewPage() {
        if let url = writeReviewURL, UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url) { success in
                if !success, let fallbackURL = webWriteReviewURL {
                    UIApplication.shared.open(fallbackURL)
                }
            }
            return
        }

        if let fallbackURL = webWriteReviewURL {
            UIApplication.shared.open(fallbackURL)
        }
    }
}
