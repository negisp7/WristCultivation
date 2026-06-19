//
//  MembershipManager.swift
//  Cultivation
//
//  订阅与终身权益管理
//

import Foundation
import StoreKit
import Observation

@MainActor
@Observable
final class MembershipManager {
    static let shared = MembershipManager()
    private static let isoFormatter = ISO8601DateFormatter()
    private static let titleDisplayOrder: [TitleID] = [.yuanShiZhenRen, .dongTianZhenRen, .sanXiu]

    private(set) var isPremiumUnlocked: Bool
    private(set) var lifetimeUnlocked: Bool
    private(set) var subscriptionActive: Bool
    private(set) var subscriptionTier: SubscriptionTier
    private(set) var sanXiuGiftPurchased: Bool
    private(set) var sanXiuGiftPurchasedAt: Date?
    private(set) var sanXiuGiftAdFreeUntil: Date?
    private(set) var sanXiuGiftRewardsGranted: Bool
    private(set) var ownedTitles: [TitleID]
    private(set) var activeTitle: TitleID?

    private(set) var productsByID: [String: Product] = [:]

    private let entitlementKey = "premium_membership_unlocked"
    private let lifetimeProductID = "com.10m.cultivation.lifetime"
    private let monthlyProductID = "com.10m.Cultivation.monthly"
    private let monthlyLegacyDiscountProductID = "com.10m.Cultivation.monthly.vipdiscount"
    private let yearlyProductID = "com.10m.Cultivation.yearly"
    private let yearlyLegacyDiscountProductID = "com.10m.Cultivation.yearly.vipdiscount"
    private let sanXiuGiftProductID = GameConfig.IAP.sanXiuGiftProductID

    private init() {
        let defaults = UserDefaults.standard
        let cachedState = CultivationStorage.shared.loadEntitlementStateV2() ?? .empty
        lifetimeUnlocked = cachedState.lifetimeUnlocked
        subscriptionActive = cachedState.subscriptionActive
        subscriptionTier = cachedState.subscriptionTier
        sanXiuGiftPurchased = cachedState.sanXiuGiftPurchased
        sanXiuGiftPurchasedAt = Self.parseISODate(cachedState.sanXiuGiftPurchasedAt)
        sanXiuGiftAdFreeUntil = Self.parseISODate(cachedState.sanXiuGiftAdFreeUntil)
        sanXiuGiftRewardsGranted = cachedState.sanXiuGiftRewardsGranted
        ownedTitles = cachedState.ownedTitles
        activeTitle = cachedState.activeTitle
        isPremiumUnlocked =
            defaults.bool(forKey: entitlementKey)
            || cachedState.lifetimeUnlocked
            || cachedState.subscriptionActive
            || cachedState.legacyLifetimeUser
        persistEntitlementState()

        Task {
            await loadProducts()
            await refreshPurchasedStatus()
        }
    }

    var isLegacyUser: Bool {
        let state = CultivationStorage.shared.loadEntitlementStateV2() ?? .empty
        return state.legacyLifetimeUser || lifetimeUnlocked
    }

    var shouldSuppressSplashAds: Bool {
        isPremiumUnlocked || isLegacyUser
    }

    var hasRequestedReview: Bool {
        currentEntitlementState().hasRequestedReview
    }

    var isSanXiuGiftAdFreeActive: Bool {
        guard sanXiuGiftPurchased else { return false }
        guard let sanXiuGiftAdFreeUntil else { return false }
        return sanXiuGiftAdFreeUntil > Date()
    }

    var canShowSanXiuGiftEntry: Bool {
        L.isChineseLanguage && !sanXiuGiftPurchased
    }

    var selectableTitles: [TitleID] {
        Self.orderedTitles(from: Set(ownedTitles))
    }

    func markReviewPromptRequested() {
        var state = currentEntitlementState()
        guard !state.hasRequestedReview else { return }
        state.hasRequestedReview = true
        state.updatedAt = ISO8601DateFormatter().string(from: Date())
        CultivationStorage.shared.saveEntitlementStateV2(state)
    }

    func setActiveTitle(_ title: TitleID?, syncToWatch: Bool = true) {
        let ownedSet = Set(ownedTitles)
        if let title {
            guard ownedSet.contains(title) else { return }
        }
        guard activeTitle != title else { return }

        var seedState = currentEntitlementState()
        seedState.ownedTitles = Self.orderedTitles(from: ownedSet)
        seedState.activeTitle = title

        applyEntitlementState(
            lifetimeUnlocked: lifetimeUnlocked,
            subscriptionTier: subscriptionTier,
            subscriptionActive: subscriptionActive,
            legacyLifetimeUser: seedState.legacyLifetimeUser,
            sanXiuGiftPurchased: sanXiuGiftPurchased,
            sanXiuGiftPurchasedAt: sanXiuGiftPurchasedAt,
            sanXiuGiftAdFreeUntil: sanXiuGiftAdFreeUntil,
            sanXiuGiftRewardsGranted: sanXiuGiftRewardsGranted,
            seedState: seedState,
            syncToWatch: syncToWatch
        )
    }

    func displayPrice(for tier: SubscriptionTier) -> String {
        switch tier {
        case .monthly:
            return selectedProduct(for: .monthly)?.displayPrice ?? L.text("paywall.plan.monthly.price")
        case .yearly:
            return selectedProduct(for: .yearly)?.displayPrice ?? L.text("paywall.plan.yearly.price")
        case .legacyLifetime:
            return productsByID[lifetimeProductID]?.displayPrice ?? "¥9.90"
        case .none:
            return ""
        }
    }

    func displayPriceForSanXiuGift() -> String {
        productsByID[sanXiuGiftProductID]?.displayPrice ?? GameConfig.IAP.sanXiuGiftFallbackPrice
    }

    func purchase(for tier: SubscriptionTier) async -> Bool {
        guard tier == .monthly || tier == .yearly || tier == .legacyLifetime else { return false }

        do {
            if productsByID.isEmpty {
                await loadProducts()
            }

            guard let product = selectedProduct(for: tier) else { return false }
            let result = try await product.purchase()
            return await handlePurchaseResult(result, expectedTier: tier, purchasedProduct: product)
        } catch {
            print("购买会员失败:", error)
            return false
        }
    }

    func purchasePremium() async -> Bool {
        await purchase(for: .legacyLifetime)
    }

    func purchaseSanXiuGift() async -> Bool {
        guard !sanXiuGiftPurchased else { return true }
        guard !sanXiuGiftProductID.isEmpty else { return false }

        do {
            if productsByID.isEmpty {
                await loadProducts()
            }
            guard let product = productsByID[sanXiuGiftProductID] else { return false }
            let result = try await product.purchase()
            return await handleSanXiuGiftPurchaseResult(result, purchasedProduct: product)
        } catch {
            print("购买散修礼包失败:", error)
            return false
        }
    }

    func restorePurchases() async {
        do {
            try await AppStore.sync()
        } catch {
            print("恢复购买同步失败:", error)
        }
        await refreshPurchasedStatus()
        await loadProducts()
    }

    func updateFromRemote(unlocked: Bool) {
        applyEntitlementState(
            lifetimeUnlocked: unlocked,
            subscriptionTier: .none,
            subscriptionActive: false,
            legacyLifetimeUser: currentEntitlementState().legacyLifetimeUser || unlocked,
            syncToWatch: false
        )
    }

    func updateFromRemote(state: EntitlementStateV2) {
        applyEntitlementState(
            lifetimeUnlocked: state.lifetimeUnlocked,
            subscriptionTier: state.subscriptionTier,
            subscriptionActive: state.subscriptionActive,
            legacyLifetimeUser: state.legacyLifetimeUser,
            sanXiuGiftPurchased: state.sanXiuGiftPurchased,
            sanXiuGiftPurchasedAt: Self.parseISODate(state.sanXiuGiftPurchasedAt),
            sanXiuGiftAdFreeUntil: Self.parseISODate(state.sanXiuGiftAdFreeUntil),
            sanXiuGiftRewardsGranted: state.sanXiuGiftRewardsGranted,
            seedState: state,
            syncToWatch: false
        )
        applySanXiuGiftRewardsIfNeeded(syncToWatch: false)
    }

    private func loadProducts() async {
        do {
            let products = try await Product.products(for: allProductIDs)
            await MainActor.run {
                self.productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
            }
        } catch {
            print("加载内购商品失败:", error)
        }
    }

    private func refreshPurchasedStatus() async {
        var hasLifetime = false
        var detectedSubscriptionTier: SubscriptionTier = .none
        var hasLegacyLifetime = currentEntitlementState().legacyLifetimeUser
        var hasSanXiuGift = currentEntitlementState().sanXiuGiftPurchased
        var sanXiuGiftPurchaseDate = Self.parseISODate(currentEntitlementState().sanXiuGiftPurchasedAt)

        for await result in Transaction.currentEntitlements {
            do {
                let transaction = try verify(result)
                if transaction.productID == lifetimeProductID {
                    hasLifetime = true
                    hasLegacyLifetime = true
                    continue
                }

                if transaction.productID == sanXiuGiftProductID {
                    hasSanXiuGift = true
                    let purchaseDate = transaction.purchaseDate
                    if purchaseDate > (sanXiuGiftPurchaseDate ?? .distantPast) {
                        sanXiuGiftPurchaseDate = purchaseDate
                    }
                    continue
                }

                if let tier = subscriptionTier(for: transaction.productID) {
                    detectedSubscriptionTier = strongestTier(between: detectedSubscriptionTier, and: tier)
                }
            } catch {
                print("验证交易失败:", error)
            }
        }

        let stateBeforeApply = currentEntitlementState()
        let sanXiuGiftAdFreeUntil = sanXiuGiftPurchaseDate.map {
            Calendar.current.date(byAdding: .day, value: GameConfig.IAP.sanXiuGiftAdFreeDays, to: $0)
        } ?? Self.parseISODate(stateBeforeApply.sanXiuGiftAdFreeUntil)

        applyEntitlementState(
            lifetimeUnlocked: hasLifetime,
            subscriptionTier: detectedSubscriptionTier,
            subscriptionActive: detectedSubscriptionTier != .none,
            legacyLifetimeUser: hasLegacyLifetime,
            sanXiuGiftPurchased: hasSanXiuGift,
            sanXiuGiftPurchasedAt: sanXiuGiftPurchaseDate,
            sanXiuGiftAdFreeUntil: sanXiuGiftAdFreeUntil,
            sanXiuGiftRewardsGranted: stateBeforeApply.sanXiuGiftRewardsGranted,
            syncToWatch: true
        )

        applySanXiuGiftRewardsIfNeeded(syncToWatch: true)
    }

    private func handlePurchaseResult(
        _ result: Product.PurchaseResult,
        expectedTier: SubscriptionTier,
        purchasedProduct: Product
    ) async -> Bool {
        switch result {
        case .success(let verificationResult):
            do {
                let transaction = try verify(verificationResult)

                let purchasedTier = transaction.productID == lifetimeProductID
                    ? SubscriptionTier.legacyLifetime
                    : subscriptionTier(for: transaction.productID) ?? expectedTier

                let becameLegacy = purchasedTier == .legacyLifetime || currentEntitlementState().legacyLifetimeUser
                applyEntitlementState(
                    lifetimeUnlocked: purchasedTier == .legacyLifetime || lifetimeUnlocked,
                    subscriptionTier: purchasedTier == .legacyLifetime ? subscriptionTier : purchasedTier,
                    subscriptionActive: purchasedTier == .monthly || purchasedTier == .yearly,
                    legacyLifetimeUser: becameLegacy,
                    syncToWatch: true
                )

                AnalyticsTracker.shared.reportPayment(money: purchasedProduct.displayPrice)
                await transaction.finish()
                return true
            } catch {
                print("验证购买失败:", error)
                return false
            }
        case .userCancelled, .pending:
            return false
        @unknown default:
            return false
        }
    }

    private func handleSanXiuGiftPurchaseResult(
        _ result: Product.PurchaseResult,
        purchasedProduct: Product
    ) async -> Bool {
        switch result {
        case .success(let verificationResult):
            do {
                let transaction = try verify(verificationResult)
                let purchaseDate = transaction.purchaseDate
                let adFreeUntil = Calendar.current.date(
                    byAdding: .day,
                    value: GameConfig.IAP.sanXiuGiftAdFreeDays,
                    to: purchaseDate
                )

                let current = currentEntitlementState()
                applyEntitlementState(
                    lifetimeUnlocked: lifetimeUnlocked,
                    subscriptionTier: subscriptionTier,
                    subscriptionActive: subscriptionActive,
                    legacyLifetimeUser: current.legacyLifetimeUser,
                    sanXiuGiftPurchased: true,
                    sanXiuGiftPurchasedAt: purchaseDate,
                    sanXiuGiftAdFreeUntil: adFreeUntil,
                    sanXiuGiftRewardsGranted: current.sanXiuGiftRewardsGranted,
                    syncToWatch: true
                )
                applySanXiuGiftRewardsIfNeeded(syncToWatch: true)

                AnalyticsTracker.shared.reportPayment(money: purchasedProduct.displayPrice)
                await transaction.finish()
                return true
            } catch {
                print("验证散修礼包购买失败:", error)
                return false
            }
        case .userCancelled, .pending:
            return false
        @unknown default:
            return false
        }
    }

    private func applySanXiuGiftRewardsIfNeeded(syncToWatch: Bool) {
        guard sanXiuGiftPurchased else { return }
        guard !sanXiuGiftRewardsGranted else { return }
        guard PhoneSyncManager.shared.cultivationState.applySanXiuGiftRewardsIfNeeded() else { return }

        applyEntitlementState(
            lifetimeUnlocked: lifetimeUnlocked,
            subscriptionTier: subscriptionTier,
            subscriptionActive: subscriptionActive,
            legacyLifetimeUser: currentEntitlementState().legacyLifetimeUser,
            sanXiuGiftPurchased: true,
            sanXiuGiftPurchasedAt: sanXiuGiftPurchasedAt,
            sanXiuGiftAdFreeUntil: sanXiuGiftAdFreeUntil,
            sanXiuGiftRewardsGranted: true,
            syncToWatch: syncToWatch
        )
    }

    private func verify(_ result: VerificationResult<Transaction>) throws -> Transaction {
        switch result {
        case .unverified:
            throw NSError(domain: "MembershipManager", code: -1, userInfo: [NSLocalizedDescriptionKey: L.text("iap.verify_failed")])
        case .verified(let transaction):
            return transaction
        }
    }

    private func selectedProduct(for tier: SubscriptionTier) -> Product? {
        switch tier {
        case .monthly:
            if isLegacyUser, let product = productsByID[monthlyLegacyDiscountProductID] {
                return product
            }
            return productsByID[monthlyProductID]
        case .yearly:
            if isLegacyUser, let product = productsByID[yearlyLegacyDiscountProductID] {
                return product
            }
            return productsByID[yearlyProductID]
        case .legacyLifetime:
            return productsByID[lifetimeProductID]
        case .none:
            return nil
        }
    }

    private func subscriptionTier(for productID: String) -> SubscriptionTier? {
        switch productID {
        case monthlyProductID, monthlyLegacyDiscountProductID:
            return .monthly
        case yearlyProductID, yearlyLegacyDiscountProductID:
            return .yearly
        default:
            return nil
        }
    }

    private func strongestTier(between lhs: SubscriptionTier, and rhs: SubscriptionTier) -> SubscriptionTier {
        let rank: [SubscriptionTier: Int] = [
            .none: 0,
            .monthly: 1,
            .yearly: 2,
            .legacyLifetime: 3
        ]
        return (rank[lhs] ?? 0) >= (rank[rhs] ?? 0) ? lhs : rhs
    }

    private var allProductIDs: [String] {
        [
            lifetimeProductID,
            monthlyProductID,
            monthlyLegacyDiscountProductID,
            yearlyProductID,
            yearlyLegacyDiscountProductID,
            sanXiuGiftProductID
        ]
    }

    private func applyEntitlementState(
        lifetimeUnlocked: Bool,
        subscriptionTier: SubscriptionTier,
        subscriptionActive: Bool,
        legacyLifetimeUser: Bool,
        sanXiuGiftPurchased: Bool? = nil,
        sanXiuGiftPurchasedAt: Date? = nil,
        sanXiuGiftAdFreeUntil: Date? = nil,
        sanXiuGiftRewardsGranted: Bool? = nil,
        seedState: EntitlementStateV2? = nil,
        syncToWatch: Bool
    ) {
        let current = currentEntitlementState()
        let effectiveUnlocked = lifetimeUnlocked || subscriptionActive || legacyLifetimeUser
        let tier = subscriptionActive ? subscriptionTier : .none
        let resolvedSanXiuGiftPurchased = sanXiuGiftPurchased ?? current.sanXiuGiftPurchased
        let resolvedSanXiuGiftPurchasedAt = sanXiuGiftPurchasedAt ?? Self.parseISODate(current.sanXiuGiftPurchasedAt)
        let resolvedSanXiuGiftAdFreeUntil = sanXiuGiftAdFreeUntil ?? Self.parseISODate(current.sanXiuGiftAdFreeUntil)
        let resolvedSanXiuGiftRewardsGranted = sanXiuGiftRewardsGranted ?? current.sanXiuGiftRewardsGranted
        let nextState = resolvedEntitlementState(
            lifetimeUnlocked: lifetimeUnlocked,
            subscriptionTier: tier,
            subscriptionActive: subscriptionActive,
            legacyLifetimeUserOverride: legacyLifetimeUser,
            sanXiuGiftPurchased: resolvedSanXiuGiftPurchased,
            sanXiuGiftPurchasedAt: resolvedSanXiuGiftPurchasedAt,
            sanXiuGiftAdFreeUntil: resolvedSanXiuGiftAdFreeUntil,
            sanXiuGiftRewardsGranted: resolvedSanXiuGiftRewardsGranted,
            seedState: seedState
        )

        let didChange =
            self.lifetimeUnlocked != lifetimeUnlocked ||
            self.subscriptionTier != tier ||
            self.subscriptionActive != subscriptionActive ||
            self.isPremiumUnlocked != effectiveUnlocked ||
            self.sanXiuGiftPurchased != resolvedSanXiuGiftPurchased ||
            self.sanXiuGiftPurchasedAt != resolvedSanXiuGiftPurchasedAt ||
            self.sanXiuGiftAdFreeUntil != resolvedSanXiuGiftAdFreeUntil ||
            self.sanXiuGiftRewardsGranted != resolvedSanXiuGiftRewardsGranted ||
            self.activeTitle != nextState.activeTitle ||
            Set(self.ownedTitles) != Set(nextState.ownedTitles) ||
            current.legacyLifetimeUser != nextState.legacyLifetimeUser ||
            current.sanXiuGiftPurchased != nextState.sanXiuGiftPurchased ||
            current.sanXiuGiftPurchasedAt != nextState.sanXiuGiftPurchasedAt ||
            current.sanXiuGiftAdFreeUntil != nextState.sanXiuGiftAdFreeUntil ||
            current.sanXiuGiftRewardsGranted != nextState.sanXiuGiftRewardsGranted

        guard didChange else { return }

        self.lifetimeUnlocked = lifetimeUnlocked
        self.subscriptionTier = tier
        self.subscriptionActive = subscriptionActive
        self.isPremiumUnlocked = effectiveUnlocked
        self.sanXiuGiftPurchased = resolvedSanXiuGiftPurchased
        self.sanXiuGiftPurchasedAt = resolvedSanXiuGiftPurchasedAt
        self.sanXiuGiftAdFreeUntil = resolvedSanXiuGiftAdFreeUntil
        self.sanXiuGiftRewardsGranted = resolvedSanXiuGiftRewardsGranted
        self.ownedTitles = nextState.ownedTitles
        self.activeTitle = nextState.activeTitle

        UserDefaults.standard.set(effectiveUnlocked, forKey: entitlementKey)
        CultivationStorage.shared.saveEntitlementStateV2(nextState)

        PhoneSyncManager.shared.cultivationState.handleMembershipEntitlementChanged()
        if effectiveUnlocked {
            PhoneSyncManager.shared.cultivationState.resumeBlockedPhoneBreakthroughIfNeeded()
        }

        if syncToWatch {
            PhoneSyncManager.shared.syncMembership(unlocked: effectiveUnlocked)
        }
    }

    private func currentEntitlementState() -> EntitlementStateV2 {
        CultivationStorage.shared.loadEntitlementStateV2() ?? .empty
    }

    private func resolvedEntitlementState(
        lifetimeUnlocked: Bool,
        subscriptionTier: SubscriptionTier,
        subscriptionActive: Bool,
        legacyLifetimeUserOverride: Bool? = nil,
        sanXiuGiftPurchased: Bool,
        sanXiuGiftPurchasedAt: Date?,
        sanXiuGiftAdFreeUntil: Date?,
        sanXiuGiftRewardsGranted: Bool,
        seedState: EntitlementStateV2? = nil
    ) -> EntitlementStateV2 {
        var state = seedState ?? currentEntitlementState()
        let legacyLifetimeUser = (legacyLifetimeUserOverride ?? state.legacyLifetimeUser) || lifetimeUnlocked

        state.legacyLifetimeUser = legacyLifetimeUser
        state.lifetimeUnlocked = lifetimeUnlocked
        state.subscriptionTier = subscriptionActive ? subscriptionTier : .none
        state.subscriptionActive = subscriptionActive
        state.sanXiuGiftPurchased = sanXiuGiftPurchased
        state.sanXiuGiftPurchasedAt = Self.isoString(from: sanXiuGiftPurchasedAt)
        state.sanXiuGiftAdFreeUntil = Self.isoString(from: sanXiuGiftAdFreeUntil)
        state.sanXiuGiftRewardsGranted = sanXiuGiftRewardsGranted

        var ownedTitles = Set(state.ownedTitles)
        if legacyLifetimeUser {
            ownedTitles.insert(.yuanShiZhenRen)
        } else {
            ownedTitles.remove(.yuanShiZhenRen)
        }
        if subscriptionActive {
            ownedTitles.insert(.dongTianZhenRen)
        } else {
            ownedTitles.remove(.dongTianZhenRen)
        }
        if sanXiuGiftPurchased {
            ownedTitles.insert(.sanXiu)
        } else {
            ownedTitles.remove(.sanXiu)
        }
        state.ownedTitles = Self.orderedTitles(from: ownedTitles)

        if let preferredTitle = state.activeTitle, ownedTitles.contains(preferredTitle) {
            state.activeTitle = preferredTitle
        } else {
            state.activeTitle = nil
        }

        state.updatedAt = Self.isoFormatter.string(from: Date())
        return state
    }

    private func persistEntitlementState(legacyLifetimeUserOverride: Bool? = nil) {
        let state = resolvedEntitlementState(
            lifetimeUnlocked: lifetimeUnlocked,
            subscriptionTier: subscriptionTier,
            subscriptionActive: subscriptionActive,
            legacyLifetimeUserOverride: legacyLifetimeUserOverride,
            sanXiuGiftPurchased: sanXiuGiftPurchased,
            sanXiuGiftPurchasedAt: sanXiuGiftPurchasedAt,
            sanXiuGiftAdFreeUntil: sanXiuGiftAdFreeUntil,
            sanXiuGiftRewardsGranted: sanXiuGiftRewardsGranted
        )
        ownedTitles = state.ownedTitles
        activeTitle = state.activeTitle
        CultivationStorage.shared.saveEntitlementStateV2(state)
    }

    private static func parseISODate(_ value: String?) -> Date? {
        guard let value, !value.isEmpty else { return nil }
        if let isoDate = isoFormatter.date(from: value) {
            return isoDate
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = TimeZone.current
        return formatter.date(from: value)
    }

    private static func isoString(from date: Date?) -> String? {
        guard let date else { return nil }
        return isoFormatter.string(from: date)
    }

    private static func orderedTitles(from titles: Set<TitleID>) -> [TitleID] {
        let known = titleDisplayOrder.filter { titles.contains($0) }
        let knownSet = Set(titleDisplayOrder)
        let others = titles.subtracting(knownSet).sorted { $0.rawValue < $1.rawValue }
        return known + others
    }
}
