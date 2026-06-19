//
//  ContentView.swift
//  Cultivation
//
//  Created by Anting Li on 2026/1/7.
//

import SwiftUI
import AVFoundation

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(CultivationState.self) private var state
    @State private var didReportLaunch = false
    @State private var isWaitingForInitialAuthorization = false
    @State private var membership = MembershipManager.shared
    @State private var selectedTab = MainAppTab.home
    @State private var showMembershipPaywall = false
    @State private var selectedSpiritRoot: SpiritRoot?
    @State private var showTitlePicker = false
    @State private var manualPavilionDialog: ManualPavilionDialogPayload?
    @State private var showSanXiuGiftSheet = false
    @State private var showSanXiuBanner = false
    @State private var lastScenePhase: ScenePhase = .inactive
    @State private var hasCompletedInitialLaunchFlow = false
    @State private var showLaunchScreen = true
    @State private var launchMinDurationFinished = false
    @State private var launchAdCycleFinished = false
    @State private var launchFlowToken = UUID()
    @State private var isSplashAdVisible = false

    private let sanXiuBannerShownDayKey = "sanxiu.banner.shown.day"

    var body: some View {
        ZStack {
            TabView(selection: $selectedTab) {
                HomePageView(
                    onShowMembershipPaywall: {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            showMembershipPaywall = true
                        }
                    },
                    onShowSpiritRootInfo: { spiritRoot in
                        withAnimation(.easeInOut(duration: 0.22)) {
                            selectedSpiritRoot = spiritRoot
                        }
                    },
                    onTapTitleSwitch: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showTitlePicker = true
                        }
                    }
                )
                    .tag(MainAppTab.home)
                    .tabItem {
                        Label(
                            L.choose(zh: "主页", zhHant: "主頁", ja: "ホーム", en: "Home"),
                            systemImage: "sparkles"
                        )
                    }

                ManualPavilionView(
                    onShowDialog: { payload in
                        withAnimation(.easeInOut(duration: 0.22)) {
                            manualPavilionDialog = payload
                        }
                    }
                )
                    .tag(MainAppTab.manuals)
                    .tabItem {
                        Label(
                            L.choose(zh: "秘籍阁", zhHant: "秘籍閣", ja: "秘籍閣", en: "Manuals"),
                            systemImage: "books.vertical"
                        )
                    }
            }

            mainWindowOverlay
        }
        .tint(Color(hex: "#60A5FA"))
        .onAppear {
            setupAudioSession()
            HealthDataManager.shared.fetchAll()
            PhoneAdService.shared.configureIfNeeded()
            WechatShareService.shared.configureIfNeeded()
            bindAdServiceCallbacks()
            bindWechatShareCallbacks()
        }
        .onChange(of: scenePhase) { _, phase in
            let previous = lastScenePhase
            lastScenePhase = phase
            handleScenePhase(phase, previousPhase: previous)
        }
        .onChange(of: membership.sanXiuGiftPurchased) { _, purchased in
            if purchased {
                withAnimation(.easeOut(duration: 0.2)) {
                    showSanXiuBanner = false
                }
            }
        }
    }
    
    func handleScenePhase(_ phase: ScenePhase, previousPhase: ScenePhase) {
        switch phase {
        case .active:
            PhoneSyncManager.shared.cultivationState.checkNewDay()
            HealthDataManager.shared.fetchAll()
            PhoneSyncManager.shared.notifyWatchToOpenApp()
            PhoneSyncManager.shared.syncAnalyticsUserID()
            PhoneSyncManager.shared.refreshGameplaySyncConflictOnPhoneForeground()
            WechatShareService.shared.handleAppDidBecomeActive()
            if shouldRunLaunchFlow(previousPhase: previousPhase) {
                startLaunchFlow()
            }
            if !isSplashAdVisible && !showLaunchScreen {
                BackgroundAudioManager.shared.resume()
            }
            triggerLaunchReportIfNeeded()
        case .inactive, .background:
            WechatShareService.shared.handleAppWillLeaveForeground()
            BackgroundAudioManager.shared.stop()
        @unknown default:
            break
        }
    }

    private func bindAdServiceCallbacks() {
        PhoneAdService.shared.onSplashCycleFinished = {
            Task { @MainActor in
                markLaunchAdCycleFinished()
            }
        }
        PhoneAdService.shared.onSplashVisibilityChanged = { visible in
            Task { @MainActor in
                isSplashAdVisible = visible
                if visible {
                    BackgroundAudioManager.shared.pause()
                } else if scenePhase == .active && !showLaunchScreen {
                    BackgroundAudioManager.shared.resume()
                }
            }
        }
    }

    private func bindWechatShareCallbacks() {
        WechatShareService.shared.onShareSucceeded = { source in
            Task { @MainActor in
                state.handleWechatShareSuccess(source)
            }
        }
    }

    private func shouldRunLaunchFlow(previousPhase: ScenePhase) -> Bool {
        if !hasCompletedInitialLaunchFlow {
            return true
        }
        return previousPhase == .background
    }

    private func startLaunchFlow() {
        hasCompletedInitialLaunchFlow = true
        let token = UUID()
        launchFlowToken = token
        showLaunchScreen = true
        launchMinDurationFinished = false
        launchAdCycleFinished = false

        PhoneAdService.shared.handleSceneDidBecomeActive(
            isPremiumUnlocked: membership.shouldSuppressSplashAds,
            isSanXiuGiftAdFreeActive: membership.isSanXiuGiftAdFreeActive
        )

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            guard token == launchFlowToken else { return }
            launchMinDurationFinished = true
            finishLaunchFlowIfNeeded(token: token)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + GameConfig.Ad.splashActivationWindow) {
            guard token == launchFlowToken else { return }
            guard !launchAdCycleFinished else { return }
            guard !PhoneAdService.shared.hasShownSplashInCurrentCycle else { return }
            launchAdCycleFinished = true
            finishLaunchFlowIfNeeded(token: token)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + GameConfig.Ad.launchScreenMaximumDuration) {
            guard token == launchFlowToken else { return }
            launchMinDurationFinished = true
            launchAdCycleFinished = true
            finishLaunchFlowIfNeeded(token: token)
        }
    }

    private func markLaunchAdCycleFinished() {
        guard !launchAdCycleFinished else { return }
        launchAdCycleFinished = true
        finishLaunchFlowIfNeeded(token: launchFlowToken)
    }

    private func finishLaunchFlowIfNeeded(token: UUID) {
        guard token == launchFlowToken else { return }
        guard launchMinDurationFinished, launchAdCycleFinished else { return }

        withAnimation(.easeOut(duration: 0.2)) {
            showLaunchScreen = false
        }
        if !isSplashAdVisible {
            BackgroundAudioManager.shared.resume()
        }
        presentSanXiuBannerIfNeeded()
    }

    private func presentSanXiuBannerIfNeeded() {
        guard L.isChineseLanguage else { return }
        guard membership.canShowSanXiuGiftEntry else { return }
        guard !membership.isPremiumUnlocked else { return }
        guard !showSanXiuGiftSheet else { return }

        let todayKey = currentDayKey()
        if UserDefaults.standard.string(forKey: sanXiuBannerShownDayKey) == todayKey {
            return
        }
        UserDefaults.standard.set(todayKey, forKey: sanXiuBannerShownDayKey)

        withAnimation(.spring(response: 0.32, dampingFraction: 0.88)) {
            showSanXiuBanner = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 6.0) {
            withAnimation(.easeOut(duration: 0.2)) {
                showSanXiuBanner = false
            }
        }
    }

    private func currentDayKey() -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar.current
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    private func triggerLaunchReportIfNeeded() {
        guard !didReportLaunch else { return }
        guard !isWaitingForInitialAuthorization else { return }

        let healthManager = HealthDataManager.shared
        if healthManager.hasCompletedInitialAuthorizationFlow {
            reportLaunch()
            return
        }

        isWaitingForInitialAuthorization = true
        healthManager.requestInitialAuthorizationIfNeeded { _ in
            isWaitingForInitialAuthorization = false
            reportLaunch()
        }
    }

    private func reportLaunch() {
        guard !didReportLaunch else { return }
        didReportLaunch = true
        AnalyticsTracker.shared.reportAppLaunch()
    }

    @ViewBuilder
    private var mainWindowOverlay: some View {
        if state.phoneGachaScanning {
            PhoneGachaScanningOverlay()
        }

        if state.phoneGachaResultID != nil {
            PhoneGachaResultOverlay()
        }

        if state.phoneManualAwakeningManualID != nil {
            PhoneManualAwakeningOverlay()
        }

        if state.phoneBattleActive {
            PhoneBattleOverlay()
        }

        if state.phoneJourneyEventAnimation != nil {
            PhoneJourneyEventAnimationOverlay()
        }

        if state.phoneInnerDemonState != nil {
            PhoneInnerDemonOverlay()
        }

        if state.phoneResultTitle != nil {
            PhoneTaskResultOverlay()
        }

        if !state.floatTexts.isEmpty {
            PhoneFloatingTextView(items: state.floatTexts)
        }

        if state.phoneTribConfirmShowing {
            PhoneTribulationConfirmOverlay()
        }

        if state.phoneSummaryShowing {
            PhoneReincarnationSummaryOverlay()
        }

        if let selectedSpiritRoot {
            PhoneSpiritRootInfoOverlay(
                spiritRoot: selectedSpiritRoot,
                onDismiss: {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        self.selectedSpiritRoot = nil
                    }
                }
            )
        }

        if showTitlePicker {
            ProfileTitlePickerOverlay(isPresented: $showTitlePicker)
                .transition(.opacity)
                .zIndex(92)
        }

        if let manualPavilionDialog {
            PhoneManualPavilionDialogOverlay(
                payload: manualPavilionDialog,
                onDismiss: {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        self.manualPavilionDialog = nil
                    }
                }
            )
        }

        if showMembershipPaywall {
            MembershipPaywallView(
                isPresented: $showMembershipPaywall,
                onUnlocked: {
                    state.resumeBlockedPhoneBreakthroughIfNeeded()
                },
                onShowSanXiuGift: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showSanXiuGiftSheet = true
                    }
                }
            )
            .transition(.opacity)
        }

        if showSanXiuBanner {
            SanXiuGiftBanner(
                onTap: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showSanXiuBanner = false
                        showSanXiuGiftSheet = true
                    }
                },
                onClose: {
                    withAnimation(.easeOut(duration: 0.2)) {
                        showSanXiuBanner = false
                    }
                }
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 84)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .zIndex(90)
        }

        if showSanXiuGiftSheet {
            SanXiuGiftSheet(
                isPresented: $showSanXiuGiftSheet,
                onPurchaseFailed: {
                    state.showToast(L.text("sanxiu.toast.failed"))
                }
            )
            .transition(.opacity)
            .zIndex(95)
        }

        if let conflict = state.gameplaySyncConflict {
            PhoneGameplaySyncConflictOverlay(
                conflict: conflict,
                isConnectionReachable: state.syncConflictConnectionReachable,
                onSelectSide: { side in
                    state.selectGameplaySyncConflictSide(side)
                },
                onConfirmSelection: {
                    state.confirmGameplaySyncConflictSelection()
                }
            )
            .transition(.opacity)
        }

        if let toast = state.toastMessage {
            PhoneToastView(message: toast)
        }

        if showLaunchScreen {
            AppLaunchSplashView()
                .transition(.opacity)
                .zIndex(200)
        }
    }
}

private struct AppLaunchSplashView: View {
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                Color.white
                    .ignoresSafeArea()

                Image("logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: min(geo.size.width * 0.57, 252))
                    .padding(.bottom, max(geo.safeAreaInsets.bottom + 52, 72))
            }
        }
        .ignoresSafeArea()
    }
}

private struct SanXiuGiftBanner: View {
    let onTap: () -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onTap) {
                HStack(spacing: 8) {
                    Image(systemName: "gift.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text(L.text("sanxiu.banner.cta"))
                        .font(.system(size: 12, weight: .semibold))
                        .multilineTextAlignment(.leading)
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white.opacity(0.72))
                    .frame(width: 24, height: 24)
                    .background(Color.black.opacity(0.25))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "#164E63"), Color(hex: "#1E3A8A")],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.15), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.22), radius: 12, x: 0, y: 8)
    }
}

private struct SanXiuGiftSheet: View {
    @Binding var isPresented: Bool
    let onPurchaseFailed: () -> Void
    @State private var membership = MembershipManager.shared
    @State private var isPurchasing = false
    @State private var statusMessage: String?

    var body: some View {
        ZStack {
            Color.black.opacity(0.7)
                .ignoresSafeArea()
                .onTapGesture {
                    isPresented = false
                }

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L.text("sanxiu.sheet.title"))
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white)
                        Text(L.text("sanxiu.sheet.subtitle"))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.white.opacity(0.74))
                    }
                    Spacer()
                    Button {
                        isPresented = false
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white.opacity(0.72))
                            .frame(width: 24, height: 24)
                            .background(Color.white.opacity(0.08))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(L.text("sanxiu.sheet.item1"))
                    Text(L.text("sanxiu.sheet.item2"))
                    Text(L.text("sanxiu.sheet.item3"))
                    Text(L.text("sanxiu.sheet.item4"))
                }
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.88))

                Text(L.text("sanxiu.sheet.limit"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.white.opacity(0.58))

                Button {
                    handlePurchase()
                } label: {
                    Text(primaryButtonTitle)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(primaryButtonEnabled ? Color(red: 33 / 255, green: 24 / 255, blue: 11 / 255) : .white.opacity(0.52))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            Capsule()
                                .fill(
                                    primaryButtonEnabled
                                    ? AnyShapeStyle(
                                        LinearGradient(
                                            colors: [Color(hex: "#FDE68A"), Color(hex: "#F59E0B")],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    : AnyShapeStyle(Color.white.opacity(0.1))
                                )
                        )
                }
                .buttonStyle(.plain)
                .disabled(!primaryButtonEnabled)

                if isPurchasing {
                    ProgressView()
                        .tint(Color(hex: "#F59E0B"))
                        .frame(maxWidth: .infinity, alignment: .center)
                }

                if let statusMessage {
                    Text(statusMessage)
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.8))
                        .frame(maxWidth: .infinity, alignment: .center)
                }

                Text(L.text("sanxiu.sheet.footnote"))
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.45))
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color(red: 16 / 255, green: 20 / 255, blue: 28 / 255).opacity(0.98))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
            .padding(.horizontal, 20)
        }
    }

    private var primaryButtonEnabled: Bool {
        !membership.sanXiuGiftPurchased && !isPurchasing
    }

    private var primaryButtonTitle: String {
        if membership.sanXiuGiftPurchased {
            return L.text("sanxiu.sheet.purchased")
        }
        let price = membership.displayPriceForSanXiuGift()
        return L.choose(
            zh: "\(price) 开启散修之路",
            zhHant: "\(price) 開啟散修之路",
            ja: "\(price) で散修の道を開く",
            en: "Unlock Rogue Path for \(price)"
        )
    }

    private func handlePurchase() {
        guard primaryButtonEnabled else { return }
        statusMessage = nil
        isPurchasing = true

        Task { @MainActor in
            let success = await membership.purchaseSanXiuGift()
            isPurchasing = false
            if success || membership.sanXiuGiftPurchased {
                isPresented = false
            } else {
                statusMessage = L.text("sanxiu.toast.failed")
                onPurchaseFailed()
            }
        }
    }
}

private enum MainAppTab {
    case home
    case manuals
}


func setupAudioSession() {
    let session = AVAudioSession.sharedInstance()
    do {
        try session.setCategory(
            .playback,
            options: [.mixWithOthers]
        )
        try session.setActive(true)
    } catch {
        print("AudioSession 设置失败:", error)
    }
}


final class BackgroundAudioManager {
    static let shared = BackgroundAudioManager()
    
    private var player: AVAudioPlayer?
    private let userDefaultsKey = "backgroundMusicEnabled"
    private(set) var isEnabled: Bool
    
    private init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: userDefaultsKey) == nil {
            // 首次默认开启背景音乐
            isEnabled = true
            defaults.set(true, forKey: userDefaultsKey)
        } else {
            isEnabled = defaults.bool(forKey: userDefaultsKey)
        }
    }
    
    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: userDefaultsKey)
        
        if enabled {
            // 如果还没有播放器则重新创建循环，否则恢复播放
            if player == nil {
                playLoop()
            } else {
                resume()
            }
        } else {
            stop()
        }
    }
    
    func playLoop() {
        guard isEnabled else { return }
        
        guard let url = Bundle.main.url(forResource: "background", withExtension: "mp3") else {
            return
        }
        
        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.numberOfLoops = -1
            player?.volume = 0.4
            player?.prepareToPlay()
            player?.play()
        } catch {
            print("背景音播放失败:", error)
        }
    }
    
    func resume() {
        guard isEnabled else { return }
        
        // 如果因为某些原因播放器被释放了，重新创建循环
        if player == nil {
            playLoop()
            return
        }
        player?.play()
    }

    func pause() {
        guard isEnabled else { return }
        player?.pause()
    }
    
    func stop() {
        player?.stop()
    }
}
