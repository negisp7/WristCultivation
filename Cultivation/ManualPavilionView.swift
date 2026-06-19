//
//  ManualPavilionView.swift
//  Cultivation
//

import SwiftUI

private let manualWoodDark = Color(red: 30/255, green: 22/255, blue: 16/255)
private let manualCardBackground = Color(red: 38/255, green: 28/255, blue: 20/255)
private let manualGoldBorder = Color(hex: "#FCD34D").opacity(0.55)
private let manualGoldText = Color(hex: "#FCD34D")
private let manualRedStamp = Color(hex: "#D62828")

struct ManualPavilionDialogPayload: Identifiable {
    let id = UUID()
    let title: String
    let content: String
    let highlightColor: Color
    let buttonLabel: String
}

struct ManualPavilionView: View {
    @Environment(CultivationState.self) private var state
    @State private var wechatShare = WechatShareService.shared
    var onShowDialog: (ManualPavilionDialogPayload) -> Void = { _ in }

    private var manualItems: [ManualDisplayItem] {
        ManualID.allCases.map { manual in
            let currentCount = min(manual.fragmentCount, state.manualFragments[manual.rawValue] ?? 0)
            return ManualDisplayItem(
                manualID: manual,
                ownedCount: currentCount,
                isMastered: state.unlockedManualIDs.contains(manual.rawValue),
                isReadyToAwaken: state.isManualReadyToAwaken(manual)
            )
        }
    }

    private var totalFragments: Int {
        manualItems.reduce(0) { $0 + $1.manualID.fragmentCount }
    }

    private var collectedCount: Int {
        manualItems.reduce(0) { $0 + $1.ownedCount }
    }

    var body: some View {
        ZStack {
            manualWoodDark.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        ForEach(manualItems, id: \.manualID.rawValue) { item in
                            ManualLibraryCard(item: item) {
                                handleTap(item)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 120)
                }
            }
        }
    }

    private var header: some View {
        HStack {
            HStack(spacing: 6) {
                Image(systemName: "book.closed.fill")
                    .foregroundColor(manualGoldText)
                Text(L.choose(zh: "秘籍阁", zhHant: "秘籍閣", ja: "秘籍閣", en: "Manual Pavilion"))
                    .font(.system(size: 22, weight: .bold, design: .serif))
                    .foregroundColor(.white)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 6) {
                if wechatShare.isWechatAvailable && state.shouldShowManualPavilionWechatShareEntry {
                    HStack(spacing: 6) {
                        Text(L.choose(
                            zh: "随机残卷1本",
                            zhHant: "隨機殘卷1本",
                            ja: "残巻1本",
                            en: "1 random fragment"
                        ))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(manualGoldText)

                        Button {
                            wechatShare.shareToWechatFriend(
                                source: .manualPavilion,
                                realmID: state.realmID
                            )
                        } label: {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.black)
                                .frame(width: 28, height: 28)
                                .background(manualGoldText)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Text(
                    L.choose(
                        zh: "仙经残卷 · \(collectedCount)/\(totalFragments)",
                        zhHant: "仙經殘卷 · \(collectedCount)/\(totalFragments)",
                        ja: "仙経残巻 · \(collectedCount)/\(totalFragments)",
                        en: "Fragments · \(collectedCount)/\(totalFragments)"
                    )
                )
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(manualGoldText.opacity(0.8))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    private func handleTap(_ item: ManualDisplayItem) {
        let manual = item.manualID

        if item.ownedCount == 0 {
            onShowDialog(
                ManualPavilionDialogPayload(
                    title: L.choose(zh: "仙门提示", zhHant: "仙門提示", ja: "仙門提示", en: "Cultivation Tip"),
                    content: L.choose(
                        zh: "此仙经尚未现世，请继续触发【天道机缘】收集残卷。",
                        zhHant: "此仙經尚未現世，請繼續觸發【天道機緣】收集殘卷。",
                        ja: "この仙経はまだ現世に現れていません。【天道機縁】を引き続き狙って残巻を集めてください。",
                        en: "This manual has not appeared yet. Keep triggering Heavenly Fortune to collect its fragments."
                    ),
                    highlightColor: manualGoldText,
                    buttonLabel: L.text("common.got_it")
                )
            )
        } else if item.isReadyToAwaken {
            state.beginPhoneManualAwakening(manual)
            return
        } else if item.isMastered {
            onShowDialog(
                ManualPavilionDialogPayload(
                    title: manual.title,
                    content: "\(manual.detailDescription)\n\n【\(manual.effectSummary)】",
                    highlightColor: manualGoldText,
                    buttonLabel: L.text("common.got_it")
                )
            )
        } else {
            let remain = manual.fragmentCount - item.ownedCount
            onShowDialog(
                ManualPavilionDialogPayload(
                    title: manual.title,
                    content: L.choose(
                        zh: "还差\(remain)卷方可参悟",
                        zhHant: "還差\(remain)卷方可參悟",
                        ja: "参悟まであと\(remain)巻です",
                        en: "\(remain) more fragment(s) needed to unlock"
                    ),
                    highlightColor: manualGoldText,
                    buttonLabel: L.text("common.got_it")
                )
            )
        }
    }
}

struct PhoneManualPavilionDialogOverlay: View {
    let payload: ManualPavilionDialogPayload
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.75)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                Text(payload.title)
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(payload.highlightColor)

                Text(payload.content)
                    .font(.system(size: 16))
                    .foregroundColor(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 24)

                Button(action: onDismiss) {
                    Text(payload.buttonLabel)
                        .font(.system(size: 18, weight: .bold))
                        .padding(.horizontal, 32)
                        .padding(.vertical, 14)
                        .background(payload.highlightColor)
                        .foregroundColor(.black)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(32)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color(red: 18/255, green: 22/255, blue: 28/255))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 0.5)
            )
            .padding(.horizontal, 32)
        }
        .transition(.opacity)
    }
}

private struct ManualLibraryCard: View {
    let item: ManualDisplayItem
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 16) {
                coverView

                VStack(alignment: .leading, spacing: 8) {
                    if item.ownedCount == 0 {
                        lockedContent
                    } else if item.isMastered {
                        masteredContent
                    } else if item.isReadyToAwaken {
                        readyContent
                    } else {
                        collectingContent
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(manualCardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(
                        (item.isMastered || item.isReadyToAwaken) ? manualGoldText.opacity(0.8) : manualGoldBorder.opacity(0.35),
                        lineWidth: (item.isMastered || item.isReadyToAwaken) ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var coverView: some View {
        if item.ownedCount == 0 {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white.opacity(0.06))

                Image(item.manualID.coverAssetName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .saturation(0)
                    .opacity(0.15)

                Image(systemName: "lock.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.white.opacity(0.3))
            }
            .frame(width: 64, height: 64)
        } else if item.isMastered {
            Image(item.manualID.coverAssetName)
                .resizable()
                .scaledToFill()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(manualGoldText.opacity(0.8), lineWidth: 1.5)
                )
                .shadow(color: manualGoldText.opacity(0.3), radius: 6, x: 0, y: 0)
        } else if item.isReadyToAwaken {
            Image(item.manualID.coverAssetName)
                .resizable()
                .scaledToFill()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(manualGoldText.opacity(0.8), lineWidth: 1.5)
                )
                .shadow(color: manualGoldText.opacity(0.25), radius: 5, x: 0, y: 0)
        } else {
            Image(item.manualID.coverAssetName)
                .resizable()
                .scaledToFill()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .saturation(0)
                .opacity(0.5)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color.white.opacity(0.15), lineWidth: 1)
                )
        }
    }

    private var lockedContent: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("？？")
                .font(.system(size: 15, weight: .semibold, design: .serif))
                .foregroundColor(.white.opacity(0.5))

            HStack(spacing: 4) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 10))
                Text(L.choose(
                    zh: "尚未获得任何仙经残卷",
                    zhHant: "尚未獲得任何仙經殘卷",
                    ja: "まだ仙経残巻を獲得していません",
                    en: "No fragments collected yet"
                ))
                .font(.system(size: 12))
            }
            .foregroundColor(.white.opacity(0.35))
        }
    }

    private var collectingContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(item.manualID.title)
                .font(.system(size: 16, weight: .bold, design: .serif))
                .foregroundColor(.white)

            let columns = item.manualID.fragmentCount <= 3
                ? Array(repeating: GridItem(.flexible(), spacing: 6), count: item.manualID.fragmentCount)
                : [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)]

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(item.manualID.fragmentDisplayNames.enumerated()), id: \.offset) { index, label in
                    fragmentCell(label: label, owned: index < item.ownedCount)
                }
            }
        }
    }

    private var masteredContent: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(item.manualID.title)
                    .font(.system(size: 16, weight: .bold, design: .serif))
                    .foregroundColor(.white)

                Spacer()

                Text(item.manualID.rarityLabel)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(manualGoldText)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .overlay(
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(manualGoldText.opacity(0.6), lineWidth: 1)
                    )
            }

            HStack(spacing: 8) {
                Text(L.choose(zh: "已大成", zhHant: "已大成", ja: "大成", en: "Mastered"))
                    .font(.system(size: 13, weight: .heavy, design: .serif))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(manualRedStamp)
                    )

                Image(systemName: "sparkle")
                    .font(.system(size: 12))
                    .foregroundColor(manualGoldText.opacity(0.6))
            }

            Text(item.manualID.effectSummary)
                .font(.system(size: 12))
                .foregroundColor(manualGoldText.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var readyContent: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(item.manualID.title)
                    .font(.system(size: 16, weight: .bold, design: .serif))
                    .foregroundColor(.white)

                Spacer()

                Text(L.choose(zh: "可参悟", zhHant: "可參悟", ja: "参悟可能", en: "Awaken"))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.black)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        Capsule()
                            .fill(manualGoldText)
                    )
            }

            Text(L.choose(
                zh: "残卷已集齐，点击参悟此仙经",
                zhHant: "殘卷已集齊，點擊參悟此仙經",
                ja: "残巻が揃いました。タップしてこの仙経を参悟",
                en: "All fragments collected. Tap to awaken this manual."
            ))
            .font(.system(size: 12))
            .foregroundColor(manualGoldText.opacity(0.9))
        }
    }

    private func fragmentCell(label: String, owned: Bool) -> some View {
        Text(owned ? label : L.choose(zh: "缺", zhHant: "缺", ja: "欠", en: "Missing"))
            .font(.system(size: 10, weight: owned ? .bold : .medium))
            .foregroundColor(owned ? manualGoldText : .white.opacity(0.4))
            .frame(maxWidth: .infinity, minHeight: 26)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(owned ? manualGoldText.opacity(0.15) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .stroke(
                        owned ? manualGoldText.opacity(0.7) : Color.white.opacity(0.2),
                        style: StrokeStyle(lineWidth: 1, dash: owned ? [] : [3])
                    )
            )
    }
}

private struct ManualDisplayItem {
    let manualID: ManualID
    let ownedCount: Int
    let isMastered: Bool
    let isReadyToAwaken: Bool
}

private extension ManualID {
    var coverAssetName: String {
        switch self {
        case .taiQingBaoLu: return "太清宝录"
        case .jiuTianXuanJing: return "九天玄经"
        case .yuJianZongJue: return "御剑总诀"
        case .wuXingXianDun: return "五行仙遁"
        case .taiYinZhenJing: return "太阴真经"
        case .mengZhongZhengDaoJue: return "梦中证道诀"
        }
    }

    var rarityLabel: String {
        switch self {
        case .taiQingBaoLu, .jiuTianXuanJing, .yuJianZongJue:
            return "SSR"
        case .wuXingXianDun, .taiYinZhenJing, .mengZhongZhengDaoJue:
            return "SR"
        }
    }

    var fragmentDisplayNames: [String] {
        switch self {
        case .taiQingBaoLu:
            return [
                L.choose(zh: "天元篇", zhHant: "天元篇", ja: "天元篇", en: "Heaven Scroll"),
                L.choose(zh: "地元篇", zhHant: "地元篇", ja: "地元篇", en: "Earth Scroll"),
                L.choose(zh: "人元篇", zhHant: "人元篇", ja: "人元篇", en: "Human Scroll")
            ]
        case .jiuTianXuanJing:
            return [
                L.choose(zh: "乾卷", zhHant: "乾卷", ja: "乾巻", en: "Qian"),
                L.choose(zh: "坤卷", zhHant: "坤卷", ja: "坤巻", en: "Kun"),
                L.choose(zh: "坎卷", zhHant: "坎卷", ja: "坎巻", en: "Kan"),
                L.choose(zh: "离卷", zhHant: "離卷", ja: "離巻", en: "Li")
            ]
        case .yuJianZongJue:
            return [
                L.choose(zh: "总诀式", zhHant: "總訣式", ja: "総訣式", en: "Core Form"),
                L.choose(zh: "破魔式", zhHant: "破魔式", ja: "破魔式", en: "Demon Break"),
                L.choose(zh: "斩邪式", zhHant: "斬邪式", ja: "斬邪式", en: "Evil Slash")
            ]
        case .wuXingXianDun:
            return [
                L.choose(zh: "阴遁卷", zhHant: "陰遁卷", ja: "陰遁巻", en: "Yin Escape"),
                L.choose(zh: "阳遁卷", zhHant: "陽遁卷", ja: "陽遁巻", en: "Yang Escape")
            ]
        case .taiYinZhenJing:
            return [
                L.choose(zh: "上卷·玄阴总纲", zhHant: "上卷·玄陰總綱", ja: "上巻・玄陰総綱", en: "Upper Volume"),
                L.choose(zh: "下卷·阴魔九变", zhHant: "下卷·陰魔九變", ja: "下巻・陰魔九変", en: "Lower Volume")
            ]
        case .mengZhongZhengDaoJue:
            return [
                L.choose(zh: "枕上篇", zhHant: "枕上篇", ja: "枕上篇", en: "Pillow Chapter"),
                L.choose(zh: "梦中篇", zhHant: "夢中篇", ja: "夢中篇", en: "Dream Chapter")
            ]
        }
    }

    var detailDescription: String {
        switch self {
        case .taiQingBaoLu:
            return L.choose(
                zh: "道门总纲，采天地清气入卷，讲究循序渐进、厚积薄发。",
                zhHant: "道門總綱，採天地清氣入卷，講究循序漸進、厚積薄發。",
                ja: "道門の総綱。天地の清気を取り込み、着実な積み重ねを重んじる。",
                en: "A foundational Daoist archive focused on steady accumulation and lasting momentum."
            )
        case .jiuTianXuanJing:
            return L.choose(
                zh: "九天玄光凝成经卷，讲究借天势入体，修行愈久，道行愈纯。",
                zhHant: "九天玄光凝成經卷，講究借天勢入體，修行愈久，道行愈純。",
                ja: "九天の玄光で綴られた経巻。天勢を借りて己に取り込み、修行を深める。",
                en: "A heavenly canon that channels celestial force directly into cultivation."
            )
        case .yuJianZongJue:
            return L.choose(
                zh: "剑意入骨，讲究一念驭剑、万法归锋，是斗法克敌的凌厉法门。",
                zhHant: "劍意入骨，講究一念馭劍、萬法歸鋒，是鬥法克敵的凌厲法門。",
                ja: "剣意を骨まで通し、一念で剣を御す。戦いに特化した鋭い法門。",
                en: "A sharp sword codex for decisive battle, where all intent converges into the blade."
            )
        case .wuXingXianDun:
            return L.choose(
                zh: "五行化遁，阴阳互转，最擅趋吉避凶、护体化劫。",
                zhHant: "五行化遁，陰陽互轉，最擅趨吉避凶、護體化劫。",
                ja: "五行を転じて遁術となし、禍を避けて身を守る護身の妙法。",
                en: "An evasive five-phase art focused on protection, reversal, and avoiding calamity."
            )
        case .taiYinZhenJing:
            return L.choose(
                zh: "太阴真经擅引月华入体，阴柔之力诡变难测，往往能在险局中扭转天机。",
                zhHant: "太陰真經擅引月華入體，陰柔之力詭變難測，往往能在險局中扭轉天機。",
                ja: "月華を引き入れて身に宿す陰柔の真経。危局を覆す妙を秘める。",
                en: "A lunar scripture of subtle and elusive force, capable of turning danger into opportunity."
            )
        case .mengZhongZhengDaoJue:
            return L.choose(
                zh: "梦中证道诀取法大梦春秋，讲究半醒半睡间悟道，于无形中积累修为。",
                zhHant: "夢中證道訣取法大夢春秋，講究半醒半睡間悟道，於無形中積累修為。",
                ja: "夢と覚醒の狭間で道を悟る秘訣。眠りの中でも修為を重ねる。",
                en: "A dream-born art that gathers cultivation quietly between sleep and waking."
            )
        }
    }
}
