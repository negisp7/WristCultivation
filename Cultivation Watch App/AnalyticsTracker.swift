import Foundation
import WatchKit

final class WatchAnalyticsTracker: Sendable {
    static let shared = WatchAnalyticsTracker()

    private static let userIdKey = "thezenithpath_analytics_user_id"
    private static let endpoint = "https://ultraserverpro.10m.com.cn/base-service/api/v1/analyze/report/batch"

    private static var appNameValue: String {
        Locale.preferredLanguages.first?.lowercased().hasPrefix("zh") == true ? "腕上修仙" : "The Zenith Path"
    }

    private let deviceId: String
    private let session: URLSession
    private let retryQueue = DispatchQueue(label: "watch.analytics.launch.retry")

    private init() {
        _ = Self.ensureUserIDStored()

        let defaults = UserDefaults.standard
        if let stored = defaults.string(forKey: "thezenithpath_analytics_device_id") {
            deviceId = stored
        } else {
            let generated = UUID().uuidString
            defaults.set(generated, forKey: "thezenithpath_analytics_device_id")
            deviceId = generated
        }

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        session = URLSession(configuration: config)
    }

    var currentUserID: String {
        Self.ensureUserIDStored()
    }

    func setSyncedUserID(_ userID: String) {
        guard !userID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        UserDefaults.standard.set(userID, forKey: Self.userIdKey)
    }

    func reportWatchLaunch() {
        let event = makeEvent(name: "watch_launch")
        send(events: [event], retryOnFailureAfter: 10)
    }

    func reportPayment(money: String = "8.00") {
        let extraDict: [String: String] = ["payType": "买断制", "payMoney": money]
        let extraString = (try? JSONSerialization.data(withJSONObject: extraDict))
            .flatMap { String(data: $0, encoding: .utf8) }
        let event = makeEvent(name: "pay", extra: extraString)
        send(events: [event])
    }

    private func makeEvent(name: String, extra: String? = nil) -> [String: Any?] {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return [
            "event": name,
            "eventTime": formatter.string(from: Date()),
            "extra": extra
        ]
    }

    private func send(events: [[String: Any?]], retryOnFailureAfter delay: TimeInterval? = nil) {
        let device = WKInterfaceDevice.current()
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let lang = Locale.preferredLanguages.first ?? "zh-CN"

        let body: [String: Any] = [
            "userId": currentUserID,
            "deviceId": deviceId,
            "appName": Self.appNameValue,
            "appVersion": version,
            "os": "watchOS",
            "osVersion": device.systemVersion,
            "language": lang,
            "deviceMode": device.name,
            "channel": "AppStore",
            "network": "WiFi",
            "events": events
        ]

        let eventNames = events.compactMap { $0["event"] as? String }.joined(separator: ",")
        print("[Analytics] events=\(eventNames), language=\(lang), appName=\(Self.appNameValue), os=watchOS")

        guard let url = URL(string: Self.endpoint),
              let jsonData = try? JSONSerialization.data(withJSONObject: body) else { return }

        if let jsonString = String(data: jsonData, encoding: .utf8) {
            print("[Analytics] Watch sending: \(jsonString)")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = jsonData

        session.dataTask(with: request) { data, response, error in
            if let error {
                print("[Analytics] Watch report failed: \(error.localizedDescription)")
                if let delay {
                    let retryEvents = events
                    self.retryQueue.asyncAfter(deadline: .now() + delay) {
                        self.send(events: retryEvents)
                    }
                }
            } else if let http = response as? HTTPURLResponse {
                let body = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                print("[Analytics] Watch report status: \(http.statusCode), response: \(body)")
                if !(200...299).contains(http.statusCode), let delay {
                    let retryEvents = events
                    self.retryQueue.asyncAfter(deadline: .now() + delay) {
                        self.send(events: retryEvents)
                    }
                }
            }
        }.resume()
    }

    private static func ensureUserIDStored() -> String {
        let defaults = UserDefaults.standard
        if let stored = defaults.string(forKey: Self.userIdKey), !stored.isEmpty {
            return stored
        }

        let generated = UUID().uuidString.replacingOccurrences(of: "-", with: "")
        defaults.set(generated, forKey: Self.userIdKey)
        return generated
    }
}
