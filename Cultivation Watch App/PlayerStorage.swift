//
//  PlayerStorage.swift
//  Cultivation Watch App
//
//  Created by Anting Li on 2026/1/7.
//

import Foundation

/// 玩家本地持久化的修仙进度
struct PlayerState: Codable {
    /// 灵根 ID（可能为空，表示尚未测灵）
    var spiritRootID: String?
    /// 当前境界 ID
    var realmID: String
    /// 当前灵力值
    var qi: Int

    /// 已轮回次数
    var ascensionCount: Int
    /// 累计渡劫成功次数
    var tribulationSuccessCount: Int
    /// 累计渡劫失败次数
    var tribulationFailureCount: Int

    /// 今日基础任务剩余次数
    var baseTasksRemaining: Int
    /// 由步数转换而来的额外刷新次数
    var extraRefreshes: Int
    /// 任务计数器（用于每 10 次触发云游）
    var taskCounter: Int

    /// 当前任务
    var currentTask: CultivationTask?

    /// 场景阶段（简化为可持久化的标识）
    var phaseIdentifier: String

    /// 最后保存的日期（用于跨天检测，可选以兼容旧数据）
    var lastSavedDate: String?
    /// 最近一次渡劫的结果（"success"/"failure"，用于 App 重启后恢复到结算页）
    var lastTribulationResult: String?

    enum CodingKeys: String, CodingKey {
        case spiritRootID, realmID, qi, ascensionCount
        case tribulationSuccessCount, tribulationFailureCount
        case baseTasksRemaining, extraRefreshes, taskCounter, currentTask
        case phaseIdentifier, lastSavedDate, lastTribulationResult
    }

    init(spiritRootID: String?, realmID: String, qi: Int, ascensionCount: Int,
         tribulationSuccessCount: Int, tribulationFailureCount: Int,
         baseTasksRemaining: Int, extraRefreshes: Int, taskCounter: Int,
         currentTask: CultivationTask?, phaseIdentifier: String, lastSavedDate: String?,
         lastTribulationResult: String?) {
        self.spiritRootID = spiritRootID
        self.realmID = realmID
        self.qi = qi
        self.ascensionCount = ascensionCount
        self.tribulationSuccessCount = tribulationSuccessCount
        self.tribulationFailureCount = tribulationFailureCount
        self.baseTasksRemaining = baseTasksRemaining
        self.extraRefreshes = extraRefreshes
        self.taskCounter = taskCounter
        self.currentTask = currentTask
        self.phaseIdentifier = phaseIdentifier
        self.lastSavedDate = lastSavedDate
        self.lastTribulationResult = lastTribulationResult
    }
}

/// 健康数据已消耗进度的持久化
struct HealthUsageState: Codable {
    var meditationMinutes: Double
    var activeEnergy: Double
    var sleepHours: Double
    var steps: Int

    /// 最后保存的日期（用于跨天检测，可选以兼容旧数据）
    var lastSavedDate: String?

    init(meditationMinutes: Double, activeEnergy: Double, sleepHours: Double, steps: Int, lastSavedDate: String?) {
        self.meditationMinutes = meditationMinutes
        self.activeEnergy = activeEnergy
        self.sleepHours = sleepHours
        self.steps = steps
        self.lastSavedDate = lastSavedDate
    }
}

enum StorageKey {
    static let playerState = "player.state.v1"
    static let playerStateV2 = CultivationStorageKey.gameplaySnapshotV2
    static let entitlementStateV2 = CultivationStorageKey.entitlementStateV2
    static let pendingRefineEventsV2 = CultivationStorageKey.pendingRefineEventsV2
    static let appliedRefineEventIDsV2 = CultivationStorageKey.appliedRefineEventIDsV2
    static let healthUsage = "health.usage.v1"
    static let lastComputedHealthOpportunity = "watch.lastComputedHealthOpportunity.v1"
}

extension PlayerStorage {
    /// 获取当前日期的字符串表示（YYYY-MM-DD）
    static func currentDateString() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        return formatter.string(from: Date())
    }

    /// 检查两个日期字符串是否在同一天
    static func isSameDay(_ date1: String, _ date2: String) -> Bool {
        guard let lhs = parsedDate(from: date1),
              let rhs = parsedDate(from: date2) else {
            return date1 == date2
        }
        return Calendar.current.isDate(lhs, inSameDayAs: rhs)
    }

    private static func parsedDate(from raw: String) -> Date? {
        guard !raw.isEmpty else { return nil }

        if let iso = ISO8601DateFormatter().date(from: raw) {
            return iso
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        return formatter.date(from: raw)
    }
}

extension GameplaySnapshotV2 {
    init(playerState: PlayerState) {
        let taskPayload = playerState.currentTask.map {
            LegacyTaskPayloadV2(
                typeRawValue: $0.type.rawValue,
                name: $0.name,
                desc: $0.desc,
                innerDemonEventID: $0.innerDemonEventID
            )
        }
        let ledger = OpportunityLedgerV2(
            baseRemaining: playerState.baseTasksRemaining,
            healthExtraCurrent: playerState.extraRefreshes,
            lastRefreshDate: playerState.lastSavedDate,
            remainingOpportunity: playerState.baseTasksRemaining + playerState.extraRefreshes
        )
        self.init(
            spiritRootID: playerState.spiritRootID,
            rootGrade: .lower,
            realmID: playerState.realmID,
            qi: playerState.qi,
            ascensionCount: playerState.ascensionCount,
            tribulationSuccessCount: playerState.tribulationSuccessCount,
            tribulationFailureCount: playerState.tribulationFailureCount,
            phaseIdentifier: GameplayPhaseID(legacyIdentifier: playerState.phaseIdentifier),
            taskCounter: playerState.taskCounter,
            legacyCurrentTask: taskPayload,
            activeStatusEffects: [],
            manualFragments: [:],
            unlockedManualIDs: [],
            opportunityLedger: ledger,
            lastSavedDate: playerState.lastSavedDate,
            lastTribulationResult: playerState.lastTribulationResult,
            updatedAt: playerState.lastSavedDate
        )
    }
}

extension PlayerState {
    init(snapshot: GameplaySnapshotV2) {
        let derivedExtraRefreshes = max(
            0,
            snapshot.opportunityLedger.remainingOpportunity
                - snapshot.opportunityLedger.baseRemaining
                - snapshot.opportunityLedger.subscriptionBonusGrantedToday
                - snapshot.opportunityLedger.manualBonusGrantedToday
        )
        let task: CultivationTask?
        if let payload = snapshot.legacyCurrentTask,
           let typeRawValue = payload.typeRawValue,
           let type = TaskType(rawValue: typeRawValue),
           let name = payload.name,
           let desc = payload.desc {
            task = CultivationTask(type: type, name: name, desc: desc, innerDemonEventID: payload.innerDemonEventID)
        } else {
            task = nil
        }

        self.init(
            spiritRootID: snapshot.spiritRootID,
            realmID: snapshot.realmID,
            qi: snapshot.qi,
            ascensionCount: snapshot.ascensionCount,
            tribulationSuccessCount: snapshot.tribulationSuccessCount,
            tribulationFailureCount: snapshot.tribulationFailureCount,
            baseTasksRemaining: snapshot.opportunityLedger.baseRemaining,
            extraRefreshes: derivedExtraRefreshes,
            taskCounter: snapshot.taskCounter,
            currentTask: task,
            phaseIdentifier: snapshot.phaseIdentifier.legacyIdentifier,
            lastSavedDate: snapshot.lastSavedDate,
            lastTribulationResult: snapshot.lastTribulationResult
        )
    }
}

final class PlayerStorage {
    static let shared = PlayerStorage()

    private let defaults = UserDefaults.standard

    // MARK: - 玩家进度

    func save(_ state: PlayerState) {
        var mergedSnapshot = GameplaySnapshotV2(playerState: state)
            .mergingAdvancedFields(from: loadGameplaySnapshotV2())
        mergedSnapshot.updatedAt = ISO8601DateFormatter().string(from: Date())
        writeLegacyPlayerState(state)
        writeGameplaySnapshotV2(mergedSnapshot)
    }

    func load() -> PlayerState? {
        if let snapshot = loadGameplaySnapshotV2() {
            return PlayerState(snapshot: snapshot)
        }

        guard let legacy = loadLegacyPlayerState() else {
            return nil
        }

        saveGameplaySnapshotV2(GameplaySnapshotV2(playerState: legacy))
        return legacy
    }

    func clear() {
        defaults.removeObject(forKey: StorageKey.playerState)
        defaults.removeObject(forKey: StorageKey.playerStateV2)
        defaults.removeObject(forKey: StorageKey.entitlementStateV2)
        defaults.removeObject(forKey: StorageKey.pendingRefineEventsV2)
        defaults.removeObject(forKey: StorageKey.appliedRefineEventIDsV2)
        defaults.removeObject(forKey: StorageKey.lastComputedHealthOpportunity)
    }

    func saveGameplaySnapshotV2(_ snapshot: GameplaySnapshotV2) {
        writeGameplaySnapshotV2(snapshot)
        writeLegacyPlayerState(PlayerState(snapshot: snapshot))
    }

    func loadGameplaySnapshotV2() -> GameplaySnapshotV2? {
        guard let data = defaults.data(forKey: StorageKey.playerStateV2) else {
            return nil
        }
        return try? JSONDecoder().decode(GameplaySnapshotV2.self, from: data)
    }

    func loadOrMigrateGameplaySnapshotV2() -> GameplaySnapshotV2? {
        if let snapshot = loadGameplaySnapshotV2() {
            return snapshot
        }

        guard let legacy = loadLegacyPlayerState() else {
            return nil
        }

        let snapshot = GameplaySnapshotV2(playerState: legacy)
        saveGameplaySnapshotV2(snapshot)
        return snapshot
    }

    func saveEntitlementStateV2(_ entitlement: EntitlementStateV2) {
        let data = try? JSONEncoder().encode(entitlement)
        defaults.set(data, forKey: StorageKey.entitlementStateV2)
    }

    func loadEntitlementStateV2() -> EntitlementStateV2? {
        guard let data = defaults.data(forKey: StorageKey.entitlementStateV2) else {
            return nil
        }
        return try? JSONDecoder().decode(EntitlementStateV2.self, from: data)
    }

    func savePendingRefineEventsV2(_ events: [RewardedRefineResultEvent]) {
        let data = try? JSONEncoder().encode(events)
        defaults.set(data, forKey: StorageKey.pendingRefineEventsV2)
    }

    func loadPendingRefineEventsV2() -> [RewardedRefineResultEvent] {
        guard let data = defaults.data(forKey: StorageKey.pendingRefineEventsV2) else {
            return []
        }
        return (try? JSONDecoder().decode([RewardedRefineResultEvent].self, from: data)) ?? []
    }

    func saveAppliedRefineEventIDsV2(_ ids: [String]) {
        defaults.set(ids, forKey: StorageKey.appliedRefineEventIDsV2)
    }

    func loadAppliedRefineEventIDsV2() -> [String] {
        defaults.stringArray(forKey: StorageKey.appliedRefineEventIDsV2) ?? []
    }

    private func loadLegacyPlayerState() -> PlayerState? {
        guard let data = defaults.data(forKey: StorageKey.playerState) else {
            return nil
        }
        return try? JSONDecoder().decode(PlayerState.self, from: data)
    }

    private func writeLegacyPlayerState(_ state: PlayerState) {
        let data = try? JSONEncoder().encode(state)
        defaults.set(data, forKey: StorageKey.playerState)
    }

    private func writeGameplaySnapshotV2(_ snapshot: GameplaySnapshotV2) {
        let data = try? JSONEncoder().encode(snapshot)
        defaults.set(data, forKey: StorageKey.playerStateV2)
    }

    // MARK: - 健康数据消耗进度

    func saveHealthUsage(_ usage: HealthUsageState) {
        let data = try? JSONEncoder().encode(usage)
        defaults.set(data, forKey: StorageKey.healthUsage)
    }

    func loadHealthUsage() -> HealthUsageState? {
        guard let data = defaults.data(forKey: StorageKey.healthUsage) else {
            return nil
        }
        return try? JSONDecoder().decode(HealthUsageState.self, from: data)
    }

    func clearHealthUsage() {
        defaults.removeObject(forKey: StorageKey.healthUsage)
    }

    func saveLastComputedHealthOpportunity(_ value: Int?) {
        if let value {
            defaults.set(value, forKey: StorageKey.lastComputedHealthOpportunity)
        } else {
            defaults.removeObject(forKey: StorageKey.lastComputedHealthOpportunity)
        }
    }

    func loadLastComputedHealthOpportunity() -> Int? {
        defaults.object(forKey: StorageKey.lastComputedHealthOpportunity) as? Int
    }
}
