package com.tenm.cultivation.shared

import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.random.Random

 val DAILY_BASE_STAMINA
     get() = if (BuildConfig.DEBUG) 1000 else 10

data class SpiritRoot(
    val id: String,
    val nameZh: String,
    val nameEn: String,
    val colorHex: String,
    val descZh: String,
    val descEn: String,
    val chance: Double,
) {
    val isValid: Boolean get() = id != "waste"
}

data class Realm(
    val id: String,
    val nameZh: String,
    val nameEn: String,
    val descZh: String,
    val descEn: String,
    val colorHex: String,
    val maxQi: Int,
)

enum class TaskType {
    FIGHT_PUNCH,
    FIGHT_SLASH,
    CLOUD_TRAVEL,
    STORY_EVENT,
}

data class CultivationTask(
    val type: TaskType,
    val nameZh: String,
    val nameEn: String,
    val descZh: String,
    val descEn: String,
)

data class Monster(
    val id: String,
    val nameZh: String,
    val nameEn: String,
    val imageAssetName: String,
    val descZh: String,
    val descEn: String,
    val realmIndex: Int,
)

data class CloudItem(
    val nameZh: String,
    val nameEn: String,
    val weight: Int,
    val multi: Double,
    val descZh: String,
    val descEn: String,
)

data class StoryEvent(
    val id: Int,
    val tier: Int,
    val tagZh: String,
    val tagEn: String,
    val descZh: String,
    val descEn: String,
    val percent: Double,
) {
    val isPositive: Boolean get() = percent > 0
}

enum class PhaseIdentifier(val wire: String) {
    START("start"),
    GAME("game"),
    END("end"),
    ;

    companion object {
        fun fromWire(value: String): PhaseIdentifier {
            return entries.firstOrNull { it.wire == value } ?: START
        }
    }
}

data class CultivationSyncDto(
    val spiritRootID: String?,
    val realmID: String,
    val qi: Int,
    val ascensionCount: Int,
    val tribulationSuccessCount: Int,
    val tribulationFailureCount: Int,
    val baseTasksRemaining: Int,
    val extraRefreshes: Int,
    val taskCounter: Int,
    val currentTask: String?,
    val phaseIdentifier: String,
    val lastSavedDate: String?,
)

data class CultivationProgress(
    val spiritRootID: String? = null,
    val realmID: String = "qi",
    val qi: Int = 0,
    val ascensionCount: Int = 0,
    val tribulationSuccessCount: Int = 0,
    val tribulationFailureCount: Int = 0,
    val baseTasksRemaining: Int = DAILY_BASE_STAMINA,
    val extraRefreshes: Int = 0,
    val taskCounter: Int = 0,
    val currentTask: CultivationTask? = null,
    val phaseIdentifier: PhaseIdentifier = PhaseIdentifier.START,
) {
    val realmIndex: Int get() = CultivationCatalog.realmIndexById(realmID)
    val realm: Realm get() = CultivationCatalog.realms[realmIndex]
    val totalTasksRemaining: Int get() = baseTasksRemaining + extraRefreshes
}

object CultivationCatalog {
    val spiritRoots: List<SpiritRoot> = listOf(
        SpiritRoot("gold", "金灵根", "Gold Spirit Root", "#FCD34D", "唯我不败", "Only I remain undefeated", 0.18),
        SpiritRoot("wood", "木灵根", "Wood Spirit Root", "#34D399", "生生不息", "Life without end", 0.18),
        SpiritRoot("water", "水灵根", "Water Spirit Root", "#60A5FA", "上善若水", "Supreme virtue is like water", 0.18),
        SpiritRoot("fire", "火灵根", "Fire Spirit Root", "#F87171", "浴火重生", "Reborn from fire", 0.18),
        SpiritRoot("earth", "土灵根", "Earth Spirit Root", "#A78BFA", "厚德载物", "Great virtue carries all", 0.18),
        SpiritRoot("waste", "废灵根", "Waste Spirit Root", "#52525B", "仙途无缘", "No fate with the immortal path", 0.10),
    )

    val realms: List<Realm> = listOf(
        Realm("qi", "炼气", "Qi Refining", "气入丹田", "Qi enters the dantian", "#22D3EE", 100),
        Realm("foundation", "筑基", "Foundation", "基筑灵台", "Build the spiritual foundation", "#3B82F6", 250),
        Realm("core", "金丹", "Core Formation", "丹成九转", "Golden core through nine turns", "#FBBF24", 500),
        Realm("nascent", "元婴", "Nascent Soul", "婴现紫府", "Nascent soul in the purple palace", "#A855F7", 1000),
        Realm("deity", "化神", "Deity Transformation", "神融赤焰", "Spirit merges with crimson blaze", "#EF4444", 2000),
        Realm("void", "炼虚", "Void Refinement", "虚合银辉", "Void joins the silver glow", "#9CA3AF", 4000),
        Realm("merge", "合体", "Body Integration", "体合天威", "Body merges with heavenly might", "#F97316", 7000),
        Realm("ascend", "大乘", "Great Ascension", "乘驾青霄", "Ride into the azure sky", "#10B981", 11000),
        Realm("tribulation", "渡劫", "Tribulation", "逆天改命", "Defy heaven and rewrite fate", "#FFFFFF", 16000),
    )

    val monsters: List<Monster> = listOf(
        Monster("zhuyu", "祝余", "Zhuyu", "monster_zhuyu.png", "像韭菜一样的小怪物，食之不饿。", "A chive-like beast; eating it prevents hunger.", 0),
        Monster("ershu", "耳鼠", "Ershu", "monster_ershu.png", "鼠身兔头用尾巴飞行，免疫百毒。", "Mouse body with rabbit head, flies by tail, immune to poison.", 0),
        Monster("shangfu", "尚付", "Shangfu", "monster_shangfu.png", "三头六目六脚三翼的鸡，食之不困。", "Three-headed six-eyed chicken; eating it wards off fatigue.", 1),
        Monster("huanshu", "䑏疏", "Huanshu", "monster_huanshu.png", "独角马，可以辟火。", "A one-horned horse that repels fire.", 1),
        Monster("xuangui", "旋龟", "Xuangui", "monster_xuangui.png", "鸟头蛇尾龟，怪力硬壳。", "Bird-headed turtle with snake tail and monstrous strength.", 2),
        Monster("jufu", "举父", "Jufu", "monster_jufu.png", "有花纹的猿猴，擅长投掷石头。", "Patterned ape skilled at throwing stones.", 2),
        Monster("huan", "讙", "Huan", "monster_huan.png", "独眼三尾野猫，模仿百声。", "One-eyed wild cat with three tails, mimics many sounds.", 3),
        Monster("jiuweihu", "九尾狐", "Nine-tailed Fox", "monster_jiuweihu.png", "九尾狐妖，善魅惑偷袭。", "Nine-tailed fox demon, expert in charm and ambush.", 3),
        Monster("feiyi", "肥遗", "Feiyi", "monster_feiyi.png", "一头两身蛇，见则大旱。", "Two-bodied serpent; sighting it heralds drought.", 4),
        Monster("bifang", "毕方", "Bifang", "monster_bifang.png", "独脚蓝鹤，见则讹火。", "One-legged blue crane, omen of strange fire.", 4),
        Monster("zheng", "狰", "Zheng", "monster_zheng.png", "五尾一角豹，吼声如击石。", "Leopard with one horn and five tails, roar like striking stone.", 5),
        Monster("fei", "蜚", "Fei", "monster_fei.png", "独眼蛇尾牛，可使水竭草死天下大疫。", "One-eyed ox with snake tail, brings plague and blight.", 5),
        Monster("zaochi", "凿齿", "Zaochi", "monster_zaochi.png", "善用兵器的高智商异兽。", "Highly intelligent beast skilled with weapons.", 6),
        Monster("jiuying", "九婴", "Nine Infants", "monster_jiuying.png", "九头水火怪，水火双修，九条命。", "Nine-headed water-fire monster with nine lives.", 6),
        Monster("qiongqi", "穷奇", "Qiongqi", "monster_qiongqi.png", "性情凶狠的双翅野兽，喜欢吃人。", "Ferocious winged beast that devours humans.", 7),
        Monster("kunpeng", "北冥鲲鹏", "Kunpeng", "monster_kunpeng.png", "北冥寒渊的远古巨兽，执掌海洋与苍穹。", "Ancient leviathan ruling sea and sky.", 7),
        Monster("luwu", "陆吾", "Luwu", "monster_luwu.png", "人面虎身九尾，神界守门人。", "Human-faced tiger with nine tails, guardian of the divine realm.", 8),
        Monster("zhulong", "烛龙", "Zhulong", "monster_zhulong.png", "战力天花板，世界的运行法则。", "Power ceiling and law of the world.", 8),
    )

    val cloudItems: List<CloudItem> = listOf(
        CloudItem("玉髓芝", "Jade Marrow Herb", 100, 1.0, "常见灵草，略增修为", "Common spiritual herb that slightly boosts cultivation."),
        CloudItem("紫猴花", "Purple Ape Flower", 80, 1.2, "形如灵猴，花香扑鼻", "Shaped like a spirit ape with a rich fragrance."),
        CloudItem("天灵果", "Heavenly Spirit Fruit", 60, 1.5, "蕴含天地灵气", "Contains dense heavenly and earthly qi."),
        CloudItem("黄龙丹", "Yellow Dragon Pill", 50, 1.8, "丹药呈龙形，药力浑厚", "Dragon-shaped pill with thick medicinal power."),
        CloudItem("金髓丸", "Golden Marrow Pellet", 40, 2.2, "洗髓伐骨之良药", "A great medicine for marrow cleansing and body reforging."),
        CloudItem("聚灵丹", "Qi Gathering Pill", 30, 2.8, "强力汇聚周身灵气", "Strongly gathers surrounding spiritual qi."),
        CloudItem("瑶池莲子", "Yaochi Lotus Seed", 20, 3.5, "传说来自仙界瑶池", "Said to come from the immortal Yaochi."),
        CloudItem("千年人参", "Millennium Ginseng", 15, 4.5, "已具人形，灵力惊人", "Already humanoid, with astonishing spiritual power."),
        CloudItem("九叶灵芝", "Nine-leaf Lingzhi", 10, 6.0, "九叶九色，世间罕见", "Nine leaves and nine colors, extremely rare."),
        CloudItem("雷劫木焦炭", "Tribulation Charcoal", 5, 8.0, "渡劫失败者遗留的至宝", "Treasure left by failed tribulation survivors."),
        CloudItem("千年钟乳石髓", "Millennium Stalactite Marrow", 1, 15.0, "万年难遇的天地精华", "A near-impossible heavenly essence."),
    )

    val storyEvents: List<StoryEvent> = listOf(
        StoryEvent(1, 1, "小吉", "Minor Blessing", "晨起吐纳时，恰逢紫气东来，意外吸入了一缕纯净的天地灵气。", "At dawn breathing practice, a purple aura arrives from the east, and you absorb pure spiritual qi.", 0.02),
        StoryEvent(2, 1, "小凶", "Minor Misfortune", "贪吃凡间的糖葫芦，导致腹中浊气郁结，不得不耗费灵力将其逼出。", "You overeat mortal sweets and spend qi to purge the resulting turbidity.", -0.01),
        StoryEvent(3, 1, "中吉", "Moderate Blessing", "路过藏经阁，捡到师兄夹在书页里的一张修炼心得残页。", "You find a cultivation notes fragment in the scripture hall.", 0.04),
        StoryEvent(4, 2, "大吉", "Great Blessing", "在深潭边观摩蛟龙蜕皮，参悟出破后而立的道理。", "Watching a flood dragon molt by a deep pool helps you realize rebirth through destruction.", 0.06),
        StoryEvent(5, 2, "中凶", "Moderate Misfortune", "闭关时想起昔日仇家，心魔滋生，真气反噬。", "During seclusion, old grudges trigger inner demons and qi backlash.", -0.02),
        StoryEvent(6, 3, "大吉", "Great Blessing", "凝视虚空裂缝，在混沌中捕捉到一丝空间法则。", "You gaze into a void rift and seize a trace of spatial law.", 0.08),
        StoryEvent(7, 3, "大凶", "Great Misfortune", "被域外天魔神念扫过，神魂受创。", "An outer demon's divine thought sweeps past and injures your soul.", -0.03),
        StoryEvent(8, 4, "特吉", "Exceptional Blessing", "呼吸之间引发天地共鸣，方圆百里灵气倒灌。", "Your breathing resonates with heaven and earth and qi floods in from afar.", 0.08),
        StoryEvent(9, 4, "大凶", "Great Misfortune", "强行融合两种截然不同的道法，体内小世界崩塌一角。", "Forcing two incompatible dao arts collapses a corner of your inner world.", -0.03),
        StoryEvent(10, 5, "大道", "Great Dao", "顿悟中触碰飞升之门，门缝仙气让灵海瞬间暴涨。", "In enlightenment, you touch the ascension gate and your spiritual sea surges.", 0.10),
        StoryEvent(11, 5, "大劫", "Great Calamity", "自我开始消散，差点化道归于天地。", "Your sense of self starts dissolving, almost returning to the dao.", -0.04),
    )

    fun realmIndexById(realmID: String): Int = realms.indexOfFirst { it.id == realmID }.coerceAtLeast(0)
    fun spiritRootById(id: String?): SpiritRoot? = spiritRoots.firstOrNull { it.id == id }
}

object CultivationRules {
    fun drawSpiritRoot(random: Random = Random.Default): SpiritRoot {
        val roll = random.nextDouble()
        var cumulative = 0.0
        for (root in CultivationCatalog.spiritRoots) {
            cumulative += root.chance
            if (roll <= cumulative) return root
        }
        return CultivationCatalog.spiritRoots.first()
    }

    fun generateTask(random: Random = Random.Default): CultivationTask {
        val roll = random.nextDouble()
        return when {
            roll < 0.2 -> CultivationTask(
                TaskType.CLOUD_TRAVEL,
                "云游四方",
                "Cloud Travel",
                "寻找机缘",
                "Search for opportunities",
            )
            random.nextBoolean() -> CultivationTask(
                TaskType.STORY_EVENT,
                "机缘巧合",
                "Fateful Encounter",
                "随缘际遇",
                "Meet whatever fate brings",
            )
            random.nextBoolean() -> CultivationTask(
                TaskType.FIGHT_PUNCH,
                "除魔卫道",
                "Demon Banishment",
                "挥拳除魔",
                "Punch away demons",
            )
            else -> CultivationTask(
                TaskType.FIGHT_SLASH,
                "斩妖除魔",
                "Demon Cleaving",
                "挥剑斩妖",
                "Slash demons with your sword",
            )
        }
    }

    fun battleReward(realmIndex: Int, monsterRealmIndex: Int): Int {
        val maxQi = CultivationCatalog.realms[realmIndex].maxQi
        val percent = if (monsterRealmIndex == realmIndex) 0.06 else 0.02
        return max(1, (maxQi * percent).toInt())
    }

    fun pickMonster(realmIndex: Int, random: Random = Random.Default): Monster {
        val pool = CultivationCatalog.monsters.filter { it.realmIndex <= realmIndex }
        return pool[random.nextInt(pool.size)]
    }

    fun pickCloudItem(random: Random = Random.Default): CloudItem {
        val totalWeight = CultivationCatalog.cloudItems.sumOf { it.weight }
        var randomWeight = random.nextDouble() * totalWeight
        for (item in CultivationCatalog.cloudItems) {
            if (randomWeight < item.weight) return item
            randomWeight -= item.weight
        }
        return CultivationCatalog.cloudItems.first()
    }

    fun cloudReward(realmIndex: Int, item: CloudItem): Int {
        val baseReward = 20 + ((realmIndex + 1) * 10)
        return (baseReward * item.multi).toInt()
    }

    fun storyEventTier(realmIndex: Int): Int = when (realmIndex) {
        0, 1 -> 1
        2, 3 -> 2
        4, 5 -> 3
        6, 7 -> 4
        8 -> 5
        else -> 1
    }

    fun pickStoryEvent(realmIndex: Int, random: Random = Random.Default): StoryEvent {
        val tier = storyEventTier(realmIndex)
        val pool = CultivationCatalog.storyEvents.filter { it.tier <= tier }
        return pool[random.nextInt(pool.size)]
    }

    fun storyEventQiDelta(realmIndex: Int, event: StoryEvent): Int {
        val maxQi = CultivationCatalog.realms[realmIndex].maxQi
        return (maxQi * event.percent).toInt()
    }

    fun applyQiChange(progress: CultivationProgress, amount: Int): CultivationProgress {
        val realmIndex = progress.realmIndex
        val realm = progress.realm
        val bonusMultiplier = 1.0 + (progress.tribulationFailureCount * 0.10)
        val adjustedAmount = (amount * bonusMultiplier).toInt()
        var newQi = max(0, progress.qi + adjustedAmount)
        var newRealmIndex = realmIndex
        var phase = progress.phaseIdentifier

        if (newQi >= realm.maxQi) {
            if (realmIndex >= CultivationCatalog.realms.lastIndex) {
                newQi = realm.maxQi
                phase = PhaseIdentifier.END
            } else {
                newRealmIndex += 1
                newQi = 0
            }
        }

        return progress.copy(
            realmID = CultivationCatalog.realms[newRealmIndex].id,
            qi = newQi,
            phaseIdentifier = phase,
        )
    }

    fun consumeTask(progress: CultivationProgress): CultivationProgress {
        val newBase = if (progress.baseTasksRemaining > -progress.extraRefreshes) {
            progress.baseTasksRemaining - 1
        } else {
            progress.baseTasksRemaining
        }
        return progress.copy(baseTasksRemaining = newBase)
    }

    fun updateExtraRefreshesFromHealth(
        totalSteps: Int,
        mindfulMinutes: Double,
        activeEnergy: Double,
        sleepHours: Double,
    ): Int {
        val fromSteps = min(100, max(0, totalSteps / 1000))
        val fromMindful = min(100, max(0, (mindfulMinutes / 3.0).toInt()))
        val fromActive = min(100, max(0, (activeEnergy / 50.0).toInt()))
        val fromSleep = min(100, max(0, sleepHours.toInt()))
        return fromSteps + fromMindful + fromActive + fromSleep
    }

    fun comparePriority(a: CultivationSyncDto, b: CultivationSyncDto): Int {
        if (a.ascensionCount != b.ascensionCount) return a.ascensionCount.compareTo(b.ascensionCount)
        val aRealm = CultivationCatalog.realmIndexById(a.realmID)
        val bRealm = CultivationCatalog.realmIndexById(b.realmID)
        if (aRealm != bRealm) return aRealm.compareTo(bRealm)
        return a.qi.compareTo(b.qi)
    }

    fun toDto(progress: CultivationProgress, lastSavedDate: String?): CultivationSyncDto {
        return CultivationSyncDto(
            spiritRootID = progress.spiritRootID,
            realmID = progress.realmID,
            qi = progress.qi,
            ascensionCount = progress.ascensionCount,
            tribulationSuccessCount = progress.tribulationSuccessCount,
            tribulationFailureCount = progress.tribulationFailureCount,
            baseTasksRemaining = progress.baseTasksRemaining,
            extraRefreshes = progress.extraRefreshes,
            taskCounter = progress.taskCounter,
            currentTask = progress.currentTask?.nameZh,
            phaseIdentifier = progress.phaseIdentifier.wire,
            lastSavedDate = lastSavedDate,
        )
    }

    fun fromDto(dto: CultivationSyncDto): CultivationProgress {
        return CultivationProgress(
            spiritRootID = dto.spiritRootID,
            realmID = dto.realmID,
            qi = dto.qi,
            ascensionCount = dto.ascensionCount,
            tribulationSuccessCount = dto.tribulationSuccessCount,
            tribulationFailureCount = dto.tribulationFailureCount,
            baseTasksRemaining = dto.baseTasksRemaining,
            extraRefreshes = dto.extraRefreshes,
            taskCounter = dto.taskCounter,
            currentTask = dto.currentTask?.let { name ->
                CultivationCatalog.cloudItems.firstOrNull { it.nameZh == name }?.let {
                    CultivationTask(TaskType.CLOUD_TRAVEL, "云游四方", "Cloud Travel", "寻找机缘", "Search for opportunities")
                }
            },
            phaseIdentifier = PhaseIdentifier.fromWire(dto.phaseIdentifier),
        )
    }

    fun tribulationResult(random: Random = Random.Default): Boolean = random.nextDouble() < 0.7
    fun failureBonusPercent(failureCount: Int): Int = max(0, (failureCount * 10))
    fun critByEventPercent(percent: Double): Boolean = abs(percent) >= 0.06
}
