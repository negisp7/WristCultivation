//
//  PhoneSyncConflictOverlay.swift
//  Cultivation
//
//  双端重连后的玩法数据冲突选择弹窗
//

import SwiftUI

struct PhoneGameplaySyncConflictOverlay: View {
    let conflict: GameplaySyncConflictState
    let isConnectionReachable: Bool
    let onSelectSide: (GameplaySyncConflictSide) -> Void
    let onConfirmSelection: () -> Void

    @State private var showDiscardConfirm = false

    private var selectedSide: GameplaySyncConflictSide? {
        conflict.selectedSide
    }

    private var requiresSecondConfirm: Bool {
        guard let selectedSide else { return false }
        return selectedSide != conflict.recommendedSide
    }

    private var canConfirm: Bool {
        selectedSide != nil && isConnectionReachable
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.82)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Text(L.choose(
                    zh: "检测到修炼进度差异",
                    zhHant: "檢測到修煉進度差異",
                    ja: "修行進捗に差異が見つかりました",
                    en: "Progress Difference Detected"
                ))
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.white)

                Text(L.choose(
                    zh: "请选择以哪端玩法数据为准",
                    zhHant: "請選擇以哪端玩法資料為準",
                    ja: "どちらのゲーム進捗を基準にするか選択してください",
                    en: "Choose which gameplay data should be authoritative"
                ))
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white.opacity(0.72))

                HStack(spacing: 10) {
                    conflictCard(for: .phone)
                    conflictCard(for: .watch)
                }

                if !isConnectionReachable {
                    Text(L.choose(
                        zh: "连接不可用，等待手表重新连接后再同步",
                        zhHant: "連線不可用，等待手錶重新連線後再同步",
                        ja: "接続できません。Watch の再接続後に同期してください",
                        en: "Connection unavailable. Reconnect Watch to continue."
                    ))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Color(hex: "#FCA5A5"))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
                }

                Button {
                    guard canConfirm else { return }
                    if requiresSecondConfirm {
                        showDiscardConfirm = true
                    } else {
                        onConfirmSelection()
                    }
                } label: {
                    Text(L.choose(zh: "确定", zhHant: "確定", ja: "確定", en: "Confirm"))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(canConfirm ? .black : .white.opacity(0.42))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            Capsule()
                                .fill(
                                    canConfirm
                                    ? AnyShapeStyle(
                                        LinearGradient(
                                            colors: [Color(hex: "#FCD34D"), Color(hex: "#F59E0B")],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    : AnyShapeStyle(Color.white.opacity(0.1))
                                )
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canConfirm)
                .padding(.top, 4)
            }
            .padding(18)
            .frame(maxWidth: 360)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Color(red: 12 / 255, green: 16 / 255, blue: 25 / 255))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
            .padding(.horizontal, 16)

            if showDiscardConfirm {
                discardConfirmView
            }
        }
        .onChange(of: conflict.selectedSide) { _, new in
            if new == nil {
                showDiscardConfirm = false
            }
        }
    }

    @ViewBuilder
    private func conflictCard(for side: GameplaySyncConflictSide) -> some View {
        let snapshot = side == .phone ? conflict.phoneSnapshot : conflict.watchSnapshot
        let preview = previewData(from: snapshot)
        let isRecommended = side == conflict.recommendedSide
        let isSelected = side == conflict.selectedSide

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ZStack {
                    Circle()
                        .stroke(isSelected ? Color(hex: "#60A5FA") : Color.white.opacity(0.32), lineWidth: 1.2)
                        .frame(width: 16, height: 16)
                    if isSelected {
                        Circle()
                            .fill(Color(hex: "#60A5FA"))
                            .frame(width: 8, height: 8)
                    }
                }

                Text(side == .phone
                     ? L.choose(zh: "手机端", zhHant: "手機端", ja: "iPhone", en: "Phone")
                     : L.choose(zh: "手表端", zhHant: "手錶端", ja: "Watch", en: "Watch"))
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.white)

                Spacer(minLength: 0)

                if isRecommended {
                    Text(L.choose(zh: "推荐", zhHant: "推薦", ja: "推奨", en: "Recommended"))
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundColor(.black)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color(hex: "#FCD34D"))
                        )
                }
            }

            dividerRow
            valueRow(
                title: L.choose(zh: "轮回", zhHant: "輪迴", ja: "輪廻", en: "Cycles"),
                value: L.choose(
                    zh: "\(preview.ascensionCount) 次",
                    zhHant: "\(preview.ascensionCount) 次",
                    ja: "\(preview.ascensionCount) 回",
                    en: "\(preview.ascensionCount)"
                )
            )
            valueRow(
                title: L.choose(zh: "境界", zhHant: "境界", ja: "境界", en: "Realm"),
                value: preview.realmName
            )
            valueRow(
                title: L.choose(zh: "灵力", zhHant: "靈力", ja: "霊力", en: "Qi"),
                value: L.choose(
                    zh: "\(preview.qi.formatted()) 点",
                    zhHant: "\(preview.qi.formatted()) 點",
                    ja: "\(preview.qi.formatted()) 点",
                    en: preview.qi.formatted()
                )
            )
            valueRow(
                title: L.choose(zh: "残卷", zhHant: "殘卷", ja: "残巻", en: "Fragments"),
                value: L.choose(
                    zh: "\(preview.fragmentCount) 卷",
                    zhHant: "\(preview.fragmentCount) 卷",
                    ja: "\(preview.fragmentCount) 巻",
                    en: "\(preview.fragmentCount)"
                )
            )
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(minHeight: 188)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(
                    isSelected
                    ? Color(hex: "#60A5FA")
                    : (isRecommended ? Color(hex: "#FCD34D") : Color.white.opacity(0.12)),
                    lineWidth: isSelected ? 1.8 : 1.0
                )
        )
        .contentShape(Rectangle())
        .onTapGesture {
            onSelectSide(side)
        }
    }

    private var dividerRow: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .frame(height: 1)
            .padding(.vertical, 1)
    }

    private func valueRow(title: String, value: String) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white.opacity(0.62))
            Spacer(minLength: 0)
            Text(value)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white.opacity(0.92))
        }
    }

    private var discardConfirmView: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                Text(L.choose(
                    zh: "警告：确认丢弃较高进度？",
                    zhHant: "警告：確認丟棄較高進度？",
                    ja: "警告：高い進捗を破棄しますか？",
                    en: "Warning: Discard Higher Progress?"
                ))
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)

                Text(L.choose(
                    zh: "您选择了较低进度的数据。\n另一端较高修炼记录将被永久丢弃。",
                    zhHant: "您選擇了較低進度的資料。\n另一端較高修煉記錄將被永久丟棄。",
                    ja: "より低い進捗データを選択しています。\nもう一方の高い進捗は永久に破棄されます。",
                    en: "You selected the lower progress data.\nThe higher progress on the other side will be lost."
                ))
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white.opacity(0.78))
                .multilineTextAlignment(.center)

                HStack(spacing: 10) {
                    Button {
                        showDiscardConfirm = false
                    } label: {
                        Text(L.choose(zh: "返回重选", zhHant: "返回重選", ja: "戻って再選択", en: "Back"))
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white.opacity(0.88))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(
                                Capsule()
                                    .fill(Color.white.opacity(0.12))
                            )
                    }
                    .buttonStyle(.plain)

                    Button {
                        showDiscardConfirm = false
                        onConfirmSelection()
                    } label: {
                        Text(L.choose(zh: "确认丢弃", zhHant: "確認丟棄", ja: "破棄を確認", en: "Discard"))
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(
                                Capsule()
                                    .fill(Color(hex: "#FCA5A5"))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(18)
            .frame(maxWidth: 330)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(red: 26 / 255, green: 13 / 255, blue: 18 / 255))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 1)
            )
            .padding(.horizontal, 24)
        }
    }

    private func previewData(from snapshot: GameplaySnapshotV2) -> GameplaySyncPreviewData {
        GameplaySyncPreviewData(
            ascensionCount: snapshot.ascensionCount,
            realmName: Realm.by(id: snapshot.realmID)?.name ?? snapshot.realmID,
            qi: snapshot.qi,
            fragmentCount: snapshot.manualFragments.values.reduce(0, +)
        )
    }
}

private struct GameplaySyncPreviewData {
    let ascensionCount: Int
    let realmName: String
    let qi: Int
    let fragmentCount: Int
}
