//
//  PhoneSyncManager.swift
//  Cultivation
//
//  Created by Anting Li on 2026/1/12.
//

import SwiftUI
import WatchConnectivity
import HealthKit

final class PhoneSyncManager: NSObject, WCSessionDelegate {
    static let shared = PhoneSyncManager()
    let cultivationState: CultivationState
    private let healthStore = HKHealthStore()
    private var syncAuthorityMode: SyncGameplayAuthorityModeV2 = .neutral
    private var isWatchAppForeground: Bool = false
    private var needsHandshake: Bool = false
    private var shouldCheckGameplayConflictOnReconnect: Bool = false
    private var isSessionCurrentlyReachable: Bool = false
    private var latestWatchGameplaySnapshotForConflict: GameplaySnapshotV2?

    var isWatchAuthoritativeForGameplay: Bool {
        syncAuthorityMode == .watchAuthoritative
    }
    
    private override init() {
        let snapshot = CultivationStorage.shared.loadOrMigrateGameplaySnapshotV2()
        cultivationState = CultivationState(snapshot: snapshot)
        super.init()
        cultivationState.checkNewDay(syncToWatch: false)
        activate()
    }
    
    private func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        isSessionCurrentlyReachable = session.isReachable
        session.delegate = self
        session.activate()
        
        // 如果会话已经是激活状态（例如应用重新打开），直接尝试唤醒手表端 App
        if session.activationState == .activated {
            notifyWatchToOpenApp()
            syncAnalyticsUserID()
        }
    }
    
    /// 比较最近一次玩法操作时间戳，决定哪端数据更新
    static func isHigher(_ lhs: CultivationSyncDTO, than rhs: CultivationSyncDTO) -> Bool {
        GameplaySnapshotComparator.isHigher(
            GameplaySnapshotV2(syncDTO: lhs),
            than: GameplaySnapshotV2(syncDTO: rhs)
        )
    }

    private func saveToLocal(_ incoming: CultivationSyncDTO) {
        let mergedIncoming = GameplaySnapshotV2(syncDTO: incoming)
            .mergingAdvancedFields(from: CultivationStorage.shared.loadGameplaySnapshotV2())
        saveToLocal(mergedIncoming)
    }

    private func saveToLocal(_ incoming: GameplaySnapshotV2) {
        latestWatchGameplaySnapshotForConflict = incoming
        let phoneSnapshot = currentGameplaySnapshotV2()

        if cultivationState.hasGameplaySyncConflict {
            let comparison = compareGameplayProgress(
                phoneSnapshot: phoneSnapshot,
                watchSnapshot: incoming
            )
            if comparison == .equal {
                DispatchQueue.main.async {
                    self.cultivationState.clearGameplaySyncConflict()
                }
            } else {
                let recommendedSide = comparison == .phoneHigher ? GameplaySyncConflictSide.phone : GameplaySyncConflictSide.watch
                DispatchQueue.main.async {
                    self.cultivationState.presentOrUpdateGameplaySyncConflict(
                        phoneSnapshot: phoneSnapshot,
                        watchSnapshot: incoming,
                        recommendedSide: recommendedSide
                    )
                }
                return
            }
        }

        if shouldCheckGameplayConflictOnReconnect {
            shouldCheckGameplayConflictOnReconnect = false
            if handleReconnectConflictIfNeeded(
                phoneSnapshot: phoneSnapshot,
                watchSnapshot: incoming
            ) {
                needsHandshake = false
                recalculateAuthorityMode()
                return
            }
        }

        if needsHandshake || syncAuthorityMode == .handshaking {
            let winner = GameplayHandshakeComparatorV2.compareMainProgress(
                local: phoneSnapshot,
                incoming: incoming
            )
            needsHandshake = false
            recalculateAuthorityMode()

            switch winner {
            case .incoming:
                applyIncomingSnapshot(incoming)
            case .local, .tie:
                applyIncomingSnapshot(phoneSnapshot)
                syncPhoneStateToWatch(phoneSnapshot)
            }
            return
        }

        if syncAuthorityMode == .watchAuthoritative {
            let incomingIsHigher = GameplaySnapshotComparator.isHigher(incoming, than: phoneSnapshot)
            guard incomingIsHigher else { return }
            applyIncomingSnapshot(incoming)
            return
        }

        let incomingIsHigher = GameplaySnapshotComparator.isHigher(incoming, than: phoneSnapshot)
        guard incomingIsHigher else { return }
        applyIncomingSnapshot(incoming)
    }

    private func handleReconnectConflictIfNeeded(
        phoneSnapshot: GameplaySnapshotV2,
        watchSnapshot: GameplaySnapshotV2
    ) -> Bool {
        let phoneEmpty = isGameplayRecordEmpty(phoneSnapshot)
        let watchEmpty = isGameplayRecordEmpty(watchSnapshot)

        if watchEmpty && !phoneEmpty {
            syncPhoneStateToWatch(phoneSnapshot)
            return true
        }

        if phoneEmpty && !watchEmpty {
            applyIncomingSnapshot(watchSnapshot)
            return true
        }

        let comparison = compareGameplayProgress(
            phoneSnapshot: phoneSnapshot,
            watchSnapshot: watchSnapshot
        )
        switch comparison {
        case .equal:
            return false
        case .phoneHigher, .watchHigher:
            let recommended = comparison == .phoneHigher ? GameplaySyncConflictSide.phone : GameplaySyncConflictSide.watch
            DispatchQueue.main.async {
                self.cultivationState.presentOrUpdateGameplaySyncConflict(
                    phoneSnapshot: phoneSnapshot,
                    watchSnapshot: watchSnapshot,
                    recommendedSide: recommended
                )
            }
            return true
        }
    }

    private enum GameplayProgressComparisonResult {
        case phoneHigher
        case watchHigher
        case equal
    }

    private func compareGameplayProgress(
        phoneSnapshot: GameplaySnapshotV2,
        watchSnapshot: GameplaySnapshotV2
    ) -> GameplayProgressComparisonResult {
        if phoneSnapshot.ascensionCount != watchSnapshot.ascensionCount {
            return phoneSnapshot.ascensionCount > watchSnapshot.ascensionCount ? .phoneHigher : .watchHigher
        }

        let phoneRealmRank = realmRank(for: phoneSnapshot.realmID)
        let watchRealmRank = realmRank(for: watchSnapshot.realmID)
        if phoneRealmRank != watchRealmRank {
            return phoneRealmRank > watchRealmRank ? .phoneHigher : .watchHigher
        }

        if phoneSnapshot.qi != watchSnapshot.qi {
            return phoneSnapshot.qi > watchSnapshot.qi ? .phoneHigher : .watchHigher
        }

        let phoneFragmentCount = fragmentCount(of: phoneSnapshot)
        let watchFragmentCount = fragmentCount(of: watchSnapshot)
        if phoneFragmentCount != watchFragmentCount {
            return phoneFragmentCount > watchFragmentCount ? .phoneHigher : .watchHigher
        }

        return .equal
    }

    private func recommendedConflictSide(
        phoneSnapshot: GameplaySnapshotV2,
        watchSnapshot: GameplaySnapshotV2
    ) -> GameplaySyncConflictSide {
        compareGameplayProgress(phoneSnapshot: phoneSnapshot, watchSnapshot: watchSnapshot) == .phoneHigher
            ? .phone
            : .watch
    }

    private func realmRank(for realmID: String) -> Int {
        Realm.all.firstIndex(where: { $0.id == realmID }) ?? -1
    }

    private func fragmentCount(of snapshot: GameplaySnapshotV2) -> Int {
        snapshot.manualFragments.values.reduce(0, +)
    }

    private func isGameplayRecordEmpty(_ snapshot: GameplaySnapshotV2) -> Bool {
        let baseRealmID = Realm.all.first?.id ?? "qi"
        return snapshot.spiritRootID == nil
            && snapshot.ascensionCount == 0
            && snapshot.realmID == baseRealmID
            && snapshot.qi == 0
            && fragmentCount(of: snapshot) == 0
            && snapshot.unlockedManualIDs.isEmpty
    }

    private func applyIncomingSnapshot(_ snapshot: GameplaySnapshotV2) {
        CultivationStorage.shared.save(snapshot)
        DispatchQueue.main.async {
            self.cultivationState.apply(snapshot)
        }
    }

    private func currentGameplaySnapshotV2() -> GameplaySnapshotV2 {
        cultivationState.gameplaySnapshotV2(savedAt: cultivationState.lastSavedDate)
    }

    private func currentSyncEnvelopeV2(gameplay override: GameplaySnapshotV2? = nil) -> SyncEnvelopeV2 {
        let gameplay = override ?? currentGameplaySnapshotV2()
        let entitlement = CultivationStorage.shared.loadEntitlementStateV2() ?? .empty
        let pendingRefineEvents = CultivationStorage.shared.loadPendingRefineEventsV2()
        return SyncEnvelopeV2(
            gameplay: gameplay,
            entitlement: entitlement,
            pendingRefineEvents: pendingRefineEvents
        )
    }

    private func receiveEnvelope(_ envelope: SyncEnvelopeV2) {
        let localEntitlement = CultivationStorage.shared.loadEntitlementStateV2() ?? .empty
        let mergedEntitlement = EntitlementStateV2.mergedForCrossDevice(
            local: localEntitlement,
            incoming: envelope.entitlement
        )
        CultivationStorage.shared.saveEntitlementStateV2(mergedEntitlement)

        let mergedEvents = mergePendingRefineEvents(
            current: CultivationStorage.shared.loadPendingRefineEventsV2(),
            incoming: envelope.pendingRefineEvents
        )
        CultivationStorage.shared.savePendingRefineEventsV2(mergedEvents)

        Task { @MainActor in
            MembershipManager.shared.updateFromRemote(state: mergedEntitlement)
        }

        saveToLocal(envelope.gameplay)
        DispatchQueue.main.async {
            self.cultivationState.consumePendingRefineEventsIfNeeded()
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
        if let isForeground = container[CultivationStorageKey.syncWatchAppForeground] as? Bool {
            isWatchAppForeground = isForeground
            recalculateAuthorityMode()
        }

        if let envelope = decodeSyncEnvelope(from: container) {
            receiveEnvelope(envelope)
            return
        }

        if let legacy = decodeLegacyDTO(from: container) {
            saveToLocal(legacy)
        }
    }

    private func jsonObject<T: Encodable>(for value: T) -> [String: Any]? {
        guard let data = try? JSONEncoder().encode(value),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        return json
    }
    
    func sessionDidBecomeInactive(_ session: WCSession) { }

    func sessionReachabilityDidChange(_ session: WCSession) {
        let wasReachable = isSessionCurrentlyReachable
        isSessionCurrentlyReachable = session.isReachable

        if !wasReachable && session.isReachable {
            needsHandshake = true
            shouldCheckGameplayConflictOnReconnect = true
            syncAuthorityMode = .handshaking
        } else if !session.isReachable {
            needsHandshake = false
            shouldCheckGameplayConflictOnReconnect = false
            syncAuthorityMode = .neutral
        } else {
            syncAuthorityMode = .watchAuthoritative
        }
        publishGameplayAuthorityToState()
    }

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?) {
        guard activationState == .activated else { return }
        recalculateAuthorityMode()
        
        // 手机端 App 打开且会话激活完成后，主动唤醒手表端 App
        notifyWatchToOpenApp()
        syncAnalyticsUserID()

        if !session.receivedApplicationContext.isEmpty {
            receiveSyncPayload(from: session.receivedApplicationContext)
            HealthDataManager.shared.fetchAll()
        }
    }
    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    func session(_ session: WCSession, didReceiveMessage message: [String : Any]) {
        let hasEnvelope = decodeSyncEnvelope(from: message) != nil
        receiveSyncPayload(from: message)

        if let payload = decodeInnerDemonSync(from: message) {
            DispatchQueue.main.async {
                self.cultivationState.receiveInnerDemonSync(payload)
            }
        }
        
        // 额外处理渡劫结果同步
        if let result = message[CultivationStorageKey.tribulationResult] as? String {
            DispatchQueue.main.async {
                self.cultivationState.tribulationResult = result
            }
        }
        
        // 会员状态同步（手表 -> 手机）
        if !hasEnvelope, let unlocked = message[CultivationStorageKey.membershipUnlocked] as? Bool {
            Task { @MainActor in
                MembershipManager.shared.updateFromRemote(unlocked: unlocked)
            }
        }
    }
    func session(
        _ session: WCSession,
        didReceiveApplicationContext applicationContext: [String : Any]
    ) {
        receiveSyncPayload(from: applicationContext)
    }

    private func recalculateAuthorityMode() {
        let session = WCSession.default
        if !session.isReachable {
            syncAuthorityMode = .neutral
        } else if needsHandshake || shouldCheckGameplayConflictOnReconnect {
            syncAuthorityMode = .handshaking
        } else {
            syncAuthorityMode = .watchAuthoritative
        }
        publishGameplayAuthorityToState()
    }

    private func publishGameplayAuthorityToState() {
        let isWatchAuthoritative = syncAuthorityMode == .watchAuthoritative || syncAuthorityMode == .handshaking
        let isReachable = WCSession.isSupported() && WCSession.default.isReachable
        DispatchQueue.main.async {
            self.cultivationState.setWatchGameplayAuthoritative(isWatchAuthoritative)
            self.cultivationState.setSyncConflictConnectionReachable(isReachable)
        }
    }

    func refreshGameplaySyncConflictOnPhoneForeground() {
        guard cultivationState.hasGameplaySyncConflict else { return }

        if WCSession.isSupported() {
            let session = WCSession.default
            if !session.receivedApplicationContext.isEmpty {
                receiveSyncPayload(from: session.receivedApplicationContext)
            }
        }
        let phoneSnapshot = currentGameplaySnapshotV2()
        guard let watchSnapshot = latestWatchGameplaySnapshotForConflict else {
            DispatchQueue.main.async {
                self.cultivationState.refreshGameplaySyncConflictPhoneSnapshot(phoneSnapshot)
            }
            return
        }

        let comparison = compareGameplayProgress(
            phoneSnapshot: phoneSnapshot,
            watchSnapshot: watchSnapshot
        )
        if comparison == .equal {
            DispatchQueue.main.async {
                self.cultivationState.clearGameplaySyncConflict()
            }
            return
        }

        let recommended = comparison == .phoneHigher ? GameplaySyncConflictSide.phone : GameplaySyncConflictSide.watch
        DispatchQueue.main.async {
            self.cultivationState.presentOrUpdateGameplaySyncConflict(
                phoneSnapshot: phoneSnapshot,
                watchSnapshot: watchSnapshot,
                recommendedSide: recommended
            )
        }
    }

    func resolveGameplaySyncConflict(
        selectedSide: GameplaySyncConflictSide,
        phoneSnapshot: GameplaySnapshotV2,
        watchSnapshot: GameplaySnapshotV2
    ) {
        guard WCSession.isSupported(), WCSession.default.isReachable else {
            DispatchQueue.main.async {
                self.cultivationState.setSyncConflictConnectionReachable(false)
            }
            return
        }

        switch selectedSide {
        case .phone:
            applyIncomingSnapshot(phoneSnapshot)
            syncPhoneStateToWatch(phoneSnapshot, forceApplyOnWatch: true)
        case .watch:
            applyIncomingSnapshot(watchSnapshot)
        }

        shouldCheckGameplayConflictOnReconnect = false
        needsHandshake = false
        DispatchQueue.main.async {
            self.cultivationState.clearGameplaySyncConflict()
        }
        recalculateAuthorityMode()
    }
}

extension PhoneSyncManager {
    /// 使用 HealthKit 的 startWatchApp 主动启动/唤醒手表端 App（通常用于锻炼相关场景）
    func notifyWatchToOpenApp() {
        guard HKHealthStore.isHealthDataAvailable() else { return }
                
        let config = HKWorkoutConfiguration()
        config.activityType = .taiChi
        config.locationType = .unknown
        
        healthStore.startWatchApp(with: config) { success, error in
            if let error {
                print("⚠️ Failed to start watch app via HealthKit:", error.localizedDescription)
            } else {
                print("✅ Requested watch app launch via HealthKit: \(success)")
            }
        }
    }
    
    /// 将手机端进度同步到手表（手机 -> 手表）
    func syncPhoneStateToWatch(_ dto: CultivationSyncDTO, forceApplyOnWatch: Bool = false) {
        let snapshot = GameplaySnapshotV2(syncDTO: dto)
            .mergingAdvancedFields(from: CultivationStorage.shared.loadGameplaySnapshotV2())
        syncPhoneStateToWatch(snapshot, forceApplyOnWatch: forceApplyOnWatch)
    }

    func syncPhoneStateToWatch(_ snapshot: GameplaySnapshotV2, forceApplyOnWatch: Bool = false) {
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
                    CultivationStorageKey.syncForceGameplayAdopt: forceApplyOnWatch,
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
            CultivationStorageKey.syncForceGameplayAdopt: forceApplyOnWatch
        ])
    }

    /// 同步会员状态到手表端（手机 -> 手表）
    func syncMembership(unlocked _: Bool) {
        let snapshot = currentGameplaySnapshotV2()
        syncPhoneStateToWatch(snapshot)
    }

    func syncAnalyticsUserID() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }

        let userID = AnalyticsTracker.shared.currentUserID

        if session.isReachable {
            session.sendMessage(
                [CultivationStorageKey.analyticsUserID: userID],
                replyHandler: nil,
                errorHandler: nil
            )
        }

        try? session.updateApplicationContext([
            CultivationStorageKey.analyticsUserID: userID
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
}


final class CultivationStorage {
    static let shared = CultivationStorage()
    private let defaults = UserDefaults.standard

    private init() {}
    
    private let avatarFileName = "avatar.jpg"
    private var avatarURL: URL {
        let dir = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!
        
        // 确保目录存在
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(
                at: dir,
                withIntermediateDirectories: true
            )
        }
        
        return dir.appendingPathComponent(avatarFileName)
    }

    func save(_ dto: CultivationSyncDTO) {
        var mergedSnapshot = GameplaySnapshotV2(syncDTO: dto)
            .mergingAdvancedFields(from: loadGameplaySnapshotV2())
        mergedSnapshot.updatedAt = ISO8601DateFormatter().string(from: Date())
        writeLegacySyncDTO(dto)
        writeGameplaySnapshotV2(mergedSnapshot)
    }

    func load() -> CultivationSyncDTO? {
        if let snapshot = loadGameplaySnapshotV2() {
            return snapshot.legacySyncDTO
        }

        guard let dto = loadLegacySyncDTO() else {
            return nil
        }

        save(GameplaySnapshotV2(syncDTO: dto))
        return dto
    }

    func save(_ snapshot: GameplaySnapshotV2) {
        writeGameplaySnapshotV2(snapshot)
        writeLegacySyncDTO(snapshot.legacySyncDTO)
    }

    func loadGameplaySnapshotV2() -> GameplaySnapshotV2? {
        guard let data = defaults.data(forKey: CultivationStorageKey.gameplaySnapshotV2) else {
            return nil
        }
        return try? JSONDecoder().decode(GameplaySnapshotV2.self, from: data)
    }

    func loadOrMigrateGameplaySnapshotV2() -> GameplaySnapshotV2? {
        if let snapshot = loadGameplaySnapshotV2() {
            return snapshot
        }

        guard let dto = loadLegacySyncDTO() else {
            return nil
        }

        let snapshot = GameplaySnapshotV2(syncDTO: dto)
        save(snapshot)
        return snapshot
    }

    func saveEntitlementStateV2(_ entitlement: EntitlementStateV2) {
        do {
            let data = try JSONEncoder().encode(entitlement)
            defaults.set(data, forKey: CultivationStorageKey.entitlementStateV2)
        } catch {
            print("❌ Failed to save EntitlementStateV2:", error)
        }
    }

    func loadEntitlementStateV2() -> EntitlementStateV2? {
        guard let data = defaults.data(forKey: CultivationStorageKey.entitlementStateV2) else {
            return nil
        }
        return try? JSONDecoder().decode(EntitlementStateV2.self, from: data)
    }

    func savePendingRefineEventsV2(_ events: [RewardedRefineResultEvent]) {
        do {
            let data = try JSONEncoder().encode(events)
            defaults.set(data, forKey: CultivationStorageKey.pendingRefineEventsV2)
        } catch {
            print("❌ Failed to save RewardedRefineResultEvent:", error)
        }
    }

    func loadPendingRefineEventsV2() -> [RewardedRefineResultEvent] {
        guard let data = defaults.data(forKey: CultivationStorageKey.pendingRefineEventsV2) else {
            return []
        }
        return (try? JSONDecoder().decode([RewardedRefineResultEvent].self, from: data)) ?? []
    }

    func saveAppliedRefineEventIDsV2(_ ids: [String]) {
        defaults.set(ids, forKey: CultivationStorageKey.appliedRefineEventIDsV2)
    }

    func loadAppliedRefineEventIDsV2() -> [String] {
        defaults.stringArray(forKey: CultivationStorageKey.appliedRefineEventIDsV2) ?? []
    }
    
    func saveNickname(_ nickname: String) {
        defaults.set(nickname, forKey: CultivationStorageKey.syncUserName)
    }
    
    func loadNickname() -> String {
        defaults.string(forKey: CultivationStorageKey.syncUserName) ?? L.text("profile.placeholder")
    }

    private func loadLegacySyncDTO() -> CultivationSyncDTO? {
        guard let data = defaults.data(forKey: CultivationStorageKey.syncDTO) else {
            return nil
        }
        return try? JSONDecoder().decode(CultivationSyncDTO.self, from: data)
    }

    private func writeLegacySyncDTO(_ dto: CultivationSyncDTO) {
        do {
            let data = try JSONEncoder().encode(dto)
            defaults.set(data, forKey: CultivationStorageKey.syncDTO)
        } catch {
            print("❌ Failed to save CultivationSyncDTO:", error)
        }
    }

    private func writeGameplaySnapshotV2(_ snapshot: GameplaySnapshotV2) {
        do {
            let data = try JSONEncoder().encode(snapshot)
            defaults.set(data, forKey: CultivationStorageKey.gameplaySnapshotV2)
        } catch {
            print("❌ Failed to save GameplaySnapshotV2:", error)
        }
    }
}

extension CultivationStorage {
    
    func saveAvatar(_ image: UIImage) {
        guard let data = image.jpegData(compressionQuality: 0.85) else { return }
        try? data.write(to: avatarURL, options: [.atomic])
    }
    
    func loadAvatar() -> UIImage? {
        guard FileManager.default.fileExists(atPath: avatarURL.path),
              let data = try? Data(contentsOf: avatarURL)
        else { return nil }
        
        return UIImage(data: data)
    }
    
    func removeAvatar() {
        try? FileManager.default.removeItem(at: avatarURL)
    }
}

extension UIImage {
    func resized(maxSize: CGFloat) -> UIImage {
        let scale = min(maxSize / size.width, maxSize / size.height, 1)
        let newSize = CGSize(
            width: size.width * scale,
            height: size.height * scale
        )

        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
