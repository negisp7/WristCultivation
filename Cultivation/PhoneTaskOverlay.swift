//
//  PhoneTaskOverlay.swift
//  Cultivation
//

import SwiftUI
import AVFoundation
import AVKit
import UIKit

// MARK: - 手机端战斗全屏覆盖层（参照手表端 WaitMotionView，适配手机）

struct PhoneBattleOverlay: View {
    @Environment(CultivationState.self) private var state

    @State private var hitScale: CGFloat = 1.0
    // Punch 特效状态
    @State private var impactScale: CGFloat = 0.3
    @State private var impactOpacity: Double = 0.0
    @State private var shakeOffset: CGSize = .zero
    // Slash 特效状态
    @State private var rayAngle: Double = 0
    @State private var rayInnerScale: CGFloat = 0.0
    @State private var rayOuterScale: CGFloat = 0.0
    @State private var rayInnerOpacity: Double = 0.0
    @State private var rayOuterOpacity: Double = 0.0

    private var isPunch: Bool { state.isPhonePunchBattle }

    private var motionManager = PhoneMotionManager.shared

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height) * 0.7

            ZStack {
                Color.black.opacity(0.85)
                    .ignoresSafeArea()

                monsterView(geo: geo, side: side)
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                performAttack()
            }
        }
        .ignoresSafeArea()
        .transition(.opacity)
        .onAppear { motionManager.start() }
        .onDisappear { motionManager.stop() }
        .onChange(of: motionManager.shakeCount) {
            performAttack()
        }
    }

    private func performAttack() {
        guard state.phoneBattleActive, state.phoneBattleHP > 0 else { return }
        state.playBattleSound()
        state.handlePhoneBattleTap()
        if isPunch { playPunchEffect() } else { playSlashEffect() }
    }

    // MARK: - 怪物视图（拆分以避免编译器超时）

    @ViewBuilder
    private func monsterView(geo: GeometryProxy, side: CGFloat) -> some View {
        if let monster = state.phoneBattleMonster {
            let realm = Realm.all[min(monster.realmIndex, Realm.all.count - 1)]
            let progress = state.phoneBattleMaxHP > 0
                ? Double(state.phoneBattleHP) / Double(state.phoneBattleMaxHP)
                : 0

            VStack(spacing: 0) {
                Text(realm.name)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(realm.color.opacity(0.8))
                    .padding(.vertical, 4)
                    .padding(.horizontal, 14)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .stroke(realm.color, lineWidth: 1)
                    )
                    .padding(.top, geo.safeAreaInsets.top + 40)

                Spacer()

                monsterImageWithEffects(monster: monster, side: side)

                Text(monster.name)
                    .font(.system(size: 22, weight: .bold, design: .serif))
                    .foregroundColor(realm.color)
                    .padding(.top, 12)

                Spacer()

                battleHUD(progress: progress, geo: geo)
            }
        }
    }

    private func monsterImageWithEffects(monster: Monster, side: CGFloat) -> some View {
        ZStack {
            Image(monster.imageName)
                .resizable()
                .scaledToFit()
                .frame(width: side, height: side)
                .scaleEffect(hitScale)

            if isPunch {
                punchImpactLayer
            } else {
                slashRayLayer
            }
        }
        .offset(shakeOffset)
    }

    private var punchImpactLayer: some View {
        Circle()
            .fill(
                RadialGradient(
                    gradient: Gradient(colors: [.white, .white.opacity(0)]),
                    center: .center,
                    startRadius: 0,
                    endRadius: 80
                )
            )
            .frame(width: 120, height: 120)
            .shadow(color: .white.opacity(0.4), radius: 15)
            .scaleEffect(impactScale)
            .opacity(impactOpacity)
    }

    private var slashRayLayer: some View {
        ZStack {
            Capsule()
                .fill(LinearGradient(colors: [.clear, .white, .clear], startPoint: .leading, endPoint: .trailing))
                .frame(width: 260, height: 4)
                .shadow(color: .white, radius: 6)
                .scaleEffect(x: rayInnerScale, y: 1.0, anchor: .center)
                .opacity(rayInnerOpacity)
            Capsule()
                .fill(LinearGradient(colors: [.clear, .white.opacity(0.5), .clear], startPoint: .leading, endPoint: .trailing))
                .frame(width: 320, height: 16)
                .scaleEffect(x: rayOuterScale, y: 1.0, anchor: .center)
                .opacity(rayOuterOpacity)
        }
        .rotationEffect(.degrees(rayAngle))
    }

    private func battleHUD(progress: Double, geo: GeometryProxy) -> some View {
        VStack(spacing: 10) {
            Text(isPunch ? L.text("battle.punch") : L.text("battle.slash"))
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)

            ZStack {
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.15))
                        .frame(height: 14)

                    Capsule()
                        .fill(Color.red)
                        .frame(width: max(0, CGFloat(progress) * (geo.size.width - 80)), height: 14)
                        .animation(.easeOut(duration: 0.2), value: state.phoneBattleHP)
                }
                .frame(maxWidth: geo.size.width - 80)

                Text(L.format("common.hp", "\(state.phoneBattleHP)", "\(state.phoneBattleMaxHP)"))
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(0.9))
            }
        }
        .padding(.bottom, geo.safeAreaInsets.bottom + 60)
    }

    // MARK: - Punch（挥拳）：圆形冲击波 + 震动

    private func playPunchEffect() {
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

        let d: CGFloat = 6
        withAnimation(.linear(duration: 0.02)) { shakeOffset = CGSize(width: -d, height: d) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
            withAnimation(.linear(duration: 0.02)) { shakeOffset = CGSize(width: d, height: -d) }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
            withAnimation(.linear(duration: 0.02)) { shakeOffset = CGSize(width: -d, height: -d) }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            withAnimation(.linear(duration: 0.02)) { shakeOffset = .zero }
        }

        withAnimation(.easeOut(duration: 0.1)) { hitScale = 1.15 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.easeIn(duration: 0.15)) { hitScale = 1.0 }
        }
    }

    // MARK: - Slash（挥剑）：随机角度光线斩击

    private func playSlashEffect() {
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

        withAnimation(.easeOut(duration: 0.1)) { hitScale = 1.15 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(.easeIn(duration: 0.15)) { hitScale = 1.0 }
        }
    }
}

// MARK: - 云游事件序列帧动画

struct PhoneJourneyEventAnimationOverlay: View {
    @Environment(CultivationState.self) private var state

    var body: some View {
        if let clip = state.phoneJourneyEventAnimation {
            PhoneJourneyEventSequencePlayer(clip: clip) {
                state.finishPhoneJourneyEventAnimation()
            }
            .transition(.opacity)
        }
    }
}

private struct PhoneJourneyEventSequencePlayer: View {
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
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.black)
                } else {
                    Color.black
                }
            }
            .ignoresSafeArea()

            VStack {
                HStack {
                    Spacer()
                    Button(action: finishIfNeeded) {
                        Text(L.choose(zh: "跳过", zhHant: "跳過", ja: "スキップ", en: "Skip"))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(
                                Capsule()
                                    .fill(Color.black.opacity(0.42))
                                    .overlay(
                                        Capsule()
                                            .stroke(Color.white.opacity(0.28), lineWidth: 1)
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 18)
                .padding(.trailing, 18)

                Spacer()
            }
        }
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

// MARK: - 任务结果弹窗（云游/剧情事件）

struct PhoneTaskResultOverlay: View {
    @Environment(CultivationState.self) private var state

    var body: some View {
        ZStack {
            Color.black.opacity(0.75)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                if let title = state.phoneResultTitle {
                    Text(title)
                        .font(.system(size: 26, weight: .heavy))
                        .foregroundColor(state.phoneResultHighlight ?? .white)
                }

                if let content = state.phoneResultContent {
                    Text(content)
                        .font(.system(size: 16))
                        .foregroundColor(.white.opacity(0.85))
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 24)
                }

                Button {
                    state.confirmPhoneResult()
                } label: {
                    Text(state.phoneResultButtonLabel)
                        .font(.system(size: 18, weight: .bold))
                        .padding(.horizontal, 32)
                        .padding(.vertical, 14)
                        .background(state.phoneResultHighlight ?? Color(hex: "#FCD34D"))
                        .foregroundColor(.black)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(32)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color(red: 18/255, green: 22/255, blue: 28/255))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 0.5)
            )
            .padding(.horizontal, 32)
        }
        .transition(.opacity)
    }
}

// MARK: - 心魔考验全屏覆盖层

struct PhoneInnerDemonOverlay: View {
    @Environment(CultivationState.self) private var game

    @State private var scenePlayer: AVPlayer?
    @State private var branchPlayer: AVPlayer?
    @State private var sceneEndObserver: NSObjectProtocol?
    @State private var branchEndObserver: NSObjectProtocol?
    @State private var fallbackBranchWorkItem: DispatchWorkItem?

    private var overlayState: InnerDemonOverlayState? { game.phoneInnerDemonState }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.ignoresSafeArea()

                if let scenePlayer {
                    FullScreenPlayerView(player: scenePlayer)
                        .ignoresSafeArea()
                }

                if let branchPlayer,
                   (overlayState?.phase == .branch || overlayState?.phase == .result) {
                    FullScreenPlayerView(player: branchPlayer)
                        .ignoresSafeArea()
                        .transition(.opacity)
                }

                gradientVignette

                if let overlayState {
                    content(for: overlayState, geo: geo)
                }
            }
            .ignoresSafeArea()
            .onAppear { loadSceneIfNeeded(force: true) }
            .onDisappear { cleanupPlayers() }
            .onChange(of: overlayState?.event.id) { _, _ in
                loadSceneIfNeeded(force: true)
            }
            .onChange(of: overlayState?.phase) { _, phase in
                if phase == .branch {
                    loadBranchIfNeeded(force: true)
                } else if phase == .result {
                    fallbackBranchWorkItem?.cancel()
                } else {
                    branchPlayer?.pause()
                    branchPlayer = nil
                    fallbackBranchWorkItem?.cancel()
                }
            }
        }
        .transition(.opacity)
    }

    private var gradientVignette: some View {
        ZStack {
            LinearGradient(
                colors: [.black.opacity(0.58), .clear, .black.opacity(0.64)],
                startPoint: .top,
                endPoint: .bottom
            )
            LinearGradient(
                colors: [.black.opacity(0.24), .clear, .black.opacity(0.24)],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func content(for state: InnerDemonOverlayState, geo: GeometryProxy) -> some View {
        ZStack {
            VStack(spacing: 0) {
                if state.phase == .intro || state.phase == .question {
                    topTitle(for: state, geo: geo)
                }
                Spacer()
                if state.phase == .question {
                    bottomPanel(for: state, geo: geo)
                }
            }

            if state.phase == .persisting {
                persistingView(for: state, geo: geo)
            }

            if state.phase == .result, let choice = state.choice {
                resultView(event: state.event, choice: choice, geo: geo)
            }

            if state.phase == .question {
                questionParticles(geo: geo)
                rightGestureHint(geo: geo)
            }
        }
    }

    private func topTitle(for state: InnerDemonOverlayState, geo: GeometryProxy) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("⚠️ 心魔来袭")
                    .font(.system(size: 15, weight: .heavy, design: .serif))
                    .foregroundColor(Color(hex: "#F5D06A"))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.42))
                            .overlay(
                                Capsule()
                                    .stroke(Color(hex: "#F5D06A").opacity(0.32), lineWidth: 1)
                            )
                    )

                Text(state.event.title)
                    .font(.system(size: 21, weight: .heavy, design: .serif))
                    .foregroundColor(.white.opacity(0.96))
                    .shadow(color: .black.opacity(0.9), radius: 6, x: 0, y: 2)
            }

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 18)
        .padding(.top, geo.safeAreaInsets.top + 14)
        .padding(.bottom, 54)
        .background(
            LinearGradient(
                colors: [.black.opacity(0.58), .black.opacity(0.18), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private func bottomPanel(for state: InnerDemonOverlayState, geo: GeometryProxy) -> some View {
        VStack(spacing: 13) {
            Text(state.event.description)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.white.opacity(0.94))
                .lineSpacing(5)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.black.opacity(0.50))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color(hex: "#B400FF").opacity(0.30), lineWidth: 1)
                        )
                )

            HStack(spacing: 12) {
                Button {
                    game.choosePhoneInnerDemon(.reject)
                } label: {
                    Text("拒绝")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(InnerDemonChoiceButtonStyle(kind: .reject, disabled: state.isMirror))
                .disabled(state.isMirror)

                Button {
                    game.choosePhoneInnerDemon(.accept)
                } label: {
                    Text(state.event.acceptText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(InnerDemonChoiceButtonStyle(kind: .accept, disabled: state.isMirror))
                .disabled(state.isMirror)
            }

            if state.isMirror {
                Text("手表端正在进行心魔考验")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.68))
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, geo.safeAreaInsets.bottom + 18)
    }

    private func persistingView(for state: InnerDemonOverlayState, geo: GeometryProxy) -> some View {
        let encouragements = [
            "「本道此心，如如不动！」",
            "「道心如磐，魔奈我何！」",
            "「心若清莲，不染尘埃！」",
            "「魔障虽重，道心更坚！」",
            "「再坚持一下，胜利在望！」"
        ]
        let remaining = max(0, state.remainingSeconds ?? 0)
        let phrase = encouragements[min(encouragements.count - 1, max(0, 3 - remaining))]
        let progress = Double(3 - remaining) / 3.0

        return VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 10) {
                Text("🖐️")
                    .font(.system(size: 50))
                    .shadow(color: Color(hex: "#F5D06A").opacity(0.95), radius: 18)

                Text("道心坚守中……")
                    .font(.system(size: 22, weight: .heavy, design: .serif))
                    .foregroundColor(Color(hex: "#F5D06A"))
                    .shadow(color: Color(hex: "#F5D06A").opacity(0.75), radius: 14)

                Text(phrase)
                    .font(.system(size: 15, weight: .semibold, design: .serif))
                    .foregroundColor(.white.opacity(0.78))
                    .shadow(color: Color(hex: "#F5D06A").opacity(0.35), radius: 8)
            }

            Spacer()

            VStack(spacing: 7) {
                HStack {
                    Text("剥除魔障中")
                        .foregroundColor(.white.opacity(0.42))
                    Spacer()
                    Text("\(remaining)s")
                        .foregroundColor(Color(hex: "#F5D06A"))
                }
                .font(.system(size: 12, weight: .bold))

                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.12))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color(hex: "#B400FF").opacity(0.70), Color(hex: "#F5D06A")],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .shadow(color: Color(hex: "#F5D06A").opacity(0.55), radius: 8)
                            .frame(width: max(8, proxy.size.width * CGFloat(progress)))
                    }
                }
                .frame(height: 7)

            }
            .padding(.horizontal, 18)
            .padding(.bottom, geo.safeAreaInsets.bottom + 28)
        }
    }

    private func branchAnimationView(for event: InnerDemonEvent, choice: InnerDemonChoice, geo: GeometryProxy) -> some View {
        let isReject = choice == .reject
        let accent = isReject ? Color(hex: "#F5C842") : Color(hex: "#FF3333")
        let softAccent = isReject ? Color(hex: "#F5C842").opacity(0.18) : Color(hex: "#B40000").opacity(0.22)

        return ZStack {
            RadialGradient(
                colors: [softAccent, Color(hex: "#05000F").opacity(0.92)],
                center: UnitPoint(x: 0.5, y: 0.40),
                startRadius: 24,
                endRadius: max(geo.size.width, geo.size.height) * 0.72
            )
            .ignoresSafeArea()

            if isReject {
                ForEach(0..<12, id: \.self) { index in
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [accent.opacity(0.85), .clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 2, height: 60 + CGFloat(index % 3) * 20)
                        .rotationEffect(.degrees(Double(index) * 30))
                        .offset(y: -30)
                        .opacity(0.55)
                }

                ForEach(0..<12, id: \.self) { index in
                    InnerDemonBranchParticle(
                        color: accent,
                        x: CGFloat(0.22 + Double((index * 37) % 58) / 100.0),
                        y: CGFloat(0.22 + Double((index * 29) % 54) / 100.0),
                        delay: Double(index) * 0.08
                    )
                }
            } else {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color(hex: "#D00000").opacity(0.70), Color(hex: "#78003C").opacity(0.38), .clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: 120
                        )
                    )
                    .frame(width: 220, height: 220)
                    .blur(radius: 2)
                    .rotationEffect(.degrees(12))
                    .offset(y: -36)

                Color(hex: "#B40000")
                    .opacity(0.10)
                    .ignoresSafeArea()

                ForEach(0..<14, id: \.self) { index in
                    InnerDemonBranchParticle(
                        color: index.isMultiple(of: 2) ? Color(hex: "#FF2222") : Color(hex: "#CC0066"),
                        x: CGFloat(0.16 + Double((index * 53) % 68) / 100.0),
                        y: CGFloat(0.12 + Double((index * 41) % 72) / 100.0),
                        delay: Double(index) * 0.10
                    )
                }
            }

            VStack(spacing: 10) {
                Text(isReject ? "✨" : "🔥")
                    .font(.system(size: 58))
                    .shadow(color: accent.opacity(0.95), radius: 28)

                Text(CultivationRulesV2.innerDemonResultTitle(for: choice))
                    .font(.system(size: 25, weight: .black, design: .serif))
                    .foregroundColor(accent)
                    .shadow(color: accent.opacity(0.92), radius: 24)

                Text(isReject ? "魔障消散，灵光大放！" : "魔障侵蚀，道心懈怠……")
                    .font(.system(size: 14, weight: .bold, design: .serif))
                    .foregroundColor((isReject ? Color(hex: "#FFE078") : Color(hex: "#FF9696")).opacity(0.86))
            }
            .offset(y: -8)

        }
    }

    private func resultView(event: InnerDemonEvent, choice: InnerDemonChoice, geo: GeometryProxy) -> some View {
        let isReject = choice == .reject
        let accent = isReject ? Color(hex: "#F5C842") : Color(hex: "#FF4444")
        let cardFill = isReject ? Color(hex: "#F5C842").opacity(0.12) : Color(hex: "#B40000").opacity(0.15)
        let cardStroke = isReject ? Color(hex: "#F5C842").opacity(0.34) : Color(hex: "#B40000").opacity(0.38)
        let detail = CultivationRulesV2.innerDemonResultDetail(for: event, choice: choice)

        return VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 14) {
                Text(isReject ? "✨" : "🔥")
                    .font(.system(size: 54))
                    .shadow(color: accent.opacity(0.95), radius: 20)

                Text(CultivationRulesV2.innerDemonResultTitle(for: choice))
                    .font(.system(size: 25, weight: .black, design: .serif))
                    .foregroundColor(accent)
                    .shadow(color: accent.opacity(0.86), radius: 18)

                Text(isReject ? "心魔消散，道心更坚固" : "道心懈怠，魔障入侵")
                    .font(.system(size: 15, weight: .semibold, design: .serif))
                    .foregroundColor(isReject ? .white.opacity(0.75) : .white.opacity(0.52))

                VStack(spacing: 7) {
                    Text("\(isReject ? "🌟" : "🔥") \(detail)")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(accent)
                    Text(detail.contains("5") ? "此后 5 次修炼持续生效" : "本次立即生效")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.42))
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .fill(cardFill)
                        .overlay(
                            RoundedRectangle(cornerRadius: 17, style: .continuous)
                                .stroke(cardStroke, lineWidth: 1)
                        )
                )
                .padding(.top, 2)

                Button {
                    game.dismissPhoneInnerDemonResultNow()
                } label: {
                    Text(isReject ? "继续修炼" : "承担后果")
                        .font(.system(size: 15, weight: .heavy, design: .serif))
                        .foregroundColor(isReject ? accent : .white.opacity(0.54))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(
                                    isReject
                                        ? Color(hex: "#F5C842").opacity(0.22)
                                        : Color.white.opacity(0.06)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(
                                            isReject
                                                ? Color(hex: "#F5C842").opacity(0.52)
                                                : Color.white.opacity(0.14),
                                            lineWidth: 1
                                        )
                                )
                        )
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity)

            Spacer()
        }
        .padding(.horizontal, 6)
        .padding(.bottom, geo.safeAreaInsets.bottom + 6)
        .background(
            RadialGradient(
                colors: [
                    (isReject ? Color(hex: "#F5C842") : Color(hex: "#B40000")).opacity(isReject ? 0.22 : 0.26),
                    Color(hex: "#05000F").opacity(0.88)
                ],
                center: UnitPoint(x: 0.5, y: 0.40),
                startRadius: 4,
                endRadius: max(geo.size.width, geo.size.height) * 0.68
            )
            .ignoresSafeArea()
        )
    }
    private func rightGestureHint(geo: GeometryProxy) -> some View {
        HStack {
            Spacer()
            InnerDemonGestureHintView()
                .frame(width: 44)
                .padding(.trailing, 6)
        }
        .padding(.top, geo.safeAreaInsets.top)
    }

    private func questionParticles(geo: GeometryProxy) -> some View {
        ZStack {
            InnerDemonParticle(x: 0.18, y: 0.24, delay: 0.0)
            InnerDemonParticle(x: 0.78, y: 0.18, delay: 0.3)
            InnerDemonParticle(x: 0.28, y: 0.48, delay: 0.7)
            InnerDemonParticle(x: 0.82, y: 0.56, delay: 1.0)
            InnerDemonParticle(x: 0.14, y: 0.72, delay: 1.4)
            InnerDemonParticle(x: 0.70, y: 0.78, delay: 1.8)
        }
        .frame(width: geo.size.width, height: geo.size.height)
        .allowsHitTesting(false)
    }

    private func loadSceneIfNeeded(force: Bool = false) {
        guard let state = overlayState else { return }
        if !force, scenePlayer != nil { return }
        scenePlayer?.pause()
        scenePlayer = nil
        removeSceneObserver()

        guard let url = InnerDemonVideoResolver.url(for: state.event.sceneVideoResource) else {
            game.finishPhoneInnerDemonIntro()
            return
        }
        let player = AVPlayer(url: url)
        player.actionAtItemEnd = .pause
        sceneEndObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { _ in
            game.finishPhoneInnerDemonIntro()
        }
        scenePlayer = player
        player.play()
    }

    private func loadBranchIfNeeded(force: Bool = false) {
        guard let state = overlayState,
              let choice = state.choice else { return }
        if !force, branchPlayer != nil { return }
        fallbackBranchWorkItem?.cancel()
        branchPlayer?.pause()
        branchPlayer = nil
        removeBranchObserver()

        let resource = choice == .reject ? state.event.rejectVideoResource : state.event.acceptVideoResource
        guard let url = InnerDemonVideoResolver.url(for: resource) else {
            scheduleFallbackBranchFinish()
            return
        }

        let player = AVPlayer(url: url)
        player.actionAtItemEnd = .pause
        branchEndObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem,
            queue: .main
        ) { _ in
            game.finishPhoneInnerDemonBranch()
        }
        branchPlayer = player
        player.play()
    }

    private func scheduleFallbackBranchFinish() {
        let workItem = DispatchWorkItem {
            game.finishPhoneInnerDemonBranch()
        }
        fallbackBranchWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: workItem)
    }

    private func cleanupPlayers() {
        scenePlayer?.pause()
        branchPlayer?.pause()
        scenePlayer = nil
        branchPlayer = nil
        fallbackBranchWorkItem?.cancel()
        removeSceneObserver()
        removeBranchObserver()
    }

    private func removeSceneObserver() {
        if let sceneEndObserver {
            NotificationCenter.default.removeObserver(sceneEndObserver)
            self.sceneEndObserver = nil
        }
    }

    private func removeBranchObserver() {
        if let branchEndObserver {
            NotificationCenter.default.removeObserver(branchEndObserver)
            self.branchEndObserver = nil
        }
    }
}

private struct InnerDemonGestureHintView: View {
    @State private var animate = false

    var body: some View {
        VStack(spacing: 7) {
            ZStack {
                Circle()
                    .stroke(Color(hex: "#F5D06A").opacity(0.36), lineWidth: 1)
                    .frame(width: 36, height: 36)
                    .scaleEffect(animate ? 1.20 : 0.78)
                    .opacity(animate ? 0.0 : 0.78)
                    .animation(.easeOut(duration: 1.8).repeatForever(autoreverses: false), value: animate)

                Circle()
                    .fill(Color(hex: "#F5D06A").opacity(0.10))
                    .frame(width: 34, height: 34)

                Image("inner_demon_push_hand")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 32, height: 32)
                    .shadow(color: Color(hex: "#F5D06A").opacity(0.45), radius: 5)
                    .offset(x: animate ? -3 : 4)
                    .scaleEffect(animate ? 1.04 : 0.95)
                    .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: animate)
            }
            .frame(width: 36, height: 36)

            VStack(spacing: -4) {
                gestureArrow(delay: 0.00)
                gestureArrow(delay: 0.18)
                gestureArrow(delay: 0.36)
            }
            .frame(height: 26)

            Text("推\n手\n拒\n绝")
                .font(.system(size: 9, weight: .heavy))
                .foregroundColor(Color(hex: "#F5D06A"))
                .multilineTextAlignment(.center)
                .lineSpacing(0)
                .shadow(color: Color(hex: "#F5D06A").opacity(0.55), radius: 4)

            Circle()
                .fill(Color(hex: "#F5D06A"))
                .frame(width: 4, height: 4)
                .scaleEffect(animate ? 1.45 : 0.65)
                .opacity(animate ? 0.30 : 0.95)
                .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: animate)

            Text("震\n动\n提\n示")
                .font(.system(size: 8, weight: .semibold))
                .foregroundColor(.white.opacity(0.34))
                .multilineTextAlignment(.center)
                .lineSpacing(0)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.black.opacity(0.55))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(hex: "#F5D06A").opacity(0.25), lineWidth: 1)
                )
        )
        .onAppear { animate = true }
    }

    private func gestureArrow(delay: Double) -> some View {
        Text("›")
            .font(.system(size: 16, weight: .black))
            .foregroundColor(Color(hex: "#F5D06A"))
            .rotationEffect(.degrees(90))
            .opacity(animate ? 0.92 : 0.18)
            .offset(y: animate ? 3 : -2)
            .animation(
                .easeInOut(duration: 0.95)
                    .repeatForever(autoreverses: true)
                    .delay(delay),
                value: animate
            )
    }
}

private struct InnerDemonBranchParticle: View {
    let color: Color
    let x: CGFloat
    let y: CGFloat
    let delay: Double

    @State private var animate = false

    var body: some View {
        GeometryReader { geo in
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
                .shadow(color: color.opacity(0.88), radius: 8)
                .position(x: geo.size.width * x, y: geo.size.height * y)
                .offset(
                    x: animate ? (x > 0.5 ? -10 : 10) : 0,
                    y: animate ? -26 : 12
                )
                .opacity(animate ? 0.12 : 0.82)
                .animation(
                    .easeInOut(duration: 1.7)
                        .repeatForever(autoreverses: true)
                        .delay(delay),
                    value: animate
                )
        }
        .allowsHitTesting(false)
        .onAppear { animate = true }
    }
}

private struct InnerDemonParticle: View {
    let x: CGFloat
    let y: CGFloat
    let delay: Double

    @State private var animate = false

    var body: some View {
        GeometryReader { geo in
            Circle()
                .fill(Color(hex: "#B400FF").opacity(0.62))
                .frame(width: 5, height: 5)
                .blur(radius: 0.7)
                .shadow(color: Color(hex: "#B400FF").opacity(0.75), radius: 7)
                .position(x: geo.size.width * x, y: geo.size.height * y)
                .offset(y: animate ? -18 : 18)
                .opacity(animate ? 0.18 : 0.72)
                .animation(
                    .easeInOut(duration: 2.4)
                        .repeatForever(autoreverses: true)
                        .delay(delay),
                    value: animate
                )
        }
        .onAppear { animate = true }
    }
}

private struct InnerDemonChoiceButtonStyle: ButtonStyle {
    let kind: InnerDemonChoice
    let disabled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .heavy, design: .serif))
            .foregroundColor(foregroundColor.opacity(disabled ? 0.55 : 1))
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(backgroundColor.opacity(disabled ? 0.32 : (configuration.isPressed ? 0.70 : 0.90)))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(borderColor.opacity(disabled ? 0.24 : 0.85), lineWidth: kind == .reject ? 1.5 : 1)
                    )
            )
            .shadow(color: shadowColor.opacity(disabled ? 0.0 : 0.32), radius: kind == .reject ? 18 : 8)
            .opacity(disabled ? 0.58 : 1)
            .scaleEffect(configuration.isPressed && !disabled ? 0.98 : 1)
    }

    private var backgroundColor: Color {
        switch kind {
        case .reject:
            return Color(hex: "#261505")
        case .accept:
            return Color(hex: "#3B0808")
        }
    }

    private var foregroundColor: Color {
        switch kind {
        case .reject:
            return Color(hex: "#F5C842")
        case .accept:
            return Color(hex: "#FF8A8A")
        }
    }

    private var borderColor: Color {
        switch kind {
        case .reject:
            return Color(hex: "#F5C842")
        case .accept:
            return Color(hex: "#B40000")
        }
    }

    private var shadowColor: Color {
        switch kind {
        case .reject:
            return Color(hex: "#F5C842")
        case .accept:
            return Color(hex: "#B40000")
        }
    }
}

enum InnerDemonVideoResolver {
    static func url(for resource: String) -> URL? {
        let normalized = resource.replacingOccurrences(of: ".mp4", with: "")
        let components = normalized.split(separator: "/").map(String.init)

        if let url = Bundle.main.url(forResource: normalized, withExtension: "mp4") {
            return url
        }

        guard let fileName = components.last else { return nil }
        let subdirectory = components.dropLast().joined(separator: "/")
        let candidateDirectories = [
            subdirectory,
            "Resources/\(subdirectory)"
        ].filter { !$0.isEmpty }

        for directory in candidateDirectories {
            if let url = Bundle.main.url(forResource: fileName, withExtension: "mp4", subdirectory: directory) {
                return url
            }
        }

        return Bundle.main.url(forResource: fileName, withExtension: "mp4")
    }
}

// MARK: - 灵力浮动数值提示（与手表端 FloatingTextView 对应，适配手机屏幕）

struct PhoneFloatingTextView: View {
    let items: [(id: UUID, text: String, crit: Bool, isNegative: Bool)]

    var body: some View {
        ZStack {
            ForEach(items, id: \.id) { item in
                let index = items.firstIndex(where: { $0.id == item.id }) ?? 0

                Text(item.text)
                    .font(.system(size: item.crit ? 28 : 22, weight: .bold))
                    .foregroundColor(
                        item.isNegative
                            ? Color(hex: "#EF4444")
                            : (item.crit ? Color(hex: "#FBBF24") : .white)
                    )
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.55))
                    )
                    .shadow(color: .black.opacity(0.8), radius: 4, x: 0, y: 2)
                    .offset(y: -60 - CGFloat(index) * 32)
                    .opacity(1.0 - Double(index) * 0.15)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: items.map(\.id))
    }
}

// MARK: - 无控件全屏视频层（AVPlayerLayer）

private struct FullScreenPlayerView: UIViewRepresentable {
    let player: AVPlayer
    let videoGravity: AVLayerVideoGravity

    init(player: AVPlayer, videoGravity: AVLayerVideoGravity = .resizeAspectFill) {
        self.player = player
        self.videoGravity = videoGravity
    }

    func makeUIView(context: Context) -> PlayerContainerView {
        PlayerContainerView(player: player, videoGravity: videoGravity)
    }

    func updateUIView(_ uiView: PlayerContainerView, context: Context) {}

    final class PlayerContainerView: UIView {
        private let playerLayer: AVPlayerLayer

        init(player: AVPlayer, videoGravity: AVLayerVideoGravity) {
            playerLayer = AVPlayerLayer(player: player)
            super.init(frame: .zero)
            backgroundColor = .black
            playerLayer.videoGravity = videoGravity
            playerLayer.backgroundColor = UIColor.black.cgColor
            layer.addSublayer(playerLayer)
        }

        required init?(coder: NSCoder) { fatalError() }

        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            playerLayer.frame = bounds
            CATransaction.commit()
        }
    }
}

// MARK: - 测灵根扫描动画

struct PhoneGachaScanningOverlay: View {
    @Environment(CultivationState.self) private var state
    @State private var player: AVPlayer?
    @State private var useFallback = false
    @State private var scanProgress: Double = 0
    @State private var ringRotation: Double = 0
    @State private var glowOpacity: Double = 0.3
    @State private var colorIndex: Int = 0

    private let rootColors: [Color] = [
        Color(hex: "#FCD34D"), Color(hex: "#34D399"),
        Color(hex: "#60A5FA"), Color(hex: "#F87171"),
        Color(hex: "#A78BFA")
    ]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let player, !useFallback {
                FullScreenPlayerView(player: player)
                    .ignoresSafeArea()
            }

            if useFallback {
                fallbackView
            }
        }
        .ignoresSafeArea()
        .transition(.opacity)
        .onAppear { startVideo() }
    }

    private var fallbackView: some View {
        ZStack {
            Color(red: 8/255, green: 12/255, blue: 24/255).ignoresSafeArea()

            Circle()
                .fill(
                    RadialGradient(
                        colors: [rootColors[colorIndex].opacity(glowOpacity), .clear],
                        center: .center, startRadius: 20, endRadius: 200
                    )
                )
                .frame(width: 400, height: 400)

            Circle()
                .stroke(rootColors[colorIndex].opacity(0.6), lineWidth: 2)
                .frame(width: 160, height: 160)
                .rotationEffect(.degrees(ringRotation))

            Circle()
                .stroke(rootColors[(colorIndex + 2) % rootColors.count].opacity(0.4), lineWidth: 1)
                .frame(width: 220, height: 220)
                .rotationEffect(.degrees(-ringRotation * 0.6))

            VStack(spacing: 16) {
                Text(L.text("gacha.scanning"))
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundColor(.white)

                ProgressView(value: scanProgress)
                    .progressViewStyle(.linear)
                    .tint(rootColors[colorIndex])
                    .frame(width: 180)

                Text(L.text("gacha.scanning_subtitle"))
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.5))
            }
        }
    }

    private func startVideo() {
        guard let url = Bundle.main.url(forResource: "scanning", withExtension: "mp4") else {
            useFallback = true
            startFallbackAnimation()
            return
        }

        let avPlayer = AVPlayer(url: url)
        player = avPlayer
        avPlayer.play()
    }

    private func startFallbackAnimation() {
        withAnimation(.linear(duration: 5.0)) {
            scanProgress = 1.0
        }
        withAnimation(.linear(duration: 5.0).repeatForever(autoreverses: false)) {
            ringRotation = 360
        }
        withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
            glowOpacity = 0.7
        }

        let colorTimer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { _ in
            withAnimation(.easeInOut(duration: 0.3)) {
                colorIndex = (colorIndex + 1) % rootColors.count
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
            colorTimer.invalidate()
        }
    }
}

// MARK: - 灵根揭晓结果

struct PhoneGachaResultOverlay: View {
    @Environment(CultivationState.self) private var state

    @State private var nameScale: CGFloat = 0.3
    @State private var nameOpacity: Double = 0
    @State private var appeared = false

    var body: some View {
        let root = SpiritRoot.by(id: state.phoneGachaResultID ?? "")

        ZStack {
            Color.black.opacity(0.92)
                .ignoresSafeArea()

            if let root {
                VStack(spacing: 20) {
                    Text(L.text("spirit_root.detected"))
                        .font(.system(size: 14))
                        .foregroundColor(.gray)
                        .opacity(nameOpacity)

                    Text(root.name)
                        .font(.system(size: 42, weight: .black))
                        .foregroundColor(root.color)
                        .scaleEffect(nameScale)
                        .opacity(nameOpacity)

                    Text(root.desc)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(.white.opacity(0.8))
                        .opacity(nameOpacity)

                    Spacer().frame(height: 24)

                    Button {
                        state.acceptPhoneGachaResult()
                    } label: {
                        Text(root.isValid ? L.text("gacha.enter_path") : L.text("gacha.reincarnate"))
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(root.isValid ? .black : .white)
                            .padding(.horizontal, 40)
                            .padding(.vertical, 16)
                            .background(
                                Capsule()
                                    .fill(root.isValid
                                          ? AnyShapeStyle(LinearGradient(
                                              colors: [root.color, root.color.opacity(0.7)],
                                              startPoint: .leading, endPoint: .trailing))
                                          : AnyShapeStyle(Color.white.opacity(0.15)))
                            )
                            .overlay(
                                Group {
                                    if !root.isValid {
                                        Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1)
                                    }
                                }
                            )
                    }
                    .buttonStyle(.plain)
                    .opacity(nameOpacity)
                }
            }
        }
        .transition(.opacity)
        .onAppear {
            guard !appeared else { return }
            appeared = true
            withAnimation(.spring(response: 0.6, dampingFraction: 0.6).delay(0.2)) {
                nameScale = 1.0
                nameOpacity = 1.0
            }
        }
    }
}

// MARK: - 广告淬炼动画

struct PhoneRewardedRefineAnimationOverlay: View {
    @Environment(CultivationState.self) private var state

    @State private var player: AVPlayer?
    @State private var playbackEndObserver: NSObjectProtocol?
    @State private var hasCompletedPlayback = false
    @State private var useFallback = false

    private var event: RewardedRefineResultEvent? {
        state.latestRewardedRefineEvent
    }

    private var previousGrade: RootGrade {
        event?.previousRootGrade ?? state.rootGrade
    }

    private var targetGrade: RootGrade {
        event?.resultRootGrade ?? state.rootGrade
    }

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()

            if let player, !useFallback {
                FullScreenPlayerView(player: player, videoGravity: .resizeAspect)
                    .ignoresSafeArea()
            } else {
                fallbackView
            }

            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    gradeIcon(for: previousGrade)
                    Image(systemName: event?.success == true ? "arrow.right.circle.fill" : "equal.circle.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(event?.success == true ? Color(hex: "#FBBF24") : Color(hex: "#93C5FD"))
                    gradeIcon(for: targetGrade)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(Color.black.opacity(0.45))
                )

                Text(
                    L.choose(
                        zh: event?.success == true ? "天道淬炼成功" : "天道淬炼未突破",
                        zhHant: event?.success == true ? "天道淬鍊成功" : "天道淬鍊未突破",
                        ja: event?.success == true ? "天道の淬錬成功" : "天道の淬錬は未突破",
                        en: event?.success == true ? "Refinement Succeeded" : "Refinement Unsuccessful"
                    )
                )
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white.opacity(0.88))
            }
            .padding(.bottom, 58)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .transition(.opacity)
        .onAppear {
            startPlayback()
        }
        .onDisappear {
            cleanupPlaybackObserver()
            player?.pause()
        }
    }

    private var fallbackView: some View {
        VStack(spacing: 14) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(Color(hex: "#FBBF24"))
                .scaleEffect(1.2)
            Text(
                L.choose(
                    zh: "淬灵中...",
                    zhHant: "淬靈中...",
                    ja: "淬錬中...",
                    en: "Refining..."
                )
            )
            .font(.system(size: 16, weight: .semibold))
            .foregroundColor(.white.opacity(0.86))
        }
    }

    private func startPlayback() {
        hasCompletedPlayback = false
        useFallback = false

        guard let resourceName = refineVideoResourceName else {
            useFallback = true
            scheduleFallbackCompletion()
            return
        }
        guard let url = Bundle.main.url(forResource: resourceName, withExtension: "mp4") else {
            useFallback = true
            scheduleFallbackCompletion()
            return
        }

        let item = AVPlayerItem(url: url)
        let avPlayer = AVPlayer(playerItem: item)
        player = avPlayer
        avPlayer.play()

        cleanupPlaybackObserver()
        playbackEndObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { _ in
            completePlaybackIfNeeded()
        }

        // 兜底：极端情况下避免卡在动画层
        DispatchQueue.main.asyncAfter(deadline: .now() + 10.0) {
            completePlaybackIfNeeded()
        }
    }

    private func scheduleFallbackCompletion() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            completePlaybackIfNeeded()
        }
    }

    private var refineVideoResourceName: String? {
        guard let event else { return nil }

        switch (event.previousRootGrade, event.success) {
        case (.lower, true):
            return "下品-中品进阶成功"
        case (.lower, false):
            return "下品-中品失败视频"
        case (.middle, true):
            return "中品-上品进阶成功"
        case (.middle, false):
            return "中品-上品进阶失败"
        case (.upper, _):
            return nil
        }
    }

    private func completePlaybackIfNeeded() {
        guard !hasCompletedPlayback else { return }
        hasCompletedPlayback = true
        cleanupPlaybackObserver()
        player?.pause()
        state.completeRewardedRefineAnimationIfNeeded()
    }

    private func cleanupPlaybackObserver() {
        if let observer = playbackEndObserver {
            NotificationCenter.default.removeObserver(observer)
            playbackEndObserver = nil
        }
    }

    @ViewBuilder
    private func gradeIcon(for grade: RootGrade) -> some View {
        if let image = gradeUIImage(for: grade) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: 30, height: 30)
        } else {
            Text(grade.displayName)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(gradeColor(for: grade))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.12)))
        }
    }

    private func gradeUIImage(for grade: RootGrade) -> UIImage? {
        let name: String
        switch grade {
        case .lower:
            name = "下品"
        case .middle:
            name = "中品"
        case .upper:
            name = "上品"
        }

        if let image = UIImage(named: name) {
            return image
        }
        if let url = Bundle.main.url(forResource: name, withExtension: "png") {
            return UIImage(contentsOfFile: url.path)
        }
        return nil
    }

    private func gradeColor(for grade: RootGrade) -> Color {
        switch grade {
        case .lower:
            return Color(hex: "#60A5FA")
        case .middle:
            return Color(hex: "#A78BFA")
        case .upper:
            return Color(hex: "#FBBF24")
        }
    }
}

// MARK: - 广告淬炼结果

struct PhoneRewardedRefineResultOverlay: View {
    @Environment(CultivationState.self) private var state

    private var event: RewardedRefineResultEvent? {
        state.latestRewardedRefineEvent
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.8)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .fill(resultColor.opacity(0.14))
                        .frame(width: 94, height: 94)

                    Circle()
                        .stroke(resultColor.opacity(0.28), lineWidth: 1)
                        .frame(width: 112, height: 112)

                    Image(systemName: resultSymbol)
                        .font(.system(size: 38, weight: .bold))
                        .foregroundColor(resultColor)
                }
                .padding(.top, 6)

                VStack(spacing: 8) {
                    Text(resultTitle)
                        .font(.system(size: 28, weight: .black, design: .serif))
                        .foregroundColor(.white)

                    Text(resultMessage)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.white.opacity(0.74))
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                }

                gradeResultCard

                HStack(spacing: 12) {
                    Label(
                        L.choose(
                            zh: "今日剩余 \(state.rewardedRefineRemainingAttempts) 次",
                            zhHant: "今日剩餘 \(state.rewardedRefineRemainingAttempts) 次",
                            ja: "本日残り \(state.rewardedRefineRemainingAttempts) 回",
                            en: "\(state.rewardedRefineRemainingAttempts) attempts left today"
                        ),
                        systemImage: "sparkles"
                    )
                    Label(currentGradeSummary, systemImage: "leaf.fill")
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.58))

                Button {
                    state.dismissRewardedRefineResult()
                } label: {
                    Text(
                        event?.success == true
                            ? L.choose(zh: "继续修行", zhHant: "繼續修行", ja: "修行を続ける", en: "Continue")
                            : L.choose(zh: "收下此果", zhHant: "收下此果", ja: "結果を受け取る", en: "Accept")
                    )
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(resultButtonGradient)
                        )
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
            .padding(26)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color(red: 18/255, green: 22/255, blue: 28/255))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(resultColor.opacity(0.25), lineWidth: 1)
            )
            .shadow(color: resultColor.opacity(0.16), radius: 22, y: 10)
            .padding(.horizontal, 28)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }

    private var gradeResultCard: some View {
        HStack(spacing: 14) {
            gradePill(
                title: L.choose(zh: "淬炼前", zhHant: "淬鍊前", ja: "錬成前", en: "Before"),
                grade: event?.previousRootGrade ?? state.rootGrade,
                emphasized: false
            )

            Image(systemName: event?.success == true ? "arrow.right.circle.fill" : "equal.circle.fill")
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(resultColor)

            gradePill(
                title: event?.success == true
                    ? L.choose(zh: "淬炼后", zhHant: "淬鍊後", ja: "錬成後", en: "After")
                    : L.choose(zh: "当前品阶", zhHant: "當前品階", ja: "現在の品階", en: "Current Grade"),
                grade: event?.resultRootGrade ?? state.rootGrade,
                emphasized: true
            )
        }
        .padding(.vertical, 4)
    }

    private func gradePill(title: String, grade: RootGrade, emphasized: Bool) -> some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white.opacity(0.5))

            if let icon = gradeUIImage(for: grade) {
                Image(uiImage: icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: emphasized ? 44 : 40, height: emphasized ? 44 : 40)
            }

            Text(gradeName(grade))
                .font(.system(size: emphasized ? 24 : 22, weight: .black))
                .foregroundColor(gradeColor(for: grade))

            Text(gradeDescription(for: grade))
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.58))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(gradeColor(for: grade).opacity(emphasized ? 0.34 : 0.14), lineWidth: 1)
        )
    }

    private var resultTitle: String {
        event?.success == true
            ? L.choose(zh: "天道青睐，灵根升阶", zhHant: "天道青睞，靈根升階", ja: "天道に選ばれ、霊根が昇階した", en: "Heaven favors you. Your spirit root advanced.")
            : L.choose(zh: "天道考验，此丹无缘", zhHant: "天道考驗，此丹無緣", ja: "天道の試練により、この丹とは縁がなかった", en: "Heaven tests you. This pill was not your fate.")
    }

    private var resultMessage: String {
        if event?.success == true {
            return L.choose(
                zh: "灵气洗髓伐脉，根骨更进一步。此后机缘加成也将随之提升。",
                zhHant: "靈氣洗髓伐脈，根骨更進一步。此後機緣加成也將隨之提升。",
                ja: "霊気が髄を洗い脈を拓き、根骨はさらに一段高まった。これからの機縁加成も伸びていく。",
                en: "Spiritual essence refines your meridians and advances your foundation. Future fortune bonuses will grow with it."
            )
        }
        return L.choose(
            zh: "这次淬炼未能突破桎梏，但灵根底蕴仍在。稍后再试，也许便是下一场造化。",
            zhHant: "這次淬鍊未能突破桎梏，但靈根底蘊仍在。稍後再試，也許便是下一場造化。",
            ja: "今回は殻を破れなかったが、霊根の素地は失われていない。次こそが造化の時かもしれない。",
            en: "This refinement did not break through, but your spirit root's foundation remains. Another attempt may bring fortune."
        )
    }

    private var resultSymbol: String {
        event?.success == true ? "sparkles" : "moon.stars"
    }

    private var resultColor: Color {
        event?.success == true ? Color(hex: "#FBBF24") : Color(hex: "#60A5FA")
    }

    private var resultButtonGradient: LinearGradient {
        LinearGradient(
            colors: event?.success == true
                ? [Color(hex: "#FCD34D"), Color(hex: "#F59E0B")]
                : [Color(hex: "#93C5FD"), Color(hex: "#60A5FA")],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    private var currentGradeSummary: String {
        L.choose(
            zh: "灵根 \(gradeName(event?.resultRootGrade ?? state.rootGrade))",
            zhHant: "靈根 \(gradeName(event?.resultRootGrade ?? state.rootGrade))",
            ja: "霊根 \(gradeName(event?.resultRootGrade ?? state.rootGrade))",
            en: "\(gradeName(event?.resultRootGrade ?? state.rootGrade)) Spirit Root"
        )
    }

    private func gradeName(_ grade: RootGrade) -> String {
        grade.displayName
    }

    private func gradeDescription(for grade: RootGrade) -> String {
        switch grade {
        case .lower:
            return L.choose(zh: "初显灵性", zhHant: "初顯靈性", ja: "霊性が芽生えた", en: "Awakening")
        case .middle:
            return L.choose(zh: "灵脉通明", zhHant: "靈脈通明", ja: "霊脈が澄み渡る", en: "Clear Meridians")
        case .upper:
            return L.choose(zh: "天资卓绝", zhHant: "天資卓絕", ja: "天賦は卓越している", en: "Heaven-Gifted")
        }
    }

    private func gradeColor(for grade: RootGrade) -> Color {
        switch grade {
        case .lower:
            return Color(hex: "#60A5FA")
        case .middle:
            return Color(hex: "#A78BFA")
        case .upper:
            return Color(hex: "#FBBF24")
        }
    }

    private func gradeUIImage(for grade: RootGrade) -> UIImage? {
        let name: String
        switch grade {
        case .lower:
            name = "下品"
        case .middle:
            name = "中品"
        case .upper:
            name = "上品"
        }

        if let image = UIImage(named: name) {
            return image
        }
        if let url = Bundle.main.url(forResource: name, withExtension: "png") {
            return UIImage(contentsOfFile: url.path)
        }
        return nil
    }
}

// MARK: - 渡劫确认弹窗

struct PhoneTribulationConfirmOverlay: View {
    @Environment(CultivationState.self) private var state

    var body: some View {
        ZStack {
            Color.black.opacity(0.5)
                .ignoresSafeArea()
                .onTapGesture {
                    state.cancelPhoneTribulation()
                }

            VStack(spacing: 20) {
                Image(systemName: "bolt.horizontal.fill")
                    .font(.system(size: 40))
                    .foregroundColor(.yellow)
                    .padding(.top, 8)

                Text(L.text("tribulation.confirm.title"))
                    .font(.system(size: 24, weight: .black))
                    .foregroundColor(.yellow)

                Text(L.text("tribulation.confirm.message"))
                    .font(.system(size: 15))
                    .foregroundColor(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)

                HStack(spacing: 16) {
                    Button {
                        state.cancelPhoneTribulation()
                    } label: {
                        Text(L.text("tribulation.cancel"))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white.opacity(0.7))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color.white.opacity(0.08))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .stroke(Color.white.opacity(0.15), lineWidth: 1)
                                    )
                            )
                    }
                    .buttonStyle(.plain)

                    Button {
                        state.confirmPhoneTribulation()
                    } label: {
                        Text(L.text("tribulation.confirm"))
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(LinearGradient(
                                        colors: [Color(hex: "#FBBF24"), Color(hex: "#F59E0B")],
                                        startPoint: .leading, endPoint: .trailing
                                    ))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(24)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color(red: 18/255, green: 22/255, blue: 28/255))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.yellow.opacity(0.15), lineWidth: 1)
            )
            .shadow(color: Color.yellow.opacity(0.1), radius: 20, y: 4)
            .padding(.horizontal, 32)
        }
        .transition(.opacity)
    }
}

// MARK: - 渡劫动画（播放 mp4 或 fallback 文字动画）

struct PhoneTribulationVideoOverlay: View {
    @Environment(CultivationState.self) private var state
    @State private var player: AVPlayer?
    @State private var useFallback = false
    @State private var lightningOpacity: Double = 0
    @State private var textOpacity: Double = 0
    @State private var progress: Double = 0

    private var videoName: String {
        state.phoneTribSuccess
            ? "tribulation_success_phone"
            : "tribulation_failure_phone"
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let player, !useFallback {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
                    .disabled(true)
            } else {
                fallbackAnimationView
            }
        }
        .ignoresSafeArea()
        .transition(.opacity)
        .onAppear { startVideo() }
    }

    private var fallbackAnimationView: some View {
        ZStack {
            Color(red: 10/255, green: 8/255, blue: 20/255).ignoresSafeArea()

            ZStack {
                ForEach(0..<5, id: \.self) { i in
                    Rectangle()
                        .fill(Color.white.opacity(lightningOpacity * 0.6))
                        .frame(width: 2, height: 300)
                        .rotationEffect(.degrees(Double.random(in: -30...30)))
                        .offset(x: CGFloat.random(in: -120...120), y: CGFloat.random(in: -200...0))
                }
            }

            VStack(spacing: 16) {
                Text(L.text("tribulation.fallback"))
                    .font(.system(size: 24, weight: .heavy))
                    .foregroundColor(.white)
                    .opacity(textOpacity)

                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .tint(.yellow)
                    .frame(width: 200)
                    .opacity(textOpacity)
            }
        }
    }

    private func startVideo() {
        if let url = Bundle.main.url(forResource: videoName, withExtension: "mp4") {
            let avPlayer = AVPlayer(url: url)
            player = avPlayer

            NotificationCenter.default.addObserver(
                forName: .AVPlayerItemDidPlayToEndTime,
                object: avPlayer.currentItem,
                queue: .main
            ) { _ in
                state.finishPhoneTribulationAnimation()
            }

            avPlayer.play()
        } else {
            useFallback = true
            startFallbackAnimation()
        }
    }

    private func startFallbackAnimation() {
        let duration: TimeInterval = 6.0

        withAnimation(.easeIn(duration: 0.5)) {
            textOpacity = 1.0
        }

        let timer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { t in
            withAnimation(.easeInOut(duration: 0.15)) {
                lightningOpacity = Double.random(in: 0.3...1.0)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                withAnimation(.easeOut(duration: 0.1)) {
                    lightningOpacity = 0
                }
            }
        }

        withAnimation(.linear(duration: duration)) {
            progress = 1.0
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + duration) {
            timer.invalidate()
            state.finishPhoneTribulationAnimation()
        }
    }
}

// MARK: - 轮回结算单

struct PhoneReincarnationSummaryOverlay: View {
    @Environment(CultivationState.self) private var state

    var body: some View {
        ZStack {
            Color.black.opacity(0.95)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 0) {
                    Spacer().frame(height: 80)

                    Text(L.text("summary.book"))
                        .font(.system(size: 14, weight: .medium))
                        .tracking(6)
                        .foregroundColor(.white.opacity(0.5))

                    Text(L.text("summary.title"))
                        .font(.system(size: 32, weight: .black, design: .serif))
                        .foregroundColor(.white)
                        .padding(.top, 4)

                    Spacer().frame(height: 36)

                    Text(L.text("summary.outcome"))
                        .font(.system(size: 14))
                        .foregroundColor(.white.opacity(0.5))

                    Text(state.phoneTribSuccess ? L.text("summary.success") : L.text("summary.failure"))
                        .font(.system(size: 28, weight: .black))
                        .foregroundColor(state.phoneTribSuccess
                                         ? Color(hex: "#FBBF24")
                                         : Color(hex: "#EF4444"))
                        .padding(.top, 4)

                    Text(state.phoneTribSuccess
                         ? L.text("summary.success_desc")
                         : L.text("summary.failure_desc"))
                        .font(.system(size: 15))
                        .foregroundColor(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                        .padding(.top, 8)

                    Spacer().frame(height: 40)

                    dividerLine

                    Text(L.text("summary.records"))
                        .font(.system(size: 13, weight: .medium))
                        .tracking(4)
                        .foregroundColor(.white.opacity(0.4))
                        .padding(.vertical, 16)

                    dividerLine

                    Spacer().frame(height: 24)

                    summaryRow(
                        icon: "🌩️",
                        label: L.text("summary.fail_count"),
                        value: L.format("summary.times", "\(state.displayTribFailureCount)"),
                        bonus: state.displayTribFailureCount > 0
                            ? L.format("summary.bonus", "\(state.displayTribFailureBonusPercent)")
                            : nil,
                        color: Color(hex: "#EF4444")
                    )

                    Spacer().frame(height: 16)

                    summaryRow(
                        icon: "✨",
                        label: L.text("summary.success_count"),
                        value: L.format("summary.times", "\(state.displayTribSuccessCount)"),
                        bonus: nil,
                        color: Color(hex: "#FBBF24")
                    )

                    Spacer().frame(height: 50)

                    Button {
                        state.startPhoneNextLife()
                    } label: {
                        Text(L.text("summary.next_life"))
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 48)
                            .padding(.vertical, 16)
                            .background(
                                Capsule()
                                    .fill(LinearGradient(
                                        colors: [Color(hex: "#FBBF24"), Color(hex: "#F59E0B")],
                                        startPoint: .leading, endPoint: .trailing
                                    ))
                            )
                            .shadow(color: Color(hex: "#FBBF24").opacity(0.4), radius: 12, y: 4)
                    }
                    .buttonStyle(.plain)

                    Spacer().frame(height: 80)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .transition(.opacity)
    }

    private var dividerLine: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .frame(height: 1)
            .padding(.horizontal, 40)
    }

    private func summaryRow(icon: String, label: String, value: String, bonus: String?, color: Color) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                Text(icon)
                    .font(.system(size: 20))
                Text(label)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.white.opacity(0.7))
                Spacer()
                Text(value)
                    .font(.system(size: 18, weight: .bold, design: .monospaced))
                    .foregroundColor(color)
            }
            .padding(.horizontal, 40)

            if let bonus {
                Text(bonus)
                    .font(.system(size: 13))
                    .foregroundColor(color.opacity(0.8))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 40)
            }
        }
    }
}

// MARK: - Toast 提示

struct PhoneManualAwakeningOverlay: View {
    @Environment(CultivationState.self) private var state

    var body: some View {
        if let rawID = state.phoneManualAwakeningManualID,
           let manualID = ManualID(rawIdentifier: rawID) {
            PhoneManualAwakeningSequencePlayer(manualID: manualID) {
                state.finishPhoneManualAwakening()
            }
            .transition(.opacity)
        }
    }
}

private struct PhoneManualAwakeningSequencePlayer: View {
    let manualID: ManualID
    let onFinished: () -> Void

    @State private var frameURLs: [URL] = []
    @State private var startDate = Date()
    @State private var player: AVAudioPlayer?
    @State private var finishWorkItem: DispatchWorkItem?
    @State private var didFinish = false

    private let fallbackFPS: Double = 24.0
    private let fallbackDuration: Double = 3.2

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            TimelineView(.animation(minimumInterval: 1.0 / fallbackFPS)) { context in
                if let frameURL = currentFrameURL(at: context.date),
                   let image = UIImage(contentsOfFile: frameURL.path) {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.black)
                } else {
                    Color.black
                }
            }
            .ignoresSafeArea()

//            VStack(spacing: 8) {
//                Spacer()
//
//                Text(manualID.title)
//                    .font(.system(size: 28, weight: .bold, design: .serif))
//                    .foregroundColor(Color(hex: "#FCD34D"))
//
//                Text(L.choose(
//                    zh: "参悟中…",
//                    zhHant: "參悟中…",
//                    ja: "参悟中…",
//                    en: "Awakening..."
//                ))
//                .font(.system(size: 14, weight: .medium))
//                .foregroundColor(.white.opacity(0.82))
//
//                Spacer().frame(height: 44)
//            }
//            .padding(.horizontal, 24)
        }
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
        frameURLs = manualAwakeningFrameURLs()
        startDate = Date()
        setupAudio()
        scheduleFinish(after: playbackDuration)
    }

    private func manualAwakeningFrameURLs() -> [URL] {
        let fileManager = FileManager.default
        if let resourceURL = Bundle.main.resourceURL {
            let folderURL = resourceURL.appendingPathComponent("秘籍参悟", isDirectory: true)
            if let urls = try? fileManager.contentsOfDirectory(at: folderURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                let frames = sortedManualAwakeningFrameURLs(
                    urls.filter { ["png", "jpg", "jpeg"].contains($0.pathExtension.lowercased()) }
                )
                if !frames.isEmpty {
                    return frames
                }
            }
        }

        let nestedPNGs = Bundle.main.urls(forResourcesWithExtension: "png", subdirectory: "秘籍参悟") ?? []
        let nestedJPGs = Bundle.main.urls(forResourcesWithExtension: "jpg", subdirectory: "秘籍参悟") ?? []
        let nestedJPEGs = Bundle.main.urls(forResourcesWithExtension: "jpeg", subdirectory: "秘籍参悟") ?? []
        let nestedFrames = sortedManualAwakeningFrameURLs(nestedPNGs + nestedJPGs + nestedJPEGs)
        if !nestedFrames.isEmpty {
            return nestedFrames
        }

        // 兼容 Xcode 将资源平铺到 bundle 根目录的情况。
        let flatPNGs = Bundle.main.urls(forResourcesWithExtension: "png", subdirectory: nil) ?? []
        let flatJPGs = Bundle.main.urls(forResourcesWithExtension: "jpg", subdirectory: nil) ?? []
        let flatJPEGs = Bundle.main.urls(forResourcesWithExtension: "jpeg", subdirectory: nil) ?? []
        let flatFrames = (flatPNGs + flatJPGs + flatJPEGs).filter { url in
            url.deletingPathExtension().lastPathComponent.hasPrefix("参悟_")
        }
        return sortedManualAwakeningFrameURLs(flatFrames)
    }

    private func manualAwakeningFrameIndex(_ url: URL) -> Int {
        let name = url.deletingPathExtension().lastPathComponent
        guard let suffix = name.split(separator: "_").last else { return 0 }
        return Int(suffix) ?? 0
    }

    private func sortedManualAwakeningFrameURLs(_ urls: [URL]) -> [URL] {
        urls.sorted { lhs, rhs in
            let lhsIndex = manualAwakeningFrameIndex(lhs)
            let rhsIndex = manualAwakeningFrameIndex(rhs)
            if lhsIndex != rhsIndex {
                return lhsIndex < rhsIndex
            }
            return lhs.lastPathComponent < rhs.lastPathComponent
        }
    }

    private func setupAudio() {
        if let resourceURL = Bundle.main.resourceURL {
            let url = resourceURL
                .appendingPathComponent("秘籍参悟", isDirectory: true)
                .appendingPathComponent("参悟.mp3")
            if FileManager.default.fileExists(atPath: url.path) {
                player = try? AVAudioPlayer(contentsOf: url)
            }
        }
        if player == nil, let url = Bundle.main.url(forResource: "参悟", withExtension: "mp3", subdirectory: "秘籍参悟") {
            player = try? AVAudioPlayer(contentsOf: url)
        }
        if player == nil, let url = Bundle.main.url(forResource: "参悟", withExtension: "mp3") {
            player = try? AVAudioPlayer(contentsOf: url)
        }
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

struct PhoneToastView: View {
    let message: String

    var body: some View {
        VStack {
            Spacer()

            Text(message)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.black)
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .background(
                    Capsule()
                        .fill(Color(red: 255/255, green: 255/255, blue: 255/255).opacity(1.0))
                )
                .shadow(color: .black.opacity(0.4), radius: 8, y: 4)
                .padding(.bottom, 80)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: message)
    }
}
