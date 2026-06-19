import Foundation

enum AdventureEventTier: String, Codable, CaseIterable {
    case n
    case r
    case sr
    case ssr
    case innerDemon

    var baseRate: Double {
        switch self {
        case .n:
            return 0.35
        case .r:
            return 0.35
        case .sr:
            return 0.15
        case .ssr:
            return 0.05
        case .innerDemon:
            return 0.10
        }
    }
}

enum ManualID: String, Codable, CaseIterable {
    case taiQingBaoLu = "tai_qing_bao_lu"
    case jiuTianXuanJing = "jiu_tian_xuan_jing"
    case yuJianZongJue = "yu_jian_zong_jue"
    case wuXingXianDun = "wu_xing_xian_dun"
    case taiYinZhenJing = "tai_yin_zhen_jing"
    case mengZhongZhengDaoJue = "meng_zhong_zheng_dao_jue"

    nonisolated init?(rawIdentifier: String) {
        self.init(rawValue: rawIdentifier)
    }

    var fragmentCount: Int {
        switch self {
        case .taiQingBaoLu:
            return 3
        case .jiuTianXuanJing:
            return 4
        case .yuJianZongJue:
            return 3
        case .wuXingXianDun:
            return 2
        case .taiYinZhenJing:
            return 2
        case .mengZhongZhengDaoJue:
            return 2
        }
    }

    var title: String {
        switch self {
        case .taiQingBaoLu:
            return L.choose(zh: "太清宝录", zhHant: "太清寶錄", ja: "太清宝録", en: "Taiqing Archive")
        case .jiuTianXuanJing:
            return L.choose(zh: "九天玄经", zhHant: "九天玄經", ja: "九天玄経", en: "Nine Heavens Canon")
        case .yuJianZongJue:
            return L.choose(zh: "御剑总诀", zhHant: "御劍總訣", ja: "御剣総訣", en: "Imperial Sword Codex")
        case .wuXingXianDun:
            return L.choose(zh: "五行仙遁", zhHant: "五行仙遁", ja: "五行仙遁", en: "Five Phases Escape")
        case .taiYinZhenJing:
            return L.choose(zh: "太阴真经", zhHant: "太陰真經", ja: "太陰真経", en: "Lunar Scripture")
        case .mengZhongZhengDaoJue:
            return L.choose(zh: "梦中证道诀", zhHant: "夢中證道訣", ja: "夢中証道訣", en: "Dream Ascension Art")
        }
    }

    var effectSummary: String {
        switch self {
        case .taiQingBaoLu:
            return L.choose(zh: "每日额外 +5 机缘", zhHant: "每日額外 +5 機緣", ja: "毎日機縁 +5", en: "+5 daily opportunities")
        case .jiuTianXuanJing:
            return L.choose(zh: "灵力收益 +10%", zhHant: "靈力收益 +10%", ja: "霊力獲得 +10%", en: "+10% spiritual power gain")
        case .yuJianZongJue:
            return L.choose(zh: "R级斗法胜率 +25%", zhHant: "R級鬥法勝率 +25%", ja: "R級戦闘勝率 +25%", en: "+25% R battle win rate")
        case .wuXingXianDun:
            return L.choose(zh: "30% 概率免疫 SR Debuff", zhHant: "30% 機率免疫 SR Debuff", ja: "30% の確率で SR デバフ無効", en: "30% chance to ignore SR debuffs")
        case .taiYinZhenJing:
            return L.choose(zh: "15% 概率战斗结算额外 +1 机缘", zhHant: "15% 機率戰鬥結算額外 +1 機緣", ja: "15% の確率で戦闘後に機縁 +1", en: "15% chance to gain +1 opportunity after battle")
        case .mengZhongZhengDaoJue:
            return L.choose(zh: "睡眠每小时额外 +1 机缘", zhHant: "睡眠每小時額外 +1 機緣", ja: "睡眠1時間ごとに機縁 +1", en: "+1 opportunity per hour of sleep")
        }
    }
}

struct GameplayModifierProfileV2: Hashable {
    var nQiGainMultiplier: Double
    var qiGainMultiplier: Double
    var rBattleWinRateBonus: Double
    var srBuffDurationBonus: Int
    var srDebuffDurationReduction: Int
    var ssrRateBonus: Double
    var ssrBlocked: Bool
    var journeyOpportunityModifier: Int
    var srDebuffImmunityChance: Double
    var battleExtraOpportunityChance: Double
    var dailyBonusOpportunity: Int
    var extraSleepOpportunityPerHour: Int

    static let neutral = GameplayModifierProfileV2(
        nQiGainMultiplier: 1.0,
        qiGainMultiplier: 1.0,
        rBattleWinRateBonus: 0.0,
        srBuffDurationBonus: 0,
        srDebuffDurationReduction: 0,
        ssrRateBonus: 0.0,
        ssrBlocked: false,
        journeyOpportunityModifier: 0,
        srDebuffImmunityChance: 0.0,
        battleExtraOpportunityChance: 0.0,
        dailyBonusOpportunity: 0,
        extraSleepOpportunityPerHour: 0
    )
}

struct ManualFragmentGrantOutcome: Hashable {
    var manualID: ManualID
    var fragmentCountAfterUpdate: Int
    var fragmentTarget: Int
    var unlocked: Bool
    var readyToAwaken: Bool
    var completedSetThisGrant: Bool
    var duplicateConvertedToQi: Bool
    var qiReward: Int
}

enum SSRRewardKindV2: Hashable {
    case opportunity(Int)
    case manualFragment(ManualID)
}

struct RolledAdventureTaskV2 {
    var tier: AdventureEventTier
    var task: CultivationTask
}

extension StatusEffectKind {
    var isPositive: Bool {
        switch self {
        case .tianGuangZhaXian, .xiangYunRuiQi, .changMeiDianHua, .daoXinTongMing, .daoXinJianDing:
            return true
        case .zouHuoRuMo, .yaoWuMiShen, .qiYunDiMi, .daoXinMengChen, .daoXinDongYao:
            return false
        }
    }

    var usesRootDurationModifiers: Bool {
        switch self {
        case .tianGuangZhaXian, .xiangYunRuiQi, .changMeiDianHua, .zouHuoRuMo, .yaoWuMiShen, .qiYunDiMi:
            return true
        case .daoXinTongMing, .daoXinMengChen, .daoXinJianDing, .daoXinDongYao:
            return false
        }
    }

    var title: String {
        switch self {
        case .tianGuangZhaXian:
            return L.choose(zh: "天光乍现", zhHant: "天光乍現", ja: "天光一閃", en: "Sudden Heavenly Light")
        case .xiangYunRuiQi:
            return L.choose(zh: "祥云瑞气", zhHant: "祥雲瑞氣", ja: "祥雲瑞気", en: "Auspicious Clouds")
        case .changMeiDianHua:
            return L.choose(zh: "长眉点化", zhHant: "長眉點化", ja: "長眉の啓示", en: "Sage Enlightenment")
        case .zouHuoRuMo:
            return L.choose(zh: "走火入魔", zhHant: "走火入魔", ja: "暴走入魔", en: "Qi Deviation")
        case .yaoWuMiShen:
            return L.choose(zh: "妖雾迷神", zhHant: "妖霧迷神", ja: "妖霧惑神", en: "Demon Mist")
        case .qiYunDiMi:
            return L.choose(zh: "心魔作乱", zhHant: "心魔作亂", ja: "心魔作乱", en: "Inner Demon Turmoil")
        case .daoXinTongMing:
            return L.choose(zh: "道心通明", zhHant: "道心通明", ja: "道心通明", en: "Clear Dao Heart")
        case .daoXinMengChen:
            return L.choose(zh: "道心蒙尘", zhHant: "道心蒙塵", ja: "道心蒙塵", en: "Clouded Dao Heart")
        case .daoXinJianDing:
            return L.choose(zh: "道心坚定", zhHant: "道心堅定", ja: "道心堅定", en: "Steadfast Dao Heart")
        case .daoXinDongYao:
            return L.choose(zh: "道心懈怠", zhHant: "道心懈怠", ja: "道心懈怠", en: "Lax Dao Heart")
        }
    }

    var symbolName: String {
        switch self {
        case .tianGuangZhaXian:
            return "sun.max.fill"
        case .xiangYunRuiQi:
            return "sparkles"
        case .changMeiDianHua:
            return "leaf.fill"
        case .zouHuoRuMo:
            return "flame.fill"
        case .yaoWuMiShen:
            return "cloud.fog.fill"
        case .qiYunDiMi:
            return "moon.stars.fill"
        case .daoXinTongMing:
            return "sparkle.magnifyingglass"
        case .daoXinMengChen:
            return "cloud.moon.fill"
        case .daoXinJianDing:
            return "shield.lefthalf.filled"
        case .daoXinDongYao:
            return "heart.slash.fill"
        }
    }

    var iconResourceName: String {
        switch self {
        case .tianGuangZhaXian:
            return "金光沐浴"
        case .xiangYunRuiQi:
            return "祥云绕顶"
        case .changMeiDianHua:
            return "长眉点化"
        case .zouHuoRuMo:
            return "走火入魔"
        case .yaoWuMiShen:
            return "妖雾迷神"
        case .qiYunDiMi:
            return "心魔作乱"
        case .daoXinTongMing:
            return "道心通明"
        case .daoXinMengChen:
            return "道心蒙尘"
        case .daoXinJianDing:
            return "道心坚定"
        case .daoXinDongYao:
            return "道心懈怠"
        }
    }

    var accentHex: String {
        switch self {
        case .tianGuangZhaXian, .xiangYunRuiQi, .changMeiDianHua, .daoXinTongMing, .daoXinJianDing:
            return "#FBBF24"
        case .zouHuoRuMo, .yaoWuMiShen, .qiYunDiMi, .daoXinMengChen, .daoXinDongYao:
            return "#F87171"
        }
    }

    var effectDescription: String {
        switch self {
        case .tianGuangZhaXian:
            return L.choose(zh: "云游免除 1 点机缘消耗", zhHant: "雲遊免除 1 點機緣消耗", ja: "巡遊時の機縁消費 -1", en: "Journey cost reduced by 1")
        case .xiangYunRuiQi:
            return L.choose(zh: "每次云游 SSR 概率 +5%", zhHant: "每次雲遊 SSR 機率 +5%", ja: "巡遊ごとに SSR 率 +5%", en: "+5% SSR chance on every journey")
        case .changMeiDianHua:
            return L.choose(zh: "云游结束后灵力收益 x2", zhHant: "雲遊結束後靈力收益 x2", ja: "巡遊後の霊力獲得 x2", en: "Journey rewards grant double spiritual power")
        case .zouHuoRuMo:
            return L.choose(zh: "云游结束后灵力收益 x0.5", zhHant: "雲遊結束後靈力收益 x0.5", ja: "巡遊後の霊力獲得 x0.5", en: "Journey rewards grant half spiritual power")
        case .yaoWuMiShen:
            return L.choose(zh: "云游额外消耗 1 点机缘", zhHant: "雲遊額外消耗 1 點機緣", ja: "巡遊時の機縁消費 +1", en: "Journey costs 1 extra opportunity")
        case .qiYunDiMi:
            return L.choose(zh: "云游期间无法触发 SSR", zhHant: "雲遊期間無法觸發 SSR", ja: "巡遊中は SSR が発生しない", en: "SSR cannot trigger during journeys")
        case .daoXinTongMing:
            return L.choose(zh: "SSR 概率 +3% × 5 次行动", zhHant: "SSR 機率 +3% × 5 次行動", ja: "SSR 率 +3% × 5回", en: "+3% SSR chance for 5 actions")
        case .daoXinMengChen:
            return L.choose(zh: "SSR 概率 -3% × 5 次行动", zhHant: "SSR 機率 -3% × 5 次行動", ja: "SSR 率 -3% × 5回", en: "-3% SSR chance for 5 actions")
        case .daoXinJianDing:
            return L.choose(zh: "灵力奖励 +100% × 5 次行动", zhHant: "靈力獎勵 +100% × 5 次行動", ja: "霊力報酬 +100% × 5回", en: "+100% spiritual power for 5 actions")
        case .daoXinDongYao:
            return L.choose(zh: "灵力奖励 -50% × 5 次行动", zhHant: "靈力獎勵 -50% × 5 次行動", ja: "霊力報酬 -50% × 5回", en: "-50% spiritual power for 5 actions")
        }
    }

    var journeyOpportunityModifier: Int {
        switch self {
        case .tianGuangZhaXian:
            return -1
        case .yaoWuMiShen:
            return 1
        default:
            return 0
        }
    }

    var qiGainMultiplier: Double {
        switch self {
        case .changMeiDianHua:
            return 2.0
        case .daoXinJianDing:
            return 2.0
        case .zouHuoRuMo, .daoXinDongYao:
            return 0.5
        default:
            return 1.0
        }
    }

    var ssrRateBonus: Double {
        switch self {
        case .xiangYunRuiQi:
            return 0.05
        case .daoXinTongMing:
            return 0.03
        case .daoXinMengChen:
            return -0.03
        default:
            return 0.0
        }
    }

    var blocksSSR: Bool {
        self == .qiYunDiMi
    }
}

enum CultivationRulesV2 {
    static let baseJourneyCost = 1
    static let baseStatusDuration = 5
    static let baseBattleWinChance = 0.50
    static let battleChancePerRealmGap = 0.10
    static let minBattleWinChance = 0.05
    static let maxBattleWinChance = 0.95
    static let baseNRewardPerRealm = 10
    static let battleWinQiRewardRate = 0.06
    static let battleLossQiPenaltyRate = 0.02
    static let fragmentDuplicateQiReward = 100
    static let ssrOpportunityReward = 10
    static let subscriptionSSRBonus = 0.05
    static let subscriptionQiGainBonus = 0.10
    static let subscriptionDailyOpportunityBonus = 5
    static let manualQiGainBonus = 0.10
    static let manualBattleWinBonus = 0.25
    static let manualSRDebuffImmunityChance = 0.30
    static let manualBattleExtraOpportunityChance = 0.15
    static let manualDailyOpportunityBonus = 5
    static let manualSleepOpportunityPerHourBonus = 1

    static let innerDemonEvents: [InnerDemonEvent] = [
        InnerDemonEvent(
            id: "T-01",
            type: .seduction,
            title: "狐妖幻化",
            description: "修炼入定之际，一道妖冶身影浮现，她樱唇微张，皓齿轻启，眼神流转间尽是妖娆……",
            acceptText: "心动了，停下修炼",
            sceneVideoResource: "InnerDemon/T-01/T-01-scene",
            rejectVideoResource: "InnerDemon/T-01/T-01-reject",
            acceptVideoResource: "InnerDemon/T-01/T-01-accept"
        ),
        InnerDemonEvent(
            id: "T-02",
            type: .sloth,
            title: "幻境美梦",
            description: "心神恍惚间，你置身一片桃花林，一位白衣女子回眸一笑……这是幻境？",
            acceptText: "沉溺其中，流连忘返",
            sceneVideoResource: "InnerDemon/T-02/T-02-scene",
            rejectVideoResource: "InnerDemon/T-02/T-02-reject",
            acceptVideoResource: "InnerDemon/T-02/T-02-accept"
        ),
        InnerDemonEvent(
            id: "T-04",
            type: .fame,
            title: "魔头诱惑",
            description: "一道阴沉的声音在脑海中响起：「我可以给你一条捷径，可以迅速获得超越凡人的力量……」",
            acceptText: "捷径……听起来不错",
            sceneVideoResource: "InnerDemon/T-04/T-04-scene",
            rejectVideoResource: "InnerDemon/T-04/T-04-reject",
            acceptVideoResource: "InnerDemon/T-04/T-04-accept"
        )
    ]

    static func innerDemonEvent(id: String) -> InnerDemonEvent? {
        innerDemonEvents.first { $0.id == id }
    }

    static func randomInnerDemonEvent(excluding lastEventID: String?) -> InnerDemonEvent {
        let candidates = innerDemonEvents.filter { $0.id != lastEventID }
        return (candidates.isEmpty ? innerDemonEvents : candidates).randomElement() ?? innerDemonEvents[0]
    }

    static func innerDemonResultTitle(for choice: InnerDemonChoice) -> String {
        switch choice {
        case .reject:
            return "向不良诱惑说不！"
        case .accept:
            return "心魔入体"
        }
    }

    static func innerDemonResultDetail(for event: InnerDemonEvent, choice: InnerDemonChoice) -> String {
        switch (event.type, choice) {
        case (.seduction, .reject):
            return "灵力 +10%（即时）"
        case (.seduction, .accept):
            return "灵力 -10%（即时）"
        case (.fame, .reject):
            return "SSR 概率 +3% × 5 次行动"
        case (.fame, .accept):
            return "SSR 概率 -3% × 5 次行动"
        case (.sloth, .reject):
            return "灵力 +100% × 5 次行动"
        case (.sloth, .accept):
            return "灵力 -50% × 5 次行动"
        }
    }

    static func innerDemonStatusEffect(for event: InnerDemonEvent, choice: InnerDemonChoice) -> StatusEffectKind? {
        switch (event.type, choice) {
        case (.fame, .reject):
            return .daoXinTongMing
        case (.fame, .accept):
            return .daoXinMengChen
        case (.sloth, .reject):
            return .daoXinJianDing
        case (.sloth, .accept):
            return .daoXinDongYao
        case (.seduction, _):
            return nil
        }
    }

    static func innerDemonQiDelta(maxQi: Int, event: InnerDemonEvent, choice: InnerDemonChoice) -> Int {
        guard event.type == .seduction else { return 0 }
        let value = max(1, Int((Double(maxQi) * 0.10).rounded()))
        return choice == .reject ? value : -value
    }

    static func manualIDs(from rawIDs: [String]) -> [ManualID] {
        rawIDs.compactMap(ManualID.init(rawIdentifier:))
    }

    static func rollAdventureTask(
        spiritRootID: String?,
        rootGrade: RootGrade,
        unlockedManualIDs: [String],
        activeStatusEffects: [StatusEffectState],
        subscriptionActive: Bool,
        lastInnerDemonEventID: String? = nil
    ) -> RolledAdventureTaskV2 {
        let modifierProfile = modifierProfile(
            spiritRootID: spiritRootID,
            rootGrade: rootGrade,
            unlockedManualIDs: unlockedManualIDs,
            activeStatusEffects: activeStatusEffects,
            subscriptionActive: subscriptionActive
        )

        var weights: [(AdventureEventTier, Double)] = AdventureEventTier.allCases.map {
            ($0, $0.baseRate)
        }

        if modifierProfile.ssrBlocked {
            weights = weights.map { tier, value in
                (tier, tier == .ssr ? 0.0 : value)
            }
        }

        if modifierProfile.ssrRateBonus != 0 {
            weights = weights.map { tier, value in
                (tier, tier == .ssr ? value + modifierProfile.ssrRateBonus : value)
            }
        }

        let totalWeight = weights.reduce(0.0) { $0 + max(0.0, $1.1) }
        let fallbackTier: AdventureEventTier = modifierProfile.ssrBlocked ? .n : .ssr
        let selectedTier = weightedAdventureTier(
            weights: weights,
            totalWeight: totalWeight,
            fallback: fallbackTier
        )

        switch selectedTier {
        case .n:
            return RolledAdventureTaskV2(
                tier: .n,
                task: CultivationTask(
                    type: .cloudTravel,
                    name: L.choose(zh: "云游四方", zhHant: "雲遊四方", ja: "四方巡遊", en: "Wander the Realm"),
                    desc: L.choose(zh: "行遍山海，寻常机缘也可积沙成塔。", zhHant: "行遍山海，尋常機緣也可積沙成塔。", ja: "山海を巡り、些細な機縁も積み重ねれば大きな力となる。", en: "Roam the world and gather steady gains.")
                )
            )
        case .r:
            let isPunch = Bool.random()
            return RolledAdventureTaskV2(
                tier: .r,
                task: CultivationTask(
                    type: isPunch ? .fightPunch : .fightSlash,
                    name: L.choose(zh: "斩妖除魔", zhHant: "斬妖除魔", ja: "妖魔討伐", en: "Demon Battle"),
                    desc: isPunch
                        ? L.choose(zh: "妖邪现身，出手定胜负。", zhHant: "妖邪現身，出手定勝負。", ja: "妖邪が現れた。ひと打ちで勝敗を決めよ。", en: "Strike swiftly and decide the battle.")
                        : L.choose(zh: "剑势已成，一击分高下。", zhHant: "劍勢已成，一擊分高下。", ja: "剣勢は整った。一撃で雌雄を決する。", en: "The blade is ready. One clash settles it.")
                )
            )
        case .sr:
            return RolledAdventureTaskV2(
                tier: .sr,
                task: CultivationTask(
                    type: .srEvent,
                    name: L.choose(zh: "祸福相依", zhHant: "禍福相依", ja: "禍福相依", en: "Fortune or Calamity"),
                    desc: L.choose(zh: "命数流转，一念成福，一念成劫。", zhHant: "命數流轉，一念成福，一念成劫。", ja: "運命は巡る。一念で福ともなり、一念で劫ともなる。", en: "Destiny turns. Blessing and bane arrive together.")
                )
            )
        case .ssr:
            return RolledAdventureTaskV2(
                tier: .ssr,
                task: CultivationTask(
                    type: .ssrEvent,
                    name: L.choose(zh: "天道机缘", zhHant: "天道機緣", ja: "天道機縁", en: "Heavenly Fortune"),
                    desc: L.choose(zh: "稀世奇遇已至，只看此番造化。", zhHant: "稀世奇遇已至，只看此番造化。", ja: "稀有な奇遇が訪れた。この巡り合わせを掴めるかはあなた次第だ。", en: "A rare destiny arrives. Embrace the opportunity.")
                )
            )
        case .innerDemon:
            let event = randomInnerDemonEvent(excluding: lastInnerDemonEventID)
            return RolledAdventureTaskV2(
                tier: .innerDemon,
                task: CultivationTask(
                    type: .innerDemonEvent,
                    name: event.title,
                    desc: event.description,
                    innerDemonEventID: event.id
                )
            )
        }
    }

    static func modifierProfile(
        spiritRootID: String?,
        rootGrade: RootGrade,
        unlockedManualIDs: [String],
        activeStatusEffects: [StatusEffectState],
        subscriptionActive: Bool
    ) -> GameplayModifierProfileV2 {
        let gradeStep = Int(rootGrade.multiplier.rounded())
        let manualSet = Set(manualIDs(from: unlockedManualIDs))
        var profile = GameplayModifierProfileV2.neutral

        if subscriptionActive {
            profile.ssrRateBonus += subscriptionSSRBonus
            profile.qiGainMultiplier += subscriptionQiGainBonus
            profile.dailyBonusOpportunity += subscriptionDailyOpportunityBonus
        }

        if manualSet.contains(.taiQingBaoLu) {
            profile.dailyBonusOpportunity += manualDailyOpportunityBonus
        }
        if manualSet.contains(.jiuTianXuanJing) {
            profile.qiGainMultiplier += manualQiGainBonus
        }
        if manualSet.contains(.yuJianZongJue) {
            profile.rBattleWinRateBonus += manualBattleWinBonus
        }
        if manualSet.contains(.wuXingXianDun) {
            profile.srDebuffImmunityChance += manualSRDebuffImmunityChance
        }
        if manualSet.contains(.taiYinZhenJing) {
            profile.battleExtraOpportunityChance += manualBattleExtraOpportunityChance
        }
        if manualSet.contains(.mengZhongZhengDaoJue) {
            profile.extraSleepOpportunityPerHour += manualSleepOpportunityPerHourBonus
        }

        switch spiritRootID {
        case "gold":
            profile.ssrRateBonus += 0.01 * rootGrade.multiplier
        case "fire":
            profile.rBattleWinRateBonus += 0.05 * rootGrade.multiplier
        case "wood":
            profile.srBuffDurationBonus += gradeStep
        case "water":
            profile.srDebuffDurationReduction += gradeStep
        case "earth":
            profile.nQiGainMultiplier += 0.05 * rootGrade.multiplier
        default:
            break
        }

        for effect in activeStatusEffects {
            profile.journeyOpportunityModifier += effect.kind.journeyOpportunityModifier
            profile.qiGainMultiplier *= effect.kind.qiGainMultiplier
            profile.ssrRateBonus += effect.kind.ssrRateBonus
            if effect.kind.blocksSSR {
                profile.ssrBlocked = true
            }
        }

        return profile
    }

    static func nEventQiReward(realmIndex: Int, modifierProfile: GameplayModifierProfileV2) -> Int {
        let baseReward = max(0, (realmIndex + 1) * baseNRewardPerRealm)
        let finalReward = Double(baseReward) * modifierProfile.nQiGainMultiplier * modifierProfile.qiGainMultiplier
        return max(0, Int(finalReward.rounded()))
    }

    static func rBattleWinChance(
        playerRealmIndex: Int,
        monsterRealmIndex: Int,
        modifierProfile: GameplayModifierProfileV2
    ) -> Double {
        let realmDelta = Double(playerRealmIndex - monsterRealmIndex) * battleChancePerRealmGap
        let rawChance = baseBattleWinChance + realmDelta + modifierProfile.rBattleWinRateBonus
        return min(maxBattleWinChance, max(minBattleWinChance, rawChance))
    }

    static func rBattleWinQiReward(
        maxQi: Int,
        modifierProfile: GameplayModifierProfileV2
    ) -> Int {
        let baseReward = Double(maxQi) * battleWinQiRewardRate
        let finalReward = baseReward * modifierProfile.qiGainMultiplier
        return max(1, Int(finalReward.rounded()))
    }

    static func rBattleLossQiPenalty(maxQi: Int) -> Int {
        max(1, Int((Double(maxQi) * battleLossQiPenaltyRate).rounded()))
    }

    static func shouldGrantBattleOpportunityBonus(modifierProfile: GameplayModifierProfileV2) -> Bool {
        guard modifierProfile.battleExtraOpportunityChance > 0 else { return false }
        return Double.random(in: 0..<1) < modifierProfile.battleExtraOpportunityChance
    }

    static func journeyOpportunityCost(activeStatusEffects: [StatusEffectState]) -> Int {
        let cost = baseJourneyCost + activeStatusEffects.reduce(0) { $0 + $1.kind.journeyOpportunityModifier }
        return max(0, cost)
    }

    static func statusDuration(
        for kind: StatusEffectKind,
        spiritRootID: String?,
        rootGrade: RootGrade
    ) -> Int {
        let gradeStep = Int(rootGrade.multiplier.rounded())
        var turns = baseStatusDuration

        if kind.usesRootDurationModifiers, kind.isPositive, spiritRootID == "wood" {
            turns += gradeStep
        }
        if kind.usesRootDurationModifiers, !kind.isPositive, spiritRootID == "water" {
            turns -= gradeStep
        }

        return max(1, turns)
    }

    static func makeStatusEffect(
        kind: StatusEffectKind,
        spiritRootID: String?,
        rootGrade: RootGrade,
        createdAt: Date = Date()
    ) -> StatusEffectState {
        StatusEffectState(
            kind: kind,
            remainingTurns: statusDuration(
                for: kind,
                spiritRootID: spiritRootID,
                rootGrade: rootGrade
            ),
            createdAt: ISO8601DateFormatter().string(from: createdAt)
        )
    }

    static func grantManualFragment(
        _ manualID: ManualID,
        manualFragments: inout [String: Int],
        unlockedManualIDs: inout [String]
    ) -> ManualFragmentGrantOutcome {
        let targetCount = manualID.fragmentCount
        let currentCount = manualFragments[manualID.rawValue] ?? 0
        let isAlreadyUnlocked = unlockedManualIDs.contains(manualID.rawValue)

        if isAlreadyUnlocked || currentCount >= targetCount {
            return ManualFragmentGrantOutcome(
                manualID: manualID,
                fragmentCountAfterUpdate: targetCount,
                fragmentTarget: targetCount,
                unlocked: isAlreadyUnlocked,
                readyToAwaken: !isAlreadyUnlocked,
                completedSetThisGrant: false,
                duplicateConvertedToQi: true,
                qiReward: fragmentDuplicateQiReward
            )
        }

        let newCount = min(targetCount, currentCount + 1)
        manualFragments[manualID.rawValue] = newCount

        let readyToAwaken = newCount >= targetCount && !isAlreadyUnlocked
        let completedSetThisGrant = currentCount < targetCount && newCount >= targetCount

        return ManualFragmentGrantOutcome(
            manualID: manualID,
            fragmentCountAfterUpdate: newCount,
            fragmentTarget: targetCount,
            unlocked: isAlreadyUnlocked,
            readyToAwaken: readyToAwaken,
            completedSetThisGrant: completedSetThisGrant,
            duplicateConvertedToQi: false,
            qiReward: 0
        )
    }

    static func randomSRStatusEffect() -> StatusEffectKind {
        let positivePool: [StatusEffectKind] = [
            .tianGuangZhaXian,
            .changMeiDianHua,
            .xiangYunRuiQi
        ]
        let negativePool: [StatusEffectKind] = [
            .zouHuoRuMo,
            .yaoWuMiShen,
            .qiYunDiMi
        ]

        let usePositive = Bool.random()
        let pool = usePositive ? positivePool : negativePool
        return pool.randomElement() ?? .tianGuangZhaXian
    }

    static func randomSSRReward() -> SSRRewardKindV2 {
        if Bool.random() {
            return .opportunity(ssrOpportunityReward)
        }
        return .manualFragment(ManualID.allCases.randomElement() ?? .taiQingBaoLu)
    }

    static func consumeJourneyStatusEffects(_ effects: [StatusEffectState]) -> [StatusEffectState] {
        effects.compactMap { effect in
            let remainingTurns = effect.remainingTurns - 1
            guard remainingTurns > 0 else { return nil }

            var updatedEffect = effect
            updatedEffect.remainingTurns = remainingTurns
            return updatedEffect
        }
    }

    private static func weightedAdventureTier(
        weights: [(AdventureEventTier, Double)],
        totalWeight: Double,
        fallback: AdventureEventTier
    ) -> AdventureEventTier {
        guard totalWeight > 0 else { return fallback }

        var roll = Double.random(in: 0..<totalWeight)
        for (tier, weight) in weights {
            let clampedWeight = max(0.0, weight)
            if roll < clampedWeight {
                return tier
            }
            roll -= clampedWeight
        }

        return fallback
    }
}
