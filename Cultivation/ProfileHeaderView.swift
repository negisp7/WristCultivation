//
//  ProfileHeaderView.swift
//  Cultivation
//
//  Created by Anting Li on 2026/1/12.
//

import SwiftUI
import PhotosUI

struct ProfileHeaderView: View {
    var isSnapshot: Bool = false
    
    @State private var avatarImage: UIImage? = CultivationStorage.shared.loadAvatar()
    @State private var selectedItem: PhotosPickerItem?
    @State private var isSoundOn: Bool = BackgroundAudioManager.shared.isEnabled
    @State private var membership = MembershipManager.shared
    var onShare: () -> Void
    /// 点击 VIP 按钮时触发，由上层决定如何展示会员弹窗
    var onShowVIP: () -> Void = {}
    var onTapTitle: () -> Void = {}
    
    @State private var nickname: String = CultivationStorage.shared.loadNickname()

    private var equippedChoice: ProfileTitleChoice {
        if let active = membership.activeTitle {
            return .unlocked(active)
        }
        return .daoYou
    }

    private var titleDisplayText: String {
        equippedChoice.displayName
    }

    private var titleTheme: ProfileTitleTheme {
        equippedChoice.theme
    }

    var body: some View {
        HStack(spacing: 12) {

            PhotosPicker(
                selection: $selectedItem,
                matching: .images,
                photoLibrary: .shared()
            ) {
                avatarView
            }
            .onChange(of: selectedItem) { _, new in
                loadImage(from: new)
            }

            VStack(alignment: .leading, spacing: 6) {
                NicknameCapsuleView(
                    nickname: $nickname,
                    titleText: titleDisplayText,
                    titleTheme: titleTheme,
                    canSelectTitle: !isSnapshot,
                    onTapTitle: onTapTitle
                )
            }

            Spacer()
            
            if !isSnapshot {
                HStack(spacing: 8) {
                    // VIP 按钮
                    Button {
                        onShowVIP()
                    } label: {
                        Image("vip")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 30, height: 30)
                            .padding(3)
                            .background(Color.black.opacity(0.4))
                            .clipShape(Circle())
                    }
                    
                    // 背景音乐开关
                    Button {
                        isSoundOn.toggle()
                        BackgroundAudioManager.shared.setEnabled(isSoundOn)
                    } label: {
                        Image(systemName: isSoundOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                            .foregroundColor(.cyan)
                            .font(.system(size: 18, weight: .medium))
                            .frame(width: 36, height: 36)
                            .background(Color.black.opacity(0.4))
                            .clipShape(Circle())
                    }
                    
                    // 分享按钮
                    Button(action: onShare) {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundColor(.cyan)
                            .font(.system(size: 20, weight: .medium))
                            .frame(width: 36, height: 36)
                            .background(Color.black.opacity(0.4))
                            .clipShape(Circle())
                    }
                }
            }
        }
        .padding(.top, 12)
        .padding(.horizontal, 20)
    }
    
    // MARK: - Avatar View
    private var avatarView: some View {
        Group {
            if let avatarImage = avatarImage {
                Image(uiImage: avatarImage)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "person.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundColor(.white.opacity(0.8))
            }
        }
        .frame(width: 36, height: 36)
        .clipShape(Circle())
        .overlay(
            Circle()
                .stroke(Color.white.opacity(0.15))
        )
    }

    // MARK: - Load Image
    private func loadImage(from item: PhotosPickerItem?) {
        guard let item else { return }

        Task {
            if let data = try? await item.loadTransferable(type: Data.self),
               let uiImage = UIImage(data: data) {
                CultivationStorage.shared.saveAvatar(uiImage)
                await MainActor.run {
                    avatarImage = uiImage
                }
            }
        }
    }
}

private struct NicknameCapsuleView: View {

    @Binding var nickname: String
    var titleText: String = L.text("profile.title")
    var titleTheme: ProfileTitleTheme = .daoYou
    var canSelectTitle: Bool = false
    var onTapTitle: () -> Void = {}
    
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if canSelectTitle {
                Button(action: onTapTitle) {
                    titleLabel
                        .frame(minHeight: 24, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                titleLabel
                    .frame(minHeight: 24, alignment: .leading)
            }

            TextField(L.text("profile.placeholder"), text: $nickname)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
                .textFieldStyle(.plain)
                .frame(minHeight: 28, alignment: .leading)
                .focused($isFocused)
                .onSubmit {
                    saveNickname()
                }
                .onChange(of: isFocused) { _, focused in
                    if !focused {
                        saveNickname()
                    }
                }
                .onChange(of: nickname) { _, new in
                    if new.count > 10 {
                        nickname = String(new.prefix(10))
                    }
                }
        }
        .frame(minWidth: 132, alignment: .leading)
    }
    
    private func saveNickname() {
        CultivationStorage.shared.saveNickname(nickname)
    }

    private var titleLabel: some View {
        Text(titleText)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(titleTheme.textColor)
            .shadow(
                color: titleTheme.glowColor?.opacity(0.95) ?? .clear,
                radius: titleTheme.glowColor == nil ? 0 : 5
            )
    }
}

enum ProfileTitleChoice: Hashable, Identifiable {
    case daoYou
    case unlocked(TitleID)

    var id: String {
        switch self {
        case .daoYou:
            return "daoYou"
        case .unlocked(let title):
            return "unlocked.\(title.rawValue)"
        }
    }

    var titleID: TitleID? {
        switch self {
        case .daoYou:
            return nil
        case .unlocked(let title):
            return title
        }
    }

    var displayName: String {
        switch self {
        case .daoYou:
            return L.text("profile.title")
        case .unlocked(let title):
            return title.displayName
        }
    }

    var sourceDescription: String {
        switch self {
        case .daoYou:
            return L.choose(zh: "默认称号", zhHant: "默認稱號", ja: "デフォルト称号", en: "Default title")
        case .unlocked(.sanXiu):
            return L.choose(zh: "购买散修礼包获得", zhHant: "購買散修禮包獲得", ja: "散修ギフト購入で獲得", en: "Unlocked from Sanxiu gift")
        case .unlocked(.yuanShiZhenRen):
            return L.choose(zh: "仙途永享用户专属", zhHant: "仙途永享用戶專屬", ja: "永続特典ユーザー専属", en: "Exclusive to lifetime users")
        case .unlocked(.dongTianZhenRen):
            return L.choose(zh: "订阅洞天月令/年令获得", zhHant: "訂閱洞天月令/年令獲得", ja: "月額/年額の購読で獲得", en: "Unlocked from subscription")
        }
    }

    var theme: ProfileTitleTheme {
        switch self {
        case .daoYou:
            return .daoYou
        case .unlocked(.sanXiu):
            return .sanXiu
        case .unlocked(.yuanShiZhenRen):
            return .yuanShi
        case .unlocked(.dongTianZhenRen):
            return .dongTian
        }
    }
}

struct ProfileTitleTheme {
    let textColor: Color
    let glowColor: Color?
    let rowFillColor: Color
    let rowStrokeColor: Color

    static let daoYou = ProfileTitleTheme(
        textColor: .white.opacity(0.95),
        glowColor: nil,
        rowFillColor: Color(hex: "#0B1328").opacity(0.92),
        rowStrokeColor: Color(hex: "#2A3652").opacity(0.66)
    )

    static let sanXiu = ProfileTitleTheme(
        textColor: Color(hex: "#63C2FF"),
        glowColor: Color(hex: "#44AFFF"),
        rowFillColor: Color(hex: "#0D2743").opacity(0.72),
        rowStrokeColor: Color(hex: "#2D8DDB").opacity(0.85)
    )

    static let yuanShi = ProfileTitleTheme(
        textColor: Color(hex: "#F8D56A"),
        glowColor: Color(hex: "#F6C84E"),
        rowFillColor: Color(hex: "#3F2F06").opacity(0.56),
        rowStrokeColor: Color(hex: "#E4B541").opacity(0.82)
    )

    static let dongTian = ProfileTitleTheme(
        textColor: Color(hex: "#A8E0FF"),
        glowColor: Color(hex: "#88CFFF"),
        rowFillColor: Color(hex: "#12364C").opacity(0.62),
        rowStrokeColor: Color(hex: "#7CC9F5").opacity(0.85)
    )
}

private struct TitleSwitchPopupView: View {
    let options: [ProfileTitleChoice]
    let equipped: ProfileTitleChoice
    var onSelect: (ProfileTitleChoice) -> Void
    var onClose: () -> Void

    var body: some View {
        GeometryReader { geo in
            let rowHeight: CGFloat = 66
            let rowSpacing: CGFloat = 10
            let headerHeight: CGFloat = 74
            let estimatedRowsHeight = CGFloat(options.count) * rowHeight
                + CGFloat(max(0, options.count - 1)) * rowSpacing
            let estimatedPopupHeight = headerHeight + estimatedRowsHeight + 24
            let maxPopupHeight = min(geo.size.height * 0.72, 420)
            let popupHeight = min(max(estimatedPopupHeight, 168), maxPopupHeight)
            let popupWidth = min(336, geo.size.width - 56)
            let listHeight = max(72, popupHeight - headerHeight)

            ZStack {
                Color.black.opacity(0.62)
                    .ignoresSafeArea()
                    .onTapGesture(perform: onClose)

                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L.choose(zh: "称号", zhHant: "稱號", ja: "称号", en: "Titles"))
                                .font(.system(size: 24, weight: .heavy))
                                .foregroundStyle(.white)
                            Text(
                                L.choose(
                                    zh: "点击称号即可装备",
                                    zhHant: "點擊稱號即可裝備",
                                    ja: "タップですぐ装備",
                                    en: "Tap a title to equip"
                                )
                            )
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.55))
                        }

                        Spacer()

                        Button(action: onClose) {
                            Image(systemName: "xmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(Color.white.opacity(0.72))
                                .frame(width: 26, height: 26)
                                .background(Color.white.opacity(0.08))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 12)

                    Divider()
                        .background(Color.white.opacity(0.08))

                    ScrollView(showsIndicators: false) {
                        VStack(spacing: rowSpacing) {
                            ForEach(options) { option in
                                optionRow(option)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                    }
                    .frame(maxHeight: listHeight)
                }
                .frame(width: popupWidth, height: popupHeight, alignment: .top)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color(hex: "#080E1F").opacity(0.88))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color(hex: "#2B3958").opacity(0.72), lineWidth: 1)
                )
            }
        }
    }

    @ViewBuilder
    private func optionRow(_ option: ProfileTitleChoice) -> some View {
        let isEquipped = option == equipped
        let theme = option.theme
        Button {
            onSelect(option)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(option.displayName)
                        .font(.system(size: 24, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                        .foregroundStyle(theme.textColor)
                        .shadow(
                            color: theme.glowColor?.opacity(0.95) ?? .clear,
                            radius: theme.glowColor == nil ? 0 : 5
                        )

                    Text(option.sourceDescription)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.45))
                }

                Spacer(minLength: 10)

                if isEquipped {
                    Text(L.choose(zh: "已装备", zhHant: "已裝備", ja: "装備中", en: "Equipped"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color(hex: "#7FD1FF"))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(Color(hex: "#10385A").opacity(0.96))
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(Color(hex: "#2F90DB").opacity(0.9), lineWidth: 1)
                        )
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isEquipped ? theme.rowFillColor : Color(hex: "#0A1226").opacity(0.62))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        isEquipped ? theme.rowStrokeColor : Color(hex: "#243450").opacity(0.56),
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

struct ProfileTitlePickerOverlay: View {
    @Binding var isPresented: Bool
    @State private var membership = MembershipManager.shared

    private var equippedChoice: ProfileTitleChoice {
        if let active = membership.activeTitle {
            return .unlocked(active)
        }
        return .daoYou
    }

    private var availableTitleChoices: [ProfileTitleChoice] {
        let unlockedSet = Set(membership.selectableTitles)
        let knownOrder: [TitleID] = [.sanXiu, .yuanShiZhenRen, .dongTianZhenRen]
        var choices: [ProfileTitleChoice] = [.daoYou]

        for title in knownOrder where unlockedSet.contains(title) {
            choices.append(.unlocked(title))
        }

        let knownSet = Set(knownOrder)
        let remaining = membership.selectableTitles.filter { !knownSet.contains($0) }
        for title in remaining {
            choices.append(.unlocked(title))
        }

        return choices
    }

    var body: some View {
        if isPresented {
            TitleSwitchPopupView(
                options: availableTitleChoices,
                equipped: equippedChoice,
                onSelect: { choice in
                    membership.setActiveTitle(choice.titleID)
                    isPresented = false
                },
                onClose: { isPresented = false }
            )
            .transition(.opacity)
            .zIndex(1000)
        }
    }
}
