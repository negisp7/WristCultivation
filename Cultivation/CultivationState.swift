//
//  CultivationState.swift
//  Cultivation
//
//  Created by Anting Li on 2026/1/13.
//

import Foundation
import SwiftUI
import AVFoundation
import WatchConnectivity

let kDailyBaseStamina = GameConfig.dailyBaseStamina

enum GameplaySyncConflictSide {
    case phone
    case watch
}

struct GameplaySyncConflictState {
    var phoneSnapshot: GameplaySnapshotV2
    var watchSnapshot: GameplaySnapshotV2
    var recommendedSide: GameplaySyncConflictSide
    var selectedSide: GameplaySyncConflictSide?
}

@Observable
final class CultivationState {
    // 哨兵值：境界下标最大只会到 Realm.all.count - 1，所以这里用 Realm.all.count
    // 表示关闭普通境界突破付费拦截；付费只在渡劫境灵力满后点击渡劫按钮时检查。
    private let paywalledBreakthroughStartRealmIndex = Realm.all.count

    var spiritRootID: String?
    var rootGrade: RootGrade
    var realmID: String
    var qi: Int
    var ascensionCount: Int
    var tribulationSuccessCount: Int
    var tribulationFailureCount: Int
    var activeStatusEffects: [StatusEffectState]
    var manualFragments: [String: Int]
    var unlockedManualIDs: [String]
    var subscriptionBonusGrantedToday: Int
    var manualBonusGrantedToday: Int
    var dailyRewardedRefineAttemptsUsed: Int
    var dailyRefineAdUsed: Int
    var refinePillInventory: Int
    var wechatShareRewardState: WechatShareRewardStateV2

    var baseTasksRemaining: Int
    var extraRefreshes: Int
    var taskCounter: Int
    var currentTask: String?
    var phaseIdentifier: String

    var lastSavedDate: Date?
    var lastGameplayOperationTimestampMS: Int64?
    var lastGameplayOperationDevice: GameplayOperationDeviceV2?
    var lastInnerDemonEventID: String?

    /// 手表端本轮渡劫的结果（"success" / "failure"），用于在手机端播放对应 mp4
    var tribulationResult: String?

    // MARK: - 手机端任务系统

    var phoneTask: CultivationTask?
    var phoneBattleActive: Bool = false
    var phoneBattleMonster: Monster?
    var phoneBattleHP: Int = 0
    var phoneBattleMaxHP: Int = 0
    var phoneJourneyEventAnimation: JourneyEventAnimationClip?
    var phoneInnerDemonState: InnerDemonOverlayState?
    var isPhoneBreakthroughAnimationPlaying: Bool = false
    /// 任务结果弹窗数据（非 nil 时显示）
    var phoneResultTitle: String?
    var phoneResultContent: String?
    var phoneResultReward: Int = 0
    var phoneResultIsCrit: Bool = false
    var phoneResultHighlight: Color?
    var phoneResultButtonLabel: String = L.text("common.collect")
    var phoneResultOnConfirm: (() -> Void)?
    /// Toast 消息
    var toastMessage: String?
    /// Alert 弹窗（标题 + 内容）
    var phoneAlert: (title: String, message: String)?
    /// 灵力浮动数值提示（与手表端 FloatingTextView 一致）
    var floatTexts: [(id: UUID, text: String, crit: Bool, isNegative: Bool)] = []

    // MARK: - 手机端渡劫系统

    var phoneTribConfirmShowing: Bool = false
    var phoneTribSuccess: Bool = false
    var phoneSummaryShowing: Bool = false
    /// 标记当前渡劫视频是由手机端主动发起的（用于 RealmHeroView 区分回调）
    var isPhoneInitiatedTribulation: Bool = false
    /// 标记当前渡劫视频仅为回放（不产生任何数据变更）
    var isReplayingTribulation: Bool = false

    private static let phoneTribResultKey = "phone.tribulation.result"

    // MARK: - 渡劫视频期间 UI 快照（数据立即持久化，UI 延迟刷新）

    private var _snapRealmID: String?
    private var _snapQi: Int?
    private var _snapSpiritRootID: String?
    private var _snapAscensionCount: Int?
    private var _snapTribSuccessCount: Int?
    private var _snapTribFailureCount: Int?

    var displayRealmID: String { _snapRealmID ?? realmID }
    var displayQi: Int { _snapQi ?? qi }
    var displaySpiritRootID: String? { _snapRealmID != nil ? _snapSpiritRootID : spiritRootID }
    var displayAscensionCount: Int { _snapAscensionCount ?? ascensionCount }
    var displayTribSuccessCount: Int { _snapTribSuccessCount ?? tribulationSuccessCount }
    var displayTribFailureCount: Int { _snapTribFailureCount ?? tribulationFailureCount }
    var displayTribFailureBonusPercent: Int { Int(Double(displayTribFailureCount) * 10.0) }

    // MARK: - 手机端测灵根

    var phoneGachaScanning: Bool = false
    var phoneGachaResultID: String?
    var latestRewardedRefineEvent: RewardedRefineResultEvent?
    var phoneRewardedRefineAnimating: Bool = false
    var phoneRewardedRefineResultShowing: Bool = false
    var phoneManualAwakeningManualID: String?
    var watchGameplayAuthoritative: Bool = false
    var gameplaySyncConflict: GameplaySyncConflictState?
    var syncConflictConnectionReachable: Bool = false

    // MARK: - 战斗音效

    private var battleSoundPlayers: [BattleSoundEffect: AVAudioPlayer] = [:]
    private var currentBattleSoundEffect: BattleSoundEffect?
    private var phoneJourneyEventAnimationOnComplete: (() -> Void)?
    private var phoneInnerDemonCountdownWorkItem: DispatchWorkItem?
    private var phoneInnerDemonDismissWorkItem: DispatchWorkItem?
    private var phoneInnerDemonHasSettled: Bool = false
    private var lastKnownSubscriptionActive: Bool = MembershipManager.shared.subscriptionActive
    private var rewardedRefineAnimationTimeoutWorkItem: DispatchWorkItem?

    // MARK: - Computed

    var realmIndex: Int {
        Realm.all.firstIndex(where: { $0.id == realmID }) ?? 0
    }

    var currentRealm: Realm {
        Realm.all[realmIndex]
    }

    var isInGame: Bool {
        phaseIdentifier == "game" && spiritRootID != nil
    }

    var totalTasksRemaining: Int {
        max(0, baseTasksRemaining + extraRefreshes + currentPhoneHealthOpportunity + grantedOpportunityBonusTotal)
    }

    var realTimeTasksRemaining: Int {
        max(0, baseTasksRemaining + extraRefreshes + currentPhoneHealthOpportunity + grantedOpportunityBonusTotal)
    }

    /// 是否可以在手机端做任务（在游戏中、未到巅峰）
    var canDoPhoneTask: Bool {
        let atMaxWithFullQi = realmIndex >= Realm.all.count - 1 && qi >= currentRealm.maxQi
        return isInGame
            && !atMaxWithFullQi
            && !isPhoneBreakthroughBlockedByMembership
            && !watchGameplayAuthoritative
    }

    var isPhoneBreakthroughBlockedByMembership: Bool {
        guard isInGame else { return false }
        guard !MembershipManager.shared.isPremiumUnlocked else { return false }
        guard realmIndex >= paywalledBreakthroughStartRealmIndex else { return false }
        guard realmIndex < Realm.all.count - 1 else { return false }
        return qi >= currentRealm.maxQi
    }

    /// 处于初始态，需要测灵根
    var isAtPhoneStartPhase: Bool {
        phaseIdentifier == "start" && spiritRootID == nil
    }

    /// 已至巅峰，可以渡劫（最高境界 + 灵力满）
    var isAtPhoneEndPhase: Bool {
        phaseIdentifier == "end" && spiritRootID != nil
    }

    var phoneTribFailureBonusPercent: Int {
        Int(Double(tribulationFailureCount) * 10.0)
    }

    var dailyRefineTotalLimit: Int {
        MembershipManager.shared.subscriptionActive ? 8 : 5
    }

    private var isWasteSpiritRoot: Bool {
        guard let spiritRootID,
              let root = SpiritRoot.by(id: spiritRootID) else {
            return true
        }
        return !root.isValid
    }

    private var canShowRefineInventoryForCurrentRoot: Bool {
        L.isChineseLanguage
            && spiritRootID != nil
            && !isWasteSpiritRoot
    }

    private var canRefineForCurrentRoot: Bool {
        canShowRefineInventoryForCurrentRoot
            && rootGrade != .upper
    }

    var rewardedRefineRemainingAttempts: Int {
        remainingGiftedRefinePills + remainingAdRefinePills
    }

    var canAttemptRewardedRefine: Bool {
        canRefineForCurrentRoot
            && rewardedRefineRemainingAttempts > 0
    }

    var canUseRefinePillFromInventory: Bool {
        canRefineForCurrentRoot
            && remainingGiftedRefinePills > 0
    }

    var canWatchRefineAdForPill: Bool {
        canRefineForCurrentRoot
            && remainingGiftedRefinePills <= 0
            && remainingAdRefinePills > 0
    }

    /// 会员/礼包赠送库存（当前还可直接服用）
    var remainingGiftedRefinePills: Int {
        canShowRefineInventoryForCurrentRoot ? max(0, refinePillInventory) : 0
    }

    /// 仍可通过广告获取并立即服用的次数（按剩余额度折算）
    var remainingAdRefinePills: Int {
        canShowRefineInventoryForCurrentRoot ? max(0, 5 - dailyRefineAdUsed) : 0
    }

    var shouldHideRefineEntryForCurrentRoot: Bool {
        isWasteSpiritRoot || !L.isChineseLanguage
    }

    private var grantedOpportunityBonusTotal: Int {
        subscriptionBonusGrantedToday + manualBonusGrantedToday
    }

    private var currentPhoneHealthOpportunity: Int {
        let hm = HealthDataManager.shared
        let sleepOpportunity = min(Int(hm.sleepHours / 1.0), 10)
        let extraSleepOpportunity = min(10, sleepOpportunity * modifierProfileV2.extraSleepOpportunityPerHour)
        return min(hm.steps / 1000, 10)
            + min(hm.mindfulMinutes / 3, 10)
            + min(hm.calories / 50, 10)
            + sleepOpportunity
            + extraSleepOpportunity
    }

    var modifierProfileV2: GameplayModifierProfileV2 {
        CultivationRulesV2.modifierProfile(
            spiritRootID: spiritRootID,
            rootGrade: rootGrade,
            unlockedManualIDs: unlockedManualIDs,
            activeStatusEffects: activeStatusEffects,
            subscriptionActive: MembershipManager.shared.subscriptionActive
        )
    }

    var nextJourneyOpportunityCost: Int {
        CultivationRulesV2.journeyOpportunityCost(activeStatusEffects: activeStatusEffects)
    }

    var nextNormalEventQiReward: Int {
        CultivationRulesV2.nEventQiReward(
            realmIndex: realmIndex,
            modifierProfile: modifierProfileV2
        )
    }

    func predictedPhoneBattleWinChance(vs monsterRealmIndex: Int) -> Double {
        CultivationRulesV2.rBattleWinChance(
            playerRealmIndex: realmIndex,
            monsterRealmIndex: monsterRealmIndex,
            modifierProfile: modifierProfileV2
        )
    }

    func statusDuration(for kind: StatusEffectKind) -> Int {
        CultivationRulesV2.statusDuration(
            for: kind,
            spiritRootID: spiritRootID,
            rootGrade: rootGrade
        )
    }

    func makeStatusEffectState(_ kind: StatusEffectKind) -> StatusEffectState {
        CultivationRulesV2.makeStatusEffect(
            kind: kind,
            spiritRootID: spiritRootID,
            rootGrade: rootGrade
        )
    }

    func replaceStatusEffectState(_ effectState: StatusEffectState) {
        activeStatusEffects.removeAll { $0.kind == effectState.kind }
        activeStatusEffects.append(effectState)
    }

    @discardableResult
    func applyManualFragmentInventory(
        _ manualID: ManualID,
        persistAfter: Bool = true
    ) -> ManualFragmentGrantOutcome {
        let outcome = CultivationRulesV2.grantManualFragment(
            manualID,
            manualFragments: &manualFragments,
            unlockedManualIDs: &unlockedManualIDs
        )

        syncDerivedDailyOpportunityBonuses()

        if persistAfter {
            persistPhoneState()
        }

        return outcome
    }

    var readyToAwakenManualIDs: [String] {
        ManualID.allCases
            .map(\.rawValue)
            .filter { rawID in
                !unlockedManualIDs.contains(rawID)
                    && (manualFragments[rawID] ?? 0) >= (ManualID(rawIdentifier: rawID)?.fragmentCount ?? Int.max)
            }
    }

    func isManualReadyToAwaken(_ manualID: ManualID) -> Bool {
        !unlockedManualIDs.contains(manualID.rawValue)
            && (manualFragments[manualID.rawValue] ?? 0) >= manualID.fragmentCount
    }

    func beginPhoneManualAwakening(_ manualID: ManualID) {
        guard isManualReadyToAwaken(manualID) else { return }
        phoneManualAwakeningManualID = manualID.rawValue
    }

    func finishPhoneManualAwakening() {
        guard let rawID = phoneManualAwakeningManualID,
              let manualID = ManualID(rawIdentifier: rawID) else {
            phoneManualAwakeningManualID = nil
            return
        }

        phoneManualAwakeningManualID = nil

        guard !unlockedManualIDs.contains(manualID.rawValue) else { return }
        unlockedManualIDs.append(manualID.rawValue)
        syncDerivedDailyOpportunityBonuses()
        persistPhoneState()
        showToast(L.choose(
            zh: "《\(manualID.title)》参悟成功",
            zhHant: "《\(manualID.title)》參悟成功",
            ja: "「\(manualID.title)」の参悟に成功",
            en: "\(manualID.title) unlocked"
        ))
    }

    static var isWatchReachable: Bool {
        guard WCSession.isSupported() else { return false }
        let session = WCSession.default
        return session.activationState == .activated && session.isReachable
    }

    // MARK: - Init

    init(dto: CultivationSyncDTO?) {
        if let dto = dto {
            self.spiritRootID = dto.spiritRootID
            self.rootGrade = .lower
            self.realmID = dto.realmID
            self.qi = dto.qi
            self.ascensionCount = dto.ascensionCount
            self.tribulationSuccessCount = dto.tribulationSuccessCount
            self.tribulationFailureCount = dto.tribulationFailureCount
            self.activeStatusEffects = []
            self.manualFragments = [:]
            self.unlockedManualIDs = []
            self.subscriptionBonusGrantedToday = 0
            self.manualBonusGrantedToday = 0
            self.dailyRewardedRefineAttemptsUsed = 0
            self.dailyRefineAdUsed = 0
            self.refinePillInventory = 0
            self.wechatShareRewardState = .empty
            self.baseTasksRemaining = dto.baseTasksRemaining
            self.extraRefreshes = dto.extraRefreshes
            self.taskCounter = dto.taskCounter
            self.currentTask = dto.currentTask
            self.phaseIdentifier = dto.phaseIdentifier
            self.lastSavedDate = Self.parseDate(dto.lastSavedDate)
            self.lastGameplayOperationTimestampMS = nil
            self.lastGameplayOperationDevice = nil
            self.lastInnerDemonEventID = nil
            self.tribulationResult = nil
        } else {
            self.spiritRootID = nil
            self.rootGrade = .lower
            self.realmID = "qi"
            self.qi = 0
            self.ascensionCount = 0
            self.tribulationSuccessCount = 0
            self.tribulationFailureCount = 0
            self.activeStatusEffects = []
            self.manualFragments = [:]
            self.unlockedManualIDs = []
            self.subscriptionBonusGrantedToday = 0
            self.manualBonusGrantedToday = 0
            self.dailyRewardedRefineAttemptsUsed = 0
            self.dailyRefineAdUsed = 0
            self.refinePillInventory = 0
            self.wechatShareRewardState = .empty
            self.baseTasksRemaining = kDailyBaseStamina
            self.extraRefreshes = 0
            self.taskCounter = 0
            self.currentTask = nil
            self.phaseIdentifier = "start"
            self.lastSavedDate = nil
            self.lastGameplayOperationTimestampMS = nil
            self.lastGameplayOperationDevice = nil
            self.lastInnerDemonEventID = nil
            self.tribulationResult = nil
        }
        if isInGame && !isPhoneBreakthroughBlockedByMembership { generatePhoneTask() }
        prepareBattleSounds()
        restorePhoneTribIfNeeded()
        consumePendingRefineEventsIfNeeded()
        syncDerivedDailyOpportunityBonuses()
        _ = migrateLegacySubscriptionRefinePillInventoryIfNeeded()
        _ = syncRefinePillGrantForSubscriptionTransition()
    }

    convenience init(snapshot: GameplaySnapshotV2?) {
        self.init(dto: snapshot?.legacySyncDTO)
        if let snapshot {
            applyAdvancedFields(from: snapshot)
        }
    }

    /// 重启后恢复：如果上次渡劫动画中被杀进程，直接进入结算页
    private func restorePhoneTribIfNeeded() {
        guard let saved = UserDefaults.standard.string(forKey: Self.phoneTribResultKey) else { return }
        phoneTribSuccess = (saved == "success")
        phoneSummaryShowing = true
    }

    private func prepareBattleSounds() {
        battleSoundPlayers = Dictionary(uniqueKeysWithValues: BattleSoundEffect.allCases.compactMap { effect in
            guard let url = Bundle.main.url(forResource: effect.fileName, withExtension: "mp3") else {
                return nil
            }
            let player = try? AVAudioPlayer(contentsOf: url)
            player?.prepareToPlay()
            guard let player else { return nil }
            return (effect, player)
        })
    }

    /// 当前战斗是否为拳击类型
    var isPhonePunchBattle: Bool {
        phoneTask?.type == .fightPunch
    }

    var hasGameplaySyncConflict: Bool {
        gameplaySyncConflict != nil
    }

    func playBattleSound() {
        guard let effect = currentBattleSoundEffect,
              let player = battleSoundPlayers[effect] else { return }
        player.currentTime = 0
        player.play()
    }

    // MARK: - Sync

    func apply(_ dto: CultivationSyncDTO) {
        spiritRootID = dto.spiritRootID
        realmID = dto.realmID
        qi = dto.qi
        ascensionCount = dto.ascensionCount
        tribulationSuccessCount = dto.tribulationSuccessCount
        tribulationFailureCount = dto.tribulationFailureCount
        baseTasksRemaining = dto.baseTasksRemaining
        extraRefreshes = dto.extraRefreshes
        taskCounter = dto.taskCounter
        currentTask = dto.currentTask
        phaseIdentifier = dto.phaseIdentifier
        lastSavedDate = Self.parseDate(dto.lastSavedDate)
        tribulationResult = nil
        syncDerivedDailyOpportunityBonuses()
        if isInGame && phoneTask == nil && !isPhoneBreakthroughBlockedByMembership { generatePhoneTask() }
    }

    func apply(_ snapshot: GameplaySnapshotV2) {
        apply(snapshot.legacySyncDTO)
        applyAdvancedFields(from: snapshot)
    }

    /// 手表触发渡劫时，手机端视频播完后仅刷新显示状态，
    /// 不修改 ascensionCount（由手表端权威更新并同步过来）
    func previewNextReincarnation() {
        spiritRootID = nil
        realmID = "qi"
        qi = 0
    }

    // MARK: - 手机端任务逻辑

    func generatePhoneTask() {
        guard !isPhoneBreakthroughBlockedByMembership else {
            phoneTask = nil
            currentTask = nil
            return
        }

        taskCounter += 1
        let task = CultivationRulesV2.rollAdventureTask(
            spiritRootID: spiritRootID,
            rootGrade: rootGrade,
            unlockedManualIDs: unlockedManualIDs,
            activeStatusEffects: activeStatusEffects,
            subscriptionActive: MembershipManager.shared.subscriptionActive,
            lastInnerDemonEventID: lastInnerDemonEventID
        ).task
        phoneTask = task
        currentTask = task.name
    }

    /// 点击任务按钮时调用
    func executePhoneTask() {
        guard canDoPhoneTask, let task = phoneTask else { return }

        if Self.isWatchReachable {
            showToast(L.text("common.watch_connected"))
            return
        }

        let requiredOpportunity = nextJourneyOpportunityCost
        if realTimeTasksRemaining < requiredOpportunity {
            phoneAlert = (title: L.text("common.energy_exhausted.title"), message: L.text("common.energy_exhausted.message"))
            return
        }

        switch task.type {
        case .fightPunch, .fightSlash:
            startPhoneBattle()
        case .cloudTravel:
            handlePhoneCloudTravel()
        case .storyEvent:
            handlePhoneStoryEvent()
        case .srEvent:
            handlePhoneSREvent()
        case .ssrEvent:
            handlePhoneSSREvent()
        case .innerDemonEvent:
            handlePhoneInnerDemonEvent(task)
        }
    }

    func setWatchGameplayAuthoritative(_ isAuthoritative: Bool) {
        guard watchGameplayAuthoritative != isAuthoritative else { return }
        watchGameplayAuthoritative = isAuthoritative
        if isAuthoritative {
            phoneTask = nil
            currentTask = nil
        } else if isInGame && phoneTask == nil && !isPhoneBreakthroughBlockedByMembership {
            generatePhoneTask()
        }
    }

    func setSyncConflictConnectionReachable(_ isReachable: Bool) {
        syncConflictConnectionReachable = isReachable
    }

    func presentOrUpdateGameplaySyncConflict(
        phoneSnapshot: GameplaySnapshotV2,
        watchSnapshot: GameplaySnapshotV2,
        recommendedSide: GameplaySyncConflictSide
    ) {
        if var current = gameplaySyncConflict {
            let didChange =
                current.phoneSnapshot != phoneSnapshot
                || current.watchSnapshot != watchSnapshot
                || current.recommendedSide != recommendedSide

            current.phoneSnapshot = phoneSnapshot
            current.watchSnapshot = watchSnapshot
            current.recommendedSide = recommendedSide
            if didChange {
                current.selectedSide = nil
            }
            gameplaySyncConflict = current
            return
        }

        gameplaySyncConflict = GameplaySyncConflictState(
            phoneSnapshot: phoneSnapshot,
            watchSnapshot: watchSnapshot,
            recommendedSide: recommendedSide,
            selectedSide: nil
        )
    }

    func refreshGameplaySyncConflictPhoneSnapshot(_ snapshot: GameplaySnapshotV2) {
        guard var current = gameplaySyncConflict else { return }
        guard current.phoneSnapshot != snapshot else { return }
        current.phoneSnapshot = snapshot
        current.selectedSide = nil
        gameplaySyncConflict = current
    }

    func clearGameplaySyncConflict() {
        gameplaySyncConflict = nil
    }

    func selectGameplaySyncConflictSide(_ side: GameplaySyncConflictSide) {
        guard var current = gameplaySyncConflict else { return }
        current.selectedSide = side
        gameplaySyncConflict = current
    }

    func confirmGameplaySyncConflictSelection() {
        guard syncConflictConnectionReachable else {
            showToast(L.choose(
                zh: "连接不可用，请等待手表重新连接",
                zhHant: "連線不可用，請等待手錶重新連線",
                ja: "接続できません。Watch の再接続を待ってください",
                en: "Connection unavailable. Wait for Watch to reconnect."
            ))
            return
        }
        guard let conflict = gameplaySyncConflict,
              let selectedSide = conflict.selectedSide else { return }
        PhoneSyncManager.shared.resolveGameplaySyncConflict(
            selectedSide: selectedSide,
            phoneSnapshot: conflict.phoneSnapshot,
            watchSnapshot: conflict.watchSnapshot
        )
    }

    // MARK: - 战斗

    private func startPhoneBattle() {
        let ri = realmIndex
        guard let monster = monsters.filter({ $0.realmIndex <= ri }).randomElement() else { return }
        let hp = 5 + monster.realmIndex
        phoneBattleMonster = monster
        phoneBattleMaxHP = hp
        phoneBattleHP = hp
        phoneBattleActive = true
        currentBattleSoundEffect = BattleSoundEffect.allCases.randomElement()
    }

    /// 手机端点击屏幕攻击一次
    func handlePhoneBattleTap() {
        guard phoneBattleActive, phoneBattleHP > 0 else { return }
        phoneBattleHP -= 1
        if phoneBattleHP <= 0 {
            finishPhoneBattle()
        }
    }

    private func finishPhoneBattle() {
        phoneBattleActive = false

        if Self.isWatchReachable {
            showToast(L.text("common.watch_connected"))
            phoneBattleMonster = nil
            currentBattleSoundEffect = nil
            generatePhoneTask()
            return
        }

        guard let monster = phoneBattleMonster else { return }
        phoneBattleMonster = nil
        defer { currentBattleSoundEffect = nil }

        let winChance = predictedPhoneBattleWinChance(vs: monster.realmIndex)
        let didWin = Double.random(in: 0..<1) < winChance
        let rewardAmount = didWin
            ? CultivationRulesV2.rBattleWinQiReward(maxQi: currentRealm.maxQi, modifierProfile: modifierProfileV2)
            : -CultivationRulesV2.rBattleLossQiPenalty(maxQi: currentRealm.maxQi)
        let grantsBonusOpportunity = CultivationRulesV2.shouldGrantBattleOpportunityBonus(modifierProfile: modifierProfileV2)

        phoneResultTitle = didWin
            ? L.choose(zh: "【斩妖除魔】", zhHant: "【斬妖除魔】", ja: "【妖魔討伐】", en: "[Victory in Battle]")
            : L.choose(zh: "【斗法失利】", zhHant: "【鬥法失利】", ja: "【戦闘敗北】", en: "[Battle Lost]")
        let outcomeText = didWin
            ? L.choose(zh: "斗法告捷，妖邪伏诛。", zhHant: "鬥法告捷，妖邪伏誅。", ja: "闘法に勝利し、妖邪を討ち払った。", en: "Victory is yours. The evil has been slain.")
            : L.choose(zh: "此战失手，灵力受创。", zhHant: "此戰失手，靈力受創。", ja: "この戦いには敗れ、霊力に傷を負った。", en: "You were defeated, and your spiritual power was wounded.")
        let qiText = rewardAmount >= 0
            ? L.format("common.qi_gain", "\(rewardAmount)")
            : L.format("common.qi_loss", "\(rewardAmount)")
        let bonusText = grantsBonusOpportunity
            ? L.choose(
                zh: "\n\n《太阴真经》生效，额外获得 1 点机缘。",
                zhHant: "\n\n《太陰真經》生效，額外獲得 1 點機緣。",
                ja: "\n\n『太陰真経』が発動し、追加で機縁を 1 獲得した。",
                en: "\n\nThe Lunar Scripture activates, granting 1 extra opportunity."
            )
            : ""
        phoneResultContent = "\(outcomeText)\n\n\(qiText)\(bonusText)"
        phoneResultReward = rewardAmount
        phoneResultIsCrit = didWin
        phoneResultHighlight = didWin ? Color(hex: "#F97316") : Color(hex: "#EF4444")
        phoneResultButtonLabel = L.text("common.got_it")
        phoneResultOnConfirm = { [weak self] in
            guard let self else { return }
            self.consumeJourneyOpportunity(self.nextJourneyOpportunityCost)
            self.advanceJourneyStatusEffects()
            if grantsBonusOpportunity {
                self.extraRefreshes += 1
            }
            self.addPhoneQi(amount: rewardAmount, isCrit: didWin)
        }
    }

    // MARK: - 云游

    private func handlePhoneCloudTravel() {
        let item = pickPhoneCloudItem()
        let taskKind = JourneyNormalTaskKind(item: item)
        let finalReward = nextNormalEventQiReward

        playPhoneJourneyEventAnimation(.n(for: item)) { [weak self] in
            guard let self else { return }
            self.phoneResultTitle = taskKind.title
            self.phoneResultContent = L.format("common.qi_gain", "\(finalReward)")
            self.phoneResultReward = finalReward
            self.phoneResultIsCrit = false
            self.phoneResultHighlight = Color(hex: "#FCD34D")
            self.phoneResultButtonLabel = L.text("common.collect")
            self.phoneResultOnConfirm = nil
        }
    }

    private func pickPhoneCloudItem() -> CloudItem {
        let totalWeight = cloudItems.reduce(0) { $0 + $1.weight }
        var random = Double.random(in: 0...1) * Double(totalWeight)
        for item in cloudItems {
            if random < Double(item.weight) { return item }
            random -= Double(item.weight)
        }
        return cloudItems[0]
    }

    // MARK: - 剧情事件

    private func handlePhoneStoryEvent() {
        let tier = storyEventTier(forRealmIndex: realmIndex)
        let candidates = storyEvents.filter { $0.tier == tier }
        guard let event = candidates.randomElement() else { return }
        let maxQi = currentRealm.maxQi
        let qiChange = Int(Double(maxQi) * event.percent)

        phoneResultTitle = event.tag
        phoneResultContent = "\(event.desc)\n\n" + (qiChange >= 0 ? L.format("common.qi_gain", "\(qiChange)") : L.format("common.qi_loss", "\(qiChange)"))
        phoneResultReward = qiChange
        phoneResultIsCrit = abs(event.percent) >= 0.06
        phoneResultHighlight = event.isPositive ? Color(hex: "#FCD34D") : Color(hex: "#F87171")
        phoneResultButtonLabel = L.text("common.got_it")
        phoneResultOnConfirm = nil
    }

    private func handlePhoneSREvent() {
        let effect = CultivationRulesV2.randomSRStatusEffect()
        let resistedDebuff = !effect.isPositive && Double.random(in: 0..<1) < modifierProfileV2.srDebuffImmunityChance
        let animationClip = JourneyEventAnimationClip.sr(for: effect)

        if resistedDebuff {
            playPhoneJourneyEventAnimation(animationClip) { [weak self] in
                guard let self else { return }
                self.phoneResultTitle = L.choose(zh: "五行仙遁", zhHant: "五行仙遁", ja: "五行仙遁", en: "Five Elements Escape")
                self.phoneResultContent = L.choose(
                    zh: "功法护体，已避开「\(effect.title)」的负面侵扰。\n\n本次祸福不加身。",
                    zhHant: "功法護體，已避開「\(effect.title)」的負面侵擾。\n\n本次禍福不加身。",
                    ja: "功法が身を護り、「\(effect.title)」の悪影響を退けた。\n\n今回は災いも恩恵も身に及ばない。",
                    en: "Your technique shields you from the negative effect of “\(effect.title)”.\n\nThis fortune leaves no trace on you."
                )
                self.phoneResultReward = 0
                self.phoneResultIsCrit = true
                self.phoneResultHighlight = Color(hex: "#34D399")
                self.phoneResultButtonLabel = L.text("common.got_it")
                self.phoneResultOnConfirm = { [weak self] in
                    guard let self else { return }
                    self.consumeJourneyOpportunity(self.nextJourneyOpportunityCost)
                    self.advanceJourneyStatusEffects()
                    self.generatePhoneTask()
                    self.persistPhoneState()
                }
            }
            return
        }

        let effectState = makeStatusEffectState(effect)
        playPhoneJourneyEventAnimation(animationClip) { [weak self] in
            guard let self else { return }
            self.phoneResultTitle = effect.isPositive
                ? L.choose(zh: "【福缘】\(effect.title)", zhHant: "【福緣】\(effect.title)", ja: "【福縁】\(effect.title)", en: "[Blessing] \(effect.title)")
                : L.choose(zh: "【劫兆】\(effect.title)", zhHant: "【劫兆】\(effect.title)", ja: "【凶兆】\(effect.title)", en: "[Omen] \(effect.title)")
            self.phoneResultContent = L.choose(
                zh: "\(effect.effectDescription)\n\n持续 \(effectState.remainingTurns) 次云游。",
                zhHant: "\(effect.effectDescription)\n\n持續 \(effectState.remainingTurns) 次雲遊。",
                ja: "\(effect.effectDescription)\n\nあと \(effectState.remainingTurns) 回の巡遊で有効。",
                en: "\(effect.effectDescription)\n\nLasts for \(effectState.remainingTurns) journeys."
            )
            self.phoneResultReward = 0
            self.phoneResultIsCrit = effect.isPositive
            self.phoneResultHighlight = effect.isPositive ? Color(hex: "#FCD34D") : Color(hex: "#F87171")
            self.phoneResultButtonLabel = L.text("common.got_it")
            self.phoneResultOnConfirm = { [weak self] in
                guard let self else { return }
                self.consumeJourneyOpportunity(self.nextJourneyOpportunityCost)
                self.advanceJourneyStatusEffects()
                self.replaceStatusEffectState(effectState)
                self.generatePhoneTask()
                self.persistPhoneState()
            }
        }
    }

    private func handlePhoneSSREvent() {
        let reward = CultivationRulesV2.randomSSRReward()
        playPhoneJourneyEventAnimation(.ssr(for: reward)) { [weak self] in
            guard let self else { return }
            self.phoneResultTitle = L.choose(zh: "【天道机缘】", zhHant: "【天道機緣】", ja: "【天道機縁】", en: "[Heavenly Fortune]")
            self.phoneResultReward = 0
            self.phoneResultIsCrit = true
            self.phoneResultHighlight = Color(hex: "#FBBF24")
            self.phoneResultButtonLabel = L.text("common.collect")

            switch reward {
            case .opportunity(let amount):
                self.phoneResultContent = L.choose(
                    zh: "一缕天机落入识海，本次奇遇额外获得 \(amount) 点机缘。",
                    zhHant: "一縷天機落入識海，本次奇遇額外獲得 \(amount) 點機緣。",
                    ja: "一筋の天機が識海に落ち、今回の奇遇で機縁を \(amount) 点追加獲得した。",
                    en: "A sliver of heavenly insight descends into your sea of consciousness, granting \(amount) extra opportunities."
                )
                self.phoneResultOnConfirm = { [weak self] in
                    guard let self else { return }
                    self.consumeJourneyOpportunity(self.nextJourneyOpportunityCost)
                    self.advanceJourneyStatusEffects()
                    self.extraRefreshes += amount
                    self.generatePhoneTask()
                    self.persistPhoneState()
                }
            case .manualFragment(let manualID):
                let currentCount = self.manualFragments[manualID.rawValue] ?? 0
                let targetCount = manualID.fragmentCount
                let nextCount = min(targetCount, currentCount + 1)
                let duplicateHint = (self.unlockedManualIDs.contains(manualID.rawValue) || currentCount >= targetCount)
                    ? L.choose(
                        zh: "\n\n【灵蕴回流】重复残卷已转化为 100 点灵力。",
                        zhHant: "\n\n【靈蘊回流】重複殘卷已轉化為 100 點靈力。",
                        ja: "\n\n【霊韻還流】重複した残巻は霊力 100 に転化されます。",
                        en: "\n\n[Spiritual Return] Duplicate fragments convert into 100 spiritual power."
                    )
                    : ""
                let awakenHint = (!self.unlockedManualIDs.contains(manualID.rawValue) && nextCount >= targetCount)
                    ? L.choose(
                        zh: "\n\n【天机已至】残卷已集齐，请前往秘籍阁参悟。",
                        zhHant: "\n\n【天機已至】殘卷已集齊，請前往秘籍閣參悟。",
                        ja: "\n\n【天機到来】残巻が揃いました。秘籍閣で参悟してください。",
                        en: "\n\n[Destiny Awaits] Fragments complete. Visit Manuals to awaken it."
                    )
                    : ""
                self.phoneResultContent = L.choose(
                    zh: "你得到了《\(manualID.title)》残卷。\n\n当前进度：\(nextCount)/\(targetCount)\(duplicateHint)\(awakenHint)",
                    zhHant: "你得到了《\(manualID.title)》殘卷。\n\n當前進度：\(nextCount)/\(targetCount)\(duplicateHint)\(awakenHint)",
                    ja: "『\(manualID.title)』の残巻を手に入れた。\n\n現在の進捗：\(nextCount)/\(targetCount)\(duplicateHint)\(awakenHint)",
                    en: "You obtained a fragment of “\(manualID.title)”.\n\nCurrent progress: \(nextCount)/\(targetCount)\(duplicateHint)\(awakenHint)"
                )
                self.phoneResultOnConfirm = { [weak self] in
                    guard let self else { return }
                    self.consumeJourneyOpportunity(self.nextJourneyOpportunityCost)
                    self.advanceJourneyStatusEffects()
                    let outcome = self.applyManualFragmentInventory(manualID, persistAfter: false)
                    if outcome.duplicateConvertedToQi {
                        self.addPhoneQi(amount: outcome.qiReward, isCrit: true)
                    } else {
                        if outcome.completedSetThisGrant {
                            self.showToast(L.choose(
                                zh: "《\(manualID.title)》残卷已集齐，请前往秘籍阁参悟",
                                zhHant: "《\(manualID.title)》殘卷已集齊，請前往秘籍閣參悟",
                                ja: "「\(manualID.title)」の残巻が揃いました。秘籍閣で参悟してください",
                                en: "\(manualID.title) is complete. Visit Manuals to awaken it."
                            ))
                        }
                        self.generatePhoneTask()
                        self.persistPhoneState()
                    }
                }
            }
        }
    }

    // MARK: - 心魔考验

    private func handlePhoneInnerDemonEvent(_ task: CultivationTask) {
        let event = task.innerDemonEventID.flatMap(CultivationRulesV2.innerDemonEvent(id:))
            ?? CultivationRulesV2.randomInnerDemonEvent(excluding: lastInnerDemonEventID)
        lastInnerDemonEventID = event.id
        phoneInnerDemonCountdownWorkItem?.cancel()
        phoneInnerDemonDismissWorkItem?.cancel()
        phoneInnerDemonHasSettled = false
        phoneInnerDemonState = InnerDemonOverlayState(event: event)
        sendPhoneInnerDemonSync(phase: .trigger, event: event)
    }

    func finishPhoneInnerDemonIntro() {
        guard var state = phoneInnerDemonState,
              state.phase == .intro else { return }
        state.phase = .question
        state.remainingSeconds = nil
        phoneInnerDemonState = state
    }

    func choosePhoneInnerDemon(_ choice: InnerDemonChoice) {
        guard var state = phoneInnerDemonState,
              state.phase == .question,
              !state.isMirror else { return }
        state.choice = choice
        phoneInnerDemonState = state
        beginPhoneInnerDemonBranch(choice: choice)
    }

    private func schedulePhoneInnerDemonCountdown(remainingSeconds: Int) {
        phoneInnerDemonCountdownWorkItem?.cancel()
        guard remainingSeconds > 0 else {
            beginPhoneInnerDemonBranch(choice: .reject)
            return
        }

        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let nextRemaining = remainingSeconds - 1
            if var state = self.phoneInnerDemonState, state.choice == .reject, state.phase == .persisting {
                state.remainingSeconds = max(0, nextRemaining)
                self.phoneInnerDemonState = state
                self.sendPhoneInnerDemonSync(
                    phase: .persisting,
                    event: state.event,
                    choice: .reject,
                    remainingSeconds: max(0, nextRemaining)
                )
            }
            self.schedulePhoneInnerDemonCountdown(remainingSeconds: nextRemaining)
        }
        phoneInnerDemonCountdownWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: workItem)
    }

    private func beginPhoneInnerDemonBranch(choice: InnerDemonChoice) {
        guard var state = phoneInnerDemonState,
              state.phase == .question || state.phase == .persisting else { return }
        state.phase = .branch
        state.choice = choice
        state.remainingSeconds = nil
        phoneInnerDemonState = state
        sendPhoneInnerDemonSync(phase: .branch, event: state.event, choice: choice)
    }

    func finishPhoneInnerDemonBranch() {
        guard var state = phoneInnerDemonState,
              let choice = state.choice,
              state.phase == .branch else { return }
        state.phase = .result
        state.remainingSeconds = nil
        phoneInnerDemonState = state

        if !state.isMirror {
            settlePhoneInnerDemonIfNeeded(event: state.event, choice: choice)
            sendPhoneInnerDemonSync(phase: .result, event: state.event, choice: choice)
        }

        phoneInnerDemonDismissWorkItem?.cancel()
        phoneInnerDemonDismissWorkItem = nil
    }

    private func settlePhoneInnerDemonIfNeeded(event: InnerDemonEvent, choice: InnerDemonChoice) {
        guard !phoneInnerDemonHasSettled else { return }
        phoneInnerDemonHasSettled = true
        lastInnerDemonEventID = event.id
        consumeJourneyOpportunity(nextJourneyOpportunityCost)
        advanceJourneyStatusEffects()

        if let effect = CultivationRulesV2.innerDemonStatusEffect(for: event, choice: choice) {
            replaceStatusEffectState(makeStatusEffectState(effect))
            generatePhoneTask()
            persistPhoneState()
            return
        }

        let qiDelta = CultivationRulesV2.innerDemonQiDelta(maxQi: currentRealm.maxQi, event: event, choice: choice)
        if qiDelta != 0 {
            addPhoneQiDirect(amount: qiDelta, isCrit: choice == .reject)
        } else {
            generatePhoneTask()
            persistPhoneState()
        }
    }

    private func schedulePhoneInnerDemonDismiss(
        isAuthority: Bool,
        event: InnerDemonEvent,
        choice: InnerDemonChoice
    ) {
        phoneInnerDemonDismissWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.phoneInnerDemonState = nil
            if isAuthority {
                self.sendPhoneInnerDemonSync(phase: .dismiss, event: event, choice: choice)
            }
        }
        phoneInnerDemonDismissWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: workItem)
    }

    func dismissPhoneInnerDemonResultNow() {
        guard let state = phoneInnerDemonState,
              state.phase == .result else { return }

        phoneInnerDemonDismissWorkItem?.cancel()
        phoneInnerDemonDismissWorkItem = nil
        phoneInnerDemonState = nil

        if !state.isMirror, let choice = state.choice {
            sendPhoneInnerDemonSync(phase: .dismiss, event: state.event, choice: choice)
        }
    }

    func receiveInnerDemonSync(_ payload: InnerDemonSyncPayload) {
        guard payload.sourceDevice == .watch,
              let event = CultivationRulesV2.innerDemonEvent(id: payload.eventID) else { return }

        switch payload.phase {
        case .trigger:
            phoneInnerDemonCountdownWorkItem?.cancel()
            phoneInnerDemonDismissWorkItem?.cancel()
            phoneInnerDemonHasSettled = true
            phoneInnerDemonState = InnerDemonOverlayState(event: event, isMirror: true)
        case .persisting:
            var state = phoneInnerDemonState ?? InnerDemonOverlayState(event: event, isMirror: true)
            state.event = event
            state.isMirror = true
            state.phase = .persisting
            state.choice = payload.choice ?? .reject
            state.remainingSeconds = payload.remainingSeconds
            phoneInnerDemonState = state
        case .choice:
            var state = phoneInnerDemonState ?? InnerDemonOverlayState(event: event, isMirror: true)
            state.choice = payload.choice
            state.isMirror = true
            phoneInnerDemonState = state
        case .branch:
            var state = phoneInnerDemonState ?? InnerDemonOverlayState(event: event, isMirror: true)
            state.event = event
            state.isMirror = true
            state.phase = .branch
            state.choice = payload.choice
            state.remainingSeconds = nil
            phoneInnerDemonState = state
        case .result:
            var state = phoneInnerDemonState ?? InnerDemonOverlayState(event: event, isMirror: true)
            state.event = event
            state.isMirror = true
            state.phase = .result
            state.choice = payload.choice
            state.remainingSeconds = nil
            phoneInnerDemonState = state
        case .dismiss:
            phoneInnerDemonCountdownWorkItem?.cancel()
            phoneInnerDemonDismissWorkItem?.cancel()
            phoneInnerDemonState = nil
        }
    }

    private func sendPhoneInnerDemonSync(
        phase: InnerDemonSyncPhase,
        event: InnerDemonEvent,
        choice: InnerDemonChoice? = nil,
        remainingSeconds: Int? = nil
    ) {
        guard Self.isWatchReachable else { return }
        PhoneSyncManager.shared.sendInnerDemonSync(InnerDemonSyncPayload(
            eventID: event.id,
            phase: phase,
            choice: choice,
            remainingSeconds: remainingSeconds,
            sourceDevice: .phone
        ))
    }

    // MARK: - 结算结果确认

    func confirmPhoneResult() {
        let onConfirm = phoneResultOnConfirm
        let reward = phoneResultReward
        let isCrit = phoneResultIsCrit
        phoneResultTitle = nil
        phoneResultContent = nil
        phoneResultReward = 0
        phoneResultIsCrit = false
        phoneResultHighlight = nil
        phoneResultOnConfirm = nil

        if Self.isWatchReachable {
            showToast(L.text("common.watch_connected"))
            generatePhoneTask()
            return
        }

        if let onConfirm {
            onConfirm()
            return
        }

        consumeJourneyOpportunity(nextJourneyOpportunityCost)
        advanceJourneyStatusEffects()
        addPhoneQi(amount: reward, isCrit: isCrit)
    }

    private func playPhoneJourneyEventAnimation(
        _ clip: JourneyEventAnimationClip,
        onComplete: @escaping () -> Void
    ) {
        phoneJourneyEventAnimationOnComplete = onComplete
        phoneJourneyEventAnimation = clip
    }

    func finishPhoneJourneyEventAnimation() {
        let onComplete = phoneJourneyEventAnimationOnComplete
        phoneJourneyEventAnimationOnComplete = nil
        phoneJourneyEventAnimation = nil
        onComplete?()
    }

    // MARK: - 灵力 & 突破

    private func addPhoneQi(amount: Int, isCrit: Bool = false) {
        let maxQi = currentRealm.maxQi

        let bonusMultiplier = 1.0 + Double(tribulationFailureCount) * 0.10
        let actualAmount = Int(Double(amount) * bonusMultiplier * GameConfig.qiMultiplier)
        var newQi = qi + actualAmount
        if newQi < 0 { newQi = 0 }

        showFloatText(amount: actualAmount, isCrit: isCrit, isNegative: actualAmount < 0)

        if newQi >= maxQi {
            if realmIndex >= Realm.all.count - 1 {
                newQi = maxQi
                phaseIdentifier = "end"
            } else if shouldBlockPhoneBreakthrough(at: realmIndex) {
                newQi = maxQi
                phoneTask = nil
                currentTask = nil
            } else {
                let nextIndex = realmIndex + 1
                realmID = Realm.all[nextIndex].id
                newQi = 0
                phoneTask = nil
                currentTask = nil
                showToast(L.format("home.breakthrough_toast", Realm.all[nextIndex].name))
            }
        }
        qi = newQi
        if !isPhoneBreakthroughBlockedByMembership {
            generatePhoneTask()
        }
        persistPhoneState()
    }

    private func addPhoneQiDirect(amount: Int, isCrit: Bool = false) {
        let maxQi = currentRealm.maxQi
        var newQi = qi + amount
        if newQi < 0 { newQi = 0 }

        showFloatText(amount: amount, isCrit: isCrit, isNegative: amount < 0)

        if newQi >= maxQi {
            if realmIndex >= Realm.all.count - 1 {
                newQi = maxQi
                phaseIdentifier = "end"
            } else if shouldBlockPhoneBreakthrough(at: realmIndex) {
                newQi = maxQi
                phoneTask = nil
                currentTask = nil
            } else {
                let nextIndex = realmIndex + 1
                realmID = Realm.all[nextIndex].id
                newQi = 0
                phoneTask = nil
                currentTask = nil
                showToast(L.format("home.breakthrough_toast", Realm.all[nextIndex].name))
            }
        }
        qi = newQi
        if !isPhoneBreakthroughBlockedByMembership {
            generatePhoneTask()
        }
        persistPhoneState()
    }

    func resumeBlockedPhoneBreakthroughIfNeeded() {
        guard isInGame else { return }
        guard MembershipManager.shared.isPremiumUnlocked else { return }
        guard realmIndex >= paywalledBreakthroughStartRealmIndex else { return }
        guard realmIndex < Realm.all.count - 1 else { return }
        guard qi >= currentRealm.maxQi else { return }

        let nextIndex = realmIndex + 1
        realmID = Realm.all[nextIndex].id
        qi = 0
        phoneTask = nil
        currentTask = nil
        showToast(L.format("home.breakthrough_toast", Realm.all[nextIndex].name))
        generatePhoneTask()
        persistPhoneState()
    }

    func handleMembershipEntitlementChanged() {
        let didChange = syncDerivedDailyOpportunityBonuses()
        let didChangeRefine = syncRefinePillGrantForSubscriptionTransition()

        if isPhoneBreakthroughBlockedByMembership {
            if didChange || didChangeRefine {
                persistPhoneState(recordGameplayOperation: didChangeRefine)
            }
            return
        }

        if MembershipManager.shared.isPremiumUnlocked,
           isInGame,
            phoneTask == nil {
            generatePhoneTask()
            persistPhoneState(recordGameplayOperation: didChangeRefine)
            return
        }

        if didChange || didChangeRefine {
            persistPhoneState(recordGameplayOperation: didChangeRefine)
        }
    }

    private func showFloatText(amount: Int, isCrit: Bool, isNegative: Bool) {
        let id = UUID()
        let text = isCrit ? L.format("common.qi_surge", "\(amount)") : (isNegative ? L.format("common.qi_loss", "\(amount)") : L.format("common.qi_gain", "\(amount)"))
        floatTexts.append((id: id, text: text, crit: isCrit, isNegative: isNegative))
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            self?.floatTexts.removeAll { $0.id == id }
        }
    }

    private func shouldBlockPhoneBreakthrough(at realmIndex: Int) -> Bool {
        guard !MembershipManager.shared.isPremiumUnlocked else { return false }
        guard realmIndex >= paywalledBreakthroughStartRealmIndex else { return false }
        return realmIndex < Realm.all.count - 1
    }

    private func consumeOneTask() {
        if baseTasksRemaining > -(extraRefreshes + currentPhoneHealthOpportunity + grantedOpportunityBonusTotal) {
            baseTasksRemaining -= 1
        }
    }

    private func consumeJourneyOpportunity(_ cost: Int) {
        guard cost > 0 else { return }
        for _ in 0..<cost {
            consumeOneTask()
        }
    }

    private func advanceJourneyStatusEffects() {
        activeStatusEffects = CultivationRulesV2.consumeJourneyStatusEffects(activeStatusEffects)
    }

    // MARK: - 手机端测灵根流程

    func startPhoneGacha() {
        if watchGameplayAuthoritative {
            showToast(L.text("common.watch_connected"))
            return
        }
        if Self.isWatchReachable {
            showToast(L.text("common.watch_connected"))
            return
        }
        phoneGachaScanning = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) { [weak self] in
            self?.completePhoneGacha()
        }
    }

    private func completePhoneGacha() {
        phoneGachaScanning = false

        let roll = Double.random(in: 0...1)
        var cumulative = 0.0
        var selected: SpiritRoot?
        for r in SpiritRoot.all {
            cumulative += r.chance
            if roll <= cumulative {
                selected = r
                break
            }
        }
        guard let selected else { return }
        phoneGachaResultID = selected.id
    }

    func acceptPhoneGachaResult() {
        guard let resultID = phoneGachaResultID,
              let root = SpiritRoot.by(id: resultID) else { return }

        phoneGachaResultID = nil

        if root.isValid {
            spiritRootID = root.id
            realmID = "qi"
            qi = 0
            phaseIdentifier = "game"
            baseTasksRemaining = kDailyBaseStamina
            taskCounter = 0
            generatePhoneTask()
            persistPhoneState()
        }
    }

    // MARK: - 手机端渡劫流程

    func offerPhoneTribulation() {
        if watchGameplayAuthoritative {
            showToast(L.text("common.watch_connected"))
            return
        }
        if Self.isWatchReachable {
            showToast(L.text("common.watch_connected"))
            return
        }
        phoneTribConfirmShowing = true
    }

    func cancelPhoneTribulation() {
        phoneTribConfirmShowing = false
    }

    func confirmPhoneTribulation() {
        phoneTribConfirmShowing = false

        let isSuccess = Double.random(in: 0..<1) < 0.7
        if isSuccess {
            tribulationSuccessCount += 1
        } else {
            tribulationFailureCount += 1
        }
        phoneTribSuccess = isSuccess

        _snapRealmID = realmID
        _snapQi = qi
        _snapSpiritRootID = spiritRootID
        _snapAscensionCount = ascensionCount
        _snapTribSuccessCount = tribulationSuccessCount
        _snapTribFailureCount = tribulationFailureCount

        isPhoneInitiatedTribulation = true
        tribulationResult = isSuccess ? "success" : "failure"

        ascensionCount += 1
        spiritRootID = nil
        realmID = "qi"
        qi = 0
        phaseIdentifier = "start"
        baseTasksRemaining = kDailyBaseStamina
        extraRefreshes = 0
        taskCounter = 0
        phoneTask = nil

        UserDefaults.standard.set(isSuccess ? "success" : "failure", forKey: Self.phoneTribResultKey)
        persistPhoneState()
    }

    /// RealmHeroView 渡劫视频播完后调用（数据已在 confirmPhoneTribulation 中重置并持久化）
    func finishPhoneTribulationAnimation() {
        _snapRealmID = nil
        _snapQi = nil
        _snapSpiritRootID = nil
        _snapAscensionCount = nil
        _snapTribSuccessCount = nil
        _snapTribFailureCount = nil
        isPhoneInitiatedTribulation = false
        phoneSummaryShowing = true
    }

    func startPhoneNextLife() {
        phoneSummaryShowing = false
        UserDefaults.standard.removeObject(forKey: Self.phoneTribResultKey)
    }

    // MARK: - Toast

    func showToast(_ message: String) {
        toastMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            if self?.toastMessage == message {
                self?.toastMessage = nil
            }
        }
    }

    // MARK: - 微信分享奖励

    var shouldShowSpiritRootWechatRewardBadge: Bool {
        wechatShareRewardState.spiritRootRewardClaimedDate != Self.currentLocalDayKey()
    }

    var shouldShowManualPavilionWechatShareEntry: Bool {
        !wechatShareRewardState.manualPavilionRewardClaimed
    }

    func handleWechatShareSuccess(_ source: WechatShareRewardSource) {
        switch source {
        case .spiritRoot:
            grantSpiritRootWechatShareReward()
        case .manualPavilion:
            grantManualPavilionWechatShareReward()
        }
    }

    private func grantSpiritRootWechatShareReward() {
        let todayKey = Self.currentLocalDayKey()
        guard wechatShareRewardState.spiritRootRewardClaimedDate != todayKey else {
            showToast(L.choose(
                zh: "分享成功！",
                zhHant: "分享成功！",
                ja: "共有成功！",
                en: "Shared successfully!"
            ))
            return
        }

        let reward = GameConfig.Wechat.spiritRootShareRewardPills
        let limit = GameConfig.Wechat.refinePillInventoryLimit
        guard refinePillInventory + reward <= limit else {
            showToast(L.choose(
                zh: "分享成功！淬灵丹已达上限，请先使用后分享",
                zhHant: "分享成功！淬靈丹已達上限，請先使用後分享",
                ja: "共有成功！淬霊丹が上限です。先に使用してから共有してください",
                en: "Shared successfully! Pill inventory is full. Use some before sharing."
            ))
            return
        }

        refinePillInventory += reward
        wechatShareRewardState.spiritRootRewardClaimedDate = todayKey
        persistPhoneState()
        showToast(L.choose(
            zh: "分享成功！获得淬灵丹 ×\(reward)",
            zhHant: "分享成功！獲得淬靈丹 ×\(reward)",
            ja: "共有成功！淬霊丹 ×\(reward) を獲得",
            en: "Shared successfully! Pill ×\(reward) obtained"
        ))
    }

    private func grantManualPavilionWechatShareReward() {
        guard !wechatShareRewardState.manualPavilionRewardClaimed else {
            showToast(L.choose(
                zh: "分享成功！",
                zhHant: "分享成功！",
                ja: "共有成功！",
                en: "Shared successfully!"
            ))
            return
        }

        let manualID = ManualID.allCases.randomElement() ?? .taiQingBaoLu
        wechatShareRewardState.manualPavilionRewardClaimed = true
        let outcome = applyManualFragmentInventory(manualID, persistAfter: false)

        if outcome.duplicateConvertedToQi {
            showToast(L.choose(
                zh: "分享成功！重复残卷转化为灵力 +\(outcome.qiReward)",
                zhHant: "分享成功！重複殘卷轉化為靈力 +\(outcome.qiReward)",
                ja: "共有成功！重複残巻が霊力 +\(outcome.qiReward) に変換",
                en: "Shared successfully! Duplicate fragment converted to +\(outcome.qiReward) spiritual power"
            ))
            addPhoneQi(amount: outcome.qiReward, isCrit: true)
            return
        }

        persistPhoneState()
        showToast(L.choose(
            zh: outcome.completedSetThisGrant
                ? "分享成功！获得《\(manualID.title)》残卷，已集齐"
                : "分享成功！获得《\(manualID.title)》残卷",
            zhHant: outcome.completedSetThisGrant
                ? "分享成功！獲得《\(manualID.title)》殘卷，已集齊"
                : "分享成功！獲得《\(manualID.title)》殘卷",
            ja: outcome.completedSetThisGrant
                ? "共有成功！「\(manualID.title)」の残巻を獲得、揃いました"
                : "共有成功！「\(manualID.title)」の残巻を獲得",
            en: outcome.completedSetThisGrant
                ? "Shared successfully! \(manualID.title) fragment obtained and completed"
                : "Shared successfully! \(manualID.title) fragment obtained"
        ))
    }

    private static func currentLocalDayKey() -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar.current
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }

    // MARK: - 持久化 & 同步

    @discardableResult
    func useRefinePillFromInventory() -> RewardedRefineResultEvent? {
        guard L.isChineseLanguage else { return nil }
        guard canUseRefinePillFromInventory else { return nil }
        refinePillInventory = max(0, refinePillInventory - 1)
        return applyOneRefineAttemptAndPresentResult(recordAsAdAttempt: false)
    }

    func handleRewardedRefineAdResult(_ result: RewardedAdPlaybackResult) {
        guard L.isChineseLanguage else { return }
        print("[Refine] handle rewarded result=\(String(describing: result))")
        switch result {
        case .rewarded:
            _ = finishRewardedRefineAd(rewardEarned: true)
        case .closedWithoutReward:
            showToast(L.choose(
                zh: "天道感应不足，稍后再试",
                zhHant: "天道感應不足，稍後再試",
                ja: "天道の感応が弱い。しばらくして再度お試しください",
                en: "Heavenly resonance is weak. Please try again later."
            ))
        case .failed:
            showToast(L.choose(
                zh: "天道感应不足，稍后再试",
                zhHant: "天道感應不足，稍後再試",
                ja: "天道の感応が弱い。しばらくして再度お試しください",
                en: "Heavenly resonance is weak. Please try again later."
            ))
        case .sdkUnavailable:
            showToast(L.choose(
                zh: "广告能力未就绪，请稍后再试",
                zhHant: "廣告能力未就緒，請稍後再試",
                ja: "広告機能の準備中です。しばらくして再度お試しください",
                en: "Ad capability is not ready yet. Please try again later."
            ))
        case .busy:
            showToast(L.choose(
                zh: "天道机缘正在降临，请稍候",
                zhHant: "天道機緣正在降臨，請稍候",
                ja: "天道の機縁を呼び寄せています。少々お待ちください",
                en: "A heavenly opportunity is in progress. Please wait."
            ))
        }
    }

    @discardableResult
    func finishRewardedRefineAd(rewardEarned: Bool) -> RewardedRefineResultEvent? {
        guard L.isChineseLanguage else { return nil }
        guard rewardEarned, canWatchRefineAdForPill else { return nil }
        return applyOneRefineAttemptAndPresentResult(recordAsAdAttempt: true)
    }

    @discardableResult
    private func applyOneRefineAttemptAndPresentResult(recordAsAdAttempt: Bool) -> RewardedRefineResultEvent? {
        guard L.isChineseLanguage else { return nil }
        guard canAttemptRewardedRefine else { return nil }
        let previousGrade = rootGrade
        let success = Bool.random()
        let resultGrade = success ? (previousGrade.nextGrade ?? previousGrade) : previousGrade
        let event = RewardedRefineResultEvent(
            previousRootGrade: previousGrade,
            success: success,
            resultRootGrade: resultGrade
        )

        if recordAsAdAttempt {
            dailyRefineAdUsed += 1
        }
        applyRewardedRefineResultEvent(event, persistAfter: false)
        recordPendingRefineEvent(event)
        markRefineEventAsApplied(event.id)
        persistPhoneState()
        presentRewardedRefineFlow(for: event)
        return event
    }

    @discardableResult
    func applySanXiuGiftRewardsIfNeeded() -> Bool {
        guard MembershipManager.shared.sanXiuGiftPurchased else { return false }
        guard !MembershipManager.shared.sanXiuGiftRewardsGranted else { return false }

        extraRefreshes += 10
        refinePillInventory = min(10, refinePillInventory + 10)
        syncDerivedDailyOpportunityBonuses()
        persistPhoneState()
        showToast(L.text("sanxiu.toast.success"))
        return true
    }

    func consumePendingRefineEventsIfNeeded() {
        let storage = CultivationStorage.shared
        let pendingEvents = storage.loadPendingRefineEventsV2().sorted { $0.createdAt < $1.createdAt }
        guard !pendingEvents.isEmpty else { return }

        var appliedIDs = Set(storage.loadAppliedRefineEventIDsV2())
        var hasNewAppliedEvent = false

        for event in pendingEvents where !appliedIDs.contains(event.id.uuidString) {
            applyRewardedRefineResultEvent(event, persistAfter: false)
            appliedIDs.insert(event.id.uuidString)
            hasNewAppliedEvent = true
        }

        guard hasNewAppliedEvent else { return }
        storage.saveAppliedRefineEventIDsV2(Array(appliedIDs))
        persistPhoneState(recordGameplayOperation: false)
    }

    private func applyAdvancedFields(from snapshot: GameplaySnapshotV2) {
        rootGrade = snapshot.rootGrade
        activeStatusEffects = snapshot.activeStatusEffects
        manualFragments = snapshot.manualFragments
        unlockedManualIDs = snapshot.unlockedManualIDs
        wechatShareRewardState = snapshot.wechatShareRewardState ?? wechatShareRewardState
        lastGameplayOperationTimestampMS = snapshot.lastGameplayOperationTimestampMS
        lastGameplayOperationDevice = snapshot.lastGameplayOperationDevice
        lastInnerDemonEventID = snapshot.lastInnerDemonEventID
        subscriptionBonusGrantedToday = snapshot.opportunityLedger.subscriptionBonusGrantedToday
        manualBonusGrantedToday = snapshot.opportunityLedger.manualBonusGrantedToday
        dailyRewardedRefineAttemptsUsed = snapshot.opportunityLedger.dailyRewardedRefineAttemptsUsed
        dailyRefineAdUsed = snapshot.opportunityLedger.dailyRefineAdUsed
        refinePillInventory = snapshot.opportunityLedger.refinePillInventory
        syncDerivedDailyOpportunityBonuses()
        _ = syncRefinePillGrantForSubscriptionTransition()
        extraRefreshes = max(
            0,
            snapshot.opportunityLedger.remainingOpportunity
                - snapshot.opportunityLedger.baseRemaining
                - currentPhoneHealthOpportunity
                - grantedOpportunityBonusTotal
        )
    }

    private func applyRewardedRefineResultEvent(
        _ event: RewardedRefineResultEvent,
        persistAfter: Bool
    ) {
        if event.resultRootGrade.sortRank > rootGrade.sortRank {
            rootGrade = event.resultRootGrade
        }
        dailyRewardedRefineAttemptsUsed += 1
        latestRewardedRefineEvent = event

        if persistAfter {
            persistPhoneState()
        }
    }

    private func recordPendingRefineEvent(_ event: RewardedRefineResultEvent) {
        let storage = CultivationStorage.shared
        var events = storage.loadPendingRefineEventsV2()
        if !events.contains(where: { $0.id == event.id }) {
            events.append(event)
            events.sort { $0.createdAt < $1.createdAt }
            storage.savePendingRefineEventsV2(events)
        }
    }

    private func markRefineEventAsApplied(_ id: UUID) {
        let storage = CultivationStorage.shared
        var appliedIDs = Set(storage.loadAppliedRefineEventIDsV2())
        appliedIDs.insert(id.uuidString)
        storage.saveAppliedRefineEventIDsV2(Array(appliedIDs))
    }

    private func presentRewardedRefineFlow(for event: RewardedRefineResultEvent) {
        rewardedRefineAnimationTimeoutWorkItem?.cancel()
        latestRewardedRefineEvent = event
        phoneRewardedRefineResultShowing = false
        phoneRewardedRefineAnimating = true

        let timeout = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.completeRewardedRefineAnimationIfNeeded()
        }
        rewardedRefineAnimationTimeoutWorkItem = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 8.0, execute: timeout)
    }

    func completeRewardedRefineAnimationIfNeeded() {
        guard phoneRewardedRefineAnimating else { return }
        rewardedRefineAnimationTimeoutWorkItem?.cancel()
        rewardedRefineAnimationTimeoutWorkItem = nil
        phoneRewardedRefineAnimating = false
        phoneRewardedRefineResultShowing = false
        latestRewardedRefineEvent = nil
    }

    func dismissRewardedRefineResult() {
        rewardedRefineAnimationTimeoutWorkItem?.cancel()
        rewardedRefineAnimationTimeoutWorkItem = nil
        phoneRewardedRefineAnimating = false
        phoneRewardedRefineResultShowing = false
        latestRewardedRefineEvent = nil
    }

    func gameplaySnapshotV2(savedAt date: Date? = nil) -> GameplaySnapshotV2 {
        let savedAtString = date.map { ISO8601DateFormatter().string(from: $0) }
        let ledger = OpportunityLedgerV2(
            baseRemaining: baseTasksRemaining,
            healthExtraCurrent: currentPhoneHealthOpportunity,
            subscriptionBonusGrantedToday: subscriptionBonusGrantedToday,
            manualBonusGrantedToday: manualBonusGrantedToday,
            dailyRewardedRefineAttemptsUsed: dailyRewardedRefineAttemptsUsed,
            dailyRefineAdUsed: dailyRefineAdUsed,
            refinePillInventory: refinePillInventory,
            lastRefreshDate: savedAtString,
            remainingOpportunity: totalTasksRemaining
        )

        return GameplaySnapshotV2(
            spiritRootID: spiritRootID,
            rootGrade: rootGrade,
            realmID: realmID,
            qi: qi,
            ascensionCount: ascensionCount,
            tribulationSuccessCount: tribulationSuccessCount,
            tribulationFailureCount: tribulationFailureCount,
            phaseIdentifier: GameplayPhaseID(legacyIdentifier: phaseIdentifier),
            taskCounter: taskCounter,
            legacyCurrentTask: phoneTask.map {
                LegacyTaskPayloadV2(
                    typeRawValue: $0.type.rawValue,
                    name: $0.name,
                    desc: $0.desc,
                    innerDemonEventID: $0.innerDemonEventID
                )
            } ?? currentTask.map {
                LegacyTaskPayloadV2(typeRawValue: nil, name: $0, desc: nil)
            },
            activeStatusEffects: activeStatusEffects,
            manualFragments: manualFragments,
            unlockedManualIDs: unlockedManualIDs,
            opportunityLedger: ledger,
            lastSavedDate: savedAtString,
            lastTribulationResult: tribulationResult,
            updatedAt: savedAtString,
            lastGameplayOperationTimestampMS: lastGameplayOperationTimestampMS,
            lastGameplayOperationDevice: lastGameplayOperationDevice,
            lastInnerDemonEventID: lastInnerDemonEventID,
            wechatShareRewardState: wechatShareRewardState
        )
    }

    func persistPhoneState(recordGameplayOperation: Bool = true) {
        syncDerivedDailyOpportunityBonuses()
        if recordGameplayOperation {
            lastGameplayOperationTimestampMS = Self.nowTimestampMS()
            lastGameplayOperationDevice = .phone
        }
        let snapshot = gameplaySnapshotV2(savedAt: lastSavedDate)
        CultivationStorage.shared.save(snapshot)
        PhoneSyncManager.shared.syncPhoneStateToWatch(snapshot)
    }

    // MARK: - Helpers

    /// 跨天检测：若 lastSavedDate 不是今天，重置每日任务进度并持久化
    /// - Parameter syncToWatch: 是否同步到手表（init 阶段 PhoneSyncManager 尚未就绪，传 false）
    func checkNewDay(syncToWatch: Bool = true) {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())

        if let saved = lastSavedDate, cal.isDate(saved, inSameDayAs: today) {
            return
        }

        baseTasksRemaining = kDailyBaseStamina
        extraRefreshes = 0
        rootGrade = .lower
        dailyRewardedRefineAttemptsUsed = 0
        dailyRefineAdUsed = 0
        if MembershipManager.shared.sanXiuGiftPurchased {
            // 充值赠送淬灵丹跨天保留，最多 10 颗
            refinePillInventory = min(10, max(0, refinePillInventory))
        } else {
            refinePillInventory = MembershipManager.shared.subscriptionActive ? 3 : 0
        }
        subscriptionBonusGrantedToday = 0
        manualBonusGrantedToday = 0
        syncDerivedDailyOpportunityBonuses()
        lastKnownSubscriptionActive = MembershipManager.shared.subscriptionActive
        lastSavedDate = today
        let snapshot = gameplaySnapshotV2(savedAt: today)

        CultivationStorage.shared.save(snapshot)

        if syncToWatch {
            PhoneSyncManager.shared.syncPhoneStateToWatch(snapshot)
        }
    }

    private static func parseDate(_ string: String?) -> Date? {
        guard let string else { return nil }
        if let isoDate = ISO8601DateFormatter().date(from: string) {
            return isoDate
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        return formatter.date(from: string)
    }

    private static func nowTimestampMS() -> Int64 {
        Int64((Date().timeIntervalSince1970 * 1000.0).rounded())
    }

    @discardableResult
    private func syncDerivedDailyOpportunityBonuses() -> Bool {
        var didChange = false
        let derivedSubscriptionBonus = MembershipManager.shared.subscriptionActive
            ? CultivationRulesV2.subscriptionDailyOpportunityBonus
            : 0
        let derivedManualBonus = CultivationRulesV2.manualIDs(from: unlockedManualIDs).contains(.taiQingBaoLu)
            ? CultivationRulesV2.manualDailyOpportunityBonus
            : 0

        if subscriptionBonusGrantedToday != derivedSubscriptionBonus {
            subscriptionBonusGrantedToday = derivedSubscriptionBonus
            didChange = true
        }

        if manualBonusGrantedToday != derivedManualBonus {
            manualBonusGrantedToday = derivedManualBonus
            didChange = true
        }

        return didChange
    }

    @discardableResult
    private func syncRefinePillGrantForSubscriptionTransition() -> Bool {
        let isSubscriptionActive = MembershipManager.shared.subscriptionActive
        defer { lastKnownSubscriptionActive = isSubscriptionActive }

        guard isSubscriptionActive, !lastKnownSubscriptionActive else { return false }
        refinePillInventory += 3
        return true
    }

    @discardableResult
    private func migrateLegacySubscriptionRefinePillInventoryIfNeeded() -> Bool {
        guard MembershipManager.shared.subscriptionActive else { return false }
        guard dailyRewardedRefineAttemptsUsed == 0 else { return false }
        guard dailyRefineAdUsed == 0 else { return false }
        guard refinePillInventory == 0 else { return false }

        refinePillInventory = 3
        return true
    }
}
