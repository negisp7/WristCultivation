import Foundation

enum BattleSoundEffect: String, CaseIterable {
    case magicShield = "法宝护体"
    case cloudPalm = "排云掌法"
    case divineThunder = "神雷轰击"
    case flyingSword = "御剑飞刺"

    var fileName: String { rawValue }
}

enum JourneyNormalTaskKind: String, CaseIterable {
    case alchemy
    case meditation
    case gathering
    case waterfall
    case spiritWandering
    case swordTraining

    var title: String {
        switch self {
        case .alchemy:
            return L.choose(zh: "炼丹", zhHant: "煉丹", ja: "錬丹", en: "Alchemy")
        case .meditation:
            return L.choose(zh: "打坐", zhHant: "打坐", ja: "座禅", en: "Meditation")
        case .gathering:
            return L.choose(zh: "采集", zhHant: "採集", ja: "採集", en: "Gathering")
        case .waterfall:
            return L.choose(zh: "观瀑", zhHant: "觀瀑", ja: "瀑布観想", en: "Waterfall")
        case .spiritWandering:
            return L.choose(zh: "神游", zhHant: "神遊", ja: "神遊", en: "Spirit Roaming")
        case .swordTraining:
            return L.choose(zh: "练剑", zhHant: "練劍", ja: "剣修練", en: "Sword Training")
        }
    }

    var animationFolderName: String {
        switch self {
        case .alchemy:
            return "N-01"
        case .meditation:
            return "N-02"
        case .gathering:
            return "N-03"
        case .waterfall:
            return "N-04"
        case .spiritWandering:
            return "N-05"
        case .swordTraining:
            return "N-06"
        }
    }

    init(item: CloudItem) {
        switch item.id {
        case "yellow_dragon_pill", "golden_marrow_pellet":
            self = .alchemy
        case "jade_pool_lotus_seed", "spirit_gathering_pill":
            self = .meditation
        case "jade_marrow_mushroom", "purple_monkey_flower":
            self = .gathering
        case "heavenfruit", "millennium_stalactite_essence":
            self = .waterfall
        case "millennium_ginseng", "nine_leaf_lingzhi":
            self = .spiritWandering
        case "tribulation_charcoal":
            self = .swordTraining
        default:
            self = .gathering
        }
    }
}

struct JourneyEventAnimationClip: Hashable, Identifiable {
    let folderName: String

    var id: String { folderName }

    static func n(for item: CloudItem) -> JourneyEventAnimationClip {
        let kind = JourneyNormalTaskKind(item: item)
        return JourneyEventAnimationClip(folderName: kind.animationFolderName)
    }

    static func randomSR(isPositive: Bool) -> JourneyEventAnimationClip {
        if isPositive {
            return pick(from: ["SR-B-01", "SR-B-02", "SR-B-03"])
        }
        return pick(from: ["SR-D-01", "SR-D-02", "SR-D-03"])
    }

    static func sr(for kind: StatusEffectKind) -> JourneyEventAnimationClip {
        switch kind {
        case .tianGuangZhaXian:
            return JourneyEventAnimationClip(folderName: "SR-B-01")
        case .xiangYunRuiQi:
            return JourneyEventAnimationClip(folderName: "SR-B-02")
        case .changMeiDianHua:
            return JourneyEventAnimationClip(folderName: "SR-B-03")
        case .zouHuoRuMo:
            return JourneyEventAnimationClip(folderName: "SR-D-01")
        case .yaoWuMiShen:
            return JourneyEventAnimationClip(folderName: "SR-D-02")
        case .qiYunDiMi:
            return JourneyEventAnimationClip(folderName: "SR-D-03")
        case .daoXinTongMing, .daoXinJianDing:
            return JourneyEventAnimationClip(folderName: "SR-B-02")
        case .daoXinMengChen, .daoXinDongYao:
            return JourneyEventAnimationClip(folderName: "SR-D-03")
        }
    }

    static func randomSSR() -> JourneyEventAnimationClip {
        pick(from: ["SSR-01", "SSR-02"])
    }

    static func ssr(for reward: SSRRewardKindV2) -> JourneyEventAnimationClip {
        switch reward {
        case .opportunity:
            return JourneyEventAnimationClip(folderName: "SSR-01")
        case .manualFragment:
            return JourneyEventAnimationClip(folderName: "SSR-02")
        }
    }

    private static func pick(from folders: [String]) -> JourneyEventAnimationClip {
        JourneyEventAnimationClip(folderName: folders.randomElement() ?? folders[0])
    }
}

enum JourneyEventAnimationResolver {
    static func frameURLs(for clip: JourneyEventAnimationClip, bundle: Bundle = .main) -> [URL] {
        let fileManager = FileManager.default

        if let resourceURL = bundle.resourceURL {
            let folderURL = resourceURL.appendingPathComponent(clip.folderName, isDirectory: true)
            if let frameURLs = try? fileManager.contentsOfDirectory(
                at: folderURL,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) {
                let sorted = sortedFrameURLs(frameURLs.filter { $0.pathExtension.lowercased() == "jpg" })
                if !sorted.isEmpty {
                    return sorted
                }
            }
        }

        if let urls = bundle.urls(forResourcesWithExtension: "jpg", subdirectory: clip.folderName) {
            let sorted = sortedFrameURLs(urls)
            if !sorted.isEmpty {
                return sorted
            }
        }

        let fallbackURLs = bundle.urls(forResourcesWithExtension: "jpg", subdirectory: nil) ?? []
        let filtered = fallbackURLs.filter { url in
            url.deletingPathExtension().lastPathComponent.hasPrefix("\(clip.folderName)_")
        }
        return sortedFrameURLs(filtered)
    }

    static func audioURL(for clip: JourneyEventAnimationClip, bundle: Bundle = .main) -> URL? {
        if let resourceURL = bundle.resourceURL {
            let nestedURL = resourceURL
                .appendingPathComponent(clip.folderName, isDirectory: true)
                .appendingPathComponent("\(clip.folderName).mp3")
            if FileManager.default.fileExists(atPath: nestedURL.path) {
                return nestedURL
            }
        }

        if let nestedURL = bundle.url(forResource: clip.folderName, withExtension: "mp3", subdirectory: clip.folderName) {
            return nestedURL
        }

        return bundle.url(forResource: clip.folderName, withExtension: "mp3")
    }

    private static func sortedFrameURLs(_ urls: [URL]) -> [URL] {
        urls.sorted { lhs, rhs in
            let lhsIndex = frameIndex(of: lhs)
            let rhsIndex = frameIndex(of: rhs)
            if lhsIndex != rhsIndex {
                return lhsIndex < rhsIndex
            }
            return lhs.lastPathComponent < rhs.lastPathComponent
        }
    }

    private static func frameIndex(of url: URL) -> Int {
        let name = url.deletingPathExtension().lastPathComponent
        guard let suffix = name.split(separator: "_").last else {
            return 0
        }
        return Int(suffix) ?? 0
    }
}
