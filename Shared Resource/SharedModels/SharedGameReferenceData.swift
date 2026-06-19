import SwiftUI

struct SpiritRoot: Identifiable {
    let id: String
    let colorHex: String
    let chance: Double

    var name: String { L.text("spirit_root.\(id).name") }
    var desc: String { L.text("spirit_root.\(id).desc") }

    static let all: [SpiritRoot] = [
        .init(id: "gold", colorHex: "#FCD34D", chance: 0.18),
        .init(id: "wood", colorHex: "#34D399", chance: 0.18),
        .init(id: "water", colorHex: "#60A5FA", chance: 0.18),
        .init(id: "fire", colorHex: "#F87171", chance: 0.18),
        .init(id: "earth", colorHex: "#A78BFA", chance: 0.18),
        .init(id: "waste", colorHex: "#52525B", chance: 0.10)
    ]

    var isValid: Bool { id != "waste" }
}

extension SpiritRoot {
    var color: Color {
        Color(hex: colorHex)
    }

    static func by(id: String) -> SpiritRoot? {
        all.first { $0.id == id }
    }
}

struct Realm: Identifiable {
    let id: String
    let colorHex: String
    let maxQi: Int

    var name: String { L.text("realm.\(id).name") }
    var desc: String { L.text("realm.\(id).desc") }

    static let all: [Realm] = [
        .init(id: "qi", colorHex: "#22D3EE", maxQi: 100),
        .init(id: "foundation", colorHex: "#3B82F6", maxQi: 250),
        .init(id: "core", colorHex: "#FBBF24", maxQi: 500),
        .init(id: "nascent", colorHex: "#A855F7", maxQi: 1000),
        .init(id: "deity", colorHex: "#EF4444", maxQi: 2000),
        .init(id: "void", colorHex: "#9CA3AF", maxQi: 4000),
        .init(id: "merge", colorHex: "#F97316", maxQi: 7000),
        .init(id: "ascend", colorHex: "#10B981", maxQi: 11000),
        .init(id: "tribulation", colorHex: "#FFFFFF", maxQi: 16000)
    ]
}

extension Realm {
    var color: Color {
        Color(hex: colorHex)
    }

    static func by(id: String) -> Realm? {
        all.first { $0.id == id }
    }
}

enum TaskType: String, Codable {
    case fightPunch
    case fightSlash
    case cloudTravel
    case storyEvent
    case srEvent
    case ssrEvent
    case innerDemonEvent
}

struct CultivationTask: Codable {
    let type: TaskType
    let name: String
    let desc: String
    let innerDemonEventID: String?

    init(type: TaskType, name: String, desc: String, innerDemonEventID: String? = nil) {
        self.type = type
        self.name = name
        self.desc = desc
        self.innerDemonEventID = innerDemonEventID
    }
}

struct Monster: Identifiable {
    let id: String
    let imageName: String
    let zhName: String
    let enName: String
    let zhDesc: String
    let enDesc: String
    let realmIndex: Int

    var name: String {
        L.choose(
            zh: zhName,
            zhHant: monsterTraditionalChineseLocalization[id]?.name,
            ja: monsterJapaneseLocalization[id]?.name,
            en: enName
        )
    }

    var desc: String {
        L.choose(
            zh: zhDesc,
            zhHant: monsterTraditionalChineseLocalization[id]?.desc,
            ja: monsterJapaneseLocalization[id]?.desc,
            en: enDesc
        )
    }
}

let monsters: [Monster] = [
    .init(id: "zhuyu", imageName: "祝余", zhName: "祝余", enName: "Herb Imp", zhDesc: "像韭菜一样的小怪物，食之不饿。", enDesc: "A chive-like little creature. Eating it keeps hunger away.", realmIndex: 0),
    .init(id: "ershu", imageName: "耳鼠", zhName: "耳鼠", enName: "Haremouse", zhDesc: "鼠身兔头用尾巴飞行，免疫百毒。", enDesc: "A rabbit-headed mouse that flies with its tail and resists all poisons.", realmIndex: 0),
    .init(id: "shangfu", imageName: "尚付", zhName: "尚付", enName: "Tribird", zhDesc: "三头六目六脚三翼的鸡，食之不困。", enDesc: "A bird with three heads, six eyes, six legs, and three wings. Eating it wards off fatigue.", realmIndex: 1),
    .init(id: "huanshu", imageName: "䑏疏", zhName: "䑏疏", enName: "Hornhorse", zhDesc: "独角马，可以辟火。", enDesc: "A one-horned horse that can ward off fire.", realmIndex: 1),
    .init(id: "xuangui", imageName: "旋龟", zhName: "旋龟", enName: "Shellbeast", zhDesc: "鸟头蛇尾龟，怪力硬壳。", enDesc: "A turtle with a bird's head and snake's tail, known for brute strength and a hard shell.", realmIndex: 2),
    .init(id: "jufu", imageName: "举父", zhName: "举父", enName: "Stone Ape", zhDesc: "有花纹的猿猴，擅长投掷石头。", enDesc: "A patterned ape skilled at throwing stones.", realmIndex: 2),
    .init(id: "huan", imageName: "讙", zhName: "讙", enName: "Wildcat", zhDesc: "独眼三尾野猫，模仿百声。", enDesc: "A one-eyed wildcat with three tails that mimics countless sounds.", realmIndex: 3),
    .init(id: "jiuweihu", imageName: "九尾狐", zhName: "九尾狐", enName: "Fox Spirit", zhDesc: "九尾狐妖，善魅惑偷袭。", enDesc: "A nine-tailed fox demon adept at charm and ambush.", realmIndex: 3),
    .init(id: "feiyi", imageName: "肥遗", zhName: "肥遗", enName: "Twinsnake", zhDesc: "一头两身蛇，见则大旱。", enDesc: "A two-bodied serpent whose appearance foretells great drought.", realmIndex: 4),
    .init(id: "bifang", imageName: "毕方", zhName: "毕方", enName: "Firecrane", zhDesc: "独脚蓝鹤，见则讹火。", enDesc: "A one-legged blue crane whose coming heralds strange fires.", realmIndex: 4),
    .init(id: "zheng", imageName: "狰", zhName: "狰", enName: "Hornclaw", zhDesc: "五尾一角豹，吼声如击石。", enDesc: "A leopard with five tails and one horn, roaring like stones crashing together.", realmIndex: 5),
    .init(id: "fei", imageName: "蜚", zhName: "蜚", enName: "Plague Ox", zhDesc: "独眼蛇尾牛，可使水竭草死天下大疫。", enDesc: "A one-eyed ox with a snake tail that brings plague, drought, and withering lands.", realmIndex: 5),
    .init(id: "zaochi", imageName: "凿齿", zhName: "凿齿", enName: "Fangbeast", zhDesc: "善用兵器的高智商异兽。", enDesc: "A highly intelligent beast skilled in wielding weapons.", realmIndex: 6),
    .init(id: "jiuying", imageName: "九婴", zhName: "九婴", enName: "Hydra", zhDesc: "九头水火怪，水火双修，九条命。", enDesc: "A nine-headed monster of water and fire with nine lives.", realmIndex: 6),
    .init(id: "qiongqi", imageName: "穷奇", zhName: "穷奇", enName: "Warbeast", zhDesc: "性情凶狠的双翅野兽，喜欢吃人。", enDesc: "A vicious winged beast known for devouring humans.", realmIndex: 7),
    .init(id: "kunpeng", imageName: "北冥鲲鹏", zhName: "北冥鲲鹏", enName: "Roc", zhDesc: "北冥寒渊的远古巨兽，执掌海洋与苍穹。", enDesc: "An ancient leviathan of the frozen northern abyss that rules sea and sky.", realmIndex: 7),
    .init(id: "luwu", imageName: "陆吾", zhName: "陆吾", enName: "Guardian", zhDesc: "人面虎身九尾，神界守门人。", enDesc: "A nine-tailed tiger-bodied guardian with a human face, keeper of the divine gate.", realmIndex: 8),
    .init(id: "zhulong", imageName: "烛龙", zhName: "烛龙", enName: "Sun Dragon", zhDesc: "战力天花板，世界的运行法则。", enDesc: "The ceiling of power, a living law of the world itself.", realmIndex: 8)
]

private let monsterTraditionalChineseLocalization: [String: (name: String, desc: String)] = [
    "zhuyu": ("祝餘", "像韭菜一樣的小怪物，食之不餓。"),
    "ershu": ("耳鼠", "鼠身兔首，用尾巴飛行，免疫百毒。"),
    "shangfu": ("尚付", "三頭六目六腳三翼的雞，食之不困。"),
    "huanshu": ("䑏疏", "獨角馬，可以辟火。"),
    "xuangui": ("旋龜", "鳥頭蛇尾龜，怪力硬殼。"),
    "jufu": ("舉父", "有花紋的猿猴，擅長投擲石頭。"),
    "huan": ("讙", "獨眼三尾野貓，模仿百聲。"),
    "jiuweihu": ("九尾狐", "九尾狐妖，善魅惑偷襲。"),
    "feiyi": ("肥遺", "一頭兩身蛇，見則大旱。"),
    "bifang": ("畢方", "獨腳藍鶴，見則訛火。"),
    "zheng": ("猙", "五尾一角豹，吼聲如擊石。"),
    "fei": ("蜚", "獨眼蛇尾牛，可使水竭草死天下大疫。"),
    "zaochi": ("鑿齒", "善用兵器的高智慧異獸。"),
    "jiuying": ("九嬰", "九頭水火怪，水火雙修，九條命。"),
    "qiongqi": ("窮奇", "性情凶狠的雙翅野獸，喜歡吃人。"),
    "kunpeng": ("北冥鯤鵬", "北冥寒淵的遠古巨獸，執掌海洋與蒼穹。"),
    "luwu": ("陸吾", "人面虎身九尾，神界守門人。"),
    "zhulong": ("燭龍", "戰力天花板，世界的運行法則。")
]

private let monsterJapaneseLocalization: [String: (name: String, desc: String)] = [
    "zhuyu": ("祝余", "ニラのような小妖。食べると空腹を感じない。"),
    "ershu": ("耳鼠", "鼠の体に兎の頭を持ち、尾で空を飛び、百毒を防ぐ。"),
    "shangfu": ("尚付", "三つの頭と六つの目・脚・翼を持つ鳥。食べると眠気が消える。"),
    "huanshu": ("䑏疏", "一本角の馬で、火除けの力を持つ。"),
    "xuangui": ("旋亀", "鳥の頭と蛇の尾を持つ亀。怪力と硬い甲羅を誇る。"),
    "jufu": ("挙父", "模様のある猿で、石投げを得意とする。"),
    "huan": ("讙", "一つ目に三本尾の山猫。あらゆる音を真似る。"),
    "jiuweihu": ("九尾狐", "魅了と奇襲に長けた九尾の狐妖。"),
    "feiyi": ("肥遺", "一つの頭に二つの胴を持つ蛇。その出現は大旱を呼ぶ。"),
    "bifang": ("畢方", "片足の青い鶴。現れると怪火が起こる。"),
    "zheng": ("猙", "五本尾と一本角を持つ豹。咆哮は石が砕けるようだ。"),
    "fei": ("蜚", "一つ目と蛇の尾を持つ牛。疫病と旱魃をもたらす。"),
    "zaochi": ("鑿歯", "武器の扱いに長けた高知能の異獣。"),
    "jiuying": ("九嬰", "水火を操る九頭の怪物。九つの命を持つ。"),
    "qiongqi": ("窮奇", "人を喰らうことを好む、凶暴な翼持つ獣。"),
    "kunpeng": ("北冥鯤鵬", "北の深淵に棲む古代巨獣。海と蒼穹を支配する。"),
    "luwu": ("陸吾", "人面虎身に九尾を持つ、神界の門番。"),
    "zhulong": ("燭龍", "世界そのものの法則と呼べる、力の極致。")
]

struct CloudItem {
    let id: String
    let weight: Int
    let multi: Double
    let zhName: String
    let enName: String
    let zhDesc: String
    let enDesc: String

    var name: String {
        L.choose(
            zh: zhName,
            zhHant: cloudTraditionalChineseLocalization[id]?.name,
            ja: cloudJapaneseLocalization[id]?.name,
            en: enName
        )
    }

    var desc: String {
        L.choose(
            zh: zhDesc,
            zhHant: cloudTraditionalChineseLocalization[id]?.desc,
            ja: cloudJapaneseLocalization[id]?.desc,
            en: enDesc
        )
    }
}

let cloudItems: [CloudItem] = [
    .init(id: "jade_marrow_mushroom", weight: 100, multi: 1.0, zhName: "玉髓芝", enName: "Jade Marrow Mushroom", zhDesc: "常见灵草，略增修为", enDesc: "A common spiritual herb that slightly increases cultivation."),
    .init(id: "purple_monkey_flower", weight: 80, multi: 1.2, zhName: "紫猴花", enName: "Purple Monkey Flower", zhDesc: "形如灵猴，花香扑鼻", enDesc: "Shaped like a spirit monkey, with an intoxicating fragrance."),
    .init(id: "heavenfruit", weight: 60, multi: 1.5, zhName: "天灵果", enName: "Heavenfruit", zhDesc: "蕴含天地灵气", enDesc: "Filled with the spiritual essence of heaven and earth."),
    .init(id: "yellow_dragon_pill", weight: 50, multi: 1.8, zhName: "黄龙丹", enName: "Yellow Dragon Pill", zhDesc: "丹药呈龙形，药力浑厚", enDesc: "A dragon-shaped pill with rich medicinal power."),
    .init(id: "golden_marrow_pellet", weight: 40, multi: 2.2, zhName: "金髓丸", enName: "Golden Marrow Pellet", zhDesc: "洗髓伐骨之良药", enDesc: "A fine medicine for cleansing marrow and reforging bones."),
    .init(id: "spirit_gathering_pill", weight: 30, multi: 2.8, zhName: "聚灵丹", enName: "Spirit Gathering Pill", zhDesc: "强力汇聚周身灵气", enDesc: "Strongly gathers spiritual energy around the body."),
    .init(id: "jade_pool_lotus_seed", weight: 20, multi: 3.5, zhName: "瑶池莲子", enName: "Jade Pool Lotus Seed", zhDesc: "传说来自仙界瑶池", enDesc: "Said to come from the immortal Jade Pool."),
    .init(id: "millennium_ginseng", weight: 15, multi: 4.5, zhName: "千年人参", enName: "Millennium Ginseng", zhDesc: "已具人形，灵力惊人", enDesc: "It has taken human form and holds astonishing spiritual power."),
    .init(id: "nine_leaf_lingzhi", weight: 10, multi: 6.0, zhName: "九叶灵芝", enName: "Nine-Leaf Lingzhi", zhDesc: "九叶九色，世间罕见", enDesc: "Nine leaves in nine colors, a rare treasure of the world."),
    .init(id: "tribulation_charcoal", weight: 5, multi: 8.0, zhName: "雷劫木焦炭", enName: "Tribulation Charcoal", zhDesc: "渡劫失败者遗留的至宝", enDesc: "A treasure left behind by one who failed a heavenly tribulation."),
    .init(id: "millennium_stalactite_essence", weight: 1, multi: 15.0, zhName: "千年钟乳石髓", enName: "Millennium Stalactite Essence", zhDesc: "万年难遇的天地精华", enDesc: "A heavenly essence encountered only once in ages.")
]

private let cloudTraditionalChineseLocalization: [String: (name: String, desc: String)] = [
    "jade_marrow_mushroom": ("玉髓芝", "常見靈草，略增修為"),
    "purple_monkey_flower": ("紫猴花", "形如靈猴，花香撲鼻"),
    "heavenfruit": ("天靈果", "蘊含天地靈氣"),
    "yellow_dragon_pill": ("黃龍丹", "丹藥呈龍形，藥力渾厚"),
    "golden_marrow_pellet": ("金髓丸", "洗髓伐骨之良藥"),
    "spirit_gathering_pill": ("聚靈丹", "強力匯聚周身靈氣"),
    "jade_pool_lotus_seed": ("瑤池蓮子", "傳說來自仙界瑤池"),
    "millennium_ginseng": ("千年人參", "已具人形，靈力驚人"),
    "nine_leaf_lingzhi": ("九葉靈芝", "九葉九色，世間罕見"),
    "tribulation_charcoal": ("雷劫木焦炭", "渡劫失敗者遺留的至寶"),
    "millennium_stalactite_essence": ("千年鐘乳石髓", "萬年難遇的天地精華")
]

private let cloudJapaneseLocalization: [String: (name: String, desc: String)] = [
    "jade_marrow_mushroom": ("玉髄芝", "よく見られる霊草で、修為をわずかに高める。"),
    "purple_monkey_flower": ("紫猴花", "霊猿のような姿を持ち、花の香りが強い。"),
    "heavenfruit": ("天霊果", "天地の霊気をたっぷり宿している。"),
    "yellow_dragon_pill": ("黄龍丹", "龍の形をした丹で、薬力が非常に濃い。"),
    "golden_marrow_pellet": ("金髄丸", "骨髄を洗い、肉体を鍛え直す妙薬。"),
    "spirit_gathering_pill": ("聚霊丹", "周囲の霊気を強力に集める。"),
    "jade_pool_lotus_seed": ("瑶池蓮子", "仙界の瑶池から来たと伝わる。"),
    "millennium_ginseng": ("千年人参", "すでに人の姿を帯び、驚異的な霊力を秘める。"),
    "nine_leaf_lingzhi": ("九葉霊芝", "九つの葉と九色の輝きを持つ、極めて珍しい宝。"),
    "tribulation_charcoal": ("雷劫木炭", "渡劫に敗れた者が残した至宝。"),
    "millennium_stalactite_essence": ("千年鍾乳石髄", "万年に一度出会えるかどうかの天地精華。")
]

struct StoryEvent {
    let id: Int
    let tier: Int
    let zhTag: String
    let enTag: String
    let zhDesc: String
    let enDesc: String
    let percent: Double

    var tag: String {
        L.choose(
            zh: zhTag,
            zhHant: storyTraditionalChineseLocalization[id]?.tag,
            ja: storyJapaneseLocalization[id]?.tag,
            en: enTag
        )
    }

    var desc: String {
        L.choose(
            zh: zhDesc,
            zhHant: storyTraditionalChineseLocalization[id]?.desc,
            ja: storyJapaneseLocalization[id]?.desc,
            en: enDesc
        )
    }
    var isPositive: Bool { percent > 0 }
}

func storyEventTier(forRealmIndex index: Int) -> Int {
    switch index {
    case 0, 1: return 1
    case 2, 3: return 2
    case 4, 5: return 3
    case 6, 7: return 4
    case 8:    return 5
    default:   return 1
    }
}

let storyEvents: [StoryEvent] = [
    .init(id: 1,  tier: 1, zhTag: "小吉", enTag: "Minor Luck", zhDesc: "晨起吐纳时，恰逢紫气东来，意外吸入了一缕纯净的天地灵气。", enDesc: "At dawn, you absorb a thread of pure chi.", percent: 0.02),
    .init(id: 2,  tier: 1, zhTag: "小凶", enTag: "Minor Loss", zhDesc: "贪吃凡间的糖葫芦，导致腹中浊气郁结，不得不耗费灵力将其逼出。", enDesc: "Street sweets upset your chi.", percent: -0.01),
    .init(id: 3,  tier: 1, zhTag: "小吉", enTag: "Minor Luck", zhDesc: "在后山劈柴时，无意中挥出符合自然韵律的一斧，顿悟了一丝力之极意。", enDesc: "A swing of your axe reveals a greater power.", percent: 0.02),
    .init(id: 4,  tier: 1, zhTag: "小凶", enTag: "Minor Loss", zhDesc: "打坐时被一只灵蚊叮咬在眉心，心浮气躁，经脉逆行了一周天。", enDesc: "A spirit gnat disrupts your meditation.", percent: -0.01),
    .init(id: 5,  tier: 1, zhTag: "中吉", enTag: "Fortunate", zhDesc: "路过藏经阁，捡到师兄夹在书页里的一张修炼心得残页。", enDesc: "You find a lost page of training notes.", percent: 0.04),
    .init(id: 6,  tier: 1, zhTag: "小凶", enTag: "Minor Loss", zhDesc: "偷看同门练剑走神，脚下一滑摔进荷花池，呛了几口淤泥水。", enDesc: "You slip into a lotus pond.", percent: -0.01),
    .init(id: 7,  tier: 1, zhTag: "小吉", enTag: "Minor Luck", zhDesc: "偶遇一只受伤的灵狐，喂了它一颗止血草，灵狐离去时留下了一枚灵果。", enDesc: "A spirit fox leaves you a fruit.", percent: 0.02),
    .init(id: 8,  tier: 1, zhTag: "中凶", enTag: "Unlucky", zhDesc: "尝试炼制辟谷丹时炸炉，被黑烟熏得三天洗不掉，吸入了少许丹毒。", enDesc: "Your pill furnace explodes in your face.", percent: -0.02),
    .init(id: 9,  tier: 1, zhTag: "小吉", enTag: "Minor Luck", zhDesc: "下雨天在屋檐下听雨，心境空灵，感觉与水灵气的亲和度提升了。", enDesc: "Rain clears your mind and boosts water chi.", percent: 0.02),
    .init(id: 10, tier: 1, zhTag: "小凶", enTag: "Minor Loss", zhDesc: "坊市淘宝被骗，买到一本假的《绝世秘籍》，气得急火攻心。", enDesc: "A fake manual throws you into a rage.", percent: -0.01),
    .init(id: 11, tier: 2, zhTag: "中吉", enTag: "Fortunate", zhDesc: "误入一处前人遗留的聚灵残阵，虽阵法破损，但残留灵压让你受益匪浅。", enDesc: "A ruined array still empowers you.", percent: 0.04),
    .init(id: 12, tier: 2, zhTag: "中凶", enTag: "Unlucky", zhDesc: "闭关时想起昔日仇家，心魔滋生，幻象丛生导致真气反噬。", enDesc: "Old grudges stir your inner demon.", percent: -0.02),
    .init(id: 13, tier: 2, zhTag: "大吉", enTag: "Great Luck", zhDesc: "在深潭边观摩蛟龙蜕皮，参悟出\"破后而立\"的道理，修为瓶颈松动。", enDesc: "A dragon's molt loosens your bottleneck.", percent: 0.06),
    .init(id: 14, tier: 2, zhTag: "中凶", enTag: "Unlucky", zhDesc: "强行修炼残缺的古法，虽然威力大增，但损伤了部分本源根基。", enDesc: "A broken art damages your foundation.", percent: -0.02),
    .init(id: 15, tier: 2, zhTag: "中吉", enTag: "Fortunate", zhDesc: "宗门灵兽园暴动，你安抚了一头暴躁的雷犀，它反哺了你一道精纯雷元。", enDesc: "A thunder beast rewards your help.", percent: 0.04),
    .init(id: 16, tier: 2, zhTag: "小凶", enTag: "Minor Loss", zhDesc: "因为太久没有渡劫，被路过的低阶雷劫误劈了一下，外焦里嫩。", enDesc: "A stray bolt leaves you half roasted.", percent: -0.01),
    .init(id: 17, tier: 2, zhTag: "中吉", enTag: "Fortunate", zhDesc: "偶得一壶千年醉仙酿，饮下后大醉三日，醒来发现灵力自行运转了三十六周天。", enDesc: "A rare brew cycles your chi for you.", percent: 0.06),
    .init(id: 18, tier: 2, zhTag: "中凶", enTag: "Unlucky", zhDesc: "探索秘境时误触传送阵，被传送到了一片灵气枯竭的荒漠，灵力逸散严重。", enDesc: "A teleport array drops you in a dead desert.", percent: -0.02),
    .init(id: 19, tier: 2, zhTag: "大吉", enTag: "Great Luck", zhDesc: "路见不平拔刀相助，救下的凡人竟是某位大能转世，获赠一道护体灵光。", enDesc: "The one you save grants you a ward.", percent: 0.06),
    .init(id: 20, tier: 2, zhTag: "中凶", enTag: "Unlucky", zhDesc: "炼化妖丹时贪功冒进，妖丹中的残魂冲击识海，让你头痛欲裂。", enDesc: "A demon core lashes back at your mind.", percent: -0.02),
    .init(id: 21, tier: 3, zhTag: "大吉", enTag: "Great Luck", zhDesc: "凝视虚空裂缝，不仅未受其害，反而在混沌中捕捉到一丝空间法则。", enDesc: "A void crack reveals a law of space.", percent: 0.08),
    .init(id: 22, tier: 3, zhTag: "大凶", enTag: "Great Loss", zhDesc: "被域外天魔神念扫过，神魂受创，忘记了自己是谁一炷香时间。", enDesc: "A demon thought leaves your spirit torn.", percent: -0.03),
    .init(id: 23, tier: 3, zhTag: "中吉", enTag: "Fortunate", zhDesc: "梦游太虚，误入仙人棋局，虽看不懂棋路，仅观棋势便让灵海沸腾。", enDesc: "An immortal chessboard stirs your sea of chi.", percent: 0.04),
    .init(id: 24, tier: 3, zhTag: "中凶", enTag: "Unlucky", zhDesc: "试图推演天机，却被天道反噬，双目流血，损耗了十年寿元对应的灵力。", enDesc: "Heaven's backlash costs you years of chi.", percent: -0.02),
    .init(id: 25, tier: 3, zhTag: "大吉", enTag: "Great Luck", zhDesc: "枯坐枯树下百年，见枯木逢春发芽，领悟\"生死轮回\"之意。", enDesc: "A dead tree teaches you rebirth.", percent: 0.06),
    .init(id: 26, tier: 3, zhTag: "中凶", enTag: "Unlucky", zhDesc: "遭遇时空乱流，身体虽然未动，但体内灵力却被时光冲刷倒退了数月。", enDesc: "Time flow washes months of chi away.", percent: -0.02),
    .init(id: 27, tier: 3, zhTag: "中吉", enTag: "Fortunate", zhDesc: "随手点化的一块顽石竟然生出灵智，顽石感激，回馈了一股先天土灵气。", enDesc: "An awakened stone returns earth chi.", percent: 0.04),
    .init(id: 28, tier: 3, zhTag: "大凶", enTag: "Great Loss", zhDesc: "你的本命法宝产生了一丝自我意识，试图反客为主，你不得不消耗灵力镇压。", enDesc: "Your treasure rebels and drains your chi.", percent: -0.03),
    .init(id: 29, tier: 3, zhTag: "大吉", enTag: "Great Luck", zhDesc: "天降流星，你接住陨铁，其中蕴含的星辰之力直接灌体而入。", enDesc: "A fallen star floods you with power.", percent: 0.08),
    .init(id: 30, tier: 3, zhTag: "中凶", enTag: "Unlucky", zhDesc: "误食一株虽然珍稀但属性相冲的万年灵草，体内冰火两重天。", enDesc: "A rare herb tears your body apart.", percent: -0.02),
    .init(id: 31, tier: 4, zhTag: "特吉", enTag: "Epic Luck", zhDesc: "呼吸之间引发天地共鸣，方圆百里的灵气如漏斗般向你倒灌而来。", enDesc: "Heaven and earth pour chi into you.", percent: 0.08),
    .init(id: 32, tier: 4, zhTag: "大凶", enTag: "Great Loss", zhDesc: "强行融合两种截然不同的道法，导致体内小世界崩塌一角。", enDesc: "Clashing Daos crack your inner world.", percent: -0.03),
    .init(id: 33, tier: 4, zhTag: "大吉", enTag: "Great Luck", zhDesc: "你的神识化身千万游历凡尘，收集了万家香火愿力，铸就不灭金身。", enDesc: "Countless avatars forge your golden body.", percent: 0.06),
    .init(id: 34, tier: 4, zhTag: "中凶", enTag: "Unlucky", zhDesc: "遭遇\"天人五衰\"的提前预警，头发突然花白，灵力如漏水的桶般流失。", enDesc: "Heaven's decline drains your chi away.", percent: -0.02),
    .init(id: 35, tier: 4, zhTag: "特吉", enTag: "Epic Luck", zhDesc: "一眼看穿了某处上古禁制的阵眼，随手破阵，吸干了阵法积攒万年的能量。", enDesc: "You break an ancient seal and absorb its power.", percent: 0.08),
    .init(id: 36, tier: 4, zhTag: "大凶", enTag: "Great Loss", zhDesc: "过于强大的气息引来了传说中的神兽鲲鹏，被它随口吸走了一口精气。", enDesc: "Kunpeng steals a mouthful of your essence.", percent: -0.03),
    .init(id: 37, tier: 4, zhTag: "大吉", enTag: "Great Luck", zhDesc: "在极寒之地打喷嚏，竟冻结了空间，意外领悟了绝对零度的真谛。", enDesc: "A sneeze in frost freezes space itself.", percent: 0.06),
    .init(id: 38, tier: 4, zhTag: "中凶", enTag: "Unlucky", zhDesc: "你的心境过于完美，反而引起了天道的嫉妒，降下一道无形心火烧灼灵根。", enDesc: "Heaven's envy scorches your spirit root.", percent: -0.02),
    .init(id: 39, tier: 4, zhTag: "大吉", enTag: "Great Luck", zhDesc: "观摩星系生灭，在脑海中模拟宇宙大爆炸，灵力呈爆发式增长。", enDesc: "Starfall visions make your chi surge.", percent: 0.06),
    .init(id: 40, tier: 4, zhTag: "大凶", enTag: "Great Loss", zhDesc: "不小心踩死了一只背负大因果的蚂蚁，沾染业力，修为受阻。", enDesc: "Karmic debt slows your cultivation.", percent: -0.02),
    .init(id: 41, tier: 5, zhTag: "奇遇", enTag: "Rare Luck", zhDesc: "九天玄雷即将落下，你却对天怒吼一声，竟将雷云吼散了三分。", enDesc: "Your roar scatters the thunderclouds.", percent: 0.06),
    .init(id: 42, tier: 5, zhTag: "大劫", enTag: "Doom", zhDesc: "你的\"自我\"开始消散，差点化道归于天地，拼死才留住最后一丝灵智。", enDesc: "Your sense of self almost fades away.", percent: -0.04),
    .init(id: 43, tier: 5, zhTag: "神迹", enTag: "Miracle", zhDesc: "听到了来自上界的召唤，虽然只有半个音节，却让你的灵魂得到了升华。", enDesc: "A heavenly call lifts your soul.", percent: 0.08),
    .init(id: 44, tier: 5, zhTag: "大凶", enTag: "Great Loss", zhDesc: "渡心魔劫时，发现心魔竟然是穿越前的自己，道心产生巨大裂痕。", enDesc: "Your old self shatters your Dao heart.", percent: -0.03),
    .init(id: 45, tier: 5, zhTag: "奇遇", enTag: "Rare Luck", zhDesc: "踏入时光长河，看见了未来的自己回头一笑，顿时明悟了前路。", enDesc: "Your future self reveals the path ahead.", percent: 0.08),
    .init(id: 46, tier: 5, zhTag: "大凶", enTag: "Great Loss", zhDesc: "仙门虽开，却从中伸出一只枯槁的大手欲将你捏碎，你断尾求生才逃脱。", enDesc: "A withered hand nearly crushes you.", percent: -0.03),
    .init(id: 47, tier: 5, zhTag: "神迹", enTag: "Miracle", zhDesc: "你的身体已经半灵半仙，普通的灵石已无法满足你，你直接开始吞噬虚空风暴。", enDesc: "You devour storms from the void.", percent: 0.06),
    .init(id: 48, tier: 5, zhTag: "大凶", enTag: "Great Loss", zhDesc: "因为太强，被当前世界的位面意志排斥，强行挤压你的灵力储备。", enDesc: "The world itself crushes your reserves.", percent: -0.03),
    .init(id: 49, tier: 5, zhTag: "特吉", enTag: "Epic Luck", zhDesc: "与天道下了一盘棋，胜半子，窃取了一丝天道本源。", enDesc: "You steal a sliver of heaven's source.", percent: 0.08),
    .init(id: 50, tier: 5, zhTag: "大道", enTag: "Dao", zhDesc: "你在顿悟中触碰到了传说中的飞升之门，仅是门缝溢出的一缕仙气，便让你的灵海瞬间沸腾暴涨。", enDesc: "A wisp from the ascension gate floods your sea.", percent: 0.10)
]

private let storyTraditionalChineseLocalization: [Int: (tag: String, desc: String)] = [
    1: ("小吉", "晨起吐納時，恰逢紫氣東來，意外吸入了一縷純淨的天地靈氣。"),
    2: ("小凶", "貪吃凡間的糖葫蘆，導致腹中濁氣鬱結，不得不耗費靈力將其逼出。"),
    3: ("小吉", "在後山劈柴時，無意中揮出符合自然韻律的一斧，頓悟了一絲力之極意。"),
    4: ("小凶", "打坐時被一隻靈蚊叮咬在眉心，心浮氣躁，經脈逆行了一周天。"),
    5: ("中吉", "路過藏經閣，撿到師兄夾在書頁裡的一張修煉心得殘頁。"),
    6: ("小凶", "偷看同門練劍走神，腳下一滑摔進荷花池，嗆了幾口淤泥水。"),
    7: ("小吉", "偶遇一隻受傷的靈狐，餵了它一顆止血草，靈狐離去時留下了一枚靈果。"),
    8: ("中凶", "嘗試煉製辟穀丹時炸爐，被黑煙熏得三天洗不掉，吸入了少許丹毒。"),
    9: ("小吉", "下雨天在屋簷下聽雨，心境空靈，感覺與水靈氣的親和度提升了。"),
    10: ("小凶", "坊市淘寶被騙，買到一本假的《絕世秘籍》，氣得急火攻心。"),
    11: ("中吉", "誤入一處前人遺留的聚靈殘陣，雖陣法破損，但殘留靈壓讓你受益匪淺。"),
    12: ("中凶", "閉關時想起昔日仇家，心魔滋生，幻象叢生導致真氣反噬。"),
    13: ("大吉", "在深潭邊觀摩蛟龍蛻皮，參悟出「破後而立」的道理，修為瓶頸鬆動。"),
    14: ("中凶", "強行修煉殘缺的古法，雖然威力大增，但損傷了部分本源根基。"),
    15: ("中吉", "宗門靈獸園暴動，你安撫了一頭暴躁的雷犀，它反哺了你一道精純雷元。"),
    16: ("小凶", "因為太久沒有渡劫，被路過的低階雷劫誤劈了一下，外焦裡嫩。"),
    17: ("中吉", "偶得一壺千年醉仙釀，飲下後大醉三日，醒來發現靈力自行運轉了三十六周天。"),
    18: ("中凶", "探索秘境時誤觸傳送陣，被傳送到了一片靈氣枯竭的荒漠，靈力逸散嚴重。"),
    19: ("大吉", "路見不平拔刀相助，救下的凡人竟是某位大能轉世，獲贈一道護體靈光。"),
    20: ("中凶", "煉化妖丹時貪功冒進，妖丹中的殘魂衝擊識海，讓你頭痛欲裂。"),
    21: ("大吉", "凝視虛空裂縫，不僅未受其害，反而在混沌中捕捉到一絲空間法則。"),
    22: ("大凶", "被域外天魔神念掃過，神魂受創，忘記了自己是誰一炷香時間。"),
    23: ("中吉", "夢遊太虛，誤入仙人棋局，雖看不懂棋路，僅觀棋勢便讓靈海沸騰。"),
    24: ("中凶", "試圖推演天機，卻被天道反噬，雙目流血，損耗了十年壽元對應的靈力。"),
    25: ("大吉", "枯坐枯樹下百年，見枯木逢春發芽，領悟「生死輪迴」之意。"),
    26: ("中凶", "遭遇時空亂流，身體雖然未動，但體內靈力卻被時光沖刷倒退了數月。"),
    27: ("中吉", "隨手點化的一塊頑石竟然生出靈智，頑石感激，回饋了一股先天土靈氣。"),
    28: ("大凶", "你的本命法寶產生了一絲自我意識，試圖反客為主，你不得不消耗靈力鎮壓。"),
    29: ("大吉", "天降流星，你接住隕鐵，其中蘊含的星辰之力直接灌體而入。"),
    30: ("中凶", "誤食一株雖然珍稀但屬性相沖的萬年靈草，體內冰火兩重天。"),
    31: ("特吉", "呼吸之間引發天地共鳴，方圓百里的靈氣如漏斗般向你倒灌而來。"),
    32: ("大凶", "強行融合兩種截然不同的道法，導致體內小世界崩塌一角。"),
    33: ("大吉", "你的神識化身千萬遊歷凡塵，收集了萬家香火願力，鑄就不滅金身。"),
    34: ("中凶", "遭遇「天人五衰」的提前預警，頭髮突然花白，靈力如漏水的桶般流失。"),
    35: ("特吉", "一眼看穿了某處上古禁制的陣眼，隨手破陣，吸乾了陣法積攢萬年的能量。"),
    36: ("大凶", "過於強大的氣息引來了傳說中的神獸鯤鵬，被它隨口吸走了一口精氣。"),
    37: ("大吉", "在極寒之地打噴嚏，竟凍結了空間，意外領悟了絕對零度的真諦。"),
    38: ("中凶", "你的心境過於完美，反而引起了天道的嫉妒，降下一道無形心火燒灼靈根。"),
    39: ("大吉", "觀摩星系生滅，在腦海中模擬宇宙大爆炸，靈力呈爆發式增長。"),
    40: ("大凶", "不小心踩死了一隻背負大因果的螞蟻，沾染業力，修為受阻。"),
    41: ("奇遇", "九天玄雷即將落下，你卻對天怒吼一聲，竟將雷雲吼散了三分。"),
    42: ("大劫", "你的「自我」開始消散，差點化道歸於天地，拼死才留住最後一絲靈智。"),
    43: ("神蹟", "聽到了來自上界的召喚，雖然只有半個音節，卻讓你的靈魂得到了昇華。"),
    44: ("大凶", "渡心魔劫時，發現心魔竟然是穿越前的自己，道心產生巨大裂痕。"),
    45: ("奇遇", "踏入時光長河，看見了未來的自己回頭一笑，頓時明悟了前路。"),
    46: ("大凶", "仙門雖開，卻從中伸出一隻枯槁的大手欲將你捏碎，你斷尾求生才逃脫。"),
    47: ("神蹟", "你的身體已經半靈半仙，普通的靈石已無法滿足你，你直接開始吞噬虛空風暴。"),
    48: ("大凶", "因為太強，被當前世界的位面意志排斥，強行擠壓你的靈力儲備。"),
    49: ("特吉", "與天道下了一盤棋，勝半子，竊取了一絲天道本源。"),
    50: ("大道", "你在頓悟中觸碰到了傳說中的飛升之門，僅是門縫溢出的一縷仙氣，便讓你的靈海瞬間沸騰暴漲。")
]

private let storyJapaneseLocalization: [Int: (tag: String, desc: String)] = [
    1: ("小吉", "朝の吐納の最中、東から紫気が差し込み、純粋な天地霊気をひと筋吸い込んだ。"),
    2: ("小凶", "俗世の糖葫蘆を食べすぎて濁気が腹に溜まり、霊力を使って追い出すはめになった。"),
    3: ("小吉", "裏山で薪を割る最中、自然の律動に沿う一斧を放ち、力の真意を少し悟った。"),
    4: ("小凶", "瞑想中に霊蚊に眉間を刺され、心が乱れ、経脈が一周逆流した。"),
    5: ("中吉", "蔵経閣の前を通りかかった時、先輩が本に挟んだ修行心得の切れ端を拾った。"),
    6: ("小凶", "同門の剣稽古に見惚れて足を滑らせ、蓮池に落ちて泥水を飲んでしまった。"),
    7: ("小吉", "傷ついた霊狐に止血草を与えると、去り際に霊果を一つ残してくれた。"),
    8: ("中凶", "辟穀丹の錬成中に炉が爆ぜ、黒煙に包まれて丹毒を少し吸い込んだ。"),
    9: ("小吉", "雨の日に軒下で雨音を聞いているうちに心境が澄み、水霊気との親和が高まった。"),
    10: ("小凶", "市で騙されて偽物の『絶世秘籍』を買わされ、怒りで気が逆上した。"),
    11: ("中吉", "先人の遺した聚霊陣の残骸に迷い込み、壊れていても残留霊圧から大きな益を得た。"),
    12: ("中凶", "閉関中に昔の仇を思い出し、心魔が育って真気の逆噴を招いた。"),
    13: ("大吉", "深潭で蛟龍の脱皮を見て、『破れてこそ立つ』の理を悟り、瓶頸が緩んだ。"),
    14: ("中凶", "欠けた古法を無理に修めた結果、威力は増したが本源の一部を損ねた。"),
    15: ("中吉", "宗門の霊獣園が暴走したが、荒ぶる雷犀をなだめたことで精純な雷元を返された。"),
    16: ("小凶", "長く渡劫していなかったため、通りすがりの低階雷劫に誤って打たれ、こんがり焼けた。"),
    17: ("中吉", "千年仙醸を手に入れて三日三晩酔い潰れ、目覚めると霊力が三十六周天も巡っていた。"),
    18: ("中凶", "秘境探索中に転送陣を踏み、霊気の枯れた荒漠に飛ばされて霊力が大きく散った。"),
    19: ("大吉", "弱きを助けて救った凡人が大能の転生体で、護体霊光を授けてくれた。"),
    20: ("中凶", "妖丹を煉化する際に功を焦り、残魂が識海を打って激しい頭痛に襲われた。"),
    21: ("大吉", "虚空の裂け目を見つめるうち、害を受けるどころか空間法則の一端を掴んだ。"),
    22: ("大凶", "域外天魔の神念がかすめ、魂が傷つき、しばし自分が誰かも分からなくなった。"),
    23: ("中吉", "太虚を彷徨う夢の中で仙人の棋局に迷い込み、盤面を見るだけで霊海が沸いた。"),
    24: ("中凶", "天機を推し量ろうとして天道の反噬を受け、両目から血を流し十年分の霊力を失った。"),
    25: ("大吉", "枯木の下に百年座し、春に芽吹く瞬間を見て『生死輪廻』の意を悟った。"),
    26: ("中凶", "時空乱流に遭い、体は動かぬまま体内霊力だけが数か月分巻き戻された。"),
    27: ("中吉", "何気なく啓いた石に霊智が宿り、その感謝として先天土霊気を返してくれた。"),
    28: ("大凶", "本命法宝が自我を芽生えさせ、主導権を奪おうとしたため、霊力を費やして鎮圧した。"),
    29: ("大吉", "流星が落ち、その隕鉄を受け止めた瞬間、星辰の力が体内へ雪崩れ込んだ。"),
    30: ("中凶", "希少だが相性の悪い万年霊草を誤食し、体内が氷火相剋の地獄となった。"),
    31: ("特吉", "ひと呼吸で天地が共鳴し、百里四方の霊気が漏斗のように一気に流れ込んできた。"),
    32: ("大凶", "相反する二つの道法を無理に融合し、体内小世界の一角が崩れた。"),
    33: ("大吉", "神識の分身が俗世を巡り万家の願力を集め、不滅金身を鍛え上げた。"),
    34: ("中凶", "天人五衰の前触れに遭い、髪が一気に白くなり、霊力が桶の水のように漏れ出した。"),
    35: ("特吉", "上古禁制の陣眼を一目で見抜き、軽く破っただけで万年蓄えた力を吸い尽くした。"),
    36: ("大凶", "強すぎる気配が伝説の神獣・鯤鵬を引き寄せ、精気をひと息で吸われた。"),
    37: ("大吉", "極寒の地でくしゃみをした拍子に空間まで凍らせ、絶対零度の真意を悟った。"),
    38: ("中凶", "心境があまりに完璧だったため天道の嫉妬を招き、無形の心火が霊根を焼いた。"),
    39: ("大吉", "星系の生滅を観想し、宇宙創生を脳内で再現したことで霊力が爆発的に増した。"),
    40: ("大凶", "大因果を背負う蟻をうっかり踏み潰し、業力に染まって修為が阻まれた。"),
    41: ("奇遇", "九天玄雷が落ちる寸前、天に向かって一喝すると雷雲が三割ほど散った。"),
    42: ("大厄", "『自我』が溶け始め、危うく化道して天地へ還りかけたが、最後の一縷の理性を守り切った。"),
    43: ("神跡", "上界からの呼び声を耳にした。半音にも満たないその響きだけで魂が昇華した。"),
    44: ("大凶", "心魔劫の最中、その心魔が転生前の自分自身だと気づき、道心に大きな亀裂が走った。"),
    45: ("奇遇", "時の長河に足を踏み入れると、未来の自分が振り返って微笑み、進むべき道を悟った。"),
    46: ("大凶", "仙門が開いたが、そこから枯れた大手が伸びてきて、尾を切る覚悟でようやく逃れた。"),
    47: ("神跡", "体はすでに半霊半仙となり、普通の霊石では足りず、虚空の嵐を直接飲み込み始めた。"),
    48: ("大凶", "あまりに強くなりすぎたため、この世界の位面意志に排斥され、霊力備蓄を圧し潰された。"),
    49: ("特吉", "天道と碁を打ち、半目勝って、その本源を一筋盗み取った。"),
    50: ("大道", "頓悟の最中、伝説の飛昇の門に触れた。扉の隙間から漏れた一筋の仙気だけで霊海が沸騰した。")
]

extension Color {
    init(hex: String) {
        var hexValue = hex
        if hexValue.hasPrefix("#") {
            hexValue.removeFirst()
        }
        var int: UInt64 = 0
        Scanner(string: hexValue).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}
