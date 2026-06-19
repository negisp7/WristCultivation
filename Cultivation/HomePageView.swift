//
//  HomePageView.swift
//  Cultivation
//
//  Created by Anting Li on 2026/1/12.
//

import SwiftUI
import AVFoundation
import UIKit

private let shareAppDownloadURL = "https://apps.apple.com/app/id6758002661"

struct HealthStats {
    let steps: Int
    let calories: Int
    let mindfulMinutes: Int
    let sleepHours: Double
}

struct HomePageView: View {
    @Environment(CultivationState.self) private var state
    var onShowMembershipPaywall: () -> Void = {}
    var onShowSpiritRootInfo: (SpiritRoot) -> Void = { _ in }
    var onTapTitleSwitch: () -> Void = {}
    
    var body: some View {
        GeometryReader { geo in
            let geoWidth = geo.size.width
            
            ScrollView(showsIndicators: false) {
                HomePageSnapshotView(
                    geoWidth: geoWidth,
                    isSnapshot: false,
                    topSafeArea: geo.safeAreaInsets.top,
                    onShowMembershipPaywall: onShowMembershipPaywall,
                    onShowSpiritRootInfo: onShowSpiritRootInfo,
                    onTapTitleSwitch: onTapTitleSwitch
                )
            }
            .scrollDismissesKeyboard(.immediately)
            .simultaneousGesture(
                TapGesture().onEnded {
                    dismissKeyboard()
                },
                including: .gesture
            )
            .background(Color.init(red: 13 / 255, green: 16 / 255, blue: 17 / 255).ignoresSafeArea())
            .alert(
                state.phoneAlert?.title ?? "",
                isPresented: Binding(
                    get: { state.phoneAlert != nil },
                    set: { if !$0 { state.phoneAlert = nil } }
                )
            ) {
                Button(L.text("common.ok"), role: .cancel) { state.phoneAlert = nil }
            } message: {
                Text(state.phoneAlert?.message ?? "")
            }
            .ignoresSafeArea()
        }
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}


struct HomePageSnapshotView: View {
    let geoWidth: CGFloat
    let isSnapshot: Bool
    var topSafeArea: CGFloat = 0
    /// 运行时主页用于触发会员弹窗，快照渲染时默认不做事
    var onShowMembershipPaywall: () -> Void = {}
    var onShowSpiritRootInfo: (SpiritRoot) -> Void = { _ in }
    var onTapTitleSwitch: () -> Void = {}

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 24) {
                let heroHeight = geoWidth * 1764.0 / 1176.0
                
                VStack(spacing: -80) {
                    RealmHeroView(
                        isSnapshot: isSnapshot,
                        onShowMembershipPaywall: onShowMembershipPaywall
                    )
                        .frame(height: heroHeight)

                    RealmStatusCard(
                        onShowMembershipPaywall: onShowMembershipPaywall,
                        onShowSpiritRootInfo: onShowSpiritRootInfo
                    )
                        .padding(.top, 12)
                }

                StatsGridView()
            }
            .padding(.bottom, isSnapshot ? 40 : 96)
            .background(
                Color(red: 13/255, green: 16/255, blue: 17/255)
            )
            
            ProfileHeaderView(
                isSnapshot: isSnapshot,
                onShare: {
                    shareImage()
                },
                onShowVIP: onShowMembershipPaywall,
                onTapTitle: onTapTitleSwitch
            )
            .padding(.top, topSafeArea)
        }
    }
}

struct PhoneSpiritRootInfoOverlay: View {
    @Environment(CultivationState.self) private var state
    @State private var wechatShare = WechatShareService.shared
    let spiritRoot: SpiritRoot
    let onDismiss: () -> Void
    @State private var refineFrameURLs: [URL] = []
    @State private var refinePlaybackStartDate = Date()
    @State private var refineAudioPlayer: AVAudioPlayer?
    @State private var refineFinishWorkItem: DispatchWorkItem?
    @State private var playingRefineEventID: UUID?
    @State private var isRewardedAdRequesting = false

    private let refineFallbackDuration: Double = 3.2
    private let refineFallbackFPS: Double = 24.0

    var body: some View {
        ZStack {
            Color.black.opacity(0.7)
                .ignoresSafeArea()
                .onTapGesture(perform: onDismiss)

            if L.isChineseLanguage {
                chinesePopup
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else {
                simplifiedPopup
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
    }

    private var refineActionEnabled: Bool {
        !isRewardedAdRequesting
            && !state.phoneRewardedRefineAnimating
            && (state.canUseRefinePillFromInventory || state.canWatchRefineAdForPill)
    }

    private var displayRootGrade: RootGrade {
        if state.phoneRewardedRefineAnimating, let event = state.latestRewardedRefineEvent {
            return event.previousRootGrade
        }
        return state.rootGrade
    }

    private var refineActionTitle: String {
        if state.rootGrade == .upper {
            return L.choose(
                zh: "已达上品·天道圆满",
                zhHant: "已達上品·天道圓滿",
                ja: "上品到達・天道円満",
                en: "High Grade Reached"
            )
        }

        if state.rewardedRefineRemainingAttempts <= 0 {
            return L.choose(
                zh: "今日淬灵丹已尽",
                zhHant: "今日淬靈丹已盡",
                ja: "本日の淬霊丹は尽きた",
                en: "No Pills Left Today"
            )
        }

        if isRewardedAdRequesting, state.canWatchRefineAdForPill {
            return L.choose(
                zh: "天道机缘降临中...",
                zhHant: "天道機緣降臨中...",
                ja: "天道機縁を呼び寄せ中...",
                en: "Loading Fortune..."
            )
        }

        if state.canUseRefinePillFromInventory {
            return L.choose(
                zh: "淬灵",
                zhHant: "淬靈",
                ja: "淬霊",
                en: "Refine"
            )
        }

        if state.canWatchRefineAdForPill {
            return L.choose(
                zh: "观天道机缘·获取淬灵丹",
                zhHant: "觀天道機緣·獲取淬靈丹",
                ja: "天道機縁を観る・淬霊丹を得る",
                en: "Watch Fortune · Get Pill"
            )
        }

        return L.choose(
            zh: "今日淬灵丹已尽·明日再来",
            zhHant: "今日淬靈丹已盡·明日再來",
            ja: "本日の淬霊丹は尽きた・また明日",
            en: "No Pills Left Today"
        )
    }

    private func handleRefineAction() {
        guard !isRewardedAdRequesting else { return }
        guard !state.phoneRewardedRefineAnimating else { return }
        if state.canUseRefinePillFromInventory {
            _ = state.useRefinePillFromInventory()
            return
        }

        guard state.canWatchRefineAdForPill else { return }
        Task { @MainActor in
            isRewardedAdRequesting = true
            let result = await PhoneAdService.shared.showRewardedRefineAd()
            isRewardedAdRequesting = false
            state.handleRewardedRefineAdResult(result)
        }
    }

    private var chinesePopup: some View {
        VStack(spacing: 10) {
            HStack(alignment: .center) {
                HStack(spacing: 0) {
                    Text(spiritRoot.name)
                        .font(.system(size: 24, weight: .black))
                        .foregroundColor(spiritRoot.color)
                    if spiritRoot.isValid {
                        gradeIconStage
                    }
                }
                Spacer()
                spiritRootShareControl
                Button(action: onDismiss) {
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
                Text(L.choose(zh: "品阶效果一览", zhHant: "品階效果一覽", ja: "Grade Effects", en: "Grade Effects"))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.6))

                ForEach(effectRows, id: \.grade) { row in
                    HStack(spacing: 10) {
                        Text(row.grade.displayName)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.82))
                            .frame(width: 28, alignment: .leading)
                        Text(row.effect)
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.86))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(row.multiplier)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(row.grade == displayRootGrade ? spiritRoot.color : .white.opacity(0.68))
                        if row.grade == displayRootGrade {
                            Text(L.choose(zh: "当前", zhHant: "當前", ja: "現在", en: "Now"))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white.opacity(0.68))
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(row.grade == displayRootGrade ? spiritRoot.color.opacity(0.16) : Color.white.opacity(0.04))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(row.grade == displayRootGrade ? spiritRoot.color.opacity(0.56) : Color.white.opacity(0.08), lineWidth: 1)
                    )
                }
            }

            if spiritRoot.isValid && !state.shouldHideRefineEntryForCurrentRoot {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(L.choose(
                            zh: "当前可用 \(state.rewardedRefineRemainingAttempts) 颗",
                            zhHant: "當前可用 \(state.rewardedRefineRemainingAttempts) 顆",
                            ja: "現在利用可能 \(state.rewardedRefineRemainingAttempts)",
                            en: "\(state.rewardedRefineRemainingAttempts) available now"
                        ))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white.opacity(0.86))

                        Spacer()

                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            Text(nextResetCountdown(reference: context.date))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Color(hex: "#FCD34D"))
                        }
                    }

                    HStack(spacing: 6) {
                        ForEach(0..<state.remainingGiftedRefinePills, id: \.self) { _ in
                            refinePillSourceIcon(
                                source: .gifted
                            )
                        }
                        ForEach(0..<state.remainingAdRefinePills, id: \.self) { _ in
                            refinePillSourceIcon(
                                source: .ad
                            )
                        }
                    }

                    Button(action: handleRefineAction) {
                        HStack(spacing: 8) {
                            if isRewardedAdRequesting {
                                ProgressView()
                                    .progressViewStyle(.circular)
                                    .tint(refineActionEnabled ? Color(red: 46 / 255, green: 30 / 255, blue: 12 / 255) : .white.opacity(0.72))
                                    .scaleEffect(0.82)
                                    .frame(width: 16, height: 16)
                            }
                            Text(refineActionTitle)
                                .font(.system(size: 15, weight: .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)
                        }
                        .foregroundColor(refineActionEnabled ? Color(red: 46 / 255, green: 30 / 255, blue: 12 / 255) : .white.opacity(0.65))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            Capsule()
                                .fill(refineActionEnabled ? spiritRoot.color : Color.white.opacity(0.12))
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!refineActionEnabled)

                    Text(refineActionHint)
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.52))
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .padding(.top, 2)
            } else {
                Text(L.choose(
                    zh: "天道不公，此乃命数",
                    zhHant: "天道不公，此乃命數",
                    ja: "天道は不公平。これもまた宿命",
                    en: "Heaven is unfair. This is your fate."
                ))
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.68))
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 6)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 18)
        .frame(maxWidth: 340)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.black)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(spiritRoot.color.opacity(0.38), lineWidth: 1)
        )
        .shadow(color: spiritRoot.color.opacity(0.25), radius: 20, x: 0, y: 10)
        .padding(.horizontal, 24)
        .onAppear {
            startInlineRefinePlaybackIfNeeded(forceRestart: false)
        }
        .onChange(of: state.phoneRewardedRefineAnimating) { _, _ in
            startInlineRefinePlaybackIfNeeded(forceRestart: false)
            if !state.phoneRewardedRefineAnimating {
                cleanupInlineRefinePlayback()
            }
        }
        .onChange(of: state.latestRewardedRefineEvent?.id) { _, _ in
            startInlineRefinePlaybackIfNeeded(forceRestart: true)
        }
        .onDisappear {
            cleanupInlineRefinePlayback()
        }
    }

    private var simplifiedPopup: some View {
        VStack(spacing: 14) {
            HStack {
                Spacer()
                spiritRootShareControl
            }

            Text(spiritRoot.name)
                .font(.system(size: 25, weight: .black))
                .foregroundColor(spiritRoot.color)

            Text(spiritRoot.popupDescription)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.white.opacity(0.82))
                .multilineTextAlignment(.center)
                .lineSpacing(3)

            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 13, weight: .bold))
                Text(spiritRoot.effectBadgeText)
                    .font(.system(size: 13, weight: .semibold))
                    .multilineTextAlignment(.center)
            }
            .foregroundColor(spiritRoot.color)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(spiritRoot.color.opacity(0.14))
            )

            Button(action: onDismiss) {
                Text(L.choose(zh: "知道了", zhHant: "知道了", ja: "分かった", en: "Got it"))
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(Color(red: 46 / 255, green: 30 / 255, blue: 12 / 255))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        Capsule()
                            .fill(spiritRoot.color)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 24)
        .frame(maxWidth: 300)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(Color.black)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(spiritRoot.color.opacity(0.48), lineWidth: 1)
        )
        .shadow(color: spiritRoot.color.opacity(0.34), radius: 22, x: 0, y: 10)
        .padding(.horizontal, 36)
    }

    @ViewBuilder
    private var spiritRootShareControl: some View {
        if wechatShare.isWechatAvailable {
            HStack(spacing: 6) {
                if state.shouldShowSpiritRootWechatRewardBadge {
                    HStack(spacing: 3) {
                        Image("淬灵丹_1")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 16, height: 16)
                        Text("×\(GameConfig.Wechat.spiritRootShareRewardPills)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Color(hex: "#FCD34D"))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(Color(hex: "#FCD34D").opacity(0.14))
                    )
                }

                Button {
                    wechatShare.shareToWechatFriend(
                        source: .spiritRoot,
                        realmID: state.realmID
                    )
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.black)
                        .frame(width: 24, height: 24)
                        .background(Color(hex: "#FCD34D"))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(wechatShare.isSharing)
            }
        }
    }

    private var effectRows: [GradeEffectRow] {
        [
            GradeEffectRow(grade: .lower, effect: effectText(for: .lower), multiplier: "×1.0"),
            GradeEffectRow(grade: .middle, effect: effectText(for: .middle), multiplier: "×2.0"),
            GradeEffectRow(grade: .upper, effect: effectText(for: .upper), multiplier: "×3.0")
        ]
    }

    private var gradeIconStage: some View {
        ZStack {
            if state.phoneRewardedRefineAnimating {
                TimelineView(.animation(minimumInterval: 1.0 / refineFallbackFPS)) { context in
                    if let frameURL = currentRefineFrameURL(at: context.date),
                       let image = UIImage(contentsOfFile: frameURL.path) {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 64, height: 64)
                    } else if let icon = gradeUIImage(for: displayRootGrade) {
                        Image(uiImage: icon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 64, height: 64)
                    } else {
                        Text(displayRootGrade.displayName)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(spiritRoot.color)
                    }
                }
                .allowsHitTesting(false)
            } else if let icon = gradeUIImage(for: displayRootGrade) {
                Image(uiImage: icon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 64, height: 64)
            } else {
                Text(displayRootGrade.displayName)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(spiritRoot.color)
            }
        }
        .frame(width: 64, height: 64)
    }

    @ViewBuilder
    private func refinePillSourceIcon(source: RefinePillSource) -> some View {
        let name = source == .gifted ? "淬灵丹_1" : "淬灵丹_2"
        if UIImage(named: name) != nil {
            Image(name)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 14, height: 14)
        } else {
            Text(source == .gifted ? "1" : "2")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.white.opacity(0.88))
                .frame(width: 14, height: 14)
                .background(Circle().fill(Color.white.opacity(0.2)))
        }
    }

    private var refineActionHint: String {
        if isRewardedAdRequesting {
            return L.choose(
                zh: "正在请求天道机缘，请稍候",
                zhHant: "正在請求天道機緣，請稍候",
                ja: "天道機縁を読み込み中です",
                en: "Loading the ad. Please wait."
            )
        }

        if state.canUseRefinePillFromInventory {
            return L.choose(
                zh: "将消耗 1 颗库存淬灵丹并立即服用",
                zhHant: "將消耗 1 顆庫存淬靈丹並立即服用",
                ja: "所持の淬霊丹を1個消費して即時使用します",
                en: "Consumes 1 pill from inventory and uses it immediately"
            )
        }
        return L.choose(
            zh: "观看约30秒广告，获得淬灵丹并立即服用",
            zhHant: "觀看約30秒廣告，獲得淬靈丹並立即服用",
            ja: "約30秒の広告視聴で淬霊丹を獲得し即時使用します",
            en: "Watch an ad to get a pill and use it immediately"
        )
    }

    private func effectText(for grade: RootGrade) -> String {
        switch spiritRoot.id {
        case "gold":
            return L.choose(
                zh: "SSR级事件概率 +\(goldSSRBonus(for: grade))%",
                zhHant: "SSR級事件機率 +\(goldSSRBonus(for: grade))%",
                ja: "SSR発生率 +\(goldSSRBonus(for: grade))%",
                en: "SSR chance +\(goldSSRBonus(for: grade))%"
            )
        case "wood":
            return L.choose(
                zh: "SR增益持续回合 +\(woodBuffTurns(for: grade))",
                zhHant: "SR增益持續回合 +\(woodBuffTurns(for: grade))",
                ja: "SRバフ継続 +\(woodBuffTurns(for: grade))",
                en: "SR buff duration +\(woodBuffTurns(for: grade))"
            )
        case "water":
            return L.choose(
                zh: "SR减益持续回合 -\(waterDebuffReduction(for: grade))",
                zhHant: "SR減益持續回合 -\(waterDebuffReduction(for: grade))",
                ja: "SRデバフ継続 -\(waterDebuffReduction(for: grade))",
                en: "SR debuff duration -\(waterDebuffReduction(for: grade))"
            )
        case "fire":
            return L.choose(
                zh: "R级斗法胜率 +\(fireBattleBonus(for: grade))%",
                zhHant: "R級鬥法勝率 +\(fireBattleBonus(for: grade))%",
                ja: "R戦闘勝率 +\(fireBattleBonus(for: grade))%",
                en: "R battle win rate +\(fireBattleBonus(for: grade))%"
            )
        case "earth":
            return L.choose(
                zh: "云游灵力收益 +\(earthQiBonus(for: grade))%",
                zhHant: "雲遊靈力收益 +\(earthQiBonus(for: grade))%",
                ja: "巡遊霊力獲得 +\(earthQiBonus(for: grade))%",
                en: "Journey spiritual gain +\(earthQiBonus(for: grade))%"
            )
        default:
            return L.choose(
                zh: "暂无额外灵根加成",
                zhHant: "暫無額外靈根加成",
                ja: "追加の霊根補正なし",
                en: "No extra spirit root bonus"
            )
        }
    }

    private func nextResetCountdown(reference: Date) -> String {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: reference)
        guard let next = calendar.date(byAdding: .day, value: 1, to: startOfToday) else {
            return "--:--:--"
        }
        let seconds = max(0, Int(next.timeIntervalSince(reference)))
        let hour = seconds / 3600
        let minute = (seconds % 3600) / 60
        let second = seconds % 60
        return String(format: "%02d:%02d:%02d", hour, minute, second)
    }

    private func goldSSRBonus(for grade: RootGrade) -> Int {
        switch grade {
        case .lower: return 1
        case .middle: return 2
        case .upper: return 3
        }
    }

    private func woodBuffTurns(for grade: RootGrade) -> Int {
        switch grade {
        case .lower: return 1
        case .middle: return 2
        case .upper: return 3
        }
    }

    private func waterDebuffReduction(for grade: RootGrade) -> Int {
        switch grade {
        case .lower: return 1
        case .middle: return 2
        case .upper: return 3
        }
    }

    private func fireBattleBonus(for grade: RootGrade) -> Int {
        switch grade {
        case .lower: return 3
        case .middle: return 6
        case .upper: return 9
        }
    }

    private func earthQiBonus(for grade: RootGrade) -> Int {
        switch grade {
        case .lower: return 5
        case .middle: return 10
        case .upper: return 15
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

    private func startInlineRefinePlaybackIfNeeded(forceRestart: Bool) {
        guard state.phoneRewardedRefineAnimating else { return }
        guard let event = state.latestRewardedRefineEvent else { return }

        if !forceRestart, playingRefineEventID == event.id {
            return
        }

        cleanupInlineRefinePlayback(resetPlayingEventID: false)
        playingRefineEventID = event.id

        guard let clip = refineSequenceClip(for: event) else {
            DispatchQueue.main.async {
                state.completeRewardedRefineAnimationIfNeeded()
            }
            return
        }

        refineFrameURLs = refineFrameURLs(forFolder: clip.folderName)
        refinePlaybackStartDate = Date()
        setupRefineAudio(forFolder: clip.folderName)

        if refineFrameURLs.isEmpty, refineAudioPlayer == nil {
            DispatchQueue.main.async {
                state.completeRewardedRefineAnimationIfNeeded()
            }
            return
        }

        scheduleRefinePlaybackCompletion(after: refinePlaybackDuration)
    }

    private func cleanupInlineRefinePlayback(resetPlayingEventID: Bool = true) {
        refineFinishWorkItem?.cancel()
        refineFinishWorkItem = nil
        refineAudioPlayer?.stop()
        refineAudioPlayer = nil
        refineFrameURLs = []
        if resetPlayingEventID {
            playingRefineEventID = nil
        }
    }

    private func currentRefineFrameURL(at date: Date) -> URL? {
        guard !refineFrameURLs.isEmpty else { return nil }
        let elapsed = max(0, date.timeIntervalSince(refinePlaybackStartDate))
        let totalDuration = max(refinePlaybackDuration, 0.01)
        let normalized = min(elapsed / totalDuration, 0.9999)
        let index = min(refineFrameURLs.count - 1, Int(normalized * Double(refineFrameURLs.count)))
        return refineFrameURLs[index]
    }

    private var refinePlaybackDuration: Double {
        max(refineAudioPlayer?.duration ?? 0, inferredRefineDurationFromFrames)
    }

    private var inferredRefineDurationFromFrames: Double {
        max(Double(refineFrameURLs.count) / refineFallbackFPS, refineFallbackDuration)
    }

    private func setupRefineAudio(forFolder folderName: String) {
        guard let url = refineAudioURL(forFolder: folderName) else { return }
        refineAudioPlayer?.stop()
        refineAudioPlayer = try? AVAudioPlayer(contentsOf: url)
        refineAudioPlayer?.numberOfLoops = 0
        refineAudioPlayer?.volume = 1.0
        refineAudioPlayer?.prepareToPlay()
        refineAudioPlayer?.play()
    }

    private func scheduleRefinePlaybackCompletion(after duration: Double) {
        refineFinishWorkItem?.cancel()
        let item = DispatchWorkItem { [state] in
            state.completeRewardedRefineAnimationIfNeeded()
        }
        refineFinishWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + max(0.2, duration), execute: item)
    }

    private func refineSequenceClip(for event: RewardedRefineResultEvent) -> RefineInlineSequenceClip? {
        switch (event.previousRootGrade, event.success) {
        case (.lower, true):
            return RefineInlineSequenceClip(folderName: "下品-中品成功")
        case (.lower, false):
            return RefineInlineSequenceClip(folderName: "下品-中品失败")
        case (.middle, true):
            return RefineInlineSequenceClip(folderName: "中品-上品成功")
        case (.middle, false):
            return RefineInlineSequenceClip(folderName: "中品-上品失败")
        case (.upper, _):
            return nil
        }
    }

    private func refineFrameURLs(forFolder folderName: String, bundle: Bundle = .main) -> [URL] {
        let fileManager = FileManager.default

        if let resourceURL = bundle.resourceURL {
            let folderURL = resourceURL.appendingPathComponent(folderName, isDirectory: true)
            if let frameURLs = try? fileManager.contentsOfDirectory(
                at: folderURL,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) {
                let sorted = sortedRefineFrameURLs(frameURLs.filter { ["png", "jpg", "jpeg"].contains($0.pathExtension.lowercased()) })
                if !sorted.isEmpty {
                    return sorted
                }
            }
        }

        var nestedURLs: [URL] = []
        for ext in ["png", "jpg", "jpeg"] {
            nestedURLs += bundle.urls(forResourcesWithExtension: ext, subdirectory: folderName) ?? []
        }
        let sortedNested = sortedRefineFrameURLs(nestedURLs)
        if !sortedNested.isEmpty {
            return sortedNested
        }

        var flatURLs: [URL] = []
        for ext in ["png", "jpg", "jpeg"] {
            flatURLs += bundle.urls(forResourcesWithExtension: ext, subdirectory: nil) ?? []
        }
        let filteredFlat = flatURLs.filter { url in
            url.deletingPathExtension().lastPathComponent.hasPrefix("\(folderName)_")
        }
        return sortedRefineFrameURLs(filteredFlat)
    }

    private func refineAudioURL(forFolder folderName: String, bundle: Bundle = .main) -> URL? {
        if let resourceURL = bundle.resourceURL {
            let nestedURL = resourceURL
                .appendingPathComponent(folderName, isDirectory: true)
                .appendingPathComponent("\(folderName).mp3")
            if FileManager.default.fileExists(atPath: nestedURL.path) {
                return nestedURL
            }
        }
        if let nestedURL = bundle.url(forResource: folderName, withExtension: "mp3", subdirectory: folderName) {
            return nestedURL
        }
        return bundle.url(forResource: folderName, withExtension: "mp3")
    }

    private func sortedRefineFrameURLs(_ urls: [URL]) -> [URL] {
        urls.sorted { lhs, rhs in
            let lhsIndex = refineFrameIndex(lhs)
            let rhsIndex = refineFrameIndex(rhs)
            if lhsIndex != rhsIndex {
                return lhsIndex < rhsIndex
            }
            return lhs.lastPathComponent < rhs.lastPathComponent
        }
    }

    private func refineFrameIndex(_ url: URL) -> Int {
        let name = url.deletingPathExtension().lastPathComponent
        guard let suffix = name.split(separator: "_").last else {
            return 0
        }
        return Int(suffix) ?? 0
    }
}

private struct GradeEffectRow {
    let grade: RootGrade
    let effect: String
    let multiplier: String
}

private enum RefinePillSource {
    case gifted
    case ad
}

private struct RefineInlineSequenceClip {
    let folderName: String
}

private extension SpiritRoot {
    var popupDescription: String {
        switch id {
        case "gold":
            return L.choose(zh: "金气凝神，天道机缘更易垂青。", zhHant: "金氣凝神，天道機緣更易垂青。", ja: "金気は神を凝らし、天道の機縁がより訪れやすくなる。", en: "Golden essence sharpens fate, making heavenly fortune easier to trigger.")
        case "wood":
            return L.choose(zh: "木息绵长，福缘护佑更久不散。", zhHant: "木息綿長，福緣護佑更久不散。", ja: "木の気は長く巡り、恩恵の加護がより長く続く。", en: "Wood energy lingers, allowing beneficial effects to last longer.")
        case "water":
            return L.choose(zh: "水意柔和，可化解更多负面侵扰。", zhHant: "水意柔和，可化解更多負面侵擾。", ja: "水の気は柔らかく、災いの影響をさらに和らげる。", en: "Water tempers adversity and reduces the duration of harmful effects.")
        case "fire":
            return L.choose(zh: "火势炽盛，斗法时更易压制对手。", zhHant: "火勢熾盛，鬥法時更易壓制對手。", ja: "火勢は激しく、闘法で相手を押し切りやすくなる。", en: "Flame surges fiercely, improving your advantage in battles.")
        case "earth":
            return L.choose(zh: "根基厚重，云游所得灵力更为稳健。", zhHant: "根基厚重，雲遊所得靈力更為穩健。", ja: "根基は重厚で、巡遊で得る霊力がより安定する。", en: "Earth steadies your foundation, increasing spiritual power gained from journeys.")
        default:
            return L.choose(zh: "灵息驳杂，暂时无法获得额外灵根加成。", zhHant: "靈息駁雜，暫時無法獲得額外靈根加成。", ja: "霊息が乱れており、追加の霊根補正は得られない。", en: "Its spiritual flow is unstable, so no extra root bonus is granted.")
        }
    }

    var effectBadgeText: String {
        switch id {
        case "gold":
            return L.choose(zh: "SSR 机缘触发概率提升", zhHant: "SSR 機緣觸發機率提升", ja: "SSR 機縁の発生率アップ", en: "Higher SSR fortune rate")
        case "wood":
            return L.choose(zh: "SR 增益持续次数增加", zhHant: "SR 增益持續次數增加", ja: "SR バフの継続回数アップ", en: "Longer SR buff duration")
        case "water":
            return L.choose(zh: "SR 减益持续次数减少", zhHant: "SR 減益持續次數減少", ja: "SR デバフの継続回数ダウン", en: "Shorter SR debuff duration")
        case "fire":
            return L.choose(zh: "R 级斗法胜率提升", zhHant: "R 級鬥法勝率提升", ja: "R級戦闘の勝率アップ", en: "Higher R battle win rate")
        case "earth":
            return L.choose(zh: "云游灵力收益提升", zhHant: "雲遊靈力收益提升", ja: "巡遊での霊力獲得アップ", en: "Higher journey spiritual gain")
        default:
            return L.choose(zh: "暂无额外灵根加成", zhHant: "暫無額外靈根加成", ja: "追加の霊根補正なし", en: "No extra spirit root bonus")
        }
    }
}


func renderFullHomePageImage(
    width: CGFloat,
    state: CultivationState
) -> UIImage {

    let snapshotView = HomePageSnapshotView(geoWidth: width, isSnapshot: true)
        .environment(state)

    let hosting = UIHostingController(rootView: snapshotView)
    hosting.view.backgroundColor = .clear

    let targetSize = hosting.sizeThatFits(
        in: CGSize(width: width, height: .greatestFiniteMagnitude)
    )

    hosting.view.bounds = CGRect(origin: .zero, size: targetSize)

    let renderer = UIGraphicsImageRenderer(size: targetSize)
    return renderer.image { _ in
        hosting.view.drawHierarchy(
            in: hosting.view.bounds,
            afterScreenUpdates: true
        )
    }
}


func drawShareOverlayOnImage(
    image: UIImage
) -> UIImage {
    
    let renderer = UIGraphicsImageRenderer(size: image.size)
    
    return renderer.image { context in
        image.draw(at: .zero)

        if let qrImage = generateQRCodeImage(from: shareAppDownloadURL, size: 56) {
            let qrPadding: CGFloat = 4
            let qrContainerSize: CGFloat = qrImage.size.width + qrPadding * 2
            let qrX = image.size.width - qrContainerSize - 24
            let qrY: CGFloat = 24
            let qrContainerRect = CGRect(
                x: qrX,
                y: qrY,
                width: qrContainerSize,
                height: qrContainerSize
            )

            let containerPath = UIBezierPath(roundedRect: qrContainerRect, cornerRadius: 10)
            context.cgContext.saveGState()
            context.cgContext.setShadow(offset: .zero, blur: 8, color: UIColor.black.withAlphaComponent(0.35).cgColor)
            UIColor.white.withAlphaComponent(0.96).setFill()
            containerPath.fill()
            context.cgContext.restoreGState()

            let qrRect = CGRect(
                x: qrContainerRect.minX + qrPadding,
                y: qrContainerRect.minY + qrPadding,
                width: qrImage.size.width,
                height: qrImage.size.height
            )
            qrImage.draw(in: qrRect)
        }
    }
}

private func generateQRCodeImage(from string: String, size: CGFloat) -> UIImage? {
    guard let data = string.data(using: .utf8),
          let filter = CIFilter(name: "CIQRCodeGenerator")
    else { return nil }

    filter.setValue(data, forKey: "inputMessage")
    filter.setValue("Q", forKey: "inputCorrectionLevel")

    guard let outputImage = filter.outputImage else { return nil }

    let extent = outputImage.extent.integral
    guard extent.width > 0, extent.height > 0 else { return nil }

    let scaleX = size / extent.width
    let scaleY = size / extent.height
    let transformed = outputImage.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))

    let context = CIContext(options: nil)
    guard let cgImage = context.createCGImage(transformed, from: transformed.extent) else { return nil }
    return UIImage(cgImage: cgImage)
}


func generateShareImage(screenWidth: CGFloat) -> UIImage {
    let base = renderFullHomePageImage(width: screenWidth, state: PhoneSyncManager.shared.cultivationState)

    return drawShareOverlayOnImage(image: base)
}


func shareImage() -> Void {
    let image = generateShareImage(screenWidth: UIScreen.main.bounds.width)

    let vc = UIActivityViewController(
        activityItems: [image],
        applicationActivities: nil
    )

    UIApplication.shared
        .connectedScenes
        .compactMap { ($0 as? UIWindowScene)?.keyWindow }
        .first?
        .rootViewController?
        .present(vc, animated: true)
}
