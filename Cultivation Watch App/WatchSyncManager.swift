//
//  WatchSyncManager.swift
//  Cultivation Watch App
//
//  Created by Anting Li on 2026/1/12.
//

import Foundation
import WatchConnectivity

extension Notification.Name {
    static let phoneProgressReceived = Notification.Name("phoneProgressReceived")
    static let sessionBecameReachable = Notification.Name("sessionBecameReachable")
    static let sessionDidLoseReachability = Notification.Name("sessionDidLoseReachability")
    static let innerDemonSyncReceived = Notification.Name("innerDemonSyncReceived")
}

final class WatchSyncManager: NSObject, WCSessionDelegate {
    static let shared = WatchSyncManager()
    private(set) var isSessionReachable = false
    private(set) var isWatchAppForeground = false

    var isWatchRealtimeAuthoritative: Bool {
        isSessionReachable && isWatchAppForeground
    }

    private override init() {
        super.init()
        activate()
    }

    private func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) { }

    func sessionReachabilityDidChange(_ session: WCSession) {
        isSessionReachable = session.isReachable
        DispatchQueue.main.async {
            if session.isReachable {
                NotificationCenter.default.post(name: .sessionBecameReachable, object: nil)
            } else {
                NotificationCenter.default.post(name: .sessionDidLoseReachability, object: nil)
            }
        }
        syncWatchForegroundStateIfPossible()
    }

    func session(
        _ session: WCSession,
        didReceiveMessage message: [String : Any]
    ) {
        let hasEnvelope = decodeSyncEnvelope(from: message) != nil
        receiveSyncPayload(from: message)

        if let payload = decodeInnerDemonSync(from: message) {
            DispatchQueue.main.async {
                NotificationCenter.default.post(
                    name: .innerDemonSyncReceived,
                    object: nil,
                    userInfo: ["payload": payload]
                )
            }
        }

        // 会员状态同步（手机 -> 手表）
        if !hasEnvelope, let unlocked = message[CultivationStorageKey.membershipUnlocked] as? Bool {
            Task { @MainActor in
                WatchMembershipManager.shared.updateFromRemote(unlocked: unlocked)
            }
        }

        if let analyticsUserID = message[CultivationStorageKey.analyticsUserID] as? String {
            WatchAnalyticsTracker.shared.setSyncedUserID(analyticsUserID)
        }
    }

    func session(
        _ session: WCSession,
        didReceiveApplicationContext applicationContext: [String : Any]
    ) {
        receiveSyncPayload(from: applicationContext)

        if let analyticsUserID = applicationContext[CultivationStorageKey.analyticsUserID] as? String {
            WatchAnalyticsTracker.shared.setSyncedUserID(analyticsUserID)
        }
    }

    func syncStateToPhone(_ state: PlayerState) {
        let snapshot = GameplaySnapshotV2(playerState: state)
            .mergingAdvancedFields(from: PlayerStorage.shared.loadGameplaySnapshotV2())
        syncStateToPhone(snapshot)
    }

    func syncStateToPhone(_ snapshot: GameplaySnapshotV2) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }

        let envelope = currentSyncEnvelopeV2(gameplay: snapshot)

        guard let envelopeJSON = jsonObject(for: envelope),
              let legacyJSON = jsonObject(for: snapshot.legacySyncDTO)
        else { return }

        if session.isReachable {
            session.sendMessage(
                [
                    CultivationStorageKey.syncEnvelopeV2: envelopeJSON,
                    CultivationStorageKey.syncDTO: legacyJSON,
                    CultivationStorageKey.syncWatchAppForeground: isWatchAppForeground,
                    CultivationStorageKey.membershipUnlocked: envelope.entitlement.lifetimeUnlocked
                        || envelope.entitlement.subscriptionActive
                        || envelope.entitlement.legacyLifetimeUser
                ],
                replyHandler: nil,
                errorHandler: nil
            )
        }
        try? session.updateApplicationContext([
            CultivationStorageKey.syncEnvelopeV2: envelopeJSON,
            CultivationStorageKey.syncDTO: legacyJSON,
            CultivationStorageKey.syncWatchAppForeground: isWatchAppForeground
        ])
    }

    func updateWatchAppForeground(_ isForeground: Bool) {
        guard isWatchAppForeground != isForeground else { return }
        isWatchAppForeground = isForeground
        syncWatchForegroundStateIfPossible()
    }

    /// 将会员状态同步到手机端（手表 -> 手机）
    func syncMembershipToPhone(_ _: Bool) {
        let snapshot = PlayerStorage.shared.loadOrMigrateGameplaySnapshotV2()
            ?? GameplaySnapshotV2(playerState: PlayerState(
                spiritRootID: nil,
                realmID: "qi",
                qi: 0,
                ascensionCount: 0,
                tribulationSuccessCount: 0,
                tribulationFailureCount: 0,
                baseTasksRemaining: kDailyBaseStamina,
                extraRefreshes: 0,
                taskCounter: 0,
                currentTask: nil,
                phaseIdentifier: "start",
                lastSavedDate: nil,
                lastTribulationResult: nil
            ))
        syncStateToPhone(snapshot)
    }

    private func currentSyncEnvelopeV2(gameplay override: GameplaySnapshotV2? = nil) -> SyncEnvelopeV2 {
        let gameplay = override
            ?? PlayerStorage.shared.loadOrMigrateGameplaySnapshotV2()
            ?? GameplaySnapshotV2(playerState: PlayerState(
                spiritRootID: nil,
                realmID: "qi",
                qi: 0,
                ascensionCount: 0,
                tribulationSuccessCount: 0,
                tribulationFailureCount: 0,
                baseTasksRemaining: kDailyBaseStamina,
                extraRefreshes: 0,
                taskCounter: 0,
                currentTask: nil,
                phaseIdentifier: "start",
                lastSavedDate: nil,
                lastTribulationResult: nil
            ))
        let entitlement = PlayerStorage.shared.loadEntitlementStateV2() ?? .empty
        let pendingRefineEvents = PlayerStorage.shared.loadPendingRefineEventsV2()
        return SyncEnvelopeV2(
            gameplay: gameplay,
            entitlement: entitlement,
            pendingRefineEvents: pendingRefineEvents
        )
    }

    private func receiveEnvelope(_ envelope: SyncEnvelopeV2, forceApplyGameplay: Bool) {
        let localEntitlement = PlayerStorage.shared.loadEntitlementStateV2() ?? .empty
        let mergedEntitlement = EntitlementStateV2.mergedForCrossDevice(
            local: localEntitlement,
            incoming: envelope.entitlement
        )
        PlayerStorage.shared.saveEntitlementStateV2(mergedEntitlement)

        let mergedEvents = mergePendingRefineEvents(
            current: PlayerStorage.shared.loadPendingRefineEventsV2(),
            incoming: envelope.pendingRefineEvents
        )
        PlayerStorage.shared.savePendingRefineEventsV2(mergedEvents)

        DispatchQueue.main.async {
            WatchMembershipManager.shared.updateFromRemote(state: mergedEntitlement)
            NotificationCenter.default.post(
                name: .phoneProgressReceived,
                object: nil,
                userInfo: [
                    "dto": envelope.gameplay.legacySyncDTO,
                    "snapshot": envelope.gameplay,
                    "forceApplyGameplay": forceApplyGameplay
                ]
            )
        }
    }

    private func mergePendingRefineEvents(
        current: [RewardedRefineResultEvent],
        incoming: [RewardedRefineResultEvent]
    ) -> [RewardedRefineResultEvent] {
        guard !incoming.isEmpty else { return current }

        var byID = Dictionary(uniqueKeysWithValues: current.map { ($0.id, $0) })
        for event in incoming {
            byID[event.id] = event
        }
        return byID.values.sorted { $0.createdAt < $1.createdAt }
    }

    private func decodeSyncEnvelope(from container: [String: Any]) -> SyncEnvelopeV2? {
        guard let json = container[CultivationStorageKey.syncEnvelopeV2] as? [String: Any],
              let data = try? JSONSerialization.data(withJSONObject: json)
        else { return nil }
        return try? JSONDecoder().decode(SyncEnvelopeV2.self, from: data)
    }

    private func decodeLegacyDTO(from container: [String: Any]) -> CultivationSyncDTO? {
        guard let json = container[CultivationStorageKey.syncDTO] as? [String: Any],
              let data = try? JSONSerialization.data(withJSONObject: json)
        else { return nil }
        return try? JSONDecoder().decode(CultivationSyncDTO.self, from: data)
    }

    private func decodeInnerDemonSync(from container: [String: Any]) -> InnerDemonSyncPayload? {
        guard let json = container[CultivationStorageKey.innerDemonSync] as? [String: Any],
              let data = try? JSONSerialization.data(withJSONObject: json)
        else { return nil }
        return try? JSONDecoder().decode(InnerDemonSyncPayload.self, from: data)
    }

    private func receiveSyncPayload(from container: [String: Any]) {
        let forceApplyGameplay = (container[CultivationStorageKey.syncForceGameplayAdopt] as? Bool) ?? false
        if let envelope = decodeSyncEnvelope(from: container) {
            receiveEnvelope(envelope, forceApplyGameplay: forceApplyGameplay)
            return
        }

        if let dto = decodeLegacyDTO(from: container) {
            DispatchQueue.main.async {
                NotificationCenter.default.post(
                    name: .phoneProgressReceived,
                    object: nil,
                    userInfo: ["dto": dto]
                )
            }
        }
    }

    private func syncWatchForegroundStateIfPossible() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }

        if session.isReachable {
            session.sendMessage(
                [CultivationStorageKey.syncWatchAppForeground: isWatchAppForeground],
                replyHandler: nil,
                errorHandler: nil
            )
        }

        try? session.updateApplicationContext([
            CultivationStorageKey.syncWatchAppForeground: isWatchAppForeground
        ])
    }

    func sendInnerDemonSync(_ payload: InnerDemonSyncPayload) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated,
              session.isReachable,
              let payloadJSON = jsonObject(for: payload)
        else { return }

        session.sendMessage(
            [CultivationStorageKey.innerDemonSync: payloadJSON],
            replyHandler: nil,
            errorHandler: nil
        )
    }

    private func jsonObject<T: Encodable>(for value: T) -> [String: Any]? {
        guard let data = try? JSONEncoder().encode(value),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return json
    }
}
