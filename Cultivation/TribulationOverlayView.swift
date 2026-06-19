//
//  TribulationOverlayView.swift
//  Cultivation
//
//  Created by ChatGPT on 2026/1/28.
//

import SwiftUI
import AVKit

/// 手机端收到手表渡劫结果后，临时覆盖在首页上的虚拟 mp4 动画层
struct TribulationOverlayView: View {
    @Environment(CultivationState.self) private var state
    
    @State private var player = AVPlayer()
    @State private var hasStarted = false
    
    var body: some View {
        ZStack {
            Color.black.opacity(0.9)
                .ignoresSafeArea()
            
            VideoPlayer(player: player)
                .onAppear {
                    startIfNeeded()
                }
        }
    }
    
    private func startIfNeeded() {
        guard !hasStarted else { return }
        hasStarted = true
        
        // 根据 success / failure 选择对应的渡劫结果视频
        let name: String
        if state.tribulationResult == "success" {
            // 渡劫成功：使用 tribulation-success.mp4
            name = "tribulation-success"
        } else {
            // 渡劫失败：使用 tribulation-fail.mp4
            name = "tribulation-fail"
        }
        
        guard let url = Bundle.main.url(forResource: name, withExtension: "mp4") else {
            // 如果暂时没有资源文件，则直接结束覆盖层
            DispatchQueue.main.async {
                self.state.tribulationResult = nil
            }
            return
        }
        
        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak state] _ in
            // 播放结束后移除覆盖层
            state?.tribulationResult = nil
        }
        
        player.play()
    }
}

