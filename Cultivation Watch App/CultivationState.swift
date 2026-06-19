//
//  CultivationState.swift
//  Cultivation Watch App
//
//  Created by Anting Li on 2026/1/7.
//

import SwiftUI
import AVFoundation
import WatchConnectivity

let kDailyBaseStamina = GameConfig.dailyBaseStamina

@Observable
final class CultivationState {
    // 哨兵值：境界下标最大只会到 Realm.all.count - 1，所以这里用 Realm.all.count
    // 表示关闭普通境界突破付费拦截；付费只在渡劫境灵力满后点击渡劫按钮时检查。
    private let paywalledBreakthroughStartRealmIndex = Realm.all.count

    enum Phase {
        case start
        case scanning
        case gachaSuccess(SpiritRoot)
        case fail(SpiritRoot)
        case game
        case breakthrough
        case end
        case tribulation(isSuccess: Bool)
        case summary(isSuccess: Bool)
        case waitingForPunch
        case waitingForSlash
        case cloudTravelResult(CloudItem, Int)
    }
    
    var phase: Phase = .start
    
    var root: SpiritRoot?
    var rootGrade: RootGrade = .lower
    var realmIndex: Int = 0
    var qi: Int = 0
    var ascensionCount: Int = 0
    /// 累计渡劫成功次数（跨世保留）
    var tribulationSuccessCount: Int = 0
    /// 累计渡劫失败次数（跨世保留）
    var tribulationFailureCount: Int = 0
    var activeStatusEffects: [StatusEffectState] = []
    var manualFragments: [String: Int] = [:]
    var unlockedManualIDs: [String] = []
    var subscriptionBonusGrantedToday: Int = 0
    var manualBonusGrantedToday: Int = 0
    var dailyRewardedRefineAttemptsUsed: Int = 0
    var dailyRefineAdUsed: Int = 0
    var refinePillInventory: Int = 0
    var wechatShareRewardState: WechatShareRewardStateV2 = .empty
    
    var currentRealm: Realm { .all[realmIndex] }

    private var isGamePhase: Bool {
        if case .game = phase {
            return true
        }
        return false
    }

    var isBreakthroughBlockedByMembership: Bool {
        guard isGamePhase else { return false }
        guard !WatchMembershipManager.shared.isPremiumUnlocked else { return false }
        guard realmIndex >= paywalledBreakthroughStartRealmIndex else { return false }
        guard realmIndex < Realm.all.count - 1 else { return false }
        return qi >= currentRealm.maxQi
    }

    private var grantedOpportunityBonusTotal: Int {
        subscriptionBonusGrantedToday + manualBonusGrantedToday
    }

    var totalTasksRemaining: Int {
        max(0, baseTasksRemaining + extraRefreshes + grantedOpportunityBonusTotal)
    }

    var modifierProfileV2: GameplayModifierProfileV2 {
        CultivationRulesV2.modifierProfile(
            spiritRootID: root?.id,
            rootGrade: rootGrade,
            unlockedManualIDs: unlockedManualIDs,
            activeStatusEffects: activeStatusEffects,
            subscriptionActive: WatchMembershipManager.shared.subscriptionActive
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

    var currentTask: CultivationTask?
    var canTapTask: Bool = true
    var floatTexts: [(id: UUID, text: String, crit: Bool, isNegative: Bool)] = []
    var journeyEventAnimation: JourneyEventAnimationClip?
    var innerDemonState: InnerDemonOverlayState?
    
    var currentMonster: Monster?
    var monsterHP: Int = 0
    var monsterMaxHP: Int = 0
    var isPunchBattle: Bool = true
    
    /// 每日基础机缘次数（固定为 10）
    var baseTasksRemaining: Int = kDailyBaseStamina
    /// 由健康数据（步数、冥想、卡路里、睡眠）换算来的额外机缘次数
    var extraRefreshes: Int = 0
    var taskCounter: Int = 0
    
    var isBreakingThrough: Bool = false
    
    var modal: ModalData?
    var latestRewardedRefineEvent: RewardedRefineResultEvent?
    
    private var lastDailyRefreshDate: String = ""
    private var lastComputedHealthOpportunity: Int?
    private var lastGameplayOperationTimestampMS: Int64?
    private var lastGameplayOperationDevice: GameplayOperationDeviceV2?
    private var lastInnerDemonEventID: String?
    /// 最近一次渡劫的结果（"success"/"failure"，用于重启后恢复结算页）
    private var lastTribulationResult: String?
    
    struct ModalData {
        let title: String
        let content: String
        let confirmText: String
        let cancelText: String?
        let highlightColor: Color?
        let onConfirm: () -> Void
        let onCancel: (() -> Void)?
        let singleButton: Bool
    }
    
    private let baseGain = GameConfig.baseQiGain
    private let storage = PlayerStorage.shared
    private var battleSoundPlayers: [BattleSoundEffect: AVAudioPlayer] = [:]
    private var currentBattleSoundEffect: BattleSoundEffect?
    private var journeyEventAnimationOnComplete: (() -> Void)?
    private var innerDemonPoseStartWorkItem: DispatchWorkItem?
    private var innerDemonBranchWorkItem: DispatchWorkItem?
    private var innerDemonDismissWorkItem: DispatchWorkItem?
    private var innerDemonHasSettled: Bool = false
    private var syncAuthorityMode: SyncGameplayAuthorityModeV2 = .neutral
    private var needsPhoneHandshake: Bool = false
    
    init() {
        restoreFromStorage()
        prepareBattleSounds()
        observePhoneProgress()
        observeReachability()
        observeInnerDemonSync()
        consumePendingRefineEventsIfNeeded()
    }

    func predictedBattleWinChance(vs monsterRealmIndex: Int) -> Double {
        CultivationRulesV2.rBattleWinChance(
            playerRealmIndex: realmIndex,
            monsterRealmIndex: monsterRealmIndex,
            modifierProfile: modifierProfileV2
        )
    }

    func statusDuration(for kind: StatusEffectKind) -> Int {
        CultivationRulesV2.statusDuration(
            for: kind,
            spiritRootID: root?.id,
            rootGrade: rootGrade
        )
    }

    func makeStatusEffectState(_ kind: StatusEffectKind) -> StatusEffectState {
        CultivationRulesV2.makeStatusEffect(
            kind: kind,
            spiritRootID: root?.id,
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
            persistState()
        }

        return outcome
    }

    /// 监听手机端发来的进度数据，若手机端更高则应用
    private func observePhoneProgress() {
        NotificationCenter.default.addObserver(
            forName: .phoneProgressReceived,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self else { return }

            if let snapshot = notification.userInfo?["snapshot"] as? GameplaySnapshotV2 {
                let forceApplyGameplay = (notification.userInfo?["forceApplyGameplay"] as? Bool) ?? false
                self.applyPhoneSnapshotIfHigher(snapshot, forceApplyGameplay: forceApplyGameplay)
                self.consumePendingRefineEventsIfNeeded()
                return
            }

            guard let dto = notification.userInfo?["dto"] as? CultivationSyncDTO else { return }
            self.applyPhoneDataIfHigher(dto)
            self.consumePendingRefineEventsIfNeeded()
        }
    }

    /// WCSession 变为可达时，主动将手表端数据同步给手机
    private func observeReachability() {
        NotificationCenter.default.addObserver(
            forName: .sessionBecameReachable,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.needsPhoneHandshake = true
            self.syncAuthorityMode = .handshaking
            self.persistState(recordGameplayOperation: false)
        }

        NotificationCenter.default.addObserver(
            forName: .sessionDidLoseReachability,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.syncAuthorityMode = .neutral
            self?.needsPhoneHandshake = false
        }
    }

    private func observeInnerDemonSync() {
        NotificationCenter.default.addObserver(
            forName: .innerDemonSyncReceived,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let self,
                  let payload = notification.userInfo?["payload"] as? InnerDemonSyncPayload
            else { return }
            self.receiveInnerDemonSync(payload)
        }
    }

    private func applyPhoneDataIfHigher(_ dto: CultivationSyncDTO) {
        let snapshot = GameplaySnapshotV2(syncDTO: dto)
            .mergingAdvancedFields(from: storage.loadGameplaySnapshotV2())
        applyPhoneSnapshotIfHigher(snapshot)
    }

    private func applyPhoneSnapshotIfHigher(
        _ snapshot: GameplaySnapshotV2,
        forceApplyGameplay: Bool = false
    ) {
        if forceApplyGameplay {
            adoptPhoneSnapshot(snapshot)
            persistState(recordGameplayOperation: false)
            return
        }

        // 仅在安全阶段接受手机端更新（避免覆盖渡劫动画/结算等进行中的特殊阶段）
        switch phase {
        case .game, .start, .end:
            break
        default:
            return
        }

        let localSnapshot = makeGameplaySnapshotV2(currentDate: lastDailyRefreshDate)
        let watchRealtimeAuthoritative = WatchSyncManager.shared.isWatchRealtimeAuthoritative

        if needsPhoneHandshake || syncAuthorityMode == .handshaking {
            let handshakeWinner = GameplayHandshakeComparatorV2.compareMainProgress(
                local: localSnapshot,
                incoming: snapshot
            )
            needsPhoneHandshake = false
            syncAuthorityMode = watchRealtimeAuthoritative ? .watchAuthoritative : .neutral

            switch handshakeWinner {
            case .incoming, .tie:
                adoptPhoneSnapshot(snapshot)
                persistState(recordGameplayOperation: false)
            case .local:
                persistState(recordGameplayOperation: false)
            }
            return
        }

        if watchRealtimeAuthoritative || syncAuthorityMode == .watchAuthoritative {
            syncAuthorityMode = .watchAuthoritative
            return
        }

        let phoneIsHigher = GameplaySnapshotComparator.isHigher(
            snapshot,
            than: localSnapshot
        )

        guard phoneIsHigher else { return }
        adoptPhoneSnapshot(snapshot)
        persistState(recordGameplayOperation: false)
    }

    private func adoptPhoneSnapshot(_ snapshot: GameplaySnapshotV2) {
        storage.saveGameplaySnapshotV2(snapshot)
        applyAdvancedFields(from: snapshot)

        let dto = snapshot.legacySyncDTO

        if let rootID = dto.spiritRootID {
            root = SpiritRoot.by(id: rootID)
        }
        if let idx = Realm.all.firstIndex(where: { $0.id == dto.realmID }) {
            realmIndex = idx
        }
        qi = dto.qi
        ascensionCount = dto.ascensionCount
        tribulationSuccessCount = dto.tribulationSuccessCount
        tribulationFailureCount = dto.tribulationFailureCount
        baseTasksRemaining = snapshot.opportunityLedger.baseRemaining
        extraRefreshes = max(
            0,
            snapshot.opportunityLedger.remainingOpportunity
                - snapshot.opportunityLedger.baseRemaining
                - subscriptionBonusGrantedToday
                - manualBonusGrantedToday
        )
        lastComputedHealthOpportunity = nil
        storage.saveLastComputedHealthOpportunity(nil)
        taskCounter = dto.taskCounter

        switch dto.phaseIdentifier {
        case "start":
            if case .start = phase { } else {
                phase = .start
                root = nil
            }
        case "game":
            if case .game = phase { } else {
                phase = .game
                refreshTask()
            }
        case "end":
            if case .end = phase { } else {
                phase = .end
            }
        default:
            break
        }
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
    }

    func consumePendingRefineEventsIfNeeded() {
        let pendingEvents = storage.loadPendingRefineEventsV2().sorted { $0.createdAt < $1.createdAt }
        guard !pendingEvents.isEmpty else { return }

        var appliedIDs = Set(storage.loadAppliedRefineEventIDsV2())
        var hasNewAppliedEvent = false

        for event in pendingEvents where !appliedIDs.contains(event.id.uuidString) {
            applyRewardedRefineResultEvent(event)
            appliedIDs.insert(event.id.uuidString)
            hasNewAppliedEvent = true
        }

        guard hasNewAppliedEvent else { return }
        storage.saveAppliedRefineEventIDsV2(Array(appliedIDs))
        persistState(recordGameplayOperation: false)
    }

    private func applyRewardedRefineResultEvent(_ event: RewardedRefineResultEvent) {
        if event.resultRootGrade.sortRank > rootGrade.sortRank {
            rootGrade = event.resultRootGrade
        }
        dailyRewardedRefineAttemptsUsed += 1
        latestRewardedRefineEvent = event
    }

    private func makeGameplaySnapshotV2(currentDate: String) -> GameplaySnapshotV2 {
        let ledger = OpportunityLedgerV2(
            baseRemaining: baseTasksRemaining,
            healthExtraCurrent: extraRefreshes,
            subscriptionBonusGrantedToday: subscriptionBonusGrantedToday,
            manualBonusGrantedToday: manualBonusGrantedToday,
            dailyRewardedRefineAttemptsUsed: dailyRewardedRefineAttemptsUsed,
            dailyRefineAdUsed: dailyRefineAdUsed,
            refinePillInventory: refinePillInventory,
            lastRefreshDate: currentDate,
            remainingOpportunity: totalTasksRemaining
        )

        return GameplaySnapshotV2(
            spiritRootID: root?.id,
            rootGrade: rootGrade,
            realmID: currentRealm.id,
            qi: qi,
            ascensionCount: ascensionCount,
            tribulationSuccessCount: tribulationSuccessCount,
            tribulationFailureCount: tribulationFailureCount,
            phaseIdentifier: GameplayPhaseID(legacyIdentifier: phaseIdentifierForPersist()),
            taskCounter: taskCounter,
            legacyCurrentTask: currentTask.map {
                LegacyTaskPayloadV2(
                    typeRawValue: $0.type.rawValue,
                    name: $0.name,
                    desc: $0.desc,
                    innerDemonEventID: $0.innerDemonEventID
                )
            },
            activeStatusEffects: activeStatusEffects,
            manualFragments: manualFragments,
            unlockedManualIDs: unlockedManualIDs,
            opportunityLedger: ledger,
            lastSavedDate: currentDate,
            lastTribulationResult: lastTribulationResult,
            updatedAt: ISO8601DateFormatter().string(from: Date()),
            lastGameplayOperationTimestampMS: lastGameplayOperationTimestampMS,
            lastGameplayOperationDevice: lastGameplayOperationDevice,
            lastInnerDemonEventID: lastInnerDemonEventID,
            wechatShareRewardState: wechatShareRewardState
        )
    }
    
    func startGacha() {
        phase = .scanning
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 7.0) {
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
            self.root = selected
            if selected.isValid {
                self.startCultivation()
                self.phase = .gachaSuccess(selected)
            } else {
                self.phase = .fail(selected)
            }
        }
    }
    
    func startCultivation() {
        realmIndex = 0
        qi = 0
        baseTasksRemaining = kDailyBaseStamina
        taskCounter = 0
        phase = .game
        refreshTask()
        persistState()
    }
    
    func restartFromFail() {
        phase = .start
        root = nil
        realmIndex = 0
        qi = 0
        baseTasksRemaining = kDailyBaseStamina
        extraRefreshes = 0
        taskCounter = 0
        currentTask = nil
        isBreakingThrough = false
        persistState()
    }
    
    func handleReincarnate() {
        ascensionCount += 1
        phase = .start
        root = nil
        qi = 0
        realmIndex = 0
        currentTask = nil
        isBreakingThrough = false
        taskCounter = 0
        baseTasksRemaining = kDailyBaseStamina
        extraRefreshes = 0
        lastTribulationResult = nil
        persistState()
    }
    
    /// 渡劫视频播放完成后：重置轮回数据并进入结算页
    /// 同时持久化为 "start" phase（.summary 映射为 "start"），
    /// 确保 app 在结算页期间被系统终止后，下次启动回到测灵界面而非渡劫准备界面
    func prepareNextReincarnation(isSuccess: Bool) {
        ascensionCount += 1
        root = nil
        qi = 0
        realmIndex = 0
        currentTask = nil
        isBreakingThrough = false
        taskCounter = 0
        baseTasksRemaining = kDailyBaseStamina
        extraRefreshes = 0
        lastTribulationResult = nil
        phase = .summary(isSuccess: isSuccess)
        persistState()
    }
    
    /// 只切换到下一世的初始 phase，不增加 ascensionCount（因为已经在 prepareNextReincarnation 中增加了）
    func startNextLife() {
        phase = .start
        persistState()
    }

    // MARK: - 渡劫 & 轮回
    
    /// 是否已经达到当前版本最高境界（渡劫）
    var isAtMaxRealm: Bool {
        realmIndex >= Realm.all.count - 1
    }
    
    /// 当前灵力是否已蓄满
    var isQiFull: Bool {
        qi >= currentRealm.maxQi
    }
    
    /// 从「已至巅峰」界面触发渡劫确认弹窗
    func offerTribulationIfNeeded() {
        guard isAtMaxRealm, isQiFull else { return }
        
        showModal(
            title: L.text("tribulation.warn.title"),
            content: L.text("tribulation.warn.message"),
            confirmText: L.text("tribulation.confirm"),
            cancelText: L.text("tribulation.cancel"),
            highlightColor: Color(hex: "#FCD34D"),
            singleButton: false,
            onConfirm: { [weak self] in
                guard let self else { return }
                self.modal = nil
                self.startTribulation()
            },
            onCancel: { [weak self] in
                self?.modal = nil
            }
        )
    }
    
    /// 开始一次新的渡劫：先在本地随机结果，再同步给手机，两端同时播放各自的 mp4
    private func startTribulation() {
        // 70% 概率成功，30% 概率失败
        let roll = Double.random(in: 0..<1)
        let isSuccess = roll < 0.7
        
        // 累积渡劫成败次数
        if isSuccess {
            tribulationSuccessCount += 1
        } else {
            tribulationFailureCount += 1
        }
        lastTribulationResult = isSuccess ? "success" : "failure"
        
        // 结果一旦确定立刻持久化，确保杀 App 后能够恢复
        persistState()
        
        syncTribulationResultToPhone(isSuccess: isSuccess)
        
        // 进入渡劫动画阶段
        phase = .tribulation(isSuccess: isSuccess)
        
        // 这里暂时不区分成败的数值结算，动画结束后统一转世重修
    }
    
    /// 通过 WatchConnectivity 把本次渡劫结果同步到手机
    private func syncTribulationResultToPhone(isSuccess: Bool) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else { return }
        
        let resultString = isSuccess ? "success" : "failure"
        WCSession.default.sendMessage(
            [CultivationStorageKey.tribulationResult: resultString],
            replyHandler: nil,
            errorHandler: nil
        )
    }
    
    // MARK: - 任务刷新
    
    func refreshTask() {
        guard !isBreakthroughBlockedByMembership else {
            currentTask = nil
            return
        }

        taskCounter += 1

        currentTask = CultivationRulesV2.rollAdventureTask(
            spiritRootID: root?.id,
            rootGrade: rootGrade,
            unlockedManualIDs: unlockedManualIDs,
            activeStatusEffects: activeStatusEffects,
            subscriptionActive: WatchMembershipManager.shared.subscriptionActive,
            lastInnerDemonEventID: lastInnerDemonEventID
        ).task
    }
    
    /// 从健康数据中换算额外机缘：步数、冥想、卡路里、睡眠
    func updateExtraRefreshesFromHealthData() {
        let group = DispatchGroup()
        
        var totalSteps: Int = 0
        var totalMeditationMinutes: Double = 0
        var totalActiveEnergy: Double = 0
        var totalSleepHours: Double = 0
        
        group.enter()
        HealthKitManager.shared.fetchTodaySteps { total in
            totalSteps = total
            group.leave()
        }
        
        group.enter()
        HealthKitManager.shared.fetchTodayMindfulSession { totalMinutes in
            totalMeditationMinutes = totalMinutes
            group.leave()
        }
        
        group.enter()
        HealthKitManager.shared.fetchTodayActiveEnergy { totalKcal in
            totalActiveEnergy = totalKcal
            group.leave()
        }
        
        group.enter()
        HealthKitManager.shared.fetchTodaySleep { hours in
            totalSleepHours = hours
            group.leave()
        }
        
        group.notify(queue: .main) {
            let fromSteps = min(10, max(0, totalSteps / 1000))
            let fromMeditation = min(10, max(0, Int(totalMeditationMinutes / 3.0)))
            let fromActive = min(10, max(0, Int(totalActiveEnergy / 50.0)))
            let fromSleep = min(10, max(0, Int(totalSleepHours / 1.0)))
            let extraSleepBonus = min(10, fromSleep * self.modifierProfileV2.extraSleepOpportunityPerHour)
            let computedHealthOpportunity = fromSteps + fromMeditation + fromActive + fromSleep + extraSleepBonus
            let baselineHealth = self.lastComputedHealthOpportunity ?? min(self.extraRefreshes, computedHealthOpportunity)
            let nonHealthBonusCarry = max(0, self.extraRefreshes - baselineHealth)
            
            // 健康机缘按实时健康数据刷新，事件额外机缘（SSR/战斗奖励）沿用 carry，避免前后台切换丢失。
            self.extraRefreshes = computedHealthOpportunity + nonHealthBonusCarry
            self.lastComputedHealthOpportunity = computedHealthOpportunity
            self.storage.saveLastComputedHealthOpportunity(computedHealthOpportunity)
            self.syncDerivedDailyOpportunityBonuses()
            self.persistState(recordGameplayOperation: false)
        }
    }
    
    // MARK: - 执行任务
    
    func executeTask() {
        checkNewDay()
        
        guard canTapTask, case .game = phase, let task = currentTask else { return }
        if totalTasksRemaining < nextJourneyOpportunityCost {
            persistState()
            showModal(title: L.text("common.energy_exhausted.title"), content: L.text("common.energy_exhausted.message"), confirmText: L.text("common.ok"), singleButton: true, onConfirm: {
                self.modal = nil
            })
            return
        }
        
        switch task.type {
        case .fightPunch:
            startMonsterBattle(isPunch: true)
        case .fightSlash:
            startMonsterBattle(isPunch: false)
        case .cloudTravel:
            handleCloudTravelTask()
        case .storyEvent:
            triggerStoryEvent()
        case .srEvent:
            triggerStatusEvent()
        case .ssrEvent:
            triggerSSREvent()
        case .innerDemonEvent:
            triggerInnerDemonEvent(task)
        }
    }
    
    private func startMonsterBattle(isPunch: Bool) {
        guard let monster = monsters.filter({ $0.realmIndex <= realmIndex }).randomElement() else { return }
        let interactions = 5 + monster.realmIndex
        currentMonster = monster
        monsterMaxHP = interactions
        monsterHP = interactions
        isPunchBattle = isPunch
        currentBattleSoundEffect = BattleSoundEffect.allCases.randomElement()
        phase = isPunch ? .waitingForPunch : .waitingForSlash
        canTapTask = false
        
        MotionManager.shared.startPunchRecognition(target: interactions, progress: { count in
            let remaining = max(0, interactions - count)
            self.monsterHP = remaining
            if isPunch {
                self.playPunchEffect()
            } else {
                self.playSlashEffect()
            }
        }, completion: { success in
            self.canTapTask = true
            self.phase = .game
            guard success, let monster = self.currentMonster else {
                self.currentMonster = nil
                self.monsterHP = 0
                self.monsterMaxHP = 0
                self.currentBattleSoundEffect = nil
                return
            }
            self.finishMonsterBattle(monster: monster)
        })
    }
    
    // MARK: - 随机剧情事件
    
    /// 从当前境界对应等级及以下的事件池中随机抽取一个剧情事件，通过弹窗展示并结算灵力变化
    private func triggerStoryEvent() {
        let maxTier = storyEventTier(forRealmIndex: realmIndex)
        let eligible = storyEvents.filter { $0.tier <= maxTier }
        guard let event = eligible.randomElement() else { return }
        
        let maxQi = currentRealm.maxQi
        let qiChange = Int(Double(maxQi) * abs(event.percent))
        
        // 收益事件标题使用金色/黄色，惩罚事件标题使用暗红色
        let titleColor: Color = event.isPositive
            ? Color(hex: "#FCD34D")
            : Color(hex: "#991B1B")
        let qiText = event.isPositive ? L.format("common.qi_gain", "\(qiChange)") : L.format("common.qi_loss", "\(qiChange)")
        
        showModal(
            title: L.choose(zh: "【\(event.tag)】", zhHant: "【\(event.tag)】", ja: "【\(event.tag)】", en: "[\(event.tag)]"),
            content: "\(event.desc)\n\n\(qiText)",
            confirmText: L.text("common.got_it"),
            highlightColor: titleColor,
            singleButton: true,
            onConfirm: { [weak self] in
                guard let self else { return }
                    self.modal = nil
                self.consumeJourneyOpportunity(self.nextJourneyOpportunityCost)
                self.advanceJourneyStatusEffects()
                if event.isPositive {
                    // 收益事件：通过 addQi 处理（含突破检测、渡劫失败加成等）
                    self.addQi(amount: qiChange, isCrit: event.percent >= 0.06)
                } else {
                    // 惩罚事件：扣除灵力（保底机制：灵力不低于 0）
                    self.qi = max(0, self.qi - qiChange)
                    // 显示灵力扣除的浮动文字（红色）
                    let id = UUID()
                    self.floatTexts.append((id: id, text: L.format("common.qi_loss", "\(qiChange)"), crit: event.percent <= -0.03, isNegative: true))
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        self.floatTexts.removeAll { $0.id == id }
                    }
                    WKInterfaceDevice.current().play(.click)
                    self.refreshTask()
                    self.persistState()
                }
            }
        )
    }
    
    private func handleCloudTravelTask() {
        let item = pickCloudItem()
        let taskKind = JourneyNormalTaskKind(item: item)
        let finalReward = nextNormalEventQiReward
        let isRare = false

        playJourneyEventAnimation(.n(for: item)) { [weak self] in
            guard let self else { return }
            self.showModal(
                title: taskKind.title,
                content: L.format("common.qi_gain", "\(finalReward)"),
                confirmText: L.text("common.collect"),
                highlightColor: Color(hex: "#FCD34D"),
                singleButton: true,
                onConfirm: {
                    self.modal = nil
                    self.consumeJourneyOpportunity(self.nextJourneyOpportunityCost)
                    self.advanceJourneyStatusEffects()
                    self.addQi(amount: finalReward, isCrit: isRare)
                }
            )
        }
    }
    
    private func pickCloudItem() -> CloudItem {
        let totalWeight = cloudItems.reduce(0) { $0 + $1.weight }
        var random = Double.random(in: 0...1) * Double(totalWeight)
        for item in cloudItems {
            if random < Double(item.weight) {
                return item
            }
            random -= Double(item.weight)
        }
        return cloudItems[0]
    }
    
    private func calculateQiReward(baseMultiplier: Double) -> Int {
        let realmFactor = Double(realmIndex + 1)
        return baseGain + Int(realmFactor * baseMultiplier)
    }
    
    private func finishMonsterBattle(monster: Monster) {
        currentMonster = nil
        monsterHP = 0
        monsterMaxHP = 0
        defer { currentBattleSoundEffect = nil }

        let winChance = predictedBattleWinChance(vs: monster.realmIndex)
        let didWin = Double.random(in: 0..<1) < winChance
        let rewardAmount = didWin
            ? CultivationRulesV2.rBattleWinQiReward(maxQi: currentRealm.maxQi, modifierProfile: modifierProfileV2)
            : -CultivationRulesV2.rBattleLossQiPenalty(maxQi: currentRealm.maxQi)
        let grantsBonusOpportunity = CultivationRulesV2.shouldGrantBattleOpportunityBonus(modifierProfile: modifierProfileV2)
        let outcomeText = didWin
            ? L.choose(zh: "斗法告捷，妖邪伏诛。", zhHant: "鬥法告捷，妖邪伏誅。", ja: "闘法に勝利し、妖邪を討ち払った。", en: "Victory is yours. The evil has been slain.")
            : L.choose(zh: "此战失手，灵力受创。", zhHant: "此戰失手，靈力受創。", ja: "この戦いには敗れ、霊力に傷を負った。", en: "You were defeated, and your spiritual power was wounded.")
        let qiText = rewardAmount >= 0
            ? L.format("common.qi_gain", "\(rewardAmount)")
            : L.format("common.qi_loss", "\(abs(rewardAmount))")
        let bonusText = grantsBonusOpportunity
            ? L.choose(
                zh: "\n\n《太阴真经》生效，额外获得 1 点机缘。",
                zhHant: "\n\n《太陰真經》生效，額外獲得 1 點機緣。",
                ja: "\n\n『太陰真経』が発動し、追加で機縁を 1 獲得した。",
                en: "\n\nThe Lunar Scripture activates, granting 1 extra opportunity."
            )
            : ""

        showModal(
            title: didWin
                ? L.choose(zh: "【斩妖除魔】", zhHant: "【斬妖除魔】", ja: "【妖魔討伐】", en: "[Victory in Battle]")
                : L.choose(zh: "【斗法失利】", zhHant: "【鬥法失利】", ja: "【戦闘敗北】", en: "[Battle Lost]"),
            content: "\(outcomeText)\n\n\(qiText)\(bonusText)",
            confirmText: L.text("common.got_it"),
            highlightColor: didWin ? Color(hex: "#F97316") : Color(hex: "#EF4444"),
            singleButton: true,
            onConfirm: {
                self.modal = nil
                self.consumeJourneyOpportunity(self.nextJourneyOpportunityCost)
                self.advanceJourneyStatusEffects()
                if grantsBonusOpportunity {
                    self.extraRefreshes += 1
                }
                if didWin {
                    self.addQi(amount: rewardAmount, isCrit: true)
                } else {
                    self.applyQiLoss(abs(rewardAmount), isCrit: false)
                }
            }
        )
    }

    private func triggerStatusEvent() {
        let effect = CultivationRulesV2.randomSRStatusEffect()
        let resistedDebuff = !effect.isPositive && Double.random(in: 0..<1) < modifierProfileV2.srDebuffImmunityChance
        let animationClip = JourneyEventAnimationClip.sr(for: effect)

        if resistedDebuff {
            playJourneyEventAnimation(animationClip) { [weak self] in
                guard let self else { return }
                self.showModal(
                    title: L.choose(zh: "五行仙遁", zhHant: "五行仙遁", ja: "五行仙遁", en: "Five Elements Escape"),
                    content: L.choose(
                        zh: "功法护体，已避开「\(effect.title)」的负面侵扰。\n\n本次祸福不加身。",
                        zhHant: "功法護體，已避開「\(effect.title)」的負面侵擾。\n\n本次禍福不加身。",
                        ja: "功法が身を護り、「\(effect.title)」の悪影響を退けた。\n\n今回は災いも恩恵も身に及ばない。",
                        en: "Your technique shields you from the negative effect of “\(effect.title)”.\n\nThis fortune leaves no trace on you."
                    ),
                    confirmText: L.text("common.got_it"),
                    highlightColor: Color(hex: "#34D399"),
                    singleButton: true,
                    onConfirm: {
                        self.modal = nil
                        self.consumeJourneyOpportunity(self.nextJourneyOpportunityCost)
                        self.advanceJourneyStatusEffects()
                        self.refreshTask()
                        self.persistState()
                    }
                )
            }
            return
        }

        let effectState = makeStatusEffectState(effect)
        playJourneyEventAnimation(animationClip) { [weak self] in
            guard let self else { return }
            self.showModal(
                title: effect.isPositive
                    ? L.choose(zh: "【福缘】\(effect.title)", zhHant: "【福緣】\(effect.title)", ja: "【福縁】\(effect.title)", en: "[Blessing] \(effect.title)")
                    : L.choose(zh: "【劫兆】\(effect.title)", zhHant: "【劫兆】\(effect.title)", ja: "【凶兆】\(effect.title)", en: "[Omen] \(effect.title)"),
                content: L.choose(
                    zh: "\(effect.effectDescription)\n\n持续 \(effectState.remainingTurns) 次云游。",
                    zhHant: "\(effect.effectDescription)\n\n持續 \(effectState.remainingTurns) 次雲遊。",
                    ja: "\(effect.effectDescription)\n\nあと \(effectState.remainingTurns) 回の巡遊で有効。",
                    en: "\(effect.effectDescription)\n\nLasts for \(effectState.remainingTurns) journeys."
                ),
                confirmText: L.text("common.got_it"),
                highlightColor: effect.isPositive ? Color(hex: "#FCD34D") : Color(hex: "#F87171"),
                singleButton: true,
                onConfirm: {
                    self.modal = nil
                    self.consumeJourneyOpportunity(self.nextJourneyOpportunityCost)
                    self.advanceJourneyStatusEffects()
                    self.replaceStatusEffectState(effectState)
                    self.refreshTask()
                    self.persistState()
                }
            )
        }
    }

    private func triggerSSREvent() {
        let reward = CultivationRulesV2.randomSSRReward()

        playJourneyEventAnimation(.ssr(for: reward)) { [weak self] in
            guard let self else { return }

            switch reward {
            case .opportunity(let amount):
                self.showModal(
                    title: L.choose(zh: "【天道机缘】", zhHant: "【天道機緣】", ja: "【天道機縁】", en: "[Heavenly Fortune]"),
                    content: L.choose(
                        zh: "一缕天机落入识海，本次奇遇额外获得 \(amount) 点机缘。",
                        zhHant: "一縷天機落入識海，本次奇遇額外獲得 \(amount) 點機緣。",
                        ja: "一筋の天機が識海に落ち、今回の奇遇で機縁を \(amount) 点追加獲得した。",
                        en: "A sliver of heavenly insight descends into your sea of consciousness, granting \(amount) extra opportunities."
                    ),
                    confirmText: L.text("common.collect"),
                    highlightColor: Color(hex: "#FBBF24"),
                    singleButton: true,
                    onConfirm: {
                        self.modal = nil
                        self.consumeJourneyOpportunity(self.nextJourneyOpportunityCost)
                        self.advanceJourneyStatusEffects()
                        self.extraRefreshes += amount
                        self.refreshTask()
                        self.persistState()
                    }
                )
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
                        zh: "\n\n【天机已至】残卷已集齐，请前往手机端参悟。",
                        zhHant: "\n\n【天機已至】殘卷已集齊，請前往手機端參悟。",
                        ja: "\n\n【天機到来】残巻が揃いました。iPhone 側で参悟してください。",
                        en: "\n\n[Destiny Awaits] Fragments complete. Visit the iPhone app to awaken it."
                    )
                    : ""
                self.showModal(
                    title: L.choose(zh: "【天道机缘】", zhHant: "【天道機緣】", ja: "【天道機縁】", en: "[Heavenly Fortune]"),
                    content: L.choose(
                        zh: "你得到了《\(manualID.title)》残卷。\n\n当前进度：\(nextCount)/\(targetCount)\(duplicateHint)\(awakenHint)",
                        zhHant: "你得到了《\(manualID.title)》殘卷。\n\n當前進度：\(nextCount)/\(targetCount)\(duplicateHint)\(awakenHint)",
                        ja: "『\(manualID.title)』の残巻を手に入れた。\n\n現在の進捗：\(nextCount)/\(targetCount)\(duplicateHint)\(awakenHint)",
                        en: "You obtained a fragment of “\(manualID.title)”.\n\nCurrent progress: \(nextCount)/\(targetCount)\(duplicateHint)\(awakenHint)"
                    ),
                    confirmText: L.text("common.collect"),
                    highlightColor: Color(hex: "#FBBF24"),
                    singleButton: true,
                    onConfirm: {
                        self.modal = nil
                        self.consumeJourneyOpportunity(self.nextJourneyOpportunityCost)
                        self.advanceJourneyStatusEffects()
                        let outcome = self.applyManualFragmentInventory(manualID, persistAfter: false)
                        if outcome.duplicateConvertedToQi {
                            self.addQi(amount: outcome.qiReward, isCrit: true)
                        } else {
                            if outcome.completedSetThisGrant {
                                let id = UUID()
                                self.floatTexts.append((id: id, text: "《\(manualID.title)》已集齐，请前往手机端参悟", crit: true, isNegative: false))
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                                    self.floatTexts.removeAll { $0.id == id }
                                }
                            }
                            self.refreshTask()
                            self.persistState()
                        }
                    }
                )
            }
        }
    }

    // MARK: - 心魔考验

    private func triggerInnerDemonEvent(_ task: CultivationTask) {
        let event = task.innerDemonEventID.flatMap(CultivationRulesV2.innerDemonEvent(id:))
            ?? CultivationRulesV2.randomInnerDemonEvent(excluding: lastInnerDemonEventID)
        lastInnerDemonEventID = event.id
        innerDemonPoseStartWorkItem?.cancel()
        innerDemonBranchWorkItem?.cancel()
        innerDemonDismissWorkItem?.cancel()
        innerDemonHasSettled = false
        canTapTask = false
        innerDemonState = InnerDemonOverlayState(event: event)
        sendWatchInnerDemonSync(phase: .trigger, event: event)
    }

    func finishWatchInnerDemonIntro() {
        guard var state = innerDemonState,
              state.phase == .intro else { return }
        state.phase = .question
        state.remainingSeconds = nil
        innerDemonState = state
        if !state.isMirror {
            scheduleWatchInnerDemonPoseRecognition(event: state.event)
        }
    }

    private func scheduleWatchInnerDemonPoseRecognition(event: InnerDemonEvent) {
        innerDemonPoseStartWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self,
                  let state = self.innerDemonState,
                  state.phase == .question,
                  state.event.id == event.id,
                  !state.isMirror else { return }
            self.startWatchInnerDemonPoseRecognition(event: event)
        }
        innerDemonPoseStartWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: workItem)
    }

    private func startWatchInnerDemonPoseRecognition(event: InnerDemonEvent) {
        MotionManager.shared.startInnerDemonPushRecognition { [weak self] remaining in
            guard let self else { return }
            self.updateInnerDemonPersisting(event: event, remainingSeconds: remaining)
        } completion: { [weak self] success in
            guard let self else { return }
            if success {
                self.beginWatchInnerDemonBranch(choice: .reject)
            }
        }
    }

    func chooseWatchInnerDemon(_ choice: InnerDemonChoice) {
        guard let state = innerDemonState,
              (state.phase == .question || state.phase == .persisting),
              !state.isMirror else { return }

        switch choice {
        case .reject:
            innerDemonPoseStartWorkItem?.cancel()
            updateInnerDemonPersisting(event: state.event, remainingSeconds: 3)
            startWatchInnerDemonPoseRecognition(event: state.event)
        case .accept:
            innerDemonPoseStartWorkItem?.cancel()
            MotionManager.shared.cancelInnerDemonPushRecognition()
            beginWatchInnerDemonBranch(choice: .accept)
        }
    }

    private func updateInnerDemonPersisting(event: InnerDemonEvent, remainingSeconds: Int) {
        guard var state = innerDemonState else { return }
        state.event = event
        state.phase = .persisting
        state.choice = .reject
        state.remainingSeconds = remainingSeconds
        innerDemonState = state
        sendWatchInnerDemonSync(
            phase: .persisting,
            event: event,
            choice: .reject,
            remainingSeconds: remainingSeconds
        )
    }

    private func beginWatchInnerDemonBranch(choice: InnerDemonChoice) {
        guard var state = innerDemonState,
              state.phase == .question || state.phase == .persisting else { return }
        innerDemonPoseStartWorkItem?.cancel()
        MotionManager.shared.cancelInnerDemonPushRecognition()
        innerDemonBranchWorkItem?.cancel()
        state.phase = .branch
        state.choice = choice
        state.remainingSeconds = nil
        innerDemonState = state
        sendWatchInnerDemonSync(phase: .branch, event: state.event, choice: choice)

        let workItem = DispatchWorkItem { [weak self] in
            self?.finishWatchInnerDemonBranch()
        }
        innerDemonBranchWorkItem = workItem
        // 序列帧播放器会按实际音频/帧数结束；这里仅作为资源缺失时的兜底。
        DispatchQueue.main.asyncAfter(deadline: .now() + 12.0, execute: workItem)
    }

    func finishWatchInnerDemonBranch() {
        guard var state = innerDemonState,
              let choice = state.choice,
              state.phase == .branch else { return }
        state.phase = .result
        state.remainingSeconds = nil
        innerDemonState = state

        if !state.isMirror {
            settleWatchInnerDemonIfNeeded(event: state.event, choice: choice)
            sendWatchInnerDemonSync(phase: .result, event: state.event, choice: choice)
        }

        innerDemonDismissWorkItem?.cancel()
        innerDemonDismissWorkItem = nil
    }

    private func settleWatchInnerDemonIfNeeded(event: InnerDemonEvent, choice: InnerDemonChoice) {
        guard !innerDemonHasSettled else { return }
        innerDemonHasSettled = true
        lastInnerDemonEventID = event.id
        consumeJourneyOpportunity(nextJourneyOpportunityCost)
        advanceJourneyStatusEffects()

        if let effect = CultivationRulesV2.innerDemonStatusEffect(for: event, choice: choice) {
            replaceStatusEffectState(makeStatusEffectState(effect))
            refreshTask()
            persistState()
            return
        }

        let qiDelta = CultivationRulesV2.innerDemonQiDelta(maxQi: currentRealm.maxQi, event: event, choice: choice)
        if qiDelta > 0 {
            addQiDirect(amount: qiDelta, isCrit: true)
        } else if qiDelta < 0 {
            applyQiLoss(abs(qiDelta), isCrit: false)
        } else {
            refreshTask()
            persistState()
        }
    }

    private func scheduleWatchInnerDemonDismiss(
        isAuthority: Bool,
        event: InnerDemonEvent,
        choice: InnerDemonChoice
    ) {
        innerDemonDismissWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.innerDemonPoseStartWorkItem?.cancel()
            self.innerDemonState = nil
            self.canTapTask = true
            if isAuthority {
                self.sendWatchInnerDemonSync(phase: .dismiss, event: event, choice: choice)
            }
        }
        innerDemonDismissWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: workItem)
    }

    func dismissWatchInnerDemonResultNow() {
        guard let state = innerDemonState,
              state.phase == .result else { return }

        innerDemonPoseStartWorkItem?.cancel()
        innerDemonBranchWorkItem?.cancel()
        innerDemonDismissWorkItem?.cancel()
        innerDemonPoseStartWorkItem = nil
        innerDemonBranchWorkItem = nil
        innerDemonDismissWorkItem = nil
        MotionManager.shared.cancelInnerDemonPushRecognition()
        innerDemonState = nil
        canTapTask = true

        if !state.isMirror, let choice = state.choice {
            sendWatchInnerDemonSync(phase: .dismiss, event: state.event, choice: choice)
        }
    }

    private func receiveInnerDemonSync(_ payload: InnerDemonSyncPayload) {
        guard payload.sourceDevice == .phone,
              let event = CultivationRulesV2.innerDemonEvent(id: payload.eventID) else { return }

        switch payload.phase {
        case .trigger:
            innerDemonPoseStartWorkItem?.cancel()
            innerDemonBranchWorkItem?.cancel()
            innerDemonDismissWorkItem?.cancel()
            innerDemonHasSettled = true
            canTapTask = false
            innerDemonState = InnerDemonOverlayState(event: event, isMirror: true)
        case .persisting:
            innerDemonPoseStartWorkItem?.cancel()
            var state = innerDemonState ?? InnerDemonOverlayState(event: event, isMirror: true)
            state.event = event
            state.isMirror = true
            state.phase = .persisting
            state.choice = payload.choice ?? .reject
            state.remainingSeconds = payload.remainingSeconds
            innerDemonState = state
        case .choice:
            var state = innerDemonState ?? InnerDemonOverlayState(event: event, isMirror: true)
            state.isMirror = true
            state.choice = payload.choice
            innerDemonState = state
        case .branch:
            innerDemonPoseStartWorkItem?.cancel()
            MotionManager.shared.cancelInnerDemonPushRecognition()
            var state = innerDemonState ?? InnerDemonOverlayState(event: event, isMirror: true)
            state.event = event
            state.isMirror = true
            state.phase = .branch
            state.choice = payload.choice
            state.remainingSeconds = nil
            innerDemonState = state
        case .result:
            innerDemonPoseStartWorkItem?.cancel()
            MotionManager.shared.cancelInnerDemonPushRecognition()
            var state = innerDemonState ?? InnerDemonOverlayState(event: event, isMirror: true)
            state.event = event
            state.isMirror = true
            state.phase = .result
            state.choice = payload.choice
            state.remainingSeconds = nil
            innerDemonState = state
        case .dismiss:
            innerDemonPoseStartWorkItem?.cancel()
            innerDemonBranchWorkItem?.cancel()
            innerDemonDismissWorkItem?.cancel()
            innerDemonState = nil
            canTapTask = true
        }
    }

    private func sendWatchInnerDemonSync(
        phase: InnerDemonSyncPhase,
        event: InnerDemonEvent,
        choice: InnerDemonChoice? = nil,
        remainingSeconds: Int? = nil
    ) {
        guard WatchSyncManager.shared.isSessionReachable else { return }
        WatchSyncManager.shared.sendInnerDemonSync(InnerDemonSyncPayload(
            eventID: event.id,
            phase: phase,
            choice: choice,
            remainingSeconds: remainingSeconds,
            sourceDevice: .watch
        ))
    }
    
    private func offerLowGuarantee(amount: Int) {
        showModal(
            title: L.text("tribulation.low_guarantee.title"),
            content: L.text("tribulation.low_guarantee.message"),
            confirmText: L.text("tribulation.low_guarantee.confirm"),
            cancelText: L.text("tribulation.low_guarantee.cancel"),
            onConfirm: {
                self.modal = nil
                if self.baseTasksRemaining > -(self.extraRefreshes + self.grantedOpportunityBonusTotal) {
                    self.baseTasksRemaining -= 1
                }
                self.addQi(amount: amount, isCrit: false)
            },
            onCancel: {
                self.modal = nil
            }
        )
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
    
    private func playPunchEffect() {
        playRandomBattleSound()
    }
    
    private func playSlashEffect() {
        playRandomBattleSound()
    }

    private func playRandomBattleSound() {
        guard let effect = currentBattleSoundEffect,
              let player = battleSoundPlayers[effect] else { return }
        player.currentTime = 0
        player.play()
    }
    
    func showModal(title: String, content: String, confirmText: String = L.text("common.ok"), cancelText: String? = nil, highlightColor: Color? = nil, singleButton: Bool = false, onConfirm: @escaping () -> Void = {}, onCancel: (() -> Void)? = nil) {
        modal = ModalData(
            title: title,
            content: content,
            confirmText: confirmText,
            cancelText: cancelText,
            highlightColor: highlightColor,
            onConfirm: onConfirm,
            onCancel: onCancel,
            singleButton: singleButton
        )
    }

    private func playJourneyEventAnimation(
        _ clip: JourneyEventAnimationClip,
        onComplete: @escaping () -> Void
    ) {
        journeyEventAnimationOnComplete = onComplete
        journeyEventAnimation = clip
    }

    func finishJourneyEventAnimation() {
        let onComplete = journeyEventAnimationOnComplete
        journeyEventAnimationOnComplete = nil
        journeyEventAnimation = nil
        onComplete?()
    }

    private func consumeJourneyOpportunity(_ cost: Int) {
        guard cost > 0 else { return }
        for _ in 0..<cost {
            if baseTasksRemaining > -(extraRefreshes + grantedOpportunityBonusTotal) {
                baseTasksRemaining -= 1
            }
        }
    }

    private func advanceJourneyStatusEffects() {
        activeStatusEffects = CultivationRulesV2.consumeJourneyStatusEffects(activeStatusEffects)
    }

    private func applyQiLoss(_ amount: Int, isCrit: Bool) {
        qi = max(0, qi - amount)

        let id = UUID()
        let text = isCrit ? L.format("common.qi_surge", "-\(amount)") : L.format("common.qi_loss", "\(amount)")
        floatTexts.append((id: id, text: text, crit: isCrit, isNegative: true))
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            self.floatTexts.removeAll { $0.id == id }
        }

        WKInterfaceDevice.current().play(.click)
        refreshTask()
        persistState()
    }
    
    // MARK: - 灵气 & 突破
    
    /// 渡劫失败带来的修炼速度加成：每失败一次 +10%
    private var tribulationFailureBonusMultiplier: Double {
        1.0 + Double(tribulationFailureCount) * 0.10
    }
    
    func addQi(amount: Int, isCrit: Bool) {
        guard realmIndex < Realm.all.count else { return }
        let maxQi = currentRealm.maxQi
        let actualAmount = Int(Double(amount) * tribulationFailureBonusMultiplier * GameConfig.qiMultiplier)
        var newQi = qi + actualAmount
        
        let id = UUID()
        // 「灵力 +数字」文案更明确（显示加成后的数值）
        let text = isCrit ? L.format("common.qi_surge", "\(actualAmount)") : L.format("common.qi_gain", "\(actualAmount)")
        floatTexts.append((id: id, text: text, crit: isCrit, isNegative: false))
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            self.floatTexts.removeAll { $0.id == id }
        }
        
        if newQi >= maxQi {
            if realmIndex >= Realm.all.count - 1 {
                newQi = maxQi
                phase = .end
                // 巅峰只作为「这一世的终点」，真正的渡劫通过 EndView 上的按钮触发
            } else if shouldBlockBreakthrough(at: realmIndex) {
                newQi = maxQi
                currentTask = nil
            } else {
                triggerBreakthrough()
                newQi = 0
            }
        } else {
            WKInterfaceDevice.current().play(.click)
        }
        
        qi = newQi
        refreshTask()
        persistState()
    }

    private func addQiDirect(amount: Int, isCrit: Bool) {
        guard realmIndex < Realm.all.count else { return }
        let maxQi = currentRealm.maxQi
        var newQi = qi + amount

        let id = UUID()
        let text = isCrit ? L.format("common.qi_surge", "\(amount)") : L.format("common.qi_gain", "\(amount)")
        floatTexts.append((id: id, text: text, crit: isCrit, isNegative: false))
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            self.floatTexts.removeAll { $0.id == id }
        }

        if newQi >= maxQi {
            if realmIndex >= Realm.all.count - 1 {
                newQi = maxQi
                phase = .end
            } else if shouldBlockBreakthrough(at: realmIndex) {
                newQi = maxQi
                currentTask = nil
            } else {
                triggerBreakthrough()
                newQi = 0
            }
        } else {
            WKInterfaceDevice.current().play(.click)
        }

        qi = newQi
        refreshTask()
        persistState()
    }

    func resumeBlockedBreakthroughIfNeeded() {
        guard isGamePhase else { return }
        guard WatchMembershipManager.shared.isPremiumUnlocked else { return }
        guard realmIndex >= paywalledBreakthroughStartRealmIndex else { return }
        guard realmIndex < Realm.all.count - 1 else { return }
        guard qi >= currentRealm.maxQi else { return }
        guard !isBreakingThrough else { return }

        triggerBreakthrough()
    }

    func handleMembershipEntitlementChanged() {
        let didChange = syncDerivedDailyOpportunityBonuses()

        if WatchMembershipManager.shared.isPremiumUnlocked,
           isGamePhase,
           currentTask == nil,
           !isBreakthroughBlockedByMembership,
           !isBreakingThrough {
            refreshTask()
            persistState(recordGameplayOperation: false)
            return
        }

        if didChange {
            persistState(recordGameplayOperation: false)
        }
    }
    
    private func triggerBreakthrough() {
        guard realmIndex < Realm.all.count - 1 else { return }
        canTapTask = false
        isBreakingThrough = true
                
        self.realmIndex += 1
        self.qi = 0
        phase = .breakthrough
        
        self.persistState()

        DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
            self.canTapTask = true
            self.isBreakingThrough = false
            self.phase = .game
            self.refreshTask()
        }
    }

    private func shouldBlockBreakthrough(at realmIndex: Int) -> Bool {
        guard !WatchMembershipManager.shared.isPremiumUnlocked else { return false }
        guard realmIndex >= paywalledBreakthroughStartRealmIndex else { return false }
        return realmIndex < Realm.all.count - 1
    }

    // MARK: - 本地化存储
    
    private func phaseIdentifierForPersist() -> String {
        switch phase {
        case .game, .gachaSuccess, .breakthrough, .waitingForPunch, .waitingForSlash, .cloudTravelResult:
            return "game"
        case .end, .tribulation:
            return "end"
        default:
            return "start"
        }
    }
    
    private func persistState(recordGameplayOperation: Bool = true) {
        syncDerivedDailyOpportunityBonuses()
        if recordGameplayOperation {
            lastGameplayOperationTimestampMS = Self.nowTimestampMS()
            lastGameplayOperationDevice = .watch
        }
        storage.saveLastComputedHealthOpportunity(lastComputedHealthOpportunity)
        let currentDate = PlayerStorage.currentDateString()
        let snapshot = makeGameplaySnapshotV2(currentDate: currentDate)
        storage.saveGameplaySnapshotV2(snapshot)
        WatchSyncManager.shared.syncStateToPhone(snapshot)
        
        let healthState = HealthKitManager.shared.makeUsageState()
        storage.saveHealthUsage(healthState)
        
        // 本地存储数据时更新通知提醒
        scheduleNotification()
    }

    private static func nowTimestampMS() -> Int64 {
        Int64((Date().timeIntervalSince1970 * 1000.0).rounded())
    }
    
    func checkNewDay() {
        let currentDate = PlayerStorage.currentDateString()
        if !lastDailyRefreshDate.isEmpty && !PlayerStorage.isSameDay(lastDailyRefreshDate, currentDate) {
            baseTasksRemaining = kDailyBaseStamina
            extraRefreshes = 0
            lastComputedHealthOpportunity = nil
            storage.saveLastComputedHealthOpportunity(nil)
            rootGrade = .lower
            dailyRewardedRefineAttemptsUsed = 0
            dailyRefineAdUsed = 0
            if WatchMembershipManager.shared.sanXiuGiftPurchased {
                refinePillInventory = min(10, max(0, refinePillInventory))
            } else {
                refinePillInventory = WatchMembershipManager.shared.subscriptionActive ? 3 : 0
            }
            subscriptionBonusGrantedToday = 0
            manualBonusGrantedToday = 0
            syncDerivedDailyOpportunityBonuses()
            HealthKitManager.shared.resetDailyUsage()
            lastDailyRefreshDate = currentDate
            persistState(recordGameplayOperation: false)
        }
    }
    
    private func restoreFromStorage() {
        let currentDate = PlayerStorage.currentDateString()
        var isNewDay = false
        lastComputedHealthOpportunity = storage.loadLastComputedHealthOpportunity()
        
        if let snapshot = storage.loadOrMigrateGameplaySnapshotV2() {
            applyAdvancedFields(from: snapshot)
            let saved = PlayerState(snapshot: snapshot)
            // 检查是否跨天（如果 lastSavedDate 为 nil 或空，视为旧数据，按跨天处理）
            if let savedDate = saved.lastSavedDate, !savedDate.isEmpty {
                isNewDay = !PlayerStorage.isSameDay(savedDate, currentDate)
            } else {
                isNewDay = true
            }
            
            // 永久进度：始终恢复
            ascensionCount = saved.ascensionCount
            tribulationSuccessCount = saved.tribulationSuccessCount
            tribulationFailureCount = saved.tribulationFailureCount
            qi = saved.qi
            taskCounter = saved.taskCounter
            currentTask = saved.currentTask
            lastTribulationResult = saved.lastTribulationResult

            
            if let rootID = saved.spiritRootID {
                root = SpiritRoot.by(id: rootID)
            }
            
            if let realm = Realm.by(id: saved.realmID),
               let index = Realm.all.firstIndex(where: { $0.id == realm.id }) {
                realmIndex = index
            }
            
            // 每日进度：跨天后重置
            if isNewDay {
                baseTasksRemaining = kDailyBaseStamina
                extraRefreshes = 0
                lastComputedHealthOpportunity = nil
                storage.saveLastComputedHealthOpportunity(nil)
                rootGrade = .lower
                dailyRewardedRefineAttemptsUsed = 0
                dailyRefineAdUsed = 0
                if WatchMembershipManager.shared.sanXiuGiftPurchased {
                    refinePillInventory = min(10, max(0, refinePillInventory))
                } else {
                    refinePillInventory = WatchMembershipManager.shared.subscriptionActive ? 3 : 0
                }
                subscriptionBonusGrantedToday = 0
                manualBonusGrantedToday = 0
                syncDerivedDailyOpportunityBonuses()
            } else {
                baseTasksRemaining = saved.baseTasksRemaining
                extraRefreshes = saved.extraRefreshes
            }
            
            switch saved.phaseIdentifier {
            case "game":
                phase = .game
            case "end":
                if let result = saved.lastTribulationResult,
                   realmIndex >= Realm.all.count - 1,
                   qi >= currentRealm.maxQi {
                    // 如果在渡劫后杀掉 App，则重启后直接进入对应结果的结算页
                    phase = .summary(isSuccess: (result == "success"))
                } else {
                    phase = .end
                }
            default:
                phase = .start
            }
        }
        
        // 健康数据消耗进度：跨天后重置
        if let healthUsage = storage.loadHealthUsage() {
            // 如果 lastSavedDate 为 nil、空或跨天了，重置健康数据消耗进度
            if let savedDate = healthUsage.lastSavedDate, !savedDate.isEmpty,
               PlayerStorage.isSameDay(savedDate, currentDate) {
                HealthKitManager.shared.applyUsageState(healthUsage)
            } else {
                HealthKitManager.shared.resetDailyUsage()
            }
        }
        
        // 如果跨天了，保存重置后的状态
        if isNewDay {
            persistState(recordGameplayOperation: false)
        }
        
        lastDailyRefreshDate = currentDate
    }
    
    // MARK: - 本地通知提醒
    private func scheduleNotification() {
        let totalTasks = totalTasksRemaining
        var notiType: DailyTaskNotificationType
        if totalTasks > 0 {
            notiType = .notFinished
        } else {
            notiType = .finished
        }

        
        let notificationBody = notificationBody(for: notiType)
        scheduleDailyStatusNotification(body: notificationBody)
    }

    @discardableResult
    private func syncDerivedDailyOpportunityBonuses() -> Bool {
        var didChange = false
        let derivedSubscriptionBonus = WatchMembershipManager.shared.subscriptionActive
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
}
