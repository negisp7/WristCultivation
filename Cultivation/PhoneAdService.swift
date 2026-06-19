import Foundation
import UIKit
import AppTrackingTransparency
import AdSupport

#if canImport(MSaas)
import MSaas

private enum RewardedAdLoadState {
    case idle
    case loadingForShow
    case showing

    var debugName: String {
        switch self {
        case .idle:
            return "idle"
        case .loadingForShow:
            return "loadingForShow"
        case .showing:
            return "showing"
        }
    }
}
#endif

enum RewardedAdPlaybackResult {
    case rewarded
    case closedWithoutReward
    case failed
    case sdkUnavailable
    case busy
}

@MainActor
final class PhoneAdService: NSObject {
    static let shared = PhoneAdService()

    private let splashLastShownTimestampKey = "ad.splash.lastShownTimestamp"
    private let splashFirstUseTimestampKey = "ad.splash.firstUseTimestamp"
    private let trackingAuthorizationRequestedKey = "ad.tracking.authorization.requested"

    private var didHandleInitialActive = false
    private var isShowingSplash = false
    private var sdkInitialized = false
    private var pendingSplashCycleCallback = false
    private var didShowSplashInCurrentCycle = false
    private var activeSplashCycleID: UUID?
    private var splashShowingCycleID: UUID?
    private var splashCycleDeadline: Date = .distantPast

    var onSplashCycleFinished: (() -> Void)?
    var onSplashVisibilityChanged: ((Bool) -> Void)?
    var hasShownSplashInCurrentCycle: Bool {
        didShowSplashInCurrentCycle
    }

    #if canImport(MSaas)
    private var splashManager: SFSplashManager?
    private var rewardedManager: SFRewardVideoManager?
    private var rewardedContinuation: CheckedContinuation<RewardedAdPlaybackResult, Never>?
    private var rewardedDidEarn = false
    private var rewardedDidBecomeVisible = false
    private var rewardedPausedBackgroundAudio = false
    private var rewardedAdLoadState: RewardedAdLoadState = .idle
    private var rewardedLoadRequestID: UUID?
    #endif

    private override init() {
        super.init()
    }

    func configureIfNeeded() {
        initializeSDKIfNeeded()
    }

    func handleSceneDidBecomeActive(
        isPremiumUnlocked: Bool,
        isSanXiuGiftAdFreeActive: Bool
    ) {
        let cycleID = UUID()
        activeSplashCycleID = cycleID
        splashCycleDeadline = Date().addingTimeInterval(GameConfig.Ad.splashActivationWindow)
        pendingSplashCycleCallback = true
        didShowSplashInCurrentCycle = false

        guard hasPassedSplashFirstUseDelay() else {
            didHandleInitialActive = true
            notifySplashCycleFinishedIfNeeded(for: cycleID)
            return
        }
        guard !isPremiumUnlocked else {
            didHandleInitialActive = true
            notifySplashCycleFinishedIfNeeded(for: cycleID)
            return
        }
        guard !isSanXiuGiftAdFreeActive else {
            didHandleInitialActive = true
            notifySplashCycleFinishedIfNeeded(for: cycleID)
            return
        }
        guard !GameConfig.Ad.debugSimulateSanXiuGiftAdFree else {
            didHandleInitialActive = true
            notifySplashCycleFinishedIfNeeded(for: cycleID)
            return
        }

        initializeSDKIfNeeded()
        requestTrackingAuthorizationIfNeeded { [weak self] in
            guard let self else { return }
            guard self.canProceedWithSplashCycle(cycleID) else {
                self.notifySplashCycleFinishedIfNeeded(for: cycleID)
                return
            }
            self.showSplashIfNeeded(
                isPremiumUnlocked: isPremiumUnlocked,
                isSanXiuGiftAdFreeActive: isSanXiuGiftAdFreeActive,
                cycleID: cycleID
            )
        }
    }

    func showRewardedRefineAd() async -> RewardedAdPlaybackResult {
        #if canImport(MSaas)
        logRewarded("showRewardedRefineAd called")
        initializeSDKIfNeeded()

        guard sdkInitialized else {
            logRewarded("showRewardedRefineAd aborted: sdk not initialized")
            return .sdkUnavailable
        }

        guard rewardedContinuation == nil else {
            logRewarded("showRewardedRefineAd aborted: existing continuation")
            return .busy
        }

        return await withCheckedContinuation { continuation in
            rewardedContinuation = continuation
            rewardedDidEarn = false
            rewardedDidBecomeVisible = false
            rewardedPausedBackgroundAudio = false
            logRewarded("showRewardedRefineAd continuation created")

            switch rewardedAdLoadState {
            case .idle:
                logRewarded("no cached ad; loading for immediate show")
                startRewardedLoad()
            case .loadingForShow, .showing:
                logRewarded("showRewardedRefineAd busy")
                finishRewardedFlow(with: .busy)
            }
        }
        #else
        return .sdkUnavailable
        #endif
    }

    private func showSplashIfNeeded(
        isPremiumUnlocked: Bool,
        isSanXiuGiftAdFreeActive: Bool,
        cycleID: UUID
    ) {
        guard canProceedWithSplashCycle(cycleID) else {
            notifySplashCycleFinishedIfNeeded(for: cycleID)
            return
        }
        guard !isPremiumUnlocked else {
            didHandleInitialActive = true
            notifySplashCycleFinishedIfNeeded(for: cycleID)
            return
        }
        guard !isSanXiuGiftAdFreeActive else {
            didHandleInitialActive = true
            notifySplashCycleFinishedIfNeeded(for: cycleID)
            return
        }
        guard !GameConfig.Ad.debugSimulateSanXiuGiftAdFree else {
            didHandleInitialActive = true
            notifySplashCycleFinishedIfNeeded(for: cycleID)
            return
        }
        guard !isShowingSplash else {
            didHandleInitialActive = true
            notifySplashCycleFinishedIfNeeded(for: cycleID)
            return
        }

        let now = Date().timeIntervalSince1970
        let isColdStart = !didHandleInitialActive
        didHandleInitialActive = true

        if !isColdStart {
            let lastShown = UserDefaults.standard.double(forKey: splashLastShownTimestampKey)
            if lastShown > 0, now - lastShown < GameConfig.Ad.splashResumeInterval {
                notifySplashCycleFinishedIfNeeded(for: cycleID)
                return
            }
        }

        #if canImport(MSaas)
        guard canProceedWithSplashCycle(cycleID) else {
            notifySplashCycleFinishedIfNeeded(for: cycleID)
            return
        }
        guard sdkInitialized else {
            notifySplashCycleFinishedIfNeeded(for: cycleID)
            return
        }
        guard !GameConfig.Ad.splashSlotID.isEmpty else {
            notifySplashCycleFinishedIfNeeded(for: cycleID)
            return
        }
        guard let window = activeKeyWindow() else {
            notifySplashCycleFinishedIfNeeded(for: cycleID)
            return
        }

        let manager = SFSplashManager()
        manager.mediaId = GameConfig.Ad.splashSlotID
        manager.timeout = 3
        manager.delegate = self
        manager.showAdController = topViewController(from: window.rootViewController)
        splashManager = manager
        isShowingSplash = true
        splashShowingCycleID = cycleID

        let resetWorkItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if self.isShowingSplash {
                self.finishSplashIfNeeded(for: cycleID)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0, execute: resetWorkItem)

        manager.perform(NSSelectorFromString("loadAndShowSplashAdWithWindow:"), with: window)
        #else
        notifySplashCycleFinishedIfNeeded(for: cycleID)
        #endif
    }

    private func requestTrackingAuthorizationIfNeeded(completion: @escaping @MainActor () -> Void) {
        guard #available(iOS 14, *) else {
            logAdvertisingIdentifier("ATT unavailable before iOS 14")
            completion()
            return
        }
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: trackingAuthorizationRequestedKey) else {
            logAdvertisingIdentifier("ATT already requested")
            completion()
            return
        }

        defaults.set(true, forKey: trackingAuthorizationRequestedKey)
        logAdvertisingIdentifier("before ATT request")
        ATTrackingManager.requestTrackingAuthorization { status in
            Task { @MainActor in
                self.logAdvertisingIdentifier("after ATT request status=\(status.debugName)")
                completion()
            }
        }
    }

    private func initializeSDKIfNeeded() {
        guard !sdkInitialized else { return }
        #if canImport(MSaas)
        guard !GameConfig.Ad.appID.isEmpty else { return }
        _ = SFAdSDKManager.registerAppId(GameConfig.Ad.appID)
        sdkInitialized = true
        logAdvertisingIdentifier("after SDK init")
        #endif
    }

    private func recordSplashShownTimestamp() {
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: splashLastShownTimestampKey)
    }

    private func hasPassedSplashFirstUseDelay() -> Bool {
        let now = Date().timeIntervalSince1970
        let defaults = UserDefaults.standard
        let firstUse = defaults.double(forKey: splashFirstUseTimestampKey)
        if firstUse <= 0 {
            let seededFirstUse = hasExistingGameplayStorage
                ? now - GameConfig.Ad.splashFirstEligibleDelay
                : now
            defaults.set(seededFirstUse, forKey: splashFirstUseTimestampKey)
            return now - seededFirstUse >= GameConfig.Ad.splashFirstEligibleDelay
        }
        return now - firstUse >= GameConfig.Ad.splashFirstEligibleDelay
    }

    private var hasExistingGameplayStorage: Bool {
        let defaults = UserDefaults.standard
        return defaults.object(forKey: CultivationStorageKey.gameplaySnapshotV2) != nil
            || defaults.object(forKey: CultivationStorageKey.syncDTO) != nil
    }

    private func notifySplashCycleFinishedIfNeeded(for cycleID: UUID? = nil) {
        guard pendingSplashCycleCallback else { return }
        if let cycleID, activeSplashCycleID != cycleID {
            return
        }
        pendingSplashCycleCallback = false
        onSplashCycleFinished?()
    }

    private func canProceedWithSplashCycle(_ cycleID: UUID) -> Bool {
        guard activeSplashCycleID == cycleID else { return false }
        guard Date() <= splashCycleDeadline else { return false }
        guard UIApplication.shared.applicationState == .active else { return false }
        return true
    }

    private func activeKeyWindow() -> UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
    }

    private func topViewController(from root: UIViewController?) -> UIViewController? {
        guard let root else { return nil }
        if let nav = root as? UINavigationController {
            return topViewController(from: nav.visibleViewController)
        }
        if let tab = root as? UITabBarController {
            return topViewController(from: tab.selectedViewController)
        }
        if let presented = root.presentedViewController {
            return topViewController(from: presented)
        }
        return root
    }

    private func logAdvertisingIdentifier(_ stage: String) {
        let status: String
        if #available(iOS 14, *) {
            status = ATTrackingManager.trackingAuthorizationStatus.debugName
        } else {
            status = "unavailable"
        }
        let idfa = ASIdentifierManager.shared().advertisingIdentifier.uuidString
        let isZeroIDFA = idfa == "00000000-0000-0000-0000-000000000000"
        print("[Ad][IDFA] \(stage) attStatus=\(status) idfa=\(idfa) isZero=\(isZeroIDFA)")
    }

    #if canImport(MSaas)
    private func logRewarded(_ message: String, requestID: UUID? = nil) {
//        let id = (requestID ?? rewardedLoadRequestID).map { String($0.uuidString.prefix(8)) } ?? "none"
//        let state = rewardedAdLoadState.debugName
//        let appState = UIApplication.shared.applicationState.debugName
//        print("[Ad][Rewarded][Trace] \(message) request=\(id) state=\(state) continuation=\(rewardedContinuation != nil) manager=\(rewardedManager != nil) appState=\(appState)")
    }

    private func logRewardedError(_ message: String, error: Error) {
        let nsError = error as NSError
        logRewarded("\(message) domain=\(nsError.domain) code=\(nsError.code) desc=\(nsError.localizedDescription)")
    }

    private func startRewardedLoad() {
        logRewarded("startRewardedLoad entered")
        guard sdkInitialized else {
            logRewarded("startRewardedLoad aborted: sdk not initialized")
            finishRewardedFlow(with: .sdkUnavailable)
            return
        }
        guard !GameConfig.Ad.rewardedSlotID.isEmpty else {
            logRewarded("startRewardedLoad aborted: empty rewarded slot")
            finishRewardedFlow(with: .sdkUnavailable)
            return
        }

        let manager = SFRewardVideoManager()
        manager.mediaId = GameConfig.Ad.rewardedSlotID
        manager.timeout = 8
        manager.delegate = self
        let requestID = UUID()
        rewardedLoadRequestID = requestID
        rewardedManager = manager
        rewardedAdLoadState = .loadingForShow

        logRewarded("SDK load request source=direct, slot=\(GameConfig.Ad.rewardedSlotID)", requestID: requestID)
        logAdvertisingIdentifier("before rewarded SDK load source=direct")
        manager.perform(NSSelectorFromString("loadAdDataWithExtra:"), with: nil)
    }

    private func showRewardedAd(with manager: SFRewardVideoManager) {
        logRewarded("showRewardedAd entered")
        guard let controller = topViewController(from: activeKeyWindow()?.rootViewController) else {
            logRewarded("showRewardedAd aborted: missing top controller")
            finishRewardedFlow(with: .failed)
            return
        }

        rewardedAdLoadState = .showing
        logRewarded("SDK show request controller=\(String(describing: type(of: controller)))")
        manager.perform(NSSelectorFromString("showRewardVideoAdWithController:"), with: controller)
    }

    private func finishRewardedFlow(with result: RewardedAdPlaybackResult) {
        let normalizedResult: RewardedAdPlaybackResult = rewardedDidEarn ? .rewarded : result
        logRewarded("finish flow raw=\(String(describing: result)) normalized=\(String(describing: normalizedResult)) earned=\(rewardedDidEarn) visible=\(rewardedDidBecomeVisible)")
        if rewardedPausedBackgroundAudio {
            BackgroundAudioManager.shared.resume()
            rewardedPausedBackgroundAudio = false
            logRewarded("background audio resumed")
        }
        let continuation = rewardedContinuation
        rewardedContinuation = nil
        rewardedManager = nil
        rewardedAdLoadState = .idle
        rewardedLoadRequestID = nil
        rewardedDidEarn = false
        rewardedDidBecomeVisible = false
        continuation?.resume(returning: normalizedResult)
    }

    private func finishSplashIfNeeded(for cycleID: UUID? = nil) {
        if let cycleID,
           let showingCycleID = splashShowingCycleID,
           showingCycleID != cycleID {
            return
        }

        guard isShowingSplash else {
            return
        }

        let finishedCycleID = splashShowingCycleID
        isShowingSplash = false
        splashShowingCycleID = nil
        splashManager = nil
        onSplashVisibilityChanged?(false)
        notifySplashCycleFinishedIfNeeded(for: finishedCycleID)
    }
    #endif
}

#if canImport(MSaas)
extension PhoneAdService: SFRewardVideoDelegate, SFSplashDelegate {
    @objc(rewardedVideoDidLoad)
    func rewardedVideoDidLoad() {
        logRewarded("callback rewardedVideoDidLoad")
        guard let manager = rewardedManager else {
            logRewarded("rewardedVideoDidLoad missing manager")
            finishRewardedFlow(with: .failed)
            return
        }

        if rewardedContinuation != nil {
            logRewarded("loaded for show")
            showRewardedAd(with: manager)
        } else {
            logRewarded("rewardedVideoDidLoad ignored: no active continuation")
            rewardedManager = nil
            rewardedAdLoadState = .idle
            rewardedLoadRequestID = nil
        }
    }

    @objc(rewardedVideoDidFailWithError:)
    func rewardedVideoDidFailWithError(_ error: Error) {
        logRewardedError("callback rewardedVideoDidFailWithError", error: error)
        if rewardedContinuation != nil {
            finishRewardedFlow(with: .failed)
        } else {
            rewardedManager = nil
            rewardedAdLoadState = .idle
            rewardedLoadRequestID = nil
        }
    }

    @objc(rewardedVideoDidRewardServerDidFail:)
    func rewardedVideoDidRewardServerDidFail(_ error: Error) {
        logRewardedError("callback rewardedVideoDidRewardServerDidFail", error: error)
//        finishRewardedFlow(with: .failed)
    }

    @objc(rewardedVideoDidRewardEffectiveWithExtra:)
    func rewardedVideoDidRewardEffective(withExtra extra: [AnyHashable: Any]) {
        logRewarded("callback rewardedVideoDidRewardEffectiveWithExtra extra=\(extra)")
        rewardedDidEarn = true
    }

    @objc(rewardedVideoDidVisible)
    func rewardedVideoDidVisible() {
        rewardedDidBecomeVisible = true
        logRewarded("callback rewardedVideoDidVisible")
        if !rewardedPausedBackgroundAudio {
            BackgroundAudioManager.shared.pause()
            rewardedPausedBackgroundAudio = true
            logRewarded("background audio paused")
        }
    }

    @objc(rewardedVideoDidClose)
    func rewardedVideoDidClose() {
        logRewarded("callback rewardedVideoDidClose")
        finishRewardedFlow(with: rewardedDidEarn ? .rewarded : .closedWithoutReward)
    }

    @objc(splashAdDidVisible)
    func splashAdDidVisible() {
        guard let showingCycleID = splashShowingCycleID else { return }
        guard canProceedWithSplashCycle(showingCycleID) else {
            finishSplashIfNeeded(for: showingCycleID)
            return
        }
        didShowSplashInCurrentCycle = true
        onSplashVisibilityChanged?(true)
        recordSplashShownTimestamp()
    }

    @objc(splashAdDidShowFinish)
    func splashAdDidShowFinish() {
        finishSplashIfNeeded()
    }

    @objc(splashAdDidFailed:)
    func splashAdDidFailed(_ error: Error) {
        finishSplashIfNeeded()
    }
}
#endif

private extension UIApplication.State {
    var debugName: String {
        switch self {
        case .active:
            return "active"
        case .inactive:
            return "inactive"
        case .background:
            return "background"
        @unknown default:
            return "unknown"
        }
    }
}

@available(iOS 14, *)
private extension ATTrackingManager.AuthorizationStatus {
    var debugName: String {
        switch self {
        case .notDetermined:
            return "notDetermined"
        case .restricted:
            return "restricted"
        case .denied:
            return "denied"
        case .authorized:
            return "authorized"
        @unknown default:
            return "unknown"
        }
    }
}
