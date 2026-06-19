//
//  StatsGridView.swift
//  Cultivation
//
//  Created by Anting Li on 2026/1/12.
//

import SwiftUI
import WatchConnectivity

struct StatsGridView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(CultivationState.self) private var state
    @State var healthManager = HealthDataManager.shared
    @State private var toastText: String?
    @State private var isWatchAvailable: Bool = false
    @State private var isWatchAppInstalled: Bool = false
    
    var body: some View {
        // 当日机缘获取（四种健康数据分别上限 10 点）
        let stepsOpportunity = min(healthManager.steps / 1000, 10)
        let mindfulOpportunity = min(healthManager.mindfulMinutes / 3, 10)
        let caloriesOpportunity = min(healthManager.calories / 50, 10)
        let sleepOpportunity = min(Int(healthManager.sleepHours / 1.0), 10)
        let extraSleepOpportunity = min(10, sleepOpportunity * state.modifierProfileV2.extraSleepOpportunityPerHour)
        let manualDailyBonus = state.manualBonusGrantedToday
        let totalOpportunity = stepsOpportunity
            + mindfulOpportunity
            + caloriesOpportunity
            + sleepOpportunity
            + extraSleepOpportunity
            + state.extraRefreshes
            + state.subscriptionBonusGrantedToday
            + manualDailyBonus
        let dailyCompleted = max(0, kDailyBaseStamina - state.baseTasksRemaining)
        let dailyTotal = dailyCompleted + state.realTimeTasksRemaining
        
        return VStack(spacing: 16) {
            TribulationSummaryCard(
                failureCount: state.displayTribFailureCount,
                successCount: state.displayTribSuccessCount
            )
            .padding(.horizontal)
            
            StatStrip(
                dailyCompleted: dailyCompleted,
                dailyTotal: dailyTotal
            )
            .padding(.horizontal)
            
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 16, alignment: .leading),
                    GridItem(.flexible(), spacing: 16, alignment: .leading)
                ],
                spacing: 16
            ) {
                StatTile(
                    title: L.text("stats.steps.title"),
                    value: "\(healthManager.steps)",
                    unit: L.text("stats.steps.unit"),
                    icon: "figure.walk",
                    color: .green,
                    desc: L.text("stats.steps.desc"),
                    opportunityText: L.format("stats.opportunity", "\(stepsOpportunity)"),
                    onTap: openHealthApp
                )
                StatTile(
                    title: L.text("stats.mindful.title"),
                    value: "\(healthManager.mindfulMinutes)",
                    unit: L.text("stats.mindful.unit"),
                    icon: "moon.fill",
                    color: .cyan,
                    desc: L.text("stats.mindful.desc"),
                    opportunityText: L.format("stats.opportunity", "\(mindfulOpportunity)"),
                    onTap: openHealthApp
                )
                StatTile(
                    title: L.text("stats.calories.title"),
                    value: "\(healthManager.calories)",
                    unit: L.text("stats.calories.unit"),
                    icon: "flame.fill",
                    color: .orange,
                    desc: L.text("stats.calories.desc"),
                    opportunityText: L.format("stats.opportunity", "\(caloriesOpportunity)"),
                    onTap: openHealthApp
                )
                StatTile(
                    title: L.text("stats.sleep.title"),
                    value: String(format: "%.1f", healthManager.sleepHours),
                    unit: L.text("stats.sleep.unit"),
                    icon: "wind",
                    color: .purple,
                    desc: L.text("stats.sleep.desc"),
                    opportunityText: L.format("stats.opportunity", "\(sleepOpportunity + extraSleepOpportunity)"),
                    onTap: openHealthApp
                )
            }
            .padding(.horizontal, 16)
            
            ReviewEntryButton {
                Task { @MainActor in
                    AppReviewGuide.openWriteReviewPage()
                    MembershipManager.shared.markReviewPromptRequested()
                }
            }
            .padding(.horizontal, 16)
            
            StatCover(
                isWatchAvailable: isWatchAvailable,
                isWatchAppInstalled: isWatchAppInstalled,
                onTap: handleWatchButtonTap
            )
        }
        .onChange(of: scenePhase) { old, new in
            if old != .active && new == .active {
                HealthDataManager.shared.fetchAll()
                updateWatchStatus()
            }
        }
        .onAppear {
            updateWatchStatus()
        }
        .overlay(alignment: .bottom) {
            if let toastText {
                ToastView(text: toastText)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .padding(.bottom, 40)
            }
        }
    }
    
    private func openHealthApp() {
        if let url = URL(string: "x-apple-health://"),
           UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }
    
    private func updateWatchStatus() {
        guard WCSession.isSupported() else {
            isWatchAvailable = false
            isWatchAppInstalled = false
            return
        }
        let session = WCSession.default
        isWatchAvailable = session.isPaired
        isWatchAppInstalled = session.isWatchAppInstalled
    }
    
    private func handleWatchButtonTap() {
        guard WCSession.isSupported() else {
            showToast(L.text("common.watch_not_connected"))
            return
        }
        let session = WCSession.default
        if !session.isPaired {
            showToast(L.text("common.watch_not_connected"))
            return
        }
        if !session.isWatchAppInstalled {
            showToast(L.text("common.watch_app_not_installed"))
            return
        }
        
        PhoneSyncManager.shared.notifyWatchToOpenApp()
    }
    
    private func showToast(_ text: String) {
        toastText = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if self.toastText == text {
                withAnimation {
                    self.toastText = nil
                }
            }
        }
    }
}


struct StatStrip: View {
    let dailyCompleted: Int
    let dailyTotal: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                ZStack {
                    Circle()
                        .fill(.indigo.opacity(0.15))
                        .frame(width: 36, height: 36)
                
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.indigo)
                }
                
                VStack(alignment: .leading, spacing: 0) {
                    Text(L.text("stats.today.title"))
                        .font(.system(size: 18, weight: .bold, design: .monospaced))
                        .foregroundColor(.white)
                    
                    Text(L.text("stats.today.subtitle"))
                        .font(.system(size: 12, weight: .regular, design: .monospaced))
                        .foregroundColor(.white.opacity(0.5))
                }
                
                Spacer()
                
                HStack(alignment: .bottom, spacing: 0) {
                    Text("\(dailyCompleted)")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.indigo)
                        .alignmentGuide(.bottom) { d in d[.bottom] }
                    
                    Text(" / \(dailyTotal)")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(.white.opacity(0.5))
                        .alignmentGuide(.bottom) { d in d[.bottom] }
                        .offset(y: -6)
                }
            }
            
            Divider()
                .background(Color.white.opacity(0.1))
            
            Text(L.text("stats.guide.title"))
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(Color(red: 0.6, green: 0.67, blue: 0.9))
                .fixedSize(horizontal: false, vertical: true)
            Text(L.text("stats.guide.line1"))
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
            Text(L.text("stats.guide.line2"))
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 18)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.white.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.06), lineWidth: 0.5)
        )
    }
}

// MARK: - 万世轮回记录卡片

struct TribulationSummaryCard: View {
    let failureCount: Int
    let successCount: Int
    
    private var failureBonusPercent: Int {
        max(0, failureCount * 10)
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // 标题 + 分割线
            HStack(spacing: 12) {
                // 左侧由中间向两端渐隐的分割线
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.0),
                                Color.white.opacity(0.18)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 1)
                
                Text(L.text("summary.records"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.7))
                
                // 右侧由中间向两端渐隐的分割线
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.18),
                                Color.white.opacity(0.0)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 1)
            }
            
            VStack(spacing: 0) {
                // 渡劫失败
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(Color.purple.opacity(0.25))
                            .frame(width: 36, height: 36)
                        Image(systemName: "cloud.bolt.rain.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(Color.purple)
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L.text("summary.fail_count"))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)

                        Text(L.format("summary.bonus", "\(failureBonusPercent)"))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(Color.green)
                    }
                    
                    Spacer()
                    
                    HStack(alignment: .bottom, spacing: 0) {
                        Text("\(failureCount)")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.indigo)
                            .alignmentGuide(.bottom) { d in d[.bottom] }
                        
                        Text(" " + L.choose(zh: "次", zhHant: "次", ja: "回", en: "times"))
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(.white.opacity(0.5))
                            .alignmentGuide(.bottom) { d in d[.bottom] }
                            .offset(y: -6)
                    }
                }
                .padding(.vertical, 10)
                
                Divider()
                    .background(Color.white.opacity(0.08))
                
                // 渡劫成功
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(Color.orange.opacity(0.25))
                            .frame(width: 36, height: 36)
                        Image(systemName: "sparkles")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(Color.orange)
                    }
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L.text("summary.success_count"))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)

                        Text(L.choose(zh: "功德圆满", zhHant: "功德圓滿", ja: "功徳円満", en: "Complete"))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(Color.white.opacity(0.7))
                    }
                    
                    Spacer()
                    
                    HStack(alignment: .bottom, spacing: 0) {
                        Text("\(successCount)")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(Color(red: 1.0, green: 0.84, blue: 0.4))
                            .alignmentGuide(.bottom) { d in d[.bottom] }
                        
                        Text(" " + L.choose(zh: "次", zhHant: "次", ja: "回", en: "times"))
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(.white.opacity(0.5))
                            .alignmentGuide(.bottom) { d in d[.bottom] }
                            .offset(y: -6)
                    }
                }
                .padding(.vertical, 10)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.white.opacity(0.06), lineWidth: 0.5)
            )
        }
    }
}


struct StatTile: View {
    let title: String
    let value: String
    let unit: String?
    let icon: String
    let color: Color
    let desc: String
    let opportunityText: String?
    let onTap: (() -> Void)?

    var body: some View {
        let content = VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(color)
                
                Text(title)
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(color)
            }
            
            HStack(alignment: .bottom, spacing: 4) {
                Text(value)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
                    .alignmentGuide(.bottom) { d in d[.bottom] }
                
                if let unit = unit {
                    Text(unit)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.6))
                        .alignmentGuide(.bottom) { d in d[.bottom] }
                        .offset(y: -3)
                }
                
                if let opportunityText {
                    Text(opportunityText)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.yellow)
                        .alignmentGuide(.bottom) { d in d[.bottom] }
                        .offset(y: -3)
                }
            }
            
            Text(desc)
                .font(.caption)
                .fontWeight(.regular)
                .foregroundColor(.white.opacity(0.5))
                .fixedSize(horizontal: false, vertical: true)
            
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.white.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.06))
        )
        
        if let onTap {
            Button(action: onTap) {
                content
            }
            .buttonStyle(.plain)
        } else {
            content
        }
    }
}


struct StatCover: View {
    let isWatchAvailable: Bool
    let isWatchAppInstalled: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack {
                Image(systemName: "applewatch")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor((isWatchAvailable && isWatchAppInstalled) ? .green : .gray)
                
                VStack(alignment: .leading, spacing: 0) {
                    Text(L.choose(zh: "数据源于Apple Watch", zhHant: "資料源於 Apple Watch", ja: "データは Apple Watch から取得", en: "Data from Apple Watch"))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)

                    Text(L.choose(zh: "前往手表端修炼以同步境界", zhHant: "前往手錶端修煉以同步境界", ja: "Apple Watch 側で修行すると境界が同期されます", en: "Cultivate on Apple Watch to sync your realm"))
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.05))
            )
            .overlay(
                Capsule()
                    .stroke(.white.opacity(0.06))
            )
        }
        .buttonStyle(.plain)
    }
}

struct ReviewEntryButton: View {
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles.rectangle.stack")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(Color(hex: "#FCD34D"))

                Text(L.choose(zh: "仙册留名", zhHant: "仙冊留名", ja: "仙冊に名を刻む", en: "Leave Your Mark"))
                    .font(.system(size: 15, weight: .bold, design: .serif))
                    .foregroundColor(.white)

                Spacer()

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.65))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.05))
            )
            .overlay(
                Capsule()
                    .stroke(Color(hex: "#FCD34D").opacity(0.16), lineWidth: 0.8)
            )
        }
        .buttonStyle(.plain)
    }
}

struct ToastView: View {
    let text: String
    
    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(Color.black.opacity(0.8))
            )
            .shadow(radius: 6)
    }
}
