//
//  WatchMembershipPaywallView.swift
//  Cultivation Watch App
//
//  手表端会员弹窗：解锁后续境界与渡劫体验
//

import SwiftUI

private enum WatchPaywallLegalLinkType {
    case privacy
    case terms
    case subscription
}

struct WatchMembershipPaywallView: View {
    @Binding var isPresented: Bool
    var onUnlocked: () -> Void = {}

    @State private var membership = WatchMembershipManager.shared
    @State private var selectedPlan: WatchMembershipPlan = .yearly
    @State private var isPurchasing = false
    @State private var isRestoring = false
    @State private var statusMessage: String?

    private var primaryButtonTitle: String {
        switch selectedPlan {
        case .yearly, .monthly:
            if isCurrentSubscriptionPlan(selectedPlan) {
                return currentPlanTitle(for: selectedPlan)
            }
            if let transitionTitle = transitionTitle(for: selectedPlan) {
                return transitionTitle
            }
            return L.format("paywall.primary.start", selectedPlan.priceText(using: membership))
        case .soldOut:
            return L.text("paywall.primary.sold_out")
        }
    }

    private var primaryButtonDisabled: Bool {
        selectedPlan == .soldOut || isRestoring || isPurchasing || isCurrentSubscriptionPlan(selectedPlan)
    }

    private var selectedDescription: String {
        switch selectedPlan {
        case .soldOut:
            return L.text("paywall.legacy.desc")
        case .yearly, .monthly:
            return L.text("paywall.desc")
        }
    }

    private var selectedFeatures: [String] {
        switch selectedPlan {
        case .soldOut:
            return [
                L.text("paywall.legacy.feature1"),
                L.text("paywall.legacy.feature.ad_free"),
                L.text("paywall.legacy.feature2"),
                L.text("paywall.legacy.feature3"),
                L.text("paywall.legacy.feature4")
            ]
        case .yearly, .monthly:
            return [
                L.text("paywall.feature1"),
                L.text("paywall.feature2"),
                L.text("paywall.feature3"),
                L.text("paywall.feature4"),
                L.text("paywall.feature5")
            ]
        }
    }

    private var featureIcons: [String] {
        switch selectedPlan {
        case .soldOut:
            return ["🔓", "🚫", "💫", "⚡", "✨"]
        case .yearly, .monthly:
            return ["🔓", "⚡", "✨", "🎬", "💫"]
        }
    }

    private var legalLinks: [WatchPaywallLink] {
        [
            WatchPaywallLink(title: L.text("paywall.link.privacy"), urlString: paywallLegalURL(for: .privacy)),
            WatchPaywallLink(title: L.text("paywall.link.terms"), urlString: paywallLegalURL(for: .terms)),
            WatchPaywallLink(title: L.text("paywall.link.subscription"), urlString: paywallLegalURL(for: .subscription))
        ]
    }

    private func paywallLegalURL(for link: WatchPaywallLegalLinkType) -> String {
        let code = Locale.preferredLanguages.first?.lowercased() ?? "en"
        let useChineseLink =
            code.hasPrefix("zh-hans")
            || code.hasPrefix("zh-cn")
            || code.hasPrefix("zh-sg")
            || code.hasPrefix("zh-hant")
            || code.hasPrefix("zh-tw")
            || code.hasPrefix("zh-hk")
            || code.hasPrefix("zh-mo")

        if useChineseLink {
            switch link {
            case .privacy:
                return "https://10m.com.cn/doc/browser/Privacy_Policy.html"
            case .terms:
                return "https://10m.com.cn/doc/browser/User_Agreement.html"
            case .subscription:
                return "https://10m.com.cn/doc/dance/Subscription_Terms.html"
            }
        }

        switch link {
        case .privacy:
            return "https://10m.com.cn/doc/browser/Privacy_Policy_en.html"
        case .terms:
            return "https://10m.com.cn/doc/browser/Terms_of_Services_en.html"
        case .subscription:
            return "https://10m.com.cn/doc/dance/Subscription_Terms_en.html"
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(
                colors: [
                    Color.black.opacity(0.98),
                    Color(red: 12/255, green: 18/255, blue: 30/255)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 12) {
                    headerSection
                    featureSection
                    planSection
                    actionSection
                    legalLinkSection
                    subscriptionNoticeSection
                }
                .padding(.horizontal, 8)
                .padding(.top, 30)
                .padding(.bottom, 8)
            }
            .ignoresSafeArea(edges: .top)

            VStack {
                HStack {
                    Button {
                        isPresented = false
                    } label: {
                        ZStack {
                            Circle()
                                .fill(Color.white.opacity(0.14))
                                .overlay(
                                    Circle()
                                        .stroke(Color.white.opacity(0.32), lineWidth: 1)
                                )

                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white.opacity(0.85))
                        }
                        .frame(width: 30, height: 30)
                        .padding(.top, 22)
                        .padding(.leading, 8)
                        .padding(.trailing, 18)
                        .padding(.bottom, 18)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 4)
                .padding(.top, 4)
                .ignoresSafeArea()

                Spacer()
            }
        }
        .onAppear(perform: syncSelectedPlanWithMembership)
        .onChange(of: membership.subscriptionTier) { _, _ in
            syncSelectedPlanWithMembership()
        }
    }

    private var headerSection: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            gradient: Gradient(colors: [Color(hex: "#60A5FA").opacity(0.42), .clear]),
                            center: .center,
                            startRadius: 0,
                            endRadius: 50
                        )
                    )
                    .frame(width: 76, height: 76)

                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(Color(hex: "#BFDBFE"))
            }

            Text(selectedPlan.title)
                .font(.system(size: 21, weight: .bold, design: .serif))
                .foregroundColor(.white)

            Text(L.text("paywall.subtitle"))
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.82))
                .multilineTextAlignment(.center)
        }
    }

    private var featureSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(selectedDescription)
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.62))

            ForEach(Array(selectedFeatures.enumerated()), id: \.offset) { index, feature in
                if index > 0 {
                    Divider().background(Color.white.opacity(0.12))
                }
                paywallFeatureRow(icon: featureIcons[index], text: feature)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(0.76))
        )
    }

    private var legalLinkSection: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                ForEach(legalLinks, id: \.self) { link in
                    paywallLinkButton(link)
                }
            }

            VStack(spacing: 6) {
                ForEach(legalLinks, id: \.self) { link in
                    paywallLinkButton(link)
                }
            }
        }
    }

    private var subscriptionNoticeSection: some View {
        Text(L.text("paywall.subscription.notice"))
            .font(.system(size: 9))
            .foregroundColor(.white.opacity(0.5))
            .lineSpacing(2)
            .padding(.horizontal, 4)
    }

    private var planSection: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(WatchMembershipPlan.allCases, id: \.self) { plan in
                    WatchMembershipPlanCard(plan: plan, isSelected: selectedPlan == plan)
                        .onTapGesture {
                            statusMessage = nil
                            selectedPlan = plan
                        }
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
    }

    private var actionSection: some View {
        VStack(spacing: 8) {
            Button {
                handlePrimaryAction()
            } label: {
                Text(primaryButtonTitle)
                    .font(.system(size: 15, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        Capsule()
                            .fill(
                                primaryButtonDisabled
                                ? AnyShapeStyle(Color.white.opacity(0.08))
                                : AnyShapeStyle(
                                    LinearGradient(
                                        colors: [Color(hex: "#93C5FD"), Color(hex: "#38BDF8")],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                            )
                    )
                    .foregroundColor(primaryButtonDisabled ? .white.opacity(0.46) : .black)
            }
            .buttonStyle(.plain)
            .disabled(primaryButtonDisabled)

            Text(L.text("paywall.restore_hint"))
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.58))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 4)

            Button {
                guard !isRestoring else { return }
                isRestoring = true
                statusMessage = nil
                Task {
                    await membership.restorePurchases()
                    isRestoring = false
                    if membership.isPremiumUnlocked {
                        onUnlocked()
                        isPresented = false
                    } else {
                        statusMessage = L.text("common.restore_not_found")
                    }
                }
            } label: {
                Text(L.text("common.restore_purchase"))
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.88))
                    .underline()
            }
            .buttonStyle(.plain)

            if isPurchasing {
                ProgressView()
                    .tint(Color(hex: "#93C5FD"))
                    .scaleEffect(0.82)
            }

            if isRestoring {
                ProgressView()
                    .tint(Color(hex: "#93C5FD"))
                    .scaleEffect(0.82)
            }

            if let statusMessage {
                Text(statusMessage)
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.86))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 6)
            }
        }
    }

    @ViewBuilder
    private func paywallFeatureRow(icon: String, text: String) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Text(icon)
                .font(.system(size: 16))
                .frame(width: 20, height: 18, alignment: .center)
            Text(text)
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.94))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func paywallLinkButton(_ link: WatchPaywallLink) -> some View {
        if let url = URL(string: link.urlString) {
            Link(destination: url) {
                Text(link.title)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(Color(hex: "#93C5FD"))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .background(
                        Capsule()
                            .fill(Color(hex: "#0F2747").opacity(0.72))
                    )
                    .overlay(
                        Capsule()
                            .stroke(Color(hex: "#60A5FA").opacity(0.6), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        }
    }

    private func handlePrimaryAction() {
        switch selectedPlan {
        case .yearly, .monthly:
            guard let tier = selectedPlan.subscriptionTier else { return }
            guard !isCurrentSubscriptionPlan(selectedPlan) else {
                statusMessage = currentPlanTitle(for: selectedPlan)
                return
            }
            guard !isPurchasing else { return }
            statusMessage = nil
            isPurchasing = true
            Task {
                let ok = await membership.purchase(for: tier)
                isPurchasing = false
                if ok || membership.isPremiumUnlocked {
                    onUnlocked()
                    isPresented = false
                } else {
                    statusMessage = L.text("common.purchase_failed")
                }
            }
        case .soldOut:
            statusMessage = L.text("paywall.primary.sold_out")
        }
    }

    private func syncSelectedPlanWithMembership() {
        guard membership.subscriptionActive else { return }
        switch membership.subscriptionTier {
        case .monthly:
            selectedPlan = .monthly
        case .yearly:
            selectedPlan = .yearly
        default:
            break
        }
    }

    private func isCurrentSubscriptionPlan(_ plan: WatchMembershipPlan) -> Bool {
        guard membership.subscriptionActive else { return false }
        return membership.subscriptionTier == plan.subscriptionTier
    }

    private func transitionTitle(for plan: WatchMembershipPlan) -> String? {
        guard membership.subscriptionActive else { return nil }
        switch (membership.subscriptionTier, plan) {
        case (.monthly, .yearly):
            return L.choose(zh: "升级为年卡", zhHant: "升級為年卡", ja: "年額へ変更", en: "Upgrade to Yearly")
        case (.yearly, .monthly):
            return L.choose(zh: "降级为月卡", zhHant: "降級為月卡", ja: "月額へ変更", en: "Downgrade to Monthly")
        default:
            return nil
        }
    }

    private func currentPlanTitle(for plan: WatchMembershipPlan) -> String {
        switch plan {
        case .monthly:
            return L.choose(zh: "当前已开通月卡", zhHant: "當前已開通月卡", ja: "月額利用中", en: "Monthly Active")
        case .yearly:
            return L.choose(zh: "当前已开通年卡", zhHant: "當前已開通年卡", ja: "年額利用中", en: "Yearly Active")
        case .soldOut:
            return L.text("paywall.primary.sold_out")
        }
    }
}

private enum WatchMembershipPlan: CaseIterable {
    case yearly
    case monthly
    case soldOut

    var title: String {
        switch self {
        case .yearly:
            return L.text("paywall.plan.yearly.title")
        case .monthly:
            return L.text("paywall.plan.monthly.title")
        case .soldOut:
            return L.text("paywall.plan.lifetime.title")
        }
    }

    var subscriptionTier: SubscriptionTier? {
        switch self {
        case .yearly:
            return .yearly
        case .monthly:
            return .monthly
        case .soldOut:
            return nil
        }
    }

    func priceText(using membership: WatchMembershipManager) -> String {
        switch self {
        case .yearly:
            return membership.displayPrice(for: .yearly)
        case .monthly:
            return membership.displayPrice(for: .monthly)
        case .soldOut:
            return L.text("paywall.plan.lifetime.price")
        }
    }

    var caption: String {
        switch self {
        case .yearly:
            return L.text("paywall.plan.yearly.caption")
        case .monthly:
            return L.text("paywall.plan.monthly.caption")
        case .soldOut:
            return L.text("paywall.plan.lifetime.caption")
        }
    }

    var badge: String? {
        switch self {
        case .yearly:
            return L.text("paywall.badge.recommended")
        case .soldOut:
            return L.text("paywall.badge.sold_out")
        case .monthly:
            return nil
        }
    }

    var accent: Color {
        switch self {
        case .yearly:
            return Color(hex: "#60A5FA")
        case .monthly:
            return Color(hex: "#38BDF8")
        case .soldOut:
            return Color(hex: "#94A3B8")
        }
    }

    var isUnavailable: Bool {
        self == .soldOut
    }
}

private struct WatchMembershipPlanCard: View {
    let plan: WatchMembershipPlan
    let isSelected: Bool
    @State private var membership = WatchMembershipManager.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                if let badge = statusBadge {
                    Text(badge)
                        .font(.system(size: 8, weight: .bold))
                        .foregroundColor(statusBadgeUsesAccentFill ? .black : .white.opacity(0.82))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(statusBadgeUsesAccentFill ? plan.accent : plan.accent.opacity(0.28))
                        )
                }
                Spacer()
            }

            Spacer(minLength: 0)

            Text(plan.title)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.white)

            Text(plan.priceText(using: membership))
                .font(.system(size: 12, weight: .heavy))
                .foregroundColor(plan.isUnavailable ? .white.opacity(0.55) : plan.accent)

            Text(plan.caption)
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)
                .lineLimit(3)
        }
        .padding(12)
        .frame(width: 124, height: 140, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: isSelected
                        ? [Color(hex: "#0F2747"), Color(hex: "#111827")]
                        : [Color.white.opacity(0.08), Color.white.opacity(0.04)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(borderColor, lineWidth: isSelected ? 1.4 : 1)
        )
        .opacity(plan.isUnavailable ? 0.84 : 1.0)
    }

    private var borderColor: Color {
        if plan.isUnavailable {
            return Color.white.opacity(0.08)
        }
        return isSelected ? plan.accent : Color.white.opacity(0.08)
    }

    private var statusBadge: String? {
        if membership.subscriptionActive, membership.subscriptionTier == plan.subscriptionTier {
            return L.choose(zh: "当前", zhHant: "當前", ja: "利用中", en: "Active")
        }

        switch (membership.subscriptionTier, plan) {
        case (.monthly, .yearly) where membership.subscriptionActive:
            return L.choose(zh: "升级", zhHant: "升級", ja: "変更", en: "Upgrade")
        case (.yearly, .monthly) where membership.subscriptionActive:
            return L.choose(zh: "降级", zhHant: "降級", ja: "変更", en: "Downgrade")
        default:
            return plan.badge
        }
    }

    private var statusBadgeUsesAccentFill: Bool {
        if membership.subscriptionActive, membership.subscriptionTier == plan.subscriptionTier {
            return false
        }
        switch (membership.subscriptionTier, plan) {
        case (.monthly, .yearly) where membership.subscriptionActive:
            return true
        case (.yearly, .monthly) where membership.subscriptionActive:
            return false
        default:
            return !plan.isUnavailable
        }
    }
}

private struct WatchPaywallLink: Hashable {
    let title: String
    let urlString: String
}
