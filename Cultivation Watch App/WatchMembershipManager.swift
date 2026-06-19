//
//  WatchMembershipManager.swift
//  Cultivation Watch App
//
//  手表端订阅与终身权益管理
//

import Foundation
import StoreKit
import Observation

extension Notification.Name {
    static let watchMembershipUnlockedChanged = Notification.Name("watchMembershipUnlockedChanged")
}

@MainActor
@Observable
final class WatchMembershipManager {
    static let shared = WatchMembershipManager()
    private static let titleDisplayOrder: [TitleID] = [.yuanShiZhenRen, .dongTianZhenRen, .sanXiu]

    private(set) var isPremiumUnlocked: Bool
    private(set) var lifetimeUnlocked: Bool
    private(set) var subscriptionActive: Bool
    private(set) var subscriptionTier: SubscriptionTier
    private(set) var ownedTitles: [TitleID]
    private(set) var activeTitle: TitleID?

    private(set) var productsByID: [String: Product] = [:]

    private let entitlementKey = "premium_membership_unlocked"
    private let lifetimeProductID = "com.10m.cultivation.lifetime"
    private let monthlyProductID = "com.10m.Cultivation.monthly"
    private let monthlyLegacyDiscountProductID = "com.10m.Cultivation.monthly.vipdiscount"
    private let yearlyProductID = "com.10m.Cultivation.yearly"
    private let yearlyLegacyDiscountProductID = "com.10m.Cultivation.yearly.vipdiscount"

    private init() {
        let defaults = UserDefaults.standard
        let cachedState = PlayerStorage.shared.loadEntitlementStateV2() ?? .empty
        lifetimeUnlocked = cachedState.lifetimeUnlocked
        subscriptionActive = cachedState.subscriptionActive
        subscriptionTier = cachedState.subscriptionTier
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
        let state = PlayerStorage.shared.loadEntitlementStateV2() ?? .empty
        return state.legacyLifetimeUser || lifetimeUnlocked
    }

    var sanXiuGiftPurchased: Bool {
        let state = PlayerStorage.shared.loadEntitlementStateV2() ?? .empty
        return state.sanXiuGiftPurchased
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
            print("Watch 端购买会员失败:", error)
            return false
        }
    }

    func purchasePremium() async -> Bool {
        await purchase(for: .legacyLifetime)
    }

    func restorePurchases() async {
        do {
            try await AppStore.sync()
        } catch {
            print("Watch 端恢复购买同步失败:", error)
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
            syncToPhone: false
        )
    }

    func updateFromRemote(state: EntitlementStateV2) {
        applyEntitlementState(
            lifetimeUnlocked: state.lifetimeUnlocked,
            subscriptionTier: state.subscriptionTier,
            subscriptionActive: state.subscriptionActive,
            legacyLifetimeUser: state.legacyLifetimeUser,
            seedState: state,
            syncToPhone: false
        )
    }

    private func loadProducts() async {
        do {
            let products = try await Product.products(for: allProductIDs)
            self.productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
        } catch {
            print("Watch 端加载内购商品失败:", error)
        }
    }

    private func refreshPurchasedStatus() async {
        var hasLifetime = false
        var detectedSubscriptionTier: SubscriptionTier = .none
        var hasLegacyLifetime = currentEntitlementState().legacyLifetimeUser

        for await result in Transaction.currentEntitlements {
            do {
                let transaction = try verify(result)
                if transaction.productID == lifetimeProductID {
                    hasLifetime = true
                    hasLegacyLifetime = true
                    continue
                }

                if let tier = subscriptionTier(for: transaction.productID) {
                    detectedSubscriptionTier = strongestTier(between: detectedSubscriptionTier, and: tier)
                }
            } catch {
                print("Watch 端验证交易失败:", error)
            }
        }

        applyEntitlementState(
            lifetimeUnlocked: hasLifetime,
            subscriptionTier: detectedSubscriptionTier,
            subscriptionActive: detectedSubscriptionTier != .none,
            legacyLifetimeUser: hasLegacyLifetime,
            syncToPhone: true
        )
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
                    syncToPhone: true
                )

                WatchAnalyticsTracker.shared.reportPayment(money: purchasedProduct.displayPrice)
                await transaction.finish()
                return true
            } catch {
                print("Watch 端验证购买失败:", error)
                return false
            }
        case .userCancelled, .pending:
            return false
        @unknown default:
            return false
        }
    }

    private func verify(_ result: VerificationResult<Transaction>) throws -> Transaction {
        switch result {
        case .unverified:
            throw NSError(domain: "WatchMembershipManager", code: -1, userInfo: [NSLocalizedDescriptionKey: L.text("iap.verify_failed")])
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
            yearlyLegacyDiscountProductID
        ]
    }

    private func applyEntitlementState(
        lifetimeUnlocked: Bool,
        subscriptionTier: SubscriptionTier,
        subscriptionActive: Bool,
        legacyLifetimeUser: Bool,
        seedState: EntitlementStateV2? = nil,
        syncToPhone: Bool
    ) {
        let effectiveUnlocked = lifetimeUnlocked || subscriptionActive || legacyLifetimeUser
        let tier = subscriptionActive ? subscriptionTier : .none
        let nextState = resolvedEntitlementState(
            lifetimeUnlocked: lifetimeUnlocked,
            subscriptionTier: tier,
            subscriptionActive: subscriptionActive,
            legacyLifetimeUserOverride: legacyLifetimeUser,
            seedState: seedState
        )

        let didChange =
            self.lifetimeUnlocked != lifetimeUnlocked ||
            self.subscriptionTier != tier ||
            self.subscriptionActive != subscriptionActive ||
            self.isPremiumUnlocked != effectiveUnlocked ||
            self.activeTitle != nextState.activeTitle ||
            Set(self.ownedTitles) != Set(nextState.ownedTitles) ||
            currentEntitlementState().legacyLifetimeUser != nextState.legacyLifetimeUser

        guard didChange else { return }

        self.lifetimeUnlocked = lifetimeUnlocked
        self.subscriptionTier = tier
        self.subscriptionActive = subscriptionActive
        self.isPremiumUnlocked = effectiveUnlocked
        self.ownedTitles = nextState.ownedTitles
        self.activeTitle = nextState.activeTitle

        UserDefaults.standard.set(effectiveUnlocked, forKey: entitlementKey)
        PlayerStorage.shared.saveEntitlementStateV2(nextState)
        NotificationCenter.default.post(
            name: .watchMembershipUnlockedChanged,
            object: nil,
            userInfo: ["unlocked": effectiveUnlocked]
        )

        if syncToPhone {
            WatchSyncManager.shared.syncMembershipToPhone(effectiveUnlocked)
        }
    }

    private func currentEntitlementState() -> EntitlementStateV2 {
        PlayerStorage.shared.loadEntitlementStateV2() ?? .empty
    }

    private func resolvedEntitlementState(
        lifetimeUnlocked: Bool,
        subscriptionTier: SubscriptionTier,
        subscriptionActive: Bool,
        legacyLifetimeUserOverride: Bool? = nil,
        seedState: EntitlementStateV2? = nil
    ) -> EntitlementStateV2 {
        var state = seedState ?? currentEntitlementState()
        let legacyLifetimeUser = (legacyLifetimeUserOverride ?? state.legacyLifetimeUser) || lifetimeUnlocked

        state.legacyLifetimeUser = legacyLifetimeUser
        state.lifetimeUnlocked = lifetimeUnlocked
        state.subscriptionTier = subscriptionActive ? subscriptionTier : .none
        state.subscriptionActive = subscriptionActive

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
        if state.sanXiuGiftPurchased {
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

        state.updatedAt = ISO8601DateFormatter().string(from: Date())
        return state
    }

    private func persistEntitlementState(legacyLifetimeUserOverride: Bool? = nil) {
        let state = resolvedEntitlementState(
            lifetimeUnlocked: lifetimeUnlocked,
            subscriptionTier: subscriptionTier,
            subscriptionActive: subscriptionActive,
            legacyLifetimeUserOverride: legacyLifetimeUserOverride
        )
        ownedTitles = state.ownedTitles
        activeTitle = state.activeTitle
        PlayerStorage.shared.saveEntitlementStateV2(state)
    }

    private static func orderedTitles(from titles: Set<TitleID>) -> [TitleID] {
        let knownTitles = titleDisplayOrder.filter { titles.contains($0) }
        let knownSet = Set(titleDisplayOrder)
        let otherTitles = titles.subtracting(knownSet).sorted { $0.rawValue < $1.rawValue }
        return knownTitles + otherTitles
    }
}
