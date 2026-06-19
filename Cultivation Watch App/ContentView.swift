//
//  ContentView.swift
//  Cultivation Watch App
//
//  Created by Anting Li on 2026/1/7.
//

import SwiftUI
import UserNotifications
import AVFoundation

struct ContentView: View {
    @State private var game = CultivationState()
    @Environment(\.scenePhase) private var scenePhase
    @State private var showMembershipPaywall = false
    @State private var didReportLaunch = false
    @State private var didStartInitialAuthorizationFlow = false
    @State private var isWaitingForInitialAuthorization = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            if let modal = game.modal {
                ModalView(modal: modal, game: game)
            } else {
                switch game.phase {
                case .start:
                    StartView(game: game)
                case .scanning:
                    ScanningView(game: game)
                case .gachaSuccess(let root):
                    GachaResultView(game: game, root: root, isFail: false)
                case .fail(let root):
                    GachaResultView(game: game, root: root, isFail: true)
                case .game:
                    GameView(
                        game: game,
                        onShowMembershipPaywall: {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                showMembershipPaywall = true
                            }
                        }
                    )
                case .breakthrough:
                    BreakthroughView(game: game)
                case .end:
                    EndView(
                        game: game,
                        onShowMembershipPaywall: {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                showMembershipPaywall = true
                            }
                        }
                    )
                case .tribulation(let isSuccess):
                    TribulationView(game: game, isSuccess: isSuccess)
                case .summary(let isSuccess):
                    ReincarnationSummaryView(game: game, isSuccess: isSuccess)
                case .waitingForPunch:
                    WaitMotionView(game: game)
                case .waitingForSlash:
                    WaitMotionView(game: game)
                case .cloudTravelResult(let item, let reward):
                    CloudTravelResultView(game: game, item: item, reward: reward)
                }
            }

            FloatingTextView(items: game.floatTexts)

            if let clip = game.journeyEventAnimation {
                WatchJourneyEventAnimationOverlay(clip: clip) {
                    game.finishJourneyEventAnimation()
                }
            }

            if let innerDemonState = game.innerDemonState {
                WatchInnerDemonOverlay(game: game, state: innerDemonState)
                    .transition(.opacity)
            }
        }
        .overlay {
            if showMembershipPaywall {
                WatchMembershipPaywallView(
                    isPresented: $showMembershipPaywall,
                    onUnlocked: {
                        game.resumeBlockedBreakthroughIfNeeded()
                        game.handleMembershipEntitlementChanged()
                    }
                )
                    .transition(.opacity)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .watchMembershipUnlockedChanged)) { notification in
            let unlocked = notification.userInfo?["unlocked"] as? Bool ?? false
            if unlocked {
                game.resumeBlockedBreakthroughIfNeeded()
            }
            game.handleMembershipEntitlementChanged()
        }
        .onAppear {
            WatchSyncManager.shared.updateWatchAppForeground(true)
            startInitialAuthorizationFlowIfNeeded()
        }
        .onChange(of: scenePhase) { old, new in
            WatchSyncManager.shared.updateWatchAppForeground(new == .active)
            if old != .active && new == .active {
                game.checkNewDay()
                game.updateExtraRefreshesFromHealthData()
                startInitialAuthorizationFlowIfNeeded()
                triggerLaunchReportIfNeeded()
            }
        }
    }

    private func startInitialAuthorizationFlowIfNeeded() {
        let healthManager = HealthKitManager.shared
        guard !healthManager.hasCompletedInitialAuthorizationFlow else { return }
        guard !didStartInitialAuthorizationFlow else { return }

        didStartInitialAuthorizationFlow = true
        isWaitingForInitialAuthorization = true

        let group = DispatchGroup()
        var healthAuthorized = false

        group.enter()
        healthManager.requestAuthorizationIfNeeded { success in
            healthAuthorized = success
            group.leave()
        }

        group.enter()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound]) { _, _ in
                    group.leave()
                }
        }

        group.notify(queue: .main) {
            healthManager.markInitialAuthorizationFlowCompleted()
            isWaitingForInitialAuthorization = false
            if healthAuthorized {
                game.updateExtraRefreshesFromHealthData()
            }
            triggerLaunchReportIfNeeded()
        }
    }

    private func triggerLaunchReportIfNeeded() {
        guard !didReportLaunch else { return }
        guard !isWaitingForInitialAuthorization else { return }
        reportLaunch()
    }

    private func reportLaunch() {
        guard !didReportLaunch else { return }
        didReportLaunch = true
        WatchAnalyticsTracker.shared.reportWatchLaunch()
    }
}

private struct WatchJourneyEventAnimationOverlay: View {
    let clip: JourneyEventAnimationClip
    let onFinished: () -> Void

    var body: some View {
        WatchJourneyEventSequencePlayer(clip: clip, onFinished: onFinished)
            .ignoresSafeArea()
            .transition(.opacity)
    }
}

private struct WatchInnerDemonOverlay: View {
    let game: CultivationState
    let state: InnerDemonOverlayState

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: "#160713"),
                    Color(hex: "#05060B"),
                    Color(hex: "#241006")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            if let sequenceClip {
                WatchInnerDemonSequenceBackground(
                    clip: sequenceClip,
                    loop: false,
                    onFinished: {
                        if state.phase == .intro {
                            game.finishWatchInnerDemonIntro()
                        } else if state.phase == .branch {
                            game.finishWatchInnerDemonBranch()
                        }
                    }
                )
                .id(sequencePlaybackID(for: sequenceClip))
                .ignoresSafeArea()
                .opacity(0.86)
            }

            Circle()
                .fill(Color(hex: "#F5D06A").opacity(0.18))
                .frame(width: 96, height: 96)
                .blur(radius: 22)
                .offset(x: 48, y: -56)

            Circle()
                .fill(Color(hex: "#7F1D1D").opacity(0.22))
                .frame(width: 120, height: 120)
                .blur(radius: 26)
                .offset(x: -52, y: 62)

            content
        }
        .ignoresSafeArea()
    }

    private var sequenceClip: JourneyEventAnimationClip? {
        let suffix: String
        switch state.phase {
        case .intro, .question, .persisting:
            suffix = "scene"
        case .branch, .result:
            guard let choice = state.choice else { return nil }
            suffix = choice == .reject ? "reject" : "accept"
        }
        return JourneyEventAnimationClip(folderName: "\(state.event.id)-\(suffix)")
    }

    private func sequencePlaybackID(for clip: JourneyEventAnimationClip) -> String {
        switch state.phase {
        case .branch, .result:
            return "\(clip.folderName)-\(state.choice?.rawValue ?? "none")"
        case .intro, .question, .persisting:
            return "\(clip.folderName)-scene"
        }
    }

    @ViewBuilder
    private var content: some View {
        switch state.phase {
        case .intro:
            introTitleView
        case .question:
            questionView
        case .persisting:
            persistingView
        case .branch:
            EmptyView()
        case .result:
            resultView
        }
    }

    private var introTitleView: some View {
        VStack(spacing: 5) {
            Text("⚠️ 心魔来袭")
                .font(.system(size: 9, weight: .heavy))
                .foregroundColor(Color(hex: "#D580FF"))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.56))
                        .overlay(Capsule().stroke(Color(hex: "#B400FF").opacity(0.22), lineWidth: 0.8))
                )

            Spacer(minLength: 0)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
    }

    private var questionView: some View {
        VStack(spacing: 5) {
            Text("⚠️ 心魔来袭")
                .font(.system(size: 9, weight: .heavy))
                .foregroundColor(Color(hex: "#D580FF"))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.56))
                        .overlay(Capsule().stroke(Color(hex: "#B400FF").opacity(0.22), lineWidth: 0.8))
                )

            Spacer(minLength: 0)

            Text(state.event.title)
                .font(.system(size: 13, weight: .heavy, design: .serif))
                .foregroundColor(.white)
                .lineLimit(1)
                .shadow(color: .black.opacity(0.9), radius: 3)

            WatchInnerDemonGesturePrompt()
                .frame(width: 52, height: 58)
                .contentShape(Rectangle())
                .onTapGesture {
                    guard !state.isMirror else { return }
                    game.chooseWatchInnerDemon(.reject)
                }

            Text("抬手拒绝")
                .font(.system(size: 10, weight: .heavy))
                .foregroundColor(Color(hex: "#F5C842"))
                .shadow(color: Color(hex: "#F5C842").opacity(0.8), radius: 5)

            if state.isMirror {
                Text("手机端进行中")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundColor(.white.opacity(0.42))
            } else {
                Button {
                    game.chooseWatchInnerDemon(.accept)
                } label: {
                    Text(state.event.acceptText)
                        .font(.system(size: 9, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.58)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color(hex: "#3B0808").opacity(0.76))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(Color(hex: "#B40000").opacity(0.50), lineWidth: 0.8)
                        )
                )
                .foregroundColor(Color(hex: "#FF8A8A").opacity(0.92))
                .padding(.horizontal, 12)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
    }

    private var persistingView: some View {
        let remaining = max(0, state.remainingSeconds ?? 0)
        return VStack(spacing: 5) {
            WatchInnerDemonCountdownRing(remaining: remaining)
                .frame(width: 66, height: 66)

            Text("道心坚守中……")
                .font(.system(size: 12, weight: .heavy, design: .serif))
                .foregroundColor(Color(hex: "#F5D06A"))
            Text("「道心如磐，魔奈我何！」")
                .font(.system(size: 9, weight: .bold, design: .serif))
                .foregroundColor(.white.opacity(0.72))
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            if !state.isMirror {
                Button {
                    game.chooseWatchInnerDemon(.accept)
                } label: {
                    Text(state.event.acceptText)
                        .font(.system(size: 9, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.58)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color(hex: "#3B0808").opacity(0.76))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(Color(hex: "#B40000").opacity(0.50), lineWidth: 0.8)
                        )
                )
                .foregroundColor(Color(hex: "#FF8A8A").opacity(0.92))
                .padding(.horizontal, 12)
            }
        }
        .padding(.horizontal, 8)
        .onDisappear {
            MotionManager.shared.stopInnerDemonHapticLoop()
        }
    }

    private var branchView: some View {
        let choice = state.choice ?? .reject
        let isReject = choice == .reject
        let accent = isReject ? Color(hex: "#F5C842") : Color(hex: "#FF4444")

        return ZStack {
            RadialGradient(
                colors: [
                    accent.opacity(isReject ? 0.18 : 0.24),
                    Color.black.opacity(0.78)
                ],
                center: .center,
                startRadius: 2,
                endRadius: 108
            )
            .ignoresSafeArea()

            VStack(spacing: 6) {
                Text(isReject ? "✨" : "🔥")
                    .font(.system(size: 36))
                    .shadow(color: accent.opacity(0.9), radius: 12)

                Text(CultivationRulesV2.innerDemonResultTitle(for: choice))
                    .font(.system(size: 14, weight: .black, design: .serif))
                    .foregroundColor(accent)
                    .multilineTextAlignment(.center)
                    .shadow(color: accent.opacity(0.85), radius: 8)

                Text(isReject ? "魔障消散，灵光大放！" : "魔障侵蚀，道心懈怠……")
                    .font(.system(size: 9, weight: .bold, design: .serif))
                    .foregroundColor((isReject ? Color(hex: "#FFE078") : Color(hex: "#FF9696")).opacity(0.80))
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 10)
        }
    }

    private var resultView: some View {
        let choice = state.choice ?? .reject
        let isReject = choice == .reject
        let accent = isReject ? Color(hex: "#F5C842") : Color(hex: "#FF4444")
        let detail = CultivationRulesV2.innerDemonResultDetail(for: state.event, choice: choice)

        return ZStack {
            RadialGradient(
                colors: [
                    accent.opacity(isReject ? 0.14 : 0.20),
                    Color.black.opacity(0.76)
                ],
                center: .center,
                startRadius: 4,
                endRadius: 108
            )
            .ignoresSafeArea()

            VStack(spacing: 6) {
                Text(isReject ? "✨" : "🔥")
                    .font(.system(size: 32))
                    .shadow(color: accent.opacity(0.9), radius: 12)

                Text(CultivationRulesV2.innerDemonResultTitle(for: choice))
                    .font(.system(size: 14, weight: .black, design: .serif))
                    .foregroundColor(accent)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.76)
                    .shadow(color: accent.opacity(0.75), radius: 8)

                Text(isReject ? "心魔消散，道心更坚固" : "道心懈怠，魔障入侵")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(.white.opacity(isReject ? 0.70 : 0.50))
                    .lineLimit(1)
                    .minimumScaleFactor(0.70)

                Text(detail)
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundColor(accent)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.70)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(accent.opacity(isReject ? 0.13 : 0.16))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(accent.opacity(isReject ? 0.34 : 0.30), lineWidth: 0.8)
                            )
                    )

                Button {
                    game.dismissWatchInnerDemonResultNow()
                } label: {
                    Text(isReject ? "继续修炼" : "承担后果")
                        .font(.system(size: 9, weight: .heavy, design: .serif))
                        .foregroundColor(isReject ? accent : .white.opacity(0.62))
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(isReject ? accent.opacity(0.13) : Color.white.opacity(0.07))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .stroke(isReject ? accent.opacity(0.34) : Color.white.opacity(0.14), lineWidth: 0.8)
                                )
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
        }
    }
}

private struct WatchInnerDemonGesturePrompt: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color(hex: "#F5C842").opacity(0.38), lineWidth: 1)
                .frame(width: 42, height: 42)
                .scaleEffect(animate ? 1.18 : 0.78)
                .opacity(animate ? 0.05 : 0.86)
                .animation(.easeOut(duration: 1.5).repeatForever(autoreverses: false), value: animate)

            pushHandImage
                .frame(width: 42, height: 42)
                .offset(x: animate ? -3 : 4)
                .scaleEffect(animate ? 1.03 : 0.95)
                .shadow(color: Color(hex: "#F5C842").opacity(0.62), radius: 5)
                .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: animate)
        }
        .onAppear { animate = true }
    }

    @ViewBuilder
    private var pushHandImage: some View {
        if let image = UIImage(named: "inner_demon_push_hand") {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        } else if let url = Bundle.main.url(forResource: "inner_demon_push_hand", withExtension: "png"),
                  let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        } else {
            Image(systemName: "hand.raised.fill")
                .resizable()
                .scaledToFit()
                .foregroundColor(Color(hex: "#F5C842"))
        }
    }
}

private struct WatchInnerDemonCountdownRing: View {
    let remaining: Int

    private var progress: CGFloat {
        let normalized = CGFloat(3 - max(0, min(3, remaining))) / 3.0
        return max(0.08, min(1.0, normalized))
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.16), lineWidth: 4)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        colors: [Color(hex: "#B400FF"), Color(hex: "#F5C842"), Color(hex: "#B400FF")],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 4, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: Color(hex: "#F5C842").opacity(0.60), radius: 5)

            Text("\(max(0, remaining))")
                .font(.system(size: 24, weight: .black, design: .rounded))
                .foregroundColor(Color(hex: "#F5D06A"))
                .shadow(color: Color(hex: "#F5D06A").opacity(0.75), radius: 7)
        }
    }
}

private struct WatchInnerDemonSequenceBackground: View {
    let clip: JourneyEventAnimationClip
    let loop: Bool
    let onFinished: () -> Void

    @State private var frameURLs: [URL] = []
    @State private var startDate = Date()
    @State private var player: AVAudioPlayer?
    @State private var finishWorkItem: DispatchWorkItem?
    @State private var didFinish = false

    private let fallbackDuration: Double = 3.2
    private let fallbackFPS: Double = 15.0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / fallbackFPS)) { context in
            if let frameURL = currentFrameURL(at: context.date),
               let image = UIImage(contentsOfFile: frameURL.path) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            } else {
                Color.black
            }
        }
        .ignoresSafeArea()
        .onAppear(perform: startPlayback)
        .onDisappear(perform: tearDownPlayback)
    }

    private func currentFrameURL(at date: Date) -> URL? {
        guard !frameURLs.isEmpty else { return nil }
        let elapsed = max(0, date.timeIntervalSince(startDate))
        let totalDuration = max(playbackDuration, 0.01)
        let progress: Double
        if loop {
            progress = elapsed.truncatingRemainder(dividingBy: totalDuration) / totalDuration
        } else {
            progress = min(elapsed / totalDuration, 0.9999)
        }
        let index = min(frameURLs.count - 1, Int(progress * Double(frameURLs.count)))
        return frameURLs[index]
    }

    private var playbackDuration: Double {
        max(player?.duration ?? 0, inferredDurationFromFrames)
    }

    private var inferredDurationFromFrames: Double {
        max(Double(frameURLs.count) / fallbackFPS, fallbackDuration)
    }

    private func startPlayback() {
        frameURLs = JourneyEventAnimationResolver.frameURLs(for: clip)
        startDate = Date()
        setupAudio()
        if !loop {
            scheduleFinish(after: playbackDuration)
        }
    }

    private func setupAudio() {
        guard let url = JourneyEventAnimationResolver.audioURL(for: clip) else { return }
        player?.stop()
        player = try? AVAudioPlayer(contentsOf: url)
        player?.numberOfLoops = loop ? -1 : 0
        player?.volume = 1.0
        player?.prepareToPlay()
        player?.play()
    }

    private func scheduleFinish(after duration: Double) {
        finishWorkItem?.cancel()
        let item = DispatchWorkItem { finishIfNeeded() }
        finishWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0.2, duration), execute: item)
    }

    private func finishIfNeeded() {
        guard !didFinish else { return }
        didFinish = true
        tearDownPlayback()
        onFinished()
    }

    private func tearDownPlayback() {
        finishWorkItem?.cancel()
        finishWorkItem = nil
        player?.stop()
        player = nil
    }
}

private struct WatchJourneyEventSequencePlayer: View {
    let clip: JourneyEventAnimationClip
    let onFinished: () -> Void

    @State private var frameURLs: [URL] = []
    @State private var startDate = Date()
    @State private var player: AVAudioPlayer?
    @State private var finishWorkItem: DispatchWorkItem?
    @State private var didFinish = false

    private let fallbackDuration: Double = 3.2
    private let fallbackFPS: Double = 24.0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            TimelineView(.animation(minimumInterval: 1.0 / fallbackFPS)) { context in
                if let frameURL = currentFrameURL(at: context.date),
                   let image = UIImage(contentsOfFile: frameURL.path) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                } else {
                    Color.black
                }
            }
            .ignoresSafeArea()
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: finishIfNeeded)
        .onAppear(perform: startPlayback)
        .onDisappear(perform: tearDownPlayback)
    }

    private func currentFrameURL(at date: Date) -> URL? {
        guard !frameURLs.isEmpty else { return nil }
        let elapsed = max(0, date.timeIntervalSince(startDate))
        let totalDuration = max(playbackDuration, 0.01)
        let normalized = min(elapsed / totalDuration, 0.9999)
        let index = min(frameURLs.count - 1, Int(normalized * Double(frameURLs.count)))
        return frameURLs[index]
    }

    private var playbackDuration: Double {
        max(player?.duration ?? 0, inferredDurationFromFrames)
    }

    private var inferredDurationFromFrames: Double {
        max(Double(frameURLs.count) / fallbackFPS, fallbackDuration)
    }

    private func startPlayback() {
        frameURLs = JourneyEventAnimationResolver.frameURLs(for: clip)
        startDate = Date()
        setupAudio()
        scheduleFinish(after: playbackDuration)
    }

    private func setupAudio() {
        guard let url = JourneyEventAnimationResolver.audioURL(for: clip) else { return }
        player?.stop()
        player = try? AVAudioPlayer(contentsOf: url)
        player?.numberOfLoops = 0
        player?.volume = 1.0
        player?.prepareToPlay()
        player?.play()
    }

    private func scheduleFinish(after duration: Double) {
        finishWorkItem?.cancel()
        let item = DispatchWorkItem { finishIfNeeded() }
        finishWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0.2, duration), execute: item)
    }

    private func finishIfNeeded() {
        guard !didFinish else { return }
        didFinish = true
        onFinished()
    }

    private func tearDownPlayback() {
        finishWorkItem?.cancel()
        finishWorkItem = nil
        player?.stop()
        player = nil
    }
}

struct StartView: View {
    @Bindable var game: CultivationState
    
    var body: some View {
        VStack(spacing: 12) {
            Text(L.text("watch.app_name"))
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(.white)
            Text(L.format("watch.reincarnation", "\(game.ascensionCount + 1)"))
                .font(.footnote)
                .foregroundColor(.gray)
            Button {
                game.startGacha()
            } label: {
                Text(L.text("gacha.start"))
                    .font(.headline)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(Color.white)
                    .foregroundColor(.black)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}

struct ScanningView: View {
    @Bindable var game: CultivationState
    let videoSize = CGSize(width: 480, height: 600)

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = width * videoSize.height / videoSize.width

            ZStack {
                Spacer(minLength: 0)

                VideoBackground(name: "scanning")
                    .frame(width: width, height: height)
                    .clipped()
                
                Spacer(minLength: 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
    }
}

struct GachaResultView: View {
    @Bindable var game: CultivationState
    let root: SpiritRoot
    let isFail: Bool
    
    var body: some View {
        VStack(spacing: 6) {
            Text(L.text("spirit_root.detected"))
                .font(.footnote)
                .foregroundColor(.gray)
            Text(root.name)
                .font(.system(size: 32, weight: .bold))
                .foregroundColor(root.color)
            Text(root.desc)
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.8))
                .padding(.bottom, 8)
            Button {
                if isFail {
                    game.restartFromFail()
                } else {
                    game.startCultivation()
                }
            } label: {
                Text(isFail ? L.text("gacha.reincarnate") : L.text("gacha.enter_path"))
                    .font(.headline)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(isFail ? Color.gray : Color.white.opacity(0.2))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}

struct GameView: View {
    @Bindable var game: CultivationState
    var onShowMembershipPaywall: () -> Void = {}
    @State private var membership = WatchMembershipManager.shared

    var body: some View {
        ZStack {
            GeometryReader { proxy in
                let size = min(proxy.size.width, proxy.size.height)
                
                ZStack {
                    VideoBackground(name: game.currentRealm.id)
                    // 最外层进度圈，尽量贴近表盘边缘
                    BezelRingView(
                        progress: game.isBreakingThrough ? 1.0 : CGFloat(game.qi) / CGFloat(game.currentRealm.maxQi),
                        color: game.currentRealm.color
                    )
                    .frame(width: size, height: size)
                    
                    // 圈内内容
                    VStack(spacing: 6) {
                        // 顶部：灵根名称 + 境界名称（整体靠上，避开中间特效）
                        VStack(spacing: 2) {
                            if let activeTitle = membership.activeTitle {
                                WatchTitleBadge(title: activeTitle.displayName)
                                    .padding(.bottom, 1)
                            }

                            HStack(spacing: 4) {
                                WatchSpiritRootOrb(
                                    color: game.root?.color ?? .white,
                                    isPremiumUnlocked: membership.isPremiumUnlocked
                                )

                                WatchOutlinedText(
                                    game.root?.name ?? L.text("watch.os"),
                                    font: .system(size: 11, weight: .bold),
                                    fill: (game.root?.color ?? .white).opacity(0.88)
                                )
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(
                                ZStack {
                                    if membership.isPremiumUnlocked {
                                        Capsule()
                                            .stroke((game.root?.color ?? .white).opacity(0.96), lineWidth: 2.2)
                                            .blur(radius: 6)
                                            .opacity(0.92)
                                            .padding(-1)
                                    }

                                    Capsule()
                                        .fill(Color.black.opacity(0.16))
                                }
                            )
                            .overlay(
                                Capsule()
                                    .stroke((game.root?.color ?? .white).opacity(membership.isPremiumUnlocked ? 0.72 : 0.34), lineWidth: membership.isPremiumUnlocked ? 1.0 : 0.8)
                            )
                            
                            WatchOutlinedText(
                                game.isBreakingThrough ? L.text("watch.breakthrough") : game.currentRealm.name,
                                font: .system(size: 18, weight: .bold),
                                fill: game.isBreakingThrough ? Color(hex: "#FCD34D") : game.currentRealm.color
                            )
                        }
                        .padding(.top, 4)
                        
                        Spacer()

                        // 底部：灵力进度与数值整体下移，远离画面中央亮区
                        if !game.isBreakingThrough {
                            VStack(spacing: 2) {
                                WatchOutlinedText(
                                    L.text("watch.qi_progress"),
                                    font: .system(size: 10),
                                    fill: .gray
                                )
                                WatchOutlinedText(
                                    "\(game.qi) / \(game.currentRealm.maxQi)",
                                    font: .system(size: 13, weight: .regular, design: .monospaced),
                                    fill: .white
                                )
                            }
                            .padding(.bottom, game.activeStatusEffects.isEmpty ? 4 : 6)
                        } else {
                            WatchOutlinedText(
                                L.text("watch.defy_fate"),
                                font: .system(size: 10),
                                fill: .gray
                            )
                                .padding(.bottom, 4)
                        }

                        if !game.activeStatusEffects.isEmpty {
                            WatchStatusEffectStrip(effects: game.activeStatusEffects)
                                .padding(.bottom, 1)
                        }

                        // 底部：当前任务按钮（在圈内，靠近最下方）
                        if game.isBreakthroughBlockedByMembership {
                            WatchBlockedBreakthroughButton(onShowPaywall: onShowMembershipPaywall)
                        } else if game.currentTask != nil {
                            Button {
                                game.executeTask()
                            } label: {
                                HStack(alignment: .center, spacing: 8) {
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 16, weight: .medium))
                                        .foregroundColor(.white)
                                    
                                    VStack(alignment: .leading, spacing: 0) {
                                        Text("修行")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundColor(.white)
                                        Text(L.format("task.remaining", "\(game.totalTasksRemaining)"))
                                            .font(.system(size: 8))
                                            .foregroundColor(.white.opacity(0.7))
                                    }
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(
                                    Capsule()
                                        .fill(taskBackground(for: .cloudTravel))
                                )
                            }
                            .buttonStyle(.plain)
                            .opacity(game.canTapTask ? 1.0 : 0.4)
                            .disabled(!game.canTapTask)
                        }
                    }
                    .frame(width: size, height: size)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
        .ignoresSafeArea()
    }
}

private struct WatchTitleBadge: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 8, weight: .bold))
            .foregroundColor(Color(hex: "#FDE68A"))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                Capsule()
                    .fill(Color.black.opacity(0.58))
                    .overlay(
                        Capsule()
                            .stroke(Color(hex: "#F59E0B").opacity(0.55), lineWidth: 0.8)
                    )
            )
    }
}

private struct WatchSpiritRootOrb: View {
    let color: Color
    let isPremiumUnlocked: Bool

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 5, height: 5)
            .frame(width: 10, height: 10)
    }
}

private struct WatchBlockedBreakthroughButton: View {
    var onShowPaywall: () -> Void = {}

    var body: some View {
        VStack(spacing: 4) {
            Text(L.text("home.breakthrough_blocked_hint"))
                .font(.system(size: 8))
                .foregroundColor(.orange.opacity(0.8))
                .multilineTextAlignment(.center)
                .lineLimit(2)

            Button {
                onShowPaywall()
            } label: {
                HStack(alignment: .center, spacing: 6) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Color(hex: "#FCD34D"))

                    Text(L.text("home.breakthrough_blocked"))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#3F1D0B"), Color(hex: "#7C2D12")],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .overlay(
                            Capsule()
                                .stroke(Color(hex: "#F59E0B").opacity(0.48), lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)
        }
    }
}

private func iconName(for type: TaskType) -> String {
    switch type {
    case .fightPunch:
        return "hand.raised.fingers.spread"
    case .fightSlash:
        return "shield.lefthalf.filled"
    case .cloudTravel:
        return "cloud.fill"
    case .storyEvent:
        return "sparkles"
    case .srEvent:
        return "aqi.medium"
    case .ssrEvent:
        return "sparkles.rectangle.stack.fill"
    case .innerDemonEvent:
        return "flame.circle.fill"
    }
}

private func taskBackground(for type: TaskType) -> LinearGradient {
    switch type {
    case .cloudTravel:
        return LinearGradient(colors: [Color(hex: "#4C1D95"), Color(hex: "#6366F1")], startPoint: .leading, endPoint: .trailing)
    case .ssrEvent:
        return LinearGradient(colors: [Color(hex: "#7C2D12"), Color(hex: "#F59E0B")], startPoint: .leading, endPoint: .trailing)
    case .srEvent:
        return LinearGradient(colors: [Color(hex: "#1E1B4B"), Color(hex: "#312E81")], startPoint: .leading, endPoint: .trailing)
    case .innerDemonEvent:
        return LinearGradient(colors: [Color(hex: "#2A0F18"), Color(hex: "#7F1D1D")], startPoint: .leading, endPoint: .trailing)
    default:
        return LinearGradient(colors: [Color(hex: "#17222A"), Color(hex: "#17222A")], startPoint: .leading, endPoint: .trailing)
    }
}

private struct WatchStatusEffectStrip: View {
    let effects: [StatusEffectState]

    private var visibleEffects: [StatusEffectState] {
        Array(effects.prefix(4))
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(visibleEffects) { effect in
                watchStatusEffectIcon(for: effect.kind)
                    .overlay(alignment: .bottomTrailing) {
                        Text("\(effect.remainingTurns)")
                            .font(.system(size: 7, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 3)
                            .padding(.vertical, 1)
                            .background(
                                Capsule()
                                    .fill(Color.black.opacity(0.78))
                            )
                            .offset(x: 3, y: 3)
                    }
            }
        }
    }

    @ViewBuilder
    private func watchStatusEffectIcon(for kind: StatusEffectKind) -> some View {
        if let image = UIImage(named: kind.iconResourceName) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 20, height: 20)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        } else if let url = Bundle.main.url(forResource: kind.iconResourceName, withExtension: "png"),
                  let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 20, height: 20)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        } else {
            Image(systemName: kind.symbolName)
                .resizable()
                .scaledToFit()
                .foregroundColor(Color(hex: kind.accentHex))
                .padding(3)
                .frame(width: 20, height: 20)
                .background(Color.black.opacity(0.22))
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
    }
}

private struct WatchOutlinedText: View {
    let text: String
    let font: Font
    let fill: Color

    init(_ text: String, font: Font, fill: Color) {
        self.text = text
        self.font = font
        self.fill = fill
    }

    var body: some View {
        ZStack {
            outlineLayer(offsetX: -0.7, offsetY: 0)
            outlineLayer(offsetX: 0.7, offsetY: 0)
            outlineLayer(offsetX: 0, offsetY: -0.7)
            outlineLayer(offsetX: 0, offsetY: 0.7)
            outlineLayer(offsetX: -0.6, offsetY: -0.6)
            outlineLayer(offsetX: 0.6, offsetY: -0.6)
            outlineLayer(offsetX: -0.6, offsetY: 0.6)
            outlineLayer(offsetX: 0.6, offsetY: 0.6)

            Text(text)
                .font(font)
                .foregroundColor(fill)
                .multilineTextAlignment(.center)
        }
    }

    private func outlineLayer(offsetX: CGFloat, offsetY: CGFloat) -> some View {
        Text(text)
            .font(font)
            .foregroundColor(.black.opacity(0.82))
            .offset(x: offsetX, y: offsetY)
            .multilineTextAlignment(.center)
    }
}

struct BezelRingView: View {
    let progress: CGFloat
    let color: Color
    
    var body: some View {
        ZStack {
            // 背景底环
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: 10)
            
            // 🌟 外发光层（最模糊、最大）
            ringStroke(lineWidth: 14)
                .blur(radius: 12)
                .opacity(0.25)
            
            // 🌟 中层发光
            ringStroke(lineWidth: 10)
                .blur(radius: 6)
                .opacity(0.45)
            
            // 主环（清晰）
            ringStroke(lineWidth: 8)
                .shadow(color: color.opacity(0.7), radius: 6)
        }
        .padding(6)
        .animation(.easeInOut(duration: 0.5), value: progress)
    }
    
    // 抽出来复用，避免写三遍
    private func ringStroke(lineWidth: CGFloat) -> some View {
        Circle()
            .trim(from: 0, to: max(0.0, progress))
            .stroke(
                AngularGradient(
                    gradient: Gradient(colors: [
                        color.opacity(0.7),
                        color,
                        color.opacity(0.9)
                    ]),
                    center: .center
                ),
                style: StrokeStyle(
                    lineWidth: lineWidth,
                    lineCap: .round
                )
            )
            .rotationEffect(.degrees(-90))
    }
}

struct BreakthroughView: View {
    @Bindable var game: CultivationState
    let videoSize = CGSize(width: 480, height: 600)

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = width * videoSize.height / videoSize.width

            ZStack {
                Spacer(minLength: 0)

                SequenceBackground(name: (game.currentRealm.id + "-"))
                    .frame(width: width, height: height)
                    .clipped()
                
                Spacer(minLength: 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
    }
}

struct EndView: View {
    @Bindable var game: CultivationState
    /// 未解锁会员时触发会员弹窗，由上层控制显示
    var onShowMembershipPaywall: () -> Void = {}
    
    var body: some View {
        VStack(spacing: 12) {
            Text(L.text("watch.end.title"))
                .font(.system(size: 28, weight: .bold))
                .foregroundColor(.yellow)
            Text(L.text("watch.end.message"))
                .font(.footnote)
                .foregroundColor(.white.opacity(0.8))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                if WatchMembershipManager.shared.isPremiumUnlocked {
                    game.offerTribulationIfNeeded()
                } else {
                    onShowMembershipPaywall()
                }
            } label: {
                HStack {
                    Text(Bool.random() ? L.text("watch.tribulation.cta1") : L.text("watch.tribulation.cta2"))
                        .font(.headline)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(Color.white)
                        .foregroundColor(.black)
                        .clipShape(Capsule())
                }
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct TribulationView: View {
    @Bindable var game: CultivationState
    let isSuccess: Bool
    let videoSize = CGSize(width: 480, height: 600)
    
    @State private var hasScheduledNextLife = false
    @State private var hasScheduledHaptics = false
    
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = width * videoSize.height / videoSize.width
            
            ZStack {
                Spacer(minLength: 0)
                
                // 根据渡劫结果播放对应的动画
                VideoBackground(name: isSuccess ? "tribulation-success" : "tribulation-fail")
                    .frame(width: width, height: height)
                    .clipped()
                
                Spacer(minLength: 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .onAppear {
            scheduleNextLifeIfNeeded()
            scheduleTribulationHapticsIfNeeded()
        }
    }
    
    /// 渡劫动画时按时间点触发触觉：闪电 (02s, 03s) 用 directionUp，爆炸 (06s) 用连续 notification
    private func scheduleTribulationHapticsIfNeeded() {
        guard !hasScheduledHaptics else { return }
        hasScheduledHaptics = true
        let device = WKInterfaceDevice.current()
        
        // 闪电 00:02
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            device.play(.directionUp)
        }
        // 闪电 00:03
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            device.play(.directionUp)
        }
        // 爆炸 00:06：连续几次 notification
        DispatchQueue.main.asyncAfter(deadline: .now() + 6.0) {
            for i in 0..<4 {
                DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.12) {
                    device.play(.notification)
                }
            }
        }
    }
    
    private func scheduleNextLifeIfNeeded() {
        guard !hasScheduledNextLife else { return }
        hasScheduledNextLife = true
        
        // 根据实际渡劫视频时长，在动画播放完成后再进入结算页
        let duration: TimeInterval = isSuccess ? 18 : 15
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            game.prepareNextReincarnation(isSuccess: isSuccess)
        }
    }
}

struct ReincarnationSummaryView: View {
    @Bindable var game: CultivationState
    let isSuccess: Bool
    
    private var resultTitle: String {
        isSuccess ? L.text("summary.success") : L.text("summary.failure")
    }
    
    private var resultColor: Color {
        isSuccess ? Color.yellow : Color.red
    }
    
    private var failureBonusPercent: Int {
        Int(Double(game.tribulationFailureCount) * 10.0)
    }
    
    var body: some View {
        VStack(spacing: 8) {
            // 本世结局
            Text(resultTitle)
                .font(.system(size: 24, weight: .heavy))
                .foregroundColor(resultColor)
            
            Spacer()
            
            // 万世轮回记录
            VStack(alignment: .leading, spacing: 6) {
                Text(L.format("watch.summary.fail_count", "\(game.tribulationFailureCount)", "\(failureBonusPercent)"))
                    .font(.system(size: 15))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                
                Text(L.format("watch.summary.success_count", "\(game.tribulationSuccessCount)"))
                    .font(.system(size: 15))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            
            Spacer()
            
            Button {
                // 如果 phase 已经是 .start，说明已经在下一世了，不需要再次调用
                if case .start = game.phase {
                    return
                }
                // 数据已经在 prepareNextReincarnation() 中更新了，这里只需要切换 phase
                game.startNextLife()
            } label: {
                Text(L.text("watch.summary.next_life"))
                    .font(.system(size: 14, weight: .bold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                    .background(Color.white)
                    .foregroundColor(.black)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }
}

struct WaitMotionView: View {
    @Bindable var game: CultivationState
    
    @State private var hitScale: CGFloat = 1.0
    @State private var rayAngle: Double = 0
    @State private var rayInnerScale: CGFloat = 0.0
    @State private var rayOuterScale: CGFloat = 0.0
    @State private var rayInnerOpacity: Double = 0.0
    @State private var rayOuterOpacity: Double = 0.0
    @State private var impactScale: CGFloat = 0.3
    @State private var impactOpacity: Double = 0.0
    @State private var shakeOffset: CGSize = .zero
    
    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            
            ZStack {
                Color.black.opacity(0.6).ignoresSafeArea()
                
                if let monster = game.currentMonster {
                    let realm = Realm.all[monster.realmIndex]
                    
                    ZStack {
                        Image(monster.imageName)
                            .resizable()
                            .scaledToFit()
                            .frame(width: side, height: side)
                            .scaleEffect(hitScale)
                            .onChange(of: game.monsterHP) { _, _ in
                                if game.isPunchBattle {
                                    impactScale = 0.3
                                    impactOpacity = 1.0
                                    
                                    withAnimation(.easeOut(duration: 0.07)) {
                                        impactScale = 1.1
                                        impactOpacity = 0.9
                                    }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) {
                                        withAnimation(.easeOut(duration: 0.06)) {
                                            impactScale = 1.2
                                            impactOpacity = 0.5
                                        }
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                                            withAnimation(.easeOut(duration: 0.07)) {
                                                impactScale = 1.3
                                                impactOpacity = 0.0
                                            }
                                        }
                                    }
                                    
                                    let d: CGFloat = 5
                                    withAnimation(.linear(duration: 0.02)) {
                                        shakeOffset = CGSize(width: -d, height: d)
                                    }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
                                        withAnimation(.linear(duration: 0.02)) {
                                            shakeOffset = CGSize(width: d, height: -d)
                                        }
                                    }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
                                        withAnimation(.linear(duration: 0.02)) {
                                            shakeOffset = CGSize(width: -d, height: -d)
                                        }
                                    }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                                        withAnimation(.linear(duration: 0.02)) {
                                            shakeOffset = .zero
                                        }
                                    }
                                } else {
                                    rayAngle = Double.random(in: 0..<360)
                                    
                                    rayInnerScale = 0.0
                                    rayOuterScale = 0.0
                                    rayInnerOpacity = 1.0
                                    rayOuterOpacity = 0.8
                                    
                                    withAnimation(.easeOut(duration: 0.1)) {
                                        rayInnerScale = 1.0
                                    }
                                    
                                    withAnimation(.easeOut(duration: 0.16).delay(0.04)) {
                                        rayOuterScale = 1.4
                                        rayOuterOpacity = 0.0
                                    }
                                    
                                    withAnimation(.easeOut(duration: 0.12).delay(0.08)) {
                                        rayInnerOpacity = 0.0
                                    }
                                }
                                withAnimation(.easeOut(duration: 0.1)) {
                                    hitScale = 1.15
                                }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                    withAnimation(.easeIn(duration: 0.15)) {
                                        hitScale = 1.0
                                    }
                                }
                            }
                        
                        if game.isPunchBattle {
                            ZStack {
                                Circle()
                                    .fill(
                                        RadialGradient(
                                            gradient: Gradient(colors: [
                                                Color.white,
                                                Color.white.opacity(0)
                                            ]),
                                            center: .center,
                                            startRadius: 0,
                                            endRadius: 60
                                        )
                                    )
                                    .frame(width: 96, height: 96)
                                    .shadow(color: .white.opacity(0.4), radius: 15)
                            }
                            .scaleEffect(impactScale)
                            .opacity(impactOpacity)
                        } else {
                            ZStack {
                                Capsule()
                                    .fill(LinearGradient(colors: [.clear, .white, .clear], startPoint: .leading, endPoint: .trailing))
                                    .frame(width: 160, height: 3)
                                    .shadow(color: .white, radius: 5)
                                    .scaleEffect(x: rayInnerScale, y: 1.0, anchor: .center)
                                    .opacity(rayInnerOpacity)
                                Capsule()
                                    .fill(LinearGradient(colors: [.clear, .white.opacity(0.5), .clear], startPoint: .leading, endPoint: .trailing))
                                    .frame(width: 200, height: 12)
                                    .scaleEffect(x: rayOuterScale, y: 1.0, anchor: .center)
                                    .opacity(rayOuterOpacity)
                            }
                            .rotationEffect(.degrees(rayAngle))
                        }
                    }
                    .frame(maxWidth: geo.size.width, maxHeight: geo.size.height, alignment: .center)
                    .offset(shakeOffset)
                    
                    VStack {
                        // 怪物名称竖排居左
                        ForEach(Array(monster.name), id: \.self) { char in
                            Text(String(char))
                                .font(.system(size: 14, weight: .bold, design: .serif))
                                .foregroundColor(realm.color)
                        }
                    }
                    .padding(.trailing, 16)
                    .padding(.top, 30)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)

                    Text(realm.name)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(realm.color.opacity(0.6))
                        .padding(.vertical, 2)
                        .padding(.horizontal, 10)
                        .background(.clear)
                        .clipShape(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .stroke(realm.color, lineWidth: 1.0)
                        )
                        .padding(.top, 10)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    
                    VStack(spacing: 4) {
                        Text(game.isPunchBattle ? L.text("watch.battle.punch") : L.text("watch.battle.slash"))
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                        
                        let progress = game.monsterMaxHP > 0 ? Double(game.monsterHP) / Double(game.monsterMaxHP) : 0
                        
                        ZStack {
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.2))
                                    .frame(width: 120, height: 12)
                                
                                Capsule()
                                    .fill(Color.red)
                                    .frame(width: 120 * progress, height: 12)
                            }
                            Text(L.format("common.hp", "\(game.monsterHP)", "\(game.monsterMaxHP)"))
                                .font(.system(size: 11))
                                .foregroundColor(.white.opacity(0.8))
                        }
                    }
                    .padding(.bottom, 10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
            }
            .ignoresSafeArea()
        }
    }
}

struct CloudTravelResultView: View {
    @Bindable var game: CultivationState
    let item: CloudItem
    let reward: Int
    
    var body: some View {
        VStack(spacing: 6) {
            Text(L.text("watch.cloud.title"))
                .font(.headline)
                .foregroundColor(Color(hex: "#FCD34D"))
            Text(L.format("watch.cloud.content", item.name, item.desc, "\(reward)"))
                .font(.footnote)
                .foregroundColor(.white.opacity(0.8))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                if game.baseTasksRemaining > -game.extraRefreshes {
                    game.baseTasksRemaining -= 1
                }
                game.addQi(amount: reward, isCrit: item.weight <= 20)
            } label: {
                Text(L.text("common.collect"))
                    .font(.headline)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 10)
                    .background(Color(hex: "#FCD34D"))
                    .foregroundColor(.black)
                    .clipShape(Capsule())
                    .fixedSize()
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
    }
}

struct ModalView: View {
    let modal: CultivationState.ModalData
    @Bindable var game: CultivationState
    
    var body: some View {
        ZStack {
            Color.black.opacity(0.9).ignoresSafeArea()

            VStack(spacing: 8) {
                Text(modal.title)
                    .font(.headline)
                    .foregroundColor(modal.highlightColor ?? .white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                
                Text(modal.content)
                    .font(.footnote)
                    .foregroundColor(.white.opacity(0.8))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                
                HStack(spacing: 8) {
                    if !modal.singleButton, let cancel = modal.cancelText {
                        Button {
                            modal.onCancel?()
                            game.modal = nil
                        } label: {
                            Text(cancel)
                                .font(.subheadline)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 8)
                                .background(Color(hex: "#303947"))
                                .foregroundColor(.white)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    
                    Button {
                        modal.onConfirm()
                    } label: {
                        Text(modal.confirmText)
                            .font(.headline)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 8)
                            .background(modal.highlightColor ?? Color.blue)
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .background(Color(hex: "#121722"))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .ignoresSafeArea()
    }
}

struct FloatingTextView: View {
    let items: [(id: UUID, text: String, crit: Bool, isNegative: Bool)]
    
    var body: some View {
        ZStack {
            ForEach(items, id: \.id) { item in
                let index = items.firstIndex(where: { $0.id == item.id }) ?? 0
                
                Text(item.text)
                    .font(.system(size: item.crit ? 22 : 18, weight: .bold))
                    .foregroundColor(item.isNegative ? Color(hex: "#EF4444") : (item.crit ? Color(hex: "#FBBF24") : .white))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.55))
                    )
                    .shadow(color: .black.opacity(0.8), radius: 4, x: 0, y: 2)
                    // 轻微向上偏移，并按索引叠放，避免重叠在中央特效
                    .offset(y: -40 - CGFloat(index) * 24)
                    .opacity(1.0 - Double(index) * 0.12)
            }
        }
    }
}
