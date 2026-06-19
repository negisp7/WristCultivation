//
//  MembershipPaywallView.swift
//  Cultivation
//
//  会员弹窗：解锁后续境界与渡劫体验
//

import SwiftUI

private enum PaywallLegalLinkType {
    case privacy
    case terms
    case subscription
}

struct MembershipPaywallView: View {
    @Binding var isPresented: Bool
    var onUnlocked: () -> Void = {}
    var onShowSanXiuGift: () -> Void = {}

    @State private var membership = MembershipManager.shared
    @State private var selectedPlan: PhoneMembershipPlan = .yearly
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

    private var selectedFeatures: [PhonePaywallBenefit] {
        switch selectedPlan {
        case .soldOut:
            return [
                PhonePaywallBenefit(icon: "🔓", text: L.text("paywall.legacy.feature1")),
                PhonePaywallBenefit(icon: "🚫", text: L.text("paywall.legacy.feature.ad_free")),
                PhonePaywallBenefit(icon: "💫", text: L.text("paywall.legacy.feature2")),
                PhonePaywallBenefit(icon: "⚡", text: L.text("paywall.legacy.feature3")),
                PhonePaywallBenefit(icon: "✨", text: L.text("paywall.legacy.feature4"))
            ]
        case .yearly, .monthly:
            if L.isChineseLanguage {
                return [
                    PhonePaywallBenefit(icon: "🚫", text: L.text("paywall.feature.ad_free")),
                    PhonePaywallBenefit(icon: "🧪", text: L.text("paywall.feature.daily_refine_pills")),
                    PhonePaywallBenefit(icon: "🔓", text: L.text("paywall.feature1")),
                    PhonePaywallBenefit(icon: "⚡", text: L.text("paywall.feature2")),
                    PhonePaywallBenefit(icon: "✨", text: L.text("paywall.feature3")),
                    PhonePaywallBenefit(icon: "🎬", text: L.text("paywall.feature4")),
                    PhonePaywallBenefit(icon: "💫", text: L.text("paywall.feature5"))
                ]
            }

            return [
                PhonePaywallBenefit(icon: "🔓", text: L.text("paywall.feature1")),
                PhonePaywallBenefit(icon: "⚡", text: L.text("paywall.feature2")),
                PhonePaywallBenefit(icon: "✨", text: L.text("paywall.feature3")),
                PhonePaywallBenefit(icon: "🎬", text: L.text("paywall.feature4")),
                PhonePaywallBenefit(icon: "💫", text: L.text("paywall.feature5"))
            ]
        }
    }

    private var legalLinks: [PhonePaywallLink] {
        [
            PhonePaywallLink(title: L.text("paywall.link.privacy"), urlString: paywallLegalURL(for: .privacy)),
            PhonePaywallLink(title: L.text("paywall.link.terms"), urlString: paywallLegalURL(for: .terms)),
            PhonePaywallLink(title: L.text("paywall.link.subscription"), urlString: paywallLegalURL(for: .subscription))
        ]
    }

    private func paywallLegalURL(for link: PaywallLegalLinkType) -> String {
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
        GeometryReader { proxy in
            let horizontalPadding: CGFloat = 16
            let cardWidth = min(proxy.size.width - horizontalPadding * 2, 360)
            let cardHeight = min(proxy.size.height - 32, 720)

            ZStack {
                Color.black.opacity(0.82)
                    .ignoresSafeArea()
                    .onTapGesture {
                        isPresented = false
                    }

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 0) {
                        headerSection
                        featureSection
                        planSection
                        footerSection
                    }
                    .frame(width: cardWidth, alignment: .top)
                }
                .frame(width: cardWidth)
                .frame(maxHeight: cardHeight)
                .background(cardBackground)
                .overlay(closeButton, alignment: .topTrailing)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
        }
        .onAppear(perform: syncSelectedPlanWithMembership)
        .onChange(of: membership.subscriptionTier) { _, _ in
            syncSelectedPlanWithMembership()
        }
    }

    private var headerSection: some View {
        VStack(spacing: 8) {
            Text(selectedPlan.title)
                .font(.system(size: 24, weight: .bold, design: .serif))
                .foregroundColor(.white)

            Text(L.text("paywall.subtitle"))
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white.opacity(0.72))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
        }
        .padding(.top, 16)
    }

    private var featureSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(selectedDescription)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.68))

            VStack(alignment: .leading, spacing: 6) {
                ForEach(selectedFeatures, id: \.self) { feature in
                    paywallFeatureRow(feature)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(0.78))
        )
        .padding(.horizontal, 20)
        .padding(.top, 14)
    }

    private var legalLinkSection: some View {
        VStack(spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    ForEach(legalLinks, id: \.self) { link in
                        paywallLinkButton(link)
                    }
                }

                VStack(spacing: 8) {
                    ForEach(legalLinks, id: \.self) { link in
                        paywallLinkButton(link)
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }

    private var subscriptionNoticeSection: some View {
        Text(L.text("paywall.subscription.notice"))
            .font(.system(size: 10))
            .foregroundColor(.white.opacity(0.5))
            .lineSpacing(2)
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 12)
    }

    private var footerSection: some View {
        VStack(spacing: 0) {
            Divider()
                .overlay(Color.white.opacity(0.08))
                .padding(.horizontal, 18)

            actionSection
            legalLinkSection
            subscriptionNoticeSection
        }
    }

    @ViewBuilder
    private var sanXiuEntrySection: some View {
        if L.isChineseLanguage {
            Button {
                guard !membership.sanXiuGiftPurchased else { return }
                onShowSanXiuGift()
            } label: {
                Text(
                    membership.sanXiuGiftPurchased
                    ? L.text("paywall.sanxiu.entry.purchased")
                    : L.text("paywall.sanxiu.entry")
                )
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(
                    membership.sanXiuGiftPurchased
                    ? .white.opacity(0.42)
                    : Color(hex: "#7DD3FC")
                )
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 20)
                .padding(.bottom, 14)
            }
            .buttonStyle(.plain)
            .disabled(membership.sanXiuGiftPurchased)
        }
    }

    private var planSection: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(PhoneMembershipPlan.allCases, id: \.self) { plan in
                    PhoneMembershipPlanCard(
                        plan: plan,
                        isSelected: selectedPlan == plan
                    )
                    .onTapGesture {
                        statusMessage = nil
                        selectedPlan = plan
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 4)
        }
        .padding(.top, 14)
    }

    private var actionSection: some View {
        VStack(spacing: 10) {
            Button {
                handlePrimaryAction()
            } label: {
                Text(primaryButtonTitle)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(primaryButtonDisabled ? .white.opacity(0.52) : .black)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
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
            }
            .buttonStyle(.plain)
            .disabled(primaryButtonDisabled)
            .padding(.horizontal, 26)

            Text(L.text("paywall.restore_hint"))
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.52))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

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
                    .foregroundColor(.white.opacity(0.72))
                    .underline()
            }
            .buttonStyle(.plain)

            sanXiuEntrySection

            if isRestoring {
                ProgressView()
                    .tint(Color(hex: "#93C5FD"))
                    .padding(.top, 2)
            }

                if isPurchasing {
                    ProgressView()
                        .tint(Color(hex: "#93C5FD"))
                        .padding(.top, 2)
                }

                if let statusMessage {
                    Text(statusMessage)
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.84))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 22)
            }

            Spacer(minLength: 0)
                .frame(height: 12)
        }
        .padding(.top, 14)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 18/255, green: 22/255, blue: 30/255),
                        Color(red: 5/255, green: 7/255, blue: 12/255)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white.opacity(0.06), lineWidth: 0.8)
            )
            .shadow(color: Color(hex: "#60A5FA").opacity(0.22), radius: 24, x: 0, y: 18)
    }

    private var closeButton: some View {
        Button {
            isPresented = false
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white.opacity(0.72))
                .frame(width: 28, height: 28)
                .background(Color.black.opacity(0.52))
                .clipShape(Circle())
        }
        .padding(10)
    }

    @ViewBuilder
    private func paywallFeatureRow(_ feature: PhonePaywallBenefit) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Text(feature.icon)
                .font(.system(size: 21))
                .frame(width: 28, height: 24, alignment: .center)

            Text(feature.text)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.88))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func paywallLinkButton(_ link: PhonePaywallLink) -> some View {
        if let url = URL(string: link.urlString) {
            Link(destination: url) {
                Text(link.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Color(hex: "#93C5FD"))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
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
        statusMessage = nil
        switch selectedPlan {
        case .yearly, .monthly:
            guard let tier = selectedPlan.subscriptionTier else { return }
            guard !isCurrentSubscriptionPlan(selectedPlan) else {
                statusMessage = currentPlanTitle(for: selectedPlan)
                return
            }
            guard !isPurchasing else { return }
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

    private func isCurrentSubscriptionPlan(_ plan: PhoneMembershipPlan) -> Bool {
        guard membership.subscriptionActive else { return false }
        return membership.subscriptionTier == plan.subscriptionTier
    }

    private func transitionTitle(for plan: PhoneMembershipPlan) -> String? {
        guard membership.subscriptionActive else { return nil }
        switch (membership.subscriptionTier, plan) {
        case (.monthly, .yearly):
            return L.choose(zh: "升级为年卡", zhHant: "升級為年卡", ja: "年額プランにアップグレード", en: "Upgrade to Yearly")
        case (.yearly, .monthly):
            return L.choose(zh: "降级为月卡", zhHant: "降級為月卡", ja: "月額プランにダウングレード", en: "Downgrade to Monthly")
        default:
            return nil
        }
    }

    private func currentPlanTitle(for plan: PhoneMembershipPlan) -> String {
        switch plan {
        case .monthly:
            return L.choose(zh: "当前已开通月卡", zhHant: "當前已開通月卡", ja: "月額プランを利用中", en: "Monthly Active")
        case .yearly:
            return L.choose(zh: "当前已开通年卡", zhHant: "當前已開通年卡", ja: "年額プランを利用中", en: "Yearly Active")
        case .soldOut:
            return L.text("paywall.primary.sold_out")
        }
    }
}

private enum PhoneMembershipPlan: CaseIterable {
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

    @MainActor
    func priceText(using membership: MembershipManager) -> String {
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

private struct PhoneMembershipPlanCard: View {
    let plan: PhoneMembershipPlan
    let isSelected: Bool
    @State private var membership = MembershipManager.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                if let badge = statusBadge {
                    Text(badge)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(statusBadgeUsesAccentFill ? .black : .white.opacity(0.82))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .fill(statusBadgeUsesAccentFill ? plan.accent : plan.accent.opacity(0.24))
                        )
                }
                Spacer()
            }

            Spacer(minLength: 0)

            Text(plan.title)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)

            Text(plan.priceText(using: membership))
                .font(.system(size: 16, weight: .heavy))
                .foregroundColor(plan.isUnavailable ? .white.opacity(0.55) : plan.accent)

            Text(plan.caption)
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)
                .lineLimit(3)
        }
        .padding(16)
        .frame(width: 168, height: 176, alignment: .topLeading)
        .background(backgroundView)
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(borderColor, lineWidth: isSelected ? 1.6 : 1)
        )
        .opacity(plan.isUnavailable ? 0.84 : 1.0)
    }

    private var backgroundView: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(
                LinearGradient(
                    colors: isSelected
                    ? [Color(hex: "#0F2747"), Color(hex: "#111827")]
                    : [Color.white.opacity(0.08), Color.white.opacity(0.04)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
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
            return L.choose(zh: "升级", zhHant: "升級", ja: "アップグレード", en: "Upgrade")
        case (.yearly, .monthly) where membership.subscriptionActive:
            return L.choose(zh: "降级", zhHant: "降級", ja: "ダウングレード", en: "Downgrade")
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

private struct PhonePaywallBenefit: Hashable {
    let icon: String
    let text: String
}

private struct PhonePaywallLink: Hashable {
    let title: String
    let urlString: String
}
