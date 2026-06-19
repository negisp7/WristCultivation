//
//  RealmHeroView.swift
//  Cultivation
//
//  Created by Anting Li on 2026/1/12.
//

import SwiftUI
import AVKit

struct RealmHeroView: View {
    let isSnapshot: Bool
    /// 触发会员弹窗，由上层（主页）控制全屏覆盖
    var onShowMembershipPaywall: () -> Void = {}

    @Environment(\.scenePhase) private var scenePhase
    @Environment(CultivationState.self) private var state

    @State private var player = AVQueuePlayer()
    @State private var looper: AVPlayerLooper?
    @State private var showRealmPicker = false
    @State private var tribulationPlayer: AVPlayer?
    @State private var isShowingTribulation = false
    @State private var reviewPromptWorkItem: DispatchWorkItem?

    private let videoSize = CGSize(width: 1176, height: 1764)

    private var snapshotImage: Image {
        Image("\(state.realmID)_cover")
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = width * videoSize.height / videoSize.width

            ZStack(alignment: .bottomLeading) {
                backgroundView(width: width, height: height)
                
                if showRealmPicker {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                showRealmPicker = false
                            }
                        }
                }
                
                VStack(alignment: .leading, spacing: 0) {
                    if showRealmPicker {
                        realmPickerMenu
                            .transition(.opacity.combined(with: .scale(scale: 0.95)))
                            .padding(.bottom, 8)
                    }
                    
                    realmLabel
                }
            }
            .ignoresSafeArea(edges: .all)
        }
        .onAppear {
            handleInitialVideo()
        }
        .onChange(of: state.realmID) { oldID, newID in
            if scenePhase == .active {
                handleRealmChange(from: oldID, to: newID)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            handleScenePhase(phase)
            if phase == .active {
                handleInitialVideo()
            }
        }
        .onChange(of: state.tribulationResult) { _, result in
            if result != nil {
                playTribulationVideo()
            } else {
                stopTribulationVideo()
            }
        }
        .onDisappear {
            cancelPendingReviewPrompt()
        }
    }
}

private extension RealmHeroView {

    func realmIndex(for id: String) -> Int? {
        Realm.all.firstIndex(where: { $0.id == id })
    }

    func handleInitialVideo() {
        let defaults = UserDefaults.standard
        let key = "lastSeenRealmID"
        let currentID = state.realmID

        if
            let lastID = defaults.string(forKey: key),
            let lastIndex = realmIndex(for: lastID),
            let currentIndex = realmIndex(for: currentID),
            currentIndex > lastIndex {
            playTransitionSequence(from: lastID, to: currentID)
        } else {
            loadLoopingVideo(for: currentID)
        }

        defaults.set(currentID, forKey: key)
    }

    func handleRealmChange(from oldID: String?, to newID: String) {
        let defaults = UserDefaults.standard
        let key = "lastSeenRealmID"
        let startID = oldID ?? defaults.string(forKey: key) ?? newID

        if
            let startIndex = realmIndex(for: startID),
            let endIndex = realmIndex(for: newID),
            endIndex > startIndex {
            playTransitionSequence(from: startID, to: newID)
        } else {
            loadLoopingVideo(for: newID)
        }

        defaults.set(newID, forKey: key)
    }
}

private extension RealmHeroView {

    func playTransitionSequence(from fromID: String, to toID: String) {
        guard
            let fromIndex = realmIndex(for: fromID),
            let toIndex = realmIndex(for: toID),
            toIndex > fromIndex
        else {
            state.isPhoneBreakthroughAnimationPlaying = false
            loadLoopingVideo(for: toID)
            return
        }

        state.isPhoneBreakthroughAnimationPlaying = true
        looper?.disableLooping()
        looper = nil

        player.removeAllItems()

        var items: [AVPlayerItem] = []

        for i in fromIndex..<toIndex {
            let r1 = Realm.all[i].id
            let r2 = Realm.all[i + 1].id
            if let url = Bundle.main.url(forResource: "\(r1)-\(r2)", withExtension: "mp4") {
                let item = AVPlayerItem(url: url)
                items.append(item)
                player.insert(item, after: nil)
            }
        }

        guard let lastItem = items.last else {
            state.isPhoneBreakthroughAnimationPlaying = false
            loadLoopingVideo(for: toID)
            return
        }

        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: lastItem,
            queue: .main
        ) { _ in
            state.isPhoneBreakthroughAnimationPlaying = false
            loadLoopingVideo(for: toID)
            scheduleReviewPromptIfNeeded()
        }

        player.play()
    }
}

private extension RealmHeroView {

    func loadLoopingVideo(for realmID: String) {
        guard
            let realm = Realm.by(id: realmID),
            let url = Bundle.main.url(forResource: realm.id, withExtension: "mp4")
        else { return }

        looper?.disableLooping()
        looper = nil

        let item = AVPlayerItem(url: url)
        player.removeAllItems()

        looper = AVPlayerLooper(player: player, templateItem: item)
        player.play()
    }

    func scheduleReviewPromptIfNeeded() {
        guard !isSnapshot else { return }
        guard !MembershipManager.shared.hasRequestedReview else { return }

        reviewPromptWorkItem?.cancel()
        let item = DispatchWorkItem {
            AppReviewGuide.requestNativeReviewIfPossible()
            MembershipManager.shared.markReviewPromptRequested()
        }
        reviewPromptWorkItem = item
        DispatchQueue.main.async(execute: item)
    }

    func cancelPendingReviewPrompt() {
        reviewPromptWorkItem?.cancel()
        reviewPromptWorkItem = nil
    }
}

private extension RealmHeroView {

    @ViewBuilder
    func backgroundView(width: CGFloat, height: CGFloat) -> some View {
        if isSnapshot {
            snapshotImage
                .resizable()
                .scaledToFill()
                .frame(width: width, height: height)
                .clipped()
                .mask(fadeMask)
        } else if isShowingTribulation, let tribulationPlayer = tribulationPlayer {
            // 显示渡劫视频时，优先显示渡劫动画
            VideoPlayer(player: tribulationPlayer)
                .allowsHitTesting(false)
                .frame(width: width, height: height)
                .mask(fadeMask)
        } else {
            // 正常显示境界循环视频或突破动画
            VideoPlayer(player: player)
                .allowsHitTesting(false)
                .frame(width: width, height: height)
                .mask(fadeMask)
        }
    }
}

private extension RealmHeroView {

    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            if isShowingTribulation {
                tribulationPlayer?.play()
            } else {
                player.play()
            }
        case .inactive, .background:
            state.isPhoneBreakthroughAnimationPlaying = false
            cancelPendingReviewPrompt()
            player.pause()
            tribulationPlayer?.pause()
        @unknown default:
            break
        }
    }
    
    // MARK: - 渡劫视频播放
    
    private func playTribulationVideo() {
        guard !isShowingTribulation else { return }
        isShowingTribulation = true
        
        // 暂停正常的境界视频
        player.pause()
        
        // 根据 success / failure 选择对应的渡劫结果视频
        let name: String
        if state.tribulationResult == "success" {
            name = "tribulation-success"
        } else {
            name = "tribulation-fail"
        }
        
        guard let url = Bundle.main.url(forResource: name, withExtension: "mp4") else {
            // 如果视频文件不存在，直接结束
            stopTribulationVideo()
            return
        }
        
        let item = AVPlayerItem(url: url)
        let newPlayer = AVPlayer(playerItem: item)
        tribulationPlayer = newPlayer
        
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { _ in
            // 播放结束后恢复正常的境界视频
            self.stopTribulationVideo()
        }
        
        newPlayer.play()
    }
    
    private func stopTribulationVideo() {
        guard isShowingTribulation else { return }
        isShowingTribulation = false
        tribulationPlayer?.pause()
        tribulationPlayer = nil

        if state.isPhoneInitiatedTribulation {
            state.finishPhoneTribulationAnimation()
        } else if state.isReplayingTribulation {
            state.isReplayingTribulation = false
        } else {
            state.previewNextReincarnation()
        }

        if scenePhase == .active {
            handleInitialVideo()
        }

        state.tribulationResult = nil
    }
}

private extension RealmHeroView {

    var fadeMask: some View {
        LinearGradient(
            gradient: Gradient(stops: [
                .init(color: .white, location: 0.0),
                .init(color: .white, location: 0.66),
                .init(color: .white.opacity(0.3), location: 0.83),
                .init(color: .clear, location: 1.0)
            ]),
            startPoint: .top,
            endPoint: .bottom
        )
    }

    @ViewBuilder
    var realmLabel: some View {
        if let realm = Realm.by(id: state.displayRealmID) {
            HStack(spacing: 6) {
                Text("\(realm.name)  ·  \(realm.desc)")
                    .font(.system(size: 12, weight: .semibold, design: .serif))
                
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .foregroundColor(realm.color)
            .background(Color.black)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(realm.color.opacity(0.5), lineWidth: 0.5)
            )
            .shadow(color: realm.color.opacity(0.4), radius: 3)
            .shadow(color: realm.color.opacity(0.3), radius: 6)
            .shadow(color: realm.color.opacity(0.2), radius: 9)
            .padding(.leading, 20)
            .padding(.bottom, 100)
            .onTapGesture {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    showRealmPicker.toggle()
                }
            }
        }
    }
    
    @ViewBuilder
    var realmPickerMenu: some View {
        if let currentRealm = Realm.by(id: state.displayRealmID),
           let currentIndex = realmIndex(for: state.displayRealmID) {
            let isAllUnlocked = state.displayAscensionCount > 0
            let canReplayTribulationSuccess = state.displayTribSuccessCount > 0
            let canReplayTribulationFailure = state.displayTribFailureCount > 0
            
            VStack(spacing: 0) {
                // 标题
                Text(L.text("home.replay_breakthrough"))
                    .font(.system(size: 10, weight: .medium, design: .serif))
                    .foregroundColor(.white.opacity(0.8))
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                
                Divider()
                    .background(currentRealm.color.opacity(0.2))
                    .padding(.horizontal, 8)
                
                ForEach(Realm.all.indices, id: \.self) { index in
                    // 排除渡劫（最后一个境界），因为渡劫没有单独的突破动画
                    if index < Realm.all.count - 1 {
                        let realm = Realm.all[index]
                        // 可以选择的条件：比当前境界低，或者已轮回且不是最后一个境界
                        let canSelect = (isAllUnlocked && index < Realm.all.count - 1) || (index < currentIndex && index < Realm.all.count - 1)
                        let isCurrent = index == currentIndex
                        
                        Button {
                            if canSelect {
                                if MembershipManager.shared.isPremiumUnlocked {
                                    playRealmTransition(from: realm.id)
                                } else {
                                    // 未解锁会员时，通过回调让上层展示全屏会员弹窗
                                    onShowMembershipPaywall()
                                }
                            }
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                showRealmPicker = false
                            }
                        } label: {
                            HStack {
                                Text(realm.name)
                                    .font(.system(size: 11, weight: .semibold, design: .serif))
                                Spacer()
                            }
                            .foregroundColor(canSelect ? realm.color : realm.color.opacity(0.3))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity)
                            .background(isCurrent ? realm.color.opacity(0.1) : Color.clear)
                        }
                        .disabled(!canSelect)
                        
                        if index < Realm.all.count - 2 {
                            Divider()
                                .background(realm.color.opacity(0.2))
                                .padding(.horizontal, 8)
                        }
                    }
                }

                // 渡劫回放区：始终显示，未满足条件时置灰
                Divider()
                    .background(currentRealm.color.opacity(0.2))
                    .padding(.horizontal, 8)
                    .padding(.top, 4)
                
                VStack(spacing: 0) {
                    if canReplayTribulationSuccess {
                            Button {
                                if MembershipManager.shared.isPremiumUnlocked {
                                    state.isReplayingTribulation = true
                                    state.tribulationResult = "success"
                                } else {
                                    onShowMembershipPaywall()
                                }
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    showRealmPicker = false
                                }
                            } label: {
                                HStack {
                                    Text(L.text("summary.success"))
                                        .font(.system(size: 11, weight: .semibold, design: .serif))
                                    Spacer()
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 10, weight: .bold))
                                }
                                .foregroundColor(Color(hex: "#FFD700"))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                                .frame(maxWidth: .infinity)
                            }
                        } else {
                            // 灰色不可点击文案
                            HStack {
                                Text(L.text("summary.success"))
                                    .font(.system(size: 11, weight: .semibold, design: .serif))
                                Spacer()
                            }
                            .foregroundColor(Color(hex: "#FFD700").opacity(0.3))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                        }
                        
                        Divider()
                            .background(currentRealm.color.opacity(0.15))
                            .padding(.horizontal, 8)
                        
                        if canReplayTribulationFailure {
                            Button {
                                if MembershipManager.shared.isPremiumUnlocked {
                                    state.isReplayingTribulation = true
                                    state.tribulationResult = "failure"
                                } else {
                                    onShowMembershipPaywall()
                                }
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    showRealmPicker = false
                                }
                            } label: {
                                HStack {
                                    Text(L.text("summary.failure"))
                                        .font(.system(size: 11, weight: .semibold, design: .serif))
                                    Spacer()
                                    Image(systemName: "cloud.bolt.rain.fill")
                                        .font(.system(size: 10, weight: .bold))
                                }
                                .foregroundColor(.red)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                                .frame(maxWidth: .infinity)
                            }
                        } else {
                            HStack {
                                Text(L.text("summary.failure"))
                                    .font(.system(size: 11, weight: .semibold, design: .serif))
                                Spacer()
                            }
                            .foregroundColor(.red.opacity(0.3))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                        }
                    }
            }
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.black)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(currentRealm.color.opacity(0.3), lineWidth: 1)
                    )
            )
            .shadow(color: currentRealm.color.opacity(0.3), radius: 8)
            .shadow(color: currentRealm.color.opacity(0.2), radius: 16)
            .frame(width: 200)
            .padding(.leading, 20)
        }
    }
    
    func playRealmTransition(from fromRealmID: String) {
        guard let fromIndex = realmIndex(for: fromRealmID),
              fromIndex < Realm.all.count - 1 else {
            return
        }
        
        let toRealmID = Realm.all[fromIndex + 1].id
        let currentRealmID = state.realmID
        
        // 播放从选择境界到下一个境界的突破动画
        // 播放完成后回到当前境界
        playTransitionSequenceForReplay(from: fromRealmID, to: toRealmID, returnTo: currentRealmID)
    }
    
    func playTransitionSequenceForReplay(from fromID: String, to toID: String, returnTo returnRealmID: String) {
        guard
            let fromIndex = realmIndex(for: fromID),
            let toIndex = realmIndex(for: toID),
            toIndex > fromIndex
        else {
            loadLoopingVideo(for: returnRealmID)
            return
        }

        looper?.disableLooping()
        looper = nil

        player.removeAllItems()

        var items: [AVPlayerItem] = []

        for i in fromIndex..<toIndex {
            let r1 = Realm.all[i].id
            let r2 = Realm.all[i + 1].id
            if let url = Bundle.main.url(forResource: "\(r1)-\(r2)", withExtension: "mp4") {
                let item = AVPlayerItem(url: url)
                items.append(item)
                player.insert(item, after: nil)
            }
        }

        guard let lastItem = items.last else {
            loadLoopingVideo(for: returnRealmID)
            return
        }

        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: lastItem,
            queue: .main
        ) { _ in
            // 播放完成后回到当前境界
            loadLoopingVideo(for: returnRealmID)
        }

        player.play()
    }
}
