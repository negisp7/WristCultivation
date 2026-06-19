//
//  WechatShareService.swift
//  Cultivation
//
//  微信分享适配层。没有接入微信 SDK 时保持可编译，入口会自动隐藏。
//

import Foundation
import UIKit
import Observation

enum WechatShareRewardSource: String, Codable, Hashable {
    case spiritRoot
    case manualPavilion
}

@Observable
final class WechatShareService: NSObject {
    static let shared = WechatShareService()

    private(set) var isWechatAvailable: Bool = false
    private(set) var isSharing: Bool = false

    var onShareSucceeded: ((WechatShareRewardSource) -> Void)?
    var onShareFailed: ((WechatShareRewardSource?) -> Void)?

    private var hasConfigured = false
    private var pendingRewardSource: WechatShareRewardSource?
    private var didLeaveAppDuringPendingShare = false

    private override init() {
        super.init()
    }

    func configureIfNeeded() {
        guard !hasConfigured else {
            debugLog("configure skipped, refreshing availability")
            refreshAvailability()
            return
        }
        hasConfigured = true

        guard !GameConfig.Wechat.appID.isEmpty,
              !GameConfig.Wechat.universalLink.isEmpty else {
            isWechatAvailable = false
            debugLog("missing appID or universalLink")
            return
        }
        let registered = WXApi.registerApp(GameConfig.Wechat.appID, universalLink: GameConfig.Wechat.universalLink)
        debugLog("register result=\(registered), appID=\(GameConfig.Wechat.appID), universalLink=\(GameConfig.Wechat.universalLink)")
        refreshAvailability()
    }

    func refreshAvailability() {
        let installed = WXApi.isWXAppInstalled()
        let supported = WXApi.isWXAppSupport()
        isWechatAvailable = installed && supported
        debugLog("availability installed=\(installed), supported=\(supported), visible=\(isWechatAvailable)")
    }

    func shareToWechatFriend(source: WechatShareRewardSource, realmID: String) {
        configureIfNeeded()
        guard isWechatAvailable else {
            onShareFailed?(source)
            return
        }

        guard let url = URL(string: GameConfig.Wechat.appStoreURL) else {
            onShareFailed?(source)
            return
        }

        let webpage = WXWebpageObject()
        webpage.webpageUrl = url.absoluteString

        let message = WXMediaMessage()
        message.title = Self.shareTitle(realmID: realmID)
        message.setValue(GameConfig.Wechat.shareDescription, forKey: "description")
        message.mediaObject = webpage
        if let thumbData = Self.thumbnailData() {
            message.thumbData = thumbData
        }

        let request = SendMessageToWXReq()
        request.bText = false
        request.message = message
        request.scene = Int32(WXSceneSession.rawValue)

        pendingRewardSource = source
        didLeaveAppDuringPendingShare = false
        isSharing = true
        WXApi.send(request) { [weak self] success in
            DispatchQueue.main.async {
                if !success {
                    self?.debugLog("send request failed")
                    self?.finishShare(success: false)
                } else {
                    self?.debugLog("send request succeeded, waiting for WeChat callback or app foreground return")
                }
            }
        }
    }

    func handleAppWillLeaveForeground() {
        guard isSharing, pendingRewardSource != nil else { return }
        didLeaveAppDuringPendingShare = true
        debugLog("app left foreground during pending share")
    }

    func handleAppDidBecomeActive() {
        refreshAvailability()
        guard isSharing, pendingRewardSource != nil else { return }
        guard didLeaveAppDuringPendingShare else {
            debugLog("app active while pending share, but app did not leave foreground yet")
            return
        }

        // 微信回调在不同环境下可能不会从手动切回 App 的路径触发。
        // 产品规则是“分享到微信后回到 App 即发奖”，因此这里把前台返回作为成功兜底。
        debugLog("app returned from WeChat without callback, treating pending share as success")
        finishShare(success: true)
    }

    @discardableResult
    func handleOpenURL(_ url: URL) -> Bool {
        return WXApi.handleOpen(url, delegate: self)
    }

    @discardableResult
    func handleUniversalLink(_ userActivity: NSUserActivity) -> Bool {
        return WXApi.handleOpenUniversalLink(userActivity, delegate: self)
    }

    private func finishShare(success: Bool) {
        let source = pendingRewardSource
        pendingRewardSource = nil
        didLeaveAppDuringPendingShare = false
        isSharing = false

        guard success, let source else {
            onShareFailed?(source)
            return
        }
        onShareSucceeded?(source)
    }

    private static func shareTitle(realmID: String) -> String {
        "我在腕上修仙突破了\(simplifiedRealmName(for: realmID))期！"
    }

    private static func simplifiedRealmName(for realmID: String) -> String {
        switch realmID {
        case "qi": return "炼气"
        case "foundation": return "筑基"
        case "core": return "金丹"
        case "nascent": return "元婴"
        case "deity": return "化神"
        case "void": return "炼虚"
        case "merge": return "合体"
        case "ascend": return "大乘"
        case "tribulation": return "渡劫"
        default: return Realm.by(id: realmID)?.name ?? "修行"
        }
    }

    private static func thumbnailData() -> Data? {
        guard let image = UIImage(named: "wechat_share_thumb") ?? UIImage(named: "logo") else { return nil }
        let resized = image.resizedForWechatThumbnail(maxPixel: 100)
        if let pngData = resized.pngData(), pngData.count <= 32 * 1024 {
            return pngData
        }
        var quality: CGFloat = 0.85
        while quality >= 0.25 {
            if let data = resized.jpegData(compressionQuality: quality), data.count <= 32 * 1024 {
                return data
            }
            quality -= 0.15
        }
        return resized.jpegData(compressionQuality: 0.2)
    }

    private func debugLog(_ message: String) {
        #if DEBUG
        print("[Wechat][Share] \(message)")
        #endif
    }
}

extension WechatShareService: WXApiDelegate {
    func onResp(_ resp: BaseResp) {
        DispatchQueue.main.async { [weak self] in
            self?.debugLog("onResp errCode=\(resp.errCode), type=\(resp.type)")
            self?.finishShare(success: resp.errCode == 0)
        }
    }
}

private extension UIImage {
    func resizedForWechatThumbnail(maxPixel: CGFloat) -> UIImage {
        let maxSide = max(size.width, size.height)
        guard maxSide > maxPixel else { return self }
        let scale = maxPixel / maxSide
        let targetSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        return UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}
