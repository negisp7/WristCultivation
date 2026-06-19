//
//  RealmStatusCard.swift
//  Cultivation
//
//  Created by Anting Li on 2026/1/12.
//

import SwiftUI
import UIKit

struct RealmStatusCard: View {
    @Environment(CultivationState.self) private var state
    @State private var healthManager = HealthDataManager.shared
    @State private var membership = MembershipManager.shared
    @State private var selectedStatusEffect: StatusEffectState?
    var onShowMembershipPaywall: () -> Void = {}
    var onShowSpiritRootInfo: (SpiritRoot) -> Void = { _ in }

    private var healthOpportunityTotal: Int {
        let sleepOpportunity = min(Int(healthManager.sleepHours / 1.0), 10)
        let extraSleepOpportunity = min(10, sleepOpportunity * state.modifierProfileV2.extraSleepOpportunityPerHour)
        return min(healthManager.steps / 1000, 10)
            + min(healthManager.mindfulMinutes / 3, 10)
            + min(healthManager.calories / 50, 10)
            + sleepOpportunity
            + extraSleepOpportunity
    }

    private var manualDailyBonus: Int {
        state.manualBonusGrantedToday
    }

    private var displayedTasksRemaining: Int {
        max(0, state.baseTasksRemaining + state.extraRefreshes + healthOpportunityTotal + state.subscriptionBonusGrantedToday + manualDailyBonus)
    }

    var body: some View {
        VStack(spacing: 12) {
            spiritRootBadge
            ascensionLabel
            realmSection
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.white.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 0.5)
        )
        .padding(.horizontal)
        .alert(item: $selectedStatusEffect) { effect in
            Alert(
                title: Text(effect.kind.title),
                message: Text(
                    "\(effect.kind.effectDescription)\n\n\(L.choose(zh: "剩余", zhHant: "剩餘", ja: "残り", en: "Remaining")) \(effect.remainingTurns) \(L.choose(zh: "次云游", zhHant: "次雲遊", ja: "回の巡遊", en: "journeys"))"
                ),
                dismissButton: .default(Text(L.text("common.got_it")))
            )
        }
    }

    // MARK: - 子视图

    @ViewBuilder
    private var spiritRootBadge: some View {
        if let spiritRootID = state.displaySpiritRootID,
           let spiritRoot = SpiritRoot.by(id: spiritRootID) {
            Button {
                onShowSpiritRootInfo(spiritRoot)
            } label: {
                HStack(spacing: 8) {
                    PhoneSpiritRootOrb(
                        color: spiritRoot.color,
                        isPremiumUnlocked: membership.isPremiumUnlocked
                    )
                    Text("\(spiritRoot.name) · \(state.rootGrade.displayName)")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 16)
                .background(
                    ZStack {
                        if membership.isPremiumUnlocked {
                            Capsule()
                                .stroke(spiritRoot.color.opacity(0.95), lineWidth: 2.6)
                                .blur(radius: 8)
                                .opacity(0.95)
                                .padding(-1)
                        }

                        Capsule()
                            .fill(Color.black.opacity(0.18))
                    }
                )
                .overlay(
                    Capsule()
                        .stroke(spiritRoot.color.opacity(membership.isPremiumUnlocked ? 0.72 : 0.34), lineWidth: membership.isPremiumUnlocked ? 1.1 : 0.8)
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var ascensionLabel: some View {
        Text(L.format("home.reincarnation", "\(state.displayAscensionCount + 1)"))
            .font(.system(size: 14, weight: .regular, design: .rounded))
            .tracking(2)
            .foregroundColor(.white.opacity(0.5))
    }

    @ViewBuilder
    private var realmSection: some View {
        if let realm = Realm.by(id: state.displayRealmID) {
            Text(realm.name)
                .font(.system(size: 38, weight: .black, design: .monospaced))
                .foregroundColor(.white)

            CustomProgressView(
                progress: min(Double(state.displayQi) / Double(realm.maxQi), 1),
                color: realm.color
            )

            HStack {
                Text(L.format("home.qi", "\(state.displayQi)"))
                Spacer()
                Text(L.format("home.breakthrough", "\(realm.maxQi)"))
            }
            .font(.caption)
            .foregroundColor(.white.opacity(0.8))

            actionButton
        }
    }

    @ViewBuilder
    private var actionButton: some View {
        if state.watchGameplayAuthoritative {
            VStack(spacing: 2) {
                if !state.activeStatusEffects.isEmpty {
                    activeStatusStrip
                }
                PhoneWatchAuthoritativeButton()
            }
            .padding(.top, 4)
        } else if state.isAtPhoneStartPhase && !state.phoneGachaScanning && state.phoneGachaResultID == nil && !state.isPhoneInitiatedTribulation && !state.phoneSummaryShowing {
            PhoneGachaButton(state: state)
                .padding(.top, 4)
        } else if state.isPhoneBreakthroughBlockedByMembership {
            PhoneBlockedBreakthroughButton(onShowPaywall: onShowMembershipPaywall)
                .padding(.top, 4)
        } else if state.canDoPhoneTask, state.phoneTask != nil {
            VStack(spacing: 2) {
                if !state.activeStatusEffects.isEmpty {
                    activeStatusStrip
                }
                PhoneTaskButton(state: state, tasksRemaining: displayedTasksRemaining)
            }
                .padding(.top, 4)
        } else if state.isAtPhoneEndPhase && !state.phoneSummaryShowing && !state.isPhoneInitiatedTribulation {
            PhoneTribulationButton(state: state, onShowPaywall: onShowMembershipPaywall)
                .padding(.top, 4)
        }
    }

    private var activeStatusStrip: some View {
        HStack(spacing: 8) {
            ForEach(state.activeStatusEffects) { effect in
                Button {
                    selectedStatusEffect = effect
                } label: {
                    statusEffectIcon(for: effect.kind)
                        .contentShape(Rectangle())
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func statusEffectIcon(for kind: StatusEffectKind) -> some View {
        if let image = UIImage(named: kind.iconResourceName) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        } else if let url = Bundle.main.url(forResource: kind.iconResourceName, withExtension: "png"),
                  let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        } else {
            Image(systemName: kind.symbolName)
                .resizable()
                .scaledToFit()
                .foregroundColor(Color(hex: kind.accentHex))
                .padding(5)
        }
    }
}

private struct PhoneSpiritRootOrb: View {
    let color: Color
    let isPremiumUnlocked: Bool

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 6, height: 6)
            .frame(width: 14, height: 14)
    }
}

// MARK: - 手机端任务按钮（参照手表端样式，适配手机屏幕）

private func phoneIconName(for type: TaskType) -> String {
    switch type {
    case .fightPunch:  return "hand.raised.fingers.spread"
    case .fightSlash:  return "shield.lefthalf.filled"
    case .cloudTravel: return "cloud.fill"
    case .storyEvent:  return "sparkles"
    case .srEvent:     return "aqi.medium"
    case .ssrEvent:    return "sparkles.rectangle.stack.fill"
    case .innerDemonEvent: return "flame.circle.fill"
    }
}

private func phoneTaskBackground(for type: TaskType) -> LinearGradient {
    switch type {
    case .cloudTravel:
        return LinearGradient(colors: [Color(hex: "#4C1D95"), Color(hex: "#6366F1")], startPoint: .leading, endPoint: .trailing)
    case .ssrEvent:
        return LinearGradient(colors: [Color(hex: "#7C2D12"), Color(hex: "#F59E0B")], startPoint: .leading, endPoint: .trailing)
    case .srEvent:
        return LinearGradient(colors: [Color(hex: "#1E1B4B"), Color(hex: "#312E81")], startPoint: .leading, endPoint: .trailing)
    case .innerDemonEvent:
        return LinearGradient(colors: [Color(hex: "#2A0F18"), Color(hex: "#7F1D1D")], startPoint: .leading, endPoint: .trailing)
    default:
        return LinearGradient(colors: [Color(hex: "#17222A"), Color(hex: "#17222A")], startPoint: .leading, endPoint: .trailing)
    }
}

struct PhoneTaskButton: View {
    let state: CultivationState
    var tasksRemaining: Int = 0

    var body: some View {
        Button {
            state.executePhoneTask()
        } label: {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(.white)

                VStack(alignment: .leading, spacing: 2) {
                    Text("修行")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                    Text(L.format("task.remaining", "\(tasksRemaining)"))
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.7))
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white.opacity(0.5))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(
                Capsule()
                    .fill(phoneTaskBackground(for: .cloudTravel))
            )
        }
        .buttonStyle(.plain)
        .disabled(state.isPhoneBreakthroughAnimationPlaying)
        .opacity(state.isPhoneBreakthroughAnimationPlaying ? 0.45 : 1.0)
    }
}


struct PhoneGachaButton: View {
    let state: CultivationState

    var body: some View {
        Button {
            state.startPhoneGacha()
        } label: {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(.cyan)

                Text(L.text("home.gacha_prompt"))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white.opacity(0.5))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(
                Capsule()
                    .fill(LinearGradient(
                        colors: [Color(hex: "#164E63"), Color(hex: "#0E7490")],
                        startPoint: .leading, endPoint: .trailing
                    ))
                    .overlay(
                        Capsule()
                            .stroke(Color.cyan.opacity(0.4), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

struct PhoneTribulationButton: View {
    let state: CultivationState
    var onShowPaywall: () -> Void = {}

    var body: some View {
        VStack(spacing: 8) {
            Text(L.text("home.tribulation_ready"))
                .font(.system(size: 13))
                .foregroundColor(.yellow.opacity(0.8))

            Button {
                if MembershipManager.shared.isPremiumUnlocked {
                    state.offerPhoneTribulation()
                } else {
                    onShowPaywall()
                }
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(.yellow)

                    Text(Bool.random() ? L.text("home.tribulation.cta1") : L.text("home.tribulation.cta2"))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.yellow)

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.yellow.opacity(0.5))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(
                    Capsule()
                        .fill(LinearGradient(
                            colors: [Color(hex: "#78350F"), Color(hex: "#B45309")],
                            startPoint: .leading, endPoint: .trailing
                        ))
                        .overlay(
                            Capsule()
                                .stroke(Color.yellow.opacity(0.4), lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)
        }
    }
}

struct PhoneBlockedBreakthroughButton: View {
    var onShowPaywall: () -> Void = {}

    var body: some View {
        VStack(spacing: 8) {
            Text(L.text("home.breakthrough_blocked_hint"))
                .font(.system(size: 13))
                .foregroundColor(.orange.opacity(0.82))

            Button {
                onShowPaywall()
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundColor(Color(hex: "#FCD34D"))

                    Text(L.text("home.breakthrough_blocked"))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white.opacity(0.52))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#3F1D0B"), Color(hex: "#7C2D12")],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .overlay(
                            Capsule()
                                .stroke(Color(hex: "#F59E0B").opacity(0.55), lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)
        }
    }
}

struct PhoneWatchAuthoritativeButton: View {
    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "applewatch")
                .font(.system(size: 20, weight: .medium))
                .foregroundColor(Color(hex: "#60A5FA"))

            VStack(alignment: .leading, spacing: 2) {
                Text(L.choose(zh: "手表端操作中", zhHant: "手錶端操作中", ja: "Watchで進行中", en: "Running on Watch"))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                Text(L.choose(zh: "请在手表端继续云游", zhHant: "請在手錶端繼續雲遊", ja: "続きはWatchで進めてください", en: "Continue journey on Watch"))
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.7))
            }

            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(
            Capsule()
                .fill(LinearGradient(
                    colors: [Color(hex: "#1D2A3A"), Color(hex: "#25374D")],
                    startPoint: .leading,
                    endPoint: .trailing
                ))
                .overlay(
                    Capsule()
                        .stroke(Color(hex: "#60A5FA").opacity(0.45), lineWidth: 1)
                )
        )
    }
}

struct CustomProgressView: View {
    var progress: Double
    var color: Color
    var backgroundColor: Color = .clear
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: height / 2)
                    .fill(backgroundColor)
                    .frame(height: height)
                    .overlay(
                        RoundedRectangle(cornerRadius: height / 2)
                            .stroke(color.opacity(0.1), lineWidth: 0.5)
                    )

                RoundedRectangle(cornerRadius: height / 2)
                    .fill(color)
                    .frame(width: geo.size.width * CGFloat(progress), height: height)
            }
        }
        .frame(height: height)
    }
}
