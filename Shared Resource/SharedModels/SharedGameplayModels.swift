import Foundation

struct CultivationSyncDTO: Codable {
    let spiritRootID: String?
    let realmID: String
    let qi: Int
    let ascensionCount: Int
    let tribulationSuccessCount: Int
    let tribulationFailureCount: Int
    let baseTasksRemaining: Int
    let extraRefreshes: Int
    let taskCounter: Int
    let currentTask: String?
    let phaseIdentifier: String
    let lastSavedDate: String?
}

enum CultivationStorageKey {
    static let syncDTO = "cultivation.sync.dto"
    static let syncEnvelopeV2 = "cultivation.sync.envelope.v2"
    static let syncWatchAppForeground = "cultivation.sync.watchAppForeground"
    static let syncForceGameplayAdopt = "cultivation.sync.forceGameplayAdopt"
    static let syncUserName = "cultivation.sync.userName"
    static let tribulationResult = "cultivation.sync.tribulationResult"
    static let membershipUnlocked = "cultivation.sync.membershipUnlocked"
    static let analyticsUserID = "cultivation.sync.analyticsUserID"
    static let gameplaySnapshotV2 = "cultivation.gameplay.snapshot.v2"
    static let entitlementStateV2 = "cultivation.entitlement.state.v2"
    static let pendingRefineEventsV2 = "cultivation.pending.refine.events.v2"
    static let appliedRefineEventIDsV2 = "cultivation.applied.refine.event.ids.v2"
    static let innerDemonSync = "cultivation.innerDemon.sync.v1"
}

enum RootGrade: String, Codable, CaseIterable {
    case lower
    case middle
    case upper

    var displayName: String {
        switch self {
        case .lower:
            return L.choose(zh: "下品", zhHant: "下品", ja: "下級", en: "Low Grade")
        case .middle:
            return L.choose(zh: "中品", zhHant: "中品", ja: "中級", en: "Mid Grade")
        case .upper:
            return L.choose(zh: "上品", zhHant: "上品", ja: "上級", en: "High Grade")
        }
    }

    var multiplier: Double {
        switch self {
        case .lower: return 1.0
        case .middle: return 2.0
        case .upper: return 3.0
        }
    }

    var sortRank: Int {
        switch self {
        case .lower: return 0
        case .middle: return 1
        case .upper: return 2
        }
    }

    var nextGrade: RootGrade? {
        switch self {
        case .lower: return .middle
        case .middle: return .upper
        case .upper: return nil
        }
    }
}

enum SubscriptionTier: String, Codable {
    case none
    case monthly
    case yearly
    case legacyLifetime
}

enum TitleID: String, Codable, Hashable {
    case yuanShiZhenRen
    case dongTianZhenRen
    case sanXiu

    var displayName: String {
        switch self {
        case .yuanShiZhenRen:
            return L.choose(zh: "元始真人", zhHant: "元始真人", ja: "元始真人", en: "Primordial Master")
        case .dongTianZhenRen:
            return L.choose(zh: "洞天真人", zhHant: "洞天真人", ja: "洞天真人", en: "Dongtian Master")
        case .sanXiu:
            return L.choose(zh: "散修", zhHant: "散修", ja: "散修", en: "Rogue Cultivator")
        }
    }
}

enum GameplayPhaseID: String, Codable {
    case start
    case game
    case end

    init(legacyIdentifier: String) {
        self = GameplayPhaseID(rawValue: legacyIdentifier) ?? .start
    }

    var legacyIdentifier: String { rawValue }
}

enum GameplayOperationDeviceV2: String, Codable {
    case phone
    case watch
    case unknown
}

enum StatusEffectKind: String, Codable, CaseIterable {
    case tianGuangZhaXian
    case xiangYunRuiQi
    case changMeiDianHua
    case zouHuoRuMo
    case yaoWuMiShen
    case qiYunDiMi
    case daoXinTongMing
    case daoXinMengChen
    case daoXinJianDing
    case daoXinDongYao
}

struct StatusEffectState: Codable, Identifiable, Hashable {
    var id: UUID
    var kind: StatusEffectKind
    var remainingTurns: Int
    var createdAt: String

    init(
        id: UUID = UUID(),
        kind: StatusEffectKind,
        remainingTurns: Int,
        createdAt: String = ISO8601DateFormatter().string(from: Date())
    ) {
        self.id = id
        self.kind = kind
        self.remainingTurns = remainingTurns
        self.createdAt = createdAt
    }
}

enum InnerDemonEventType: String, Codable, Hashable, CaseIterable {
    case seduction
    case fame
    case sloth
}

enum InnerDemonChoice: String, Codable, Hashable {
    case reject
    case accept
}

enum InnerDemonOverlayPhase: String, Codable, Hashable {
    case intro
    case question
    case persisting
    case branch
    case result
}

struct InnerDemonEvent: Identifiable, Codable, Hashable {
    let id: String
    let type: InnerDemonEventType
    let title: String
    let description: String
    let acceptText: String
    let sceneVideoResource: String
    let rejectVideoResource: String
    let acceptVideoResource: String
}

struct InnerDemonOverlayState: Codable, Hashable {
    var event: InnerDemonEvent
    var phase: InnerDemonOverlayPhase
    var choice: InnerDemonChoice?
    var isMirror: Bool
    var remainingSeconds: Int?

    init(
        event: InnerDemonEvent,
        phase: InnerDemonOverlayPhase = .intro,
        choice: InnerDemonChoice? = nil,
        isMirror: Bool = false,
        remainingSeconds: Int? = nil
    ) {
        self.event = event
        self.phase = phase
        self.choice = choice
        self.isMirror = isMirror
        self.remainingSeconds = remainingSeconds
    }
}

enum InnerDemonSyncPhase: String, Codable, Hashable {
    case trigger
    case persisting
    case choice
    case branch
    case result
    case dismiss
}

struct InnerDemonSyncPayload: Codable, Hashable {
    var eventID: String
    var phase: InnerDemonSyncPhase
    var choice: InnerDemonChoice?
    var remainingSeconds: Int?
    var timestampMS: Int64
    var sourceDevice: GameplayOperationDeviceV2

    init(
        eventID: String,
        phase: InnerDemonSyncPhase,
        choice: InnerDemonChoice? = nil,
        remainingSeconds: Int? = nil,
        timestampMS: Int64 = Int64((Date().timeIntervalSince1970 * 1000.0).rounded()),
        sourceDevice: GameplayOperationDeviceV2
    ) {
        self.eventID = eventID
        self.phase = phase
        self.choice = choice
        self.remainingSeconds = remainingSeconds
        self.timestampMS = timestampMS
        self.sourceDevice = sourceDevice
    }
}

struct LegacyTaskPayloadV2: Codable, Hashable {
    var typeRawValue: String? = nil
    var name: String? = nil
    var desc: String? = nil
    var innerDemonEventID: String? = nil
}

struct OpportunityLedgerV2: Codable, Hashable {
    var baseRemaining: Int
    var healthExtraCurrent: Int
    var subscriptionBonusGrantedToday: Int
    var manualBonusGrantedToday: Int
    var dailyRewardedRefineAttemptsUsed: Int
    var dailyRefineAdUsed: Int
    var refinePillInventory: Int
    var lastRefreshDate: String?
    var remainingOpportunity: Int

    init(
        baseRemaining: Int,
        healthExtraCurrent: Int,
        subscriptionBonusGrantedToday: Int = 0,
        manualBonusGrantedToday: Int = 0,
        dailyRewardedRefineAttemptsUsed: Int = 0,
        dailyRefineAdUsed: Int = 0,
        refinePillInventory: Int = 0,
        lastRefreshDate: String?,
        remainingOpportunity: Int? = nil
    ) {
        self.baseRemaining = baseRemaining
        self.healthExtraCurrent = healthExtraCurrent
        self.subscriptionBonusGrantedToday = subscriptionBonusGrantedToday
        self.manualBonusGrantedToday = manualBonusGrantedToday
        self.dailyRewardedRefineAttemptsUsed = dailyRewardedRefineAttemptsUsed
        self.dailyRefineAdUsed = dailyRefineAdUsed
        self.refinePillInventory = refinePillInventory
        self.lastRefreshDate = lastRefreshDate
        self.remainingOpportunity = remainingOpportunity
            ?? max(0, baseRemaining + healthExtraCurrent + subscriptionBonusGrantedToday + manualBonusGrantedToday)
    }

    enum CodingKeys: String, CodingKey {
        case baseRemaining
        case healthExtraCurrent
        case subscriptionBonusGrantedToday
        case manualBonusGrantedToday
        case dailyRewardedRefineAttemptsUsed
        case dailyRefineAdUsed
        case refinePillInventory
        case lastRefreshDate
        case remainingOpportunity
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        baseRemaining = try container.decode(Int.self, forKey: .baseRemaining)
        healthExtraCurrent = try container.decode(Int.self, forKey: .healthExtraCurrent)
        subscriptionBonusGrantedToday = try container.decodeIfPresent(Int.self, forKey: .subscriptionBonusGrantedToday) ?? 0
        manualBonusGrantedToday = try container.decodeIfPresent(Int.self, forKey: .manualBonusGrantedToday) ?? 0
        dailyRewardedRefineAttemptsUsed = try container.decodeIfPresent(Int.self, forKey: .dailyRewardedRefineAttemptsUsed) ?? 0
        dailyRefineAdUsed = try container.decodeIfPresent(Int.self, forKey: .dailyRefineAdUsed) ?? 0
        refinePillInventory = try container.decodeIfPresent(Int.self, forKey: .refinePillInventory) ?? 0
        lastRefreshDate = try container.decodeIfPresent(String.self, forKey: .lastRefreshDate)
        remainingOpportunity = try container.decodeIfPresent(Int.self, forKey: .remainingOpportunity)
            ?? max(0, baseRemaining + healthExtraCurrent + subscriptionBonusGrantedToday + manualBonusGrantedToday)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(baseRemaining, forKey: .baseRemaining)
        try container.encode(healthExtraCurrent, forKey: .healthExtraCurrent)
        try container.encode(subscriptionBonusGrantedToday, forKey: .subscriptionBonusGrantedToday)
        try container.encode(manualBonusGrantedToday, forKey: .manualBonusGrantedToday)
        try container.encode(dailyRewardedRefineAttemptsUsed, forKey: .dailyRewardedRefineAttemptsUsed)
        try container.encode(dailyRefineAdUsed, forKey: .dailyRefineAdUsed)
        try container.encode(refinePillInventory, forKey: .refinePillInventory)
        try container.encodeIfPresent(lastRefreshDate, forKey: .lastRefreshDate)
        try container.encode(remainingOpportunity, forKey: .remainingOpportunity)
    }
}

struct WechatShareRewardStateV2: Codable, Hashable {
    var spiritRootRewardClaimedDate: String?
    var manualPavilionRewardClaimed: Bool

    static let empty = WechatShareRewardStateV2(
        spiritRootRewardClaimedDate: nil,
        manualPavilionRewardClaimed: false
    )
}

struct GameplaySnapshotV2: Codable, Hashable {
    var spiritRootID: String?
    var rootGrade: RootGrade
    var realmID: String
    var qi: Int
    var ascensionCount: Int
    var tribulationSuccessCount: Int
    var tribulationFailureCount: Int
    var phaseIdentifier: GameplayPhaseID
    var taskCounter: Int
    var legacyCurrentTask: LegacyTaskPayloadV2?
    var activeStatusEffects: [StatusEffectState]
    var manualFragments: [String: Int]
    var unlockedManualIDs: [String]
    var opportunityLedger: OpportunityLedgerV2
    var lastSavedDate: String?
    var lastTribulationResult: String?
    var updatedAt: String?
    var lastGameplayOperationTimestampMS: Int64?
    var lastGameplayOperationDevice: GameplayOperationDeviceV2?
    var lastInnerDemonEventID: String?
    var wechatShareRewardState: WechatShareRewardStateV2?

    init(
        spiritRootID: String?,
        rootGrade: RootGrade,
        realmID: String,
        qi: Int,
        ascensionCount: Int,
        tribulationSuccessCount: Int,
        tribulationFailureCount: Int,
        phaseIdentifier: GameplayPhaseID,
        taskCounter: Int,
        legacyCurrentTask: LegacyTaskPayloadV2?,
        activeStatusEffects: [StatusEffectState],
        manualFragments: [String: Int],
        unlockedManualIDs: [String],
        opportunityLedger: OpportunityLedgerV2,
        lastSavedDate: String?,
        lastTribulationResult: String?,
        updatedAt: String?,
        lastGameplayOperationTimestampMS: Int64? = nil,
        lastGameplayOperationDevice: GameplayOperationDeviceV2? = nil,
        lastInnerDemonEventID: String? = nil,
        wechatShareRewardState: WechatShareRewardStateV2? = .empty
    ) {
        self.spiritRootID = spiritRootID
        self.rootGrade = rootGrade
        self.realmID = realmID
        self.qi = qi
        self.ascensionCount = ascensionCount
        self.tribulationSuccessCount = tribulationSuccessCount
        self.tribulationFailureCount = tribulationFailureCount
        self.phaseIdentifier = phaseIdentifier
        self.taskCounter = taskCounter
        self.legacyCurrentTask = legacyCurrentTask
        self.activeStatusEffects = activeStatusEffects
        self.manualFragments = manualFragments
        self.unlockedManualIDs = unlockedManualIDs
        self.opportunityLedger = opportunityLedger
        self.lastSavedDate = lastSavedDate
        self.lastTribulationResult = lastTribulationResult
        self.updatedAt = updatedAt
        self.lastGameplayOperationTimestampMS = lastGameplayOperationTimestampMS
        self.lastGameplayOperationDevice = lastGameplayOperationDevice
        self.lastInnerDemonEventID = lastInnerDemonEventID
        self.wechatShareRewardState = wechatShareRewardState
    }

    init(syncDTO: CultivationSyncDTO) {
        let ledger = OpportunityLedgerV2(
            baseRemaining: syncDTO.baseTasksRemaining,
            healthExtraCurrent: syncDTO.extraRefreshes,
            lastRefreshDate: syncDTO.lastSavedDate,
            remainingOpportunity: syncDTO.baseTasksRemaining + syncDTO.extraRefreshes
        )
        self.init(
            spiritRootID: syncDTO.spiritRootID,
            rootGrade: .lower,
            realmID: syncDTO.realmID,
            qi: syncDTO.qi,
            ascensionCount: syncDTO.ascensionCount,
            tribulationSuccessCount: syncDTO.tribulationSuccessCount,
            tribulationFailureCount: syncDTO.tribulationFailureCount,
            phaseIdentifier: GameplayPhaseID(legacyIdentifier: syncDTO.phaseIdentifier),
            taskCounter: syncDTO.taskCounter,
            legacyCurrentTask: syncDTO.currentTask.map {
                LegacyTaskPayloadV2(typeRawValue: nil, name: $0, desc: nil)
            },
            activeStatusEffects: [],
            manualFragments: [:],
            unlockedManualIDs: [],
            opportunityLedger: ledger,
            lastSavedDate: syncDTO.lastSavedDate,
            lastTribulationResult: nil,
            updatedAt: syncDTO.lastSavedDate,
            lastGameplayOperationTimestampMS: nil,
            lastGameplayOperationDevice: nil,
            wechatShareRewardState: .empty
        )
    }

    var legacySyncDTO: CultivationSyncDTO {
        CultivationSyncDTO(
            spiritRootID: spiritRootID,
            realmID: realmID,
            qi: qi,
            ascensionCount: ascensionCount,
            tribulationSuccessCount: tribulationSuccessCount,
            tribulationFailureCount: tribulationFailureCount,
            baseTasksRemaining: opportunityLedger.baseRemaining,
            extraRefreshes: opportunityLedger.healthExtraCurrent,
            taskCounter: taskCounter,
            currentTask: legacyCurrentTask?.name,
            phaseIdentifier: phaseIdentifier.legacyIdentifier,
            lastSavedDate: lastSavedDate
        )
    }

    func mergingAdvancedFields(from existing: GameplaySnapshotV2?) -> GameplaySnapshotV2 {
        guard let existing else { return self }

        let mergedLedger = OpportunityLedgerV2(
            baseRemaining: opportunityLedger.baseRemaining,
            healthExtraCurrent: opportunityLedger.healthExtraCurrent,
            subscriptionBonusGrantedToday: existing.opportunityLedger.subscriptionBonusGrantedToday,
            manualBonusGrantedToday: existing.opportunityLedger.manualBonusGrantedToday,
            dailyRewardedRefineAttemptsUsed: existing.opportunityLedger.dailyRewardedRefineAttemptsUsed,
            dailyRefineAdUsed: existing.opportunityLedger.dailyRefineAdUsed,
            refinePillInventory: existing.opportunityLedger.refinePillInventory,
            lastRefreshDate: opportunityLedger.lastRefreshDate ?? existing.opportunityLedger.lastRefreshDate,
            remainingOpportunity: max(
                0,
                opportunityLedger.baseRemaining
                    + opportunityLedger.healthExtraCurrent
                    + existing.opportunityLedger.subscriptionBonusGrantedToday
                    + existing.opportunityLedger.manualBonusGrantedToday
            )
        )

        return GameplaySnapshotV2(
            spiritRootID: spiritRootID,
            rootGrade: existing.rootGrade,
            realmID: realmID,
            qi: qi,
            ascensionCount: ascensionCount,
            tribulationSuccessCount: tribulationSuccessCount,
            tribulationFailureCount: tribulationFailureCount,
            phaseIdentifier: phaseIdentifier,
            taskCounter: taskCounter,
            legacyCurrentTask: legacyCurrentTask,
            activeStatusEffects: existing.activeStatusEffects,
            manualFragments: existing.manualFragments,
            unlockedManualIDs: existing.unlockedManualIDs,
            opportunityLedger: mergedLedger,
            lastSavedDate: lastSavedDate ?? existing.lastSavedDate,
            lastTribulationResult: lastTribulationResult ?? existing.lastTribulationResult,
            updatedAt: updatedAt ?? existing.updatedAt,
            lastGameplayOperationTimestampMS: lastGameplayOperationTimestampMS ?? existing.lastGameplayOperationTimestampMS,
            lastGameplayOperationDevice: lastGameplayOperationDevice ?? existing.lastGameplayOperationDevice,
            lastInnerDemonEventID: lastInnerDemonEventID ?? existing.lastInnerDemonEventID,
            wechatShareRewardState: existing.wechatShareRewardState ?? wechatShareRewardState ?? .empty
        )
    }
}

struct EntitlementStateV2: Codable, Hashable {
    var legacyLifetimeUser: Bool
    var lifetimeUnlocked: Bool
    var subscriptionTier: SubscriptionTier
    var subscriptionActive: Bool
    var sanXiuGiftPurchased: Bool
    var sanXiuGiftPurchasedAt: String?
    var sanXiuGiftAdFreeUntil: String?
    var sanXiuGiftRewardsGranted: Bool
    var ownedTitles: [TitleID]
    var activeTitle: TitleID?
    var hasShownLegacyLetter: Bool
    var hasRequestedReview: Bool
    var updatedAt: String?

    static let empty = EntitlementStateV2(
        legacyLifetimeUser: false,
        lifetimeUnlocked: false,
        subscriptionTier: .none,
        subscriptionActive: false,
        sanXiuGiftPurchased: false,
        sanXiuGiftPurchasedAt: nil,
        sanXiuGiftAdFreeUntil: nil,
        sanXiuGiftRewardsGranted: false,
        ownedTitles: [],
        activeTitle: nil,
        hasShownLegacyLetter: false,
        hasRequestedReview: false,
        updatedAt: nil
    )

    enum CodingKeys: String, CodingKey {
        case legacyLifetimeUser
        case lifetimeUnlocked
        case subscriptionTier
        case subscriptionActive
        case sanXiuGiftPurchased
        case sanXiuGiftPurchasedAt
        case sanXiuGiftAdFreeUntil
        case sanXiuGiftRewardsGranted
        case ownedTitles
        case activeTitle
        case hasShownLegacyLetter
        case hasRequestedReview
        case updatedAt
    }

    init(
        legacyLifetimeUser: Bool,
        lifetimeUnlocked: Bool,
        subscriptionTier: SubscriptionTier,
        subscriptionActive: Bool,
        sanXiuGiftPurchased: Bool,
        sanXiuGiftPurchasedAt: String?,
        sanXiuGiftAdFreeUntil: String?,
        sanXiuGiftRewardsGranted: Bool,
        ownedTitles: [TitleID],
        activeTitle: TitleID?,
        hasShownLegacyLetter: Bool,
        hasRequestedReview: Bool,
        updatedAt: String?
    ) {
        self.legacyLifetimeUser = legacyLifetimeUser
        self.lifetimeUnlocked = lifetimeUnlocked
        self.subscriptionTier = subscriptionTier
        self.subscriptionActive = subscriptionActive
        self.sanXiuGiftPurchased = sanXiuGiftPurchased
        self.sanXiuGiftPurchasedAt = sanXiuGiftPurchasedAt
        self.sanXiuGiftAdFreeUntil = sanXiuGiftAdFreeUntil
        self.sanXiuGiftRewardsGranted = sanXiuGiftRewardsGranted
        self.ownedTitles = ownedTitles
        self.activeTitle = activeTitle
        self.hasShownLegacyLetter = hasShownLegacyLetter
        self.hasRequestedReview = hasRequestedReview
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        legacyLifetimeUser = try container.decodeIfPresent(Bool.self, forKey: .legacyLifetimeUser) ?? false
        lifetimeUnlocked = try container.decodeIfPresent(Bool.self, forKey: .lifetimeUnlocked) ?? false
        subscriptionTier = try container.decodeIfPresent(SubscriptionTier.self, forKey: .subscriptionTier) ?? .none
        subscriptionActive = try container.decodeIfPresent(Bool.self, forKey: .subscriptionActive) ?? false
        sanXiuGiftPurchased = try container.decodeIfPresent(Bool.self, forKey: .sanXiuGiftPurchased) ?? false
        sanXiuGiftPurchasedAt = try container.decodeIfPresent(String.self, forKey: .sanXiuGiftPurchasedAt)
        sanXiuGiftAdFreeUntil = try container.decodeIfPresent(String.self, forKey: .sanXiuGiftAdFreeUntil)
        sanXiuGiftRewardsGranted = try container.decodeIfPresent(Bool.self, forKey: .sanXiuGiftRewardsGranted) ?? false
        ownedTitles = try container.decodeIfPresent([TitleID].self, forKey: .ownedTitles) ?? []
        activeTitle = try container.decodeIfPresent(TitleID.self, forKey: .activeTitle)
        hasShownLegacyLetter = try container.decodeIfPresent(Bool.self, forKey: .hasShownLegacyLetter) ?? false
        hasRequestedReview = try container.decodeIfPresent(Bool.self, forKey: .hasRequestedReview) ?? false
        updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(legacyLifetimeUser, forKey: .legacyLifetimeUser)
        try container.encode(lifetimeUnlocked, forKey: .lifetimeUnlocked)
        try container.encode(subscriptionTier, forKey: .subscriptionTier)
        try container.encode(subscriptionActive, forKey: .subscriptionActive)
        try container.encode(sanXiuGiftPurchased, forKey: .sanXiuGiftPurchased)
        try container.encodeIfPresent(sanXiuGiftPurchasedAt, forKey: .sanXiuGiftPurchasedAt)
        try container.encodeIfPresent(sanXiuGiftAdFreeUntil, forKey: .sanXiuGiftAdFreeUntil)
        try container.encode(sanXiuGiftRewardsGranted, forKey: .sanXiuGiftRewardsGranted)
        try container.encode(ownedTitles, forKey: .ownedTitles)
        try container.encodeIfPresent(activeTitle, forKey: .activeTitle)
        try container.encode(hasShownLegacyLetter, forKey: .hasShownLegacyLetter)
        try container.encode(hasRequestedReview, forKey: .hasRequestedReview)
        try container.encodeIfPresent(updatedAt, forKey: .updatedAt)
    }
}

extension EntitlementStateV2 {
    private static let titleDisplayOrder: [TitleID] = [.yuanShiZhenRen, .dongTianZhenRen, .sanXiu]

    static func mergedForCrossDevice(
        local: EntitlementStateV2,
        incoming: EntitlementStateV2
    ) -> EntitlementStateV2 {
        let mergedLegacyLifetime = local.legacyLifetimeUser || incoming.legacyLifetimeUser
        let mergedLifetimeUnlocked = local.lifetimeUnlocked || incoming.lifetimeUnlocked
        let mergedSubscriptionActive = local.subscriptionActive || incoming.subscriptionActive
        let localActiveTier = local.subscriptionActive ? local.subscriptionTier : .none
        let incomingActiveTier = incoming.subscriptionActive ? incoming.subscriptionTier : .none
        let mergedTier = mergedSubscriptionActive
            ? strongestTier(localActiveTier, incomingActiveTier)
            : .none
        let mergedSanXiuGiftPurchased = local.sanXiuGiftPurchased || incoming.sanXiuGiftPurchased
        let mergedSanXiuGiftPurchasedAt = latestTimestamp(local.sanXiuGiftPurchasedAt, incoming.sanXiuGiftPurchasedAt)
        let mergedSanXiuGiftAdFreeUntil = latestTimestamp(local.sanXiuGiftAdFreeUntil, incoming.sanXiuGiftAdFreeUntil)
        let mergedSanXiuGiftRewardsGranted = local.sanXiuGiftRewardsGranted || incoming.sanXiuGiftRewardsGranted

        var mergedOwnedTitleSet = Set(local.ownedTitles).union(incoming.ownedTitles)
        // Rebuild entitlement-driven titles from merged entitlement truth to avoid stale title retention.
        if mergedLegacyLifetime || mergedLifetimeUnlocked {
            mergedOwnedTitleSet.insert(.yuanShiZhenRen)
        } else {
            mergedOwnedTitleSet.remove(.yuanShiZhenRen)
        }
        if mergedSubscriptionActive {
            mergedOwnedTitleSet.insert(.dongTianZhenRen)
        } else {
            mergedOwnedTitleSet.remove(.dongTianZhenRen)
        }
        if mergedSanXiuGiftPurchased {
            mergedOwnedTitleSet.insert(.sanXiu)
        } else {
            mergedOwnedTitleSet.remove(.sanXiu)
        }
        let mergedOwnedTitles = orderedTitles(from: mergedOwnedTitleSet)

        let mergedActiveTitle: TitleID?
        let localIsNewerOrEqual = parseDate(local.updatedAt) >= parseDate(incoming.updatedAt)
        let primaryState = localIsNewerOrEqual ? local : incoming
        let secondaryState = localIsNewerOrEqual ? incoming : local
        if let preferred = primaryState.activeTitle, mergedOwnedTitleSet.contains(preferred) {
            mergedActiveTitle = preferred
        } else if let preferred = secondaryState.activeTitle, mergedOwnedTitleSet.contains(preferred) {
            mergedActiveTitle = preferred
        } else {
            mergedActiveTitle = nil
        }

        return EntitlementStateV2(
            legacyLifetimeUser: mergedLegacyLifetime,
            lifetimeUnlocked: mergedLifetimeUnlocked,
            subscriptionTier: mergedTier,
            subscriptionActive: mergedSubscriptionActive,
            sanXiuGiftPurchased: mergedSanXiuGiftPurchased,
            sanXiuGiftPurchasedAt: mergedSanXiuGiftPurchasedAt,
            sanXiuGiftAdFreeUntil: mergedSanXiuGiftAdFreeUntil,
            sanXiuGiftRewardsGranted: mergedSanXiuGiftRewardsGranted,
            ownedTitles: mergedOwnedTitles,
            activeTitle: mergedActiveTitle,
            hasShownLegacyLetter: local.hasShownLegacyLetter || incoming.hasShownLegacyLetter,
            hasRequestedReview: local.hasRequestedReview || incoming.hasRequestedReview,
            updatedAt: latestTimestamp(local.updatedAt, incoming.updatedAt)
        )
    }

    private static func strongestTier(_ lhs: SubscriptionTier, _ rhs: SubscriptionTier) -> SubscriptionTier {
        let rank: [SubscriptionTier: Int] = [
            .none: 0,
            .monthly: 1,
            .yearly: 2,
            .legacyLifetime: 3
        ]
        return (rank[lhs] ?? 0) >= (rank[rhs] ?? 0) ? lhs : rhs
    }

    private static func latestTimestamp(_ lhs: String?, _ rhs: String?) -> String? {
        let lhsDate = parseDate(lhs)
        let rhsDate = parseDate(rhs)
        if lhsDate >= rhsDate {
            return lhs ?? rhs
        }
        return rhs ?? lhs
    }

    private static func parseDate(_ value: String?) -> Date {
        guard let value, !value.isEmpty else { return .distantPast }
        if let iso = ISO8601DateFormatter().date(from: value) {
            return iso
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        return formatter.date(from: value) ?? .distantPast
    }

    private static func orderedTitles(from titles: Set<TitleID>) -> [TitleID] {
        let knownTitles = titleDisplayOrder.filter { titles.contains($0) }
        let knownSet = Set(titleDisplayOrder)
        let otherTitles = titles.subtracting(knownSet).sorted { $0.rawValue < $1.rawValue }
        return knownTitles + otherTitles
    }
}

struct RewardedRefineResultEvent: Codable, Identifiable, Hashable {
    var id: UUID
    var createdAt: String
    var previousRootGrade: RootGrade
    var success: Bool
    var resultRootGrade: RootGrade

    init(
        id: UUID = UUID(),
        createdAt: String = ISO8601DateFormatter().string(from: Date()),
        previousRootGrade: RootGrade,
        success: Bool,
        resultRootGrade: RootGrade
    ) {
        self.id = id
        self.createdAt = createdAt
        self.previousRootGrade = previousRootGrade
        self.success = success
        self.resultRootGrade = resultRootGrade
    }
}

struct SyncEnvelopeV2: Codable, Hashable {
    var gameplay: GameplaySnapshotV2
    var entitlement: EntitlementStateV2
    var pendingRefineEvents: [RewardedRefineResultEvent]
}

enum SyncGameplayAuthorityModeV2: String, Codable {
    case neutral
    case handshaking
    case watchAuthoritative
}

enum HandshakeProgressWinnerV2 {
    case local
    case incoming
    case tie
}

enum GameplayHandshakeComparatorV2 {
    static func compareMainProgress(
        local: GameplaySnapshotV2,
        incoming: GameplaySnapshotV2
    ) -> HandshakeProgressWinnerV2 {
        GameplaySnapshotComparator.compareLatestOperation(local: local, incoming: incoming)
    }
}

enum GameplaySnapshotComparator {
    static func isHigher(_ lhs: GameplaySnapshotV2, than rhs: GameplaySnapshotV2) -> Bool {
        compareLatestOperation(local: rhs, incoming: lhs) == .incoming
    }

    static func compareLatestOperation(
        local: GameplaySnapshotV2,
        incoming: GameplaySnapshotV2
    ) -> HandshakeProgressWinnerV2 {
        let localTimestamp = timestampMS(for: local)
        let incomingTimestamp = timestampMS(for: incoming)
        if localTimestamp != incomingTimestamp {
            return localTimestamp > incomingTimestamp ? .local : .incoming
        }

        let localDevice = local.lastGameplayOperationDevice ?? .unknown
        let incomingDevice = incoming.lastGameplayOperationDevice ?? .unknown

        if localDevice == .phone, incomingDevice != .phone {
            return .local
        }
        if incomingDevice == .phone, localDevice != .phone {
            return .incoming
        }

        return .tie
    }

    private static func timestampMS(for snapshot: GameplaySnapshotV2) -> Int64 {
        if let value = snapshot.lastGameplayOperationTimestampMS {
            return value
        }
        return Int64.min
    }

    private static func timestamp(for value: String?) -> Date? {
        guard let value, !value.isEmpty else { return nil }
        if let isoDate = ISO8601DateFormatter().date(from: value) {
            return isoDate
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        return formatter.date(from: value)
    }
}
