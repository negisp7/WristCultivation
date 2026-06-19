//
//  VideoBackgroundView.swift
//  Cultivation Watch App
//
//  Created by Anting Li on 2026/1/12.
//

import SwiftUI
import AVFoundation

struct VideoBackground: WKInterfaceObjectRepresentable {
    var name: String
    var alpha: Double = 1.0
    let video = WKInterfaceInlineMovie()
    private var videoURL: URL? {
        Bundle.main.url(forResource: name, withExtension: "mp4")
    }

    func makeWKInterfaceObject(context: Context) -> WKInterfaceInlineMovie {
        return video
    }
    
    func updateWKInterfaceObject(_ wkInterfaceObject: WKInterfaceInlineMovie, context: Context) {
        if let url = videoURL {
            video.pause()
            video.setLoops(true)
            video.setMovieURL(url)
            video.play()
            video.setAlpha(alpha)
        }
    }
    
    static func dismantleWKInterfaceObject(_ wkInterfaceObject: WKInterfaceInlineMovie, coordinator: ()) {
        wkInterfaceObject.pause()
    }
}

struct SequenceBackground: View {
    var name: String
    var frameCount: Int = 90
    var duration: Double = 6.0
    
    @State private var startDate = Date()
    @State private var player: AVAudioPlayer?
    
    var body: some View {
        TimelineView(.animation) { context in
            let elapsed = context.date.timeIntervalSince(startDate)
            let total = max(duration, 0.01)
            let cycle = min(elapsed, total)
            let progress = cycle / total
            let index = min(frameCount - 1, max(0, Int(progress * Double(frameCount))))
            let name = "\(name)\(index)"
            
            Image(uiImage: UIImage(contentsOfFile: Bundle.main.path(forResource: name, ofType: "jpg") ?? "") ?? UIImage())
                .resizable()
                .scaledToFill()
        }
        .onAppear {
            startDate = Date()
            setupAudio()
        }
        .onDisappear {
            tearDownAudio()
        }
    }
    
    private func setupAudio() {
        guard let url = Bundle.main.url(forResource: name, withExtension: "mp3") else {
            return
        }
        player?.stop()
        player = try? AVAudioPlayer(contentsOf: url)
        player?.numberOfLoops = 0
        player?.volume = 1.0
        player?.prepareToPlay()
        player?.play()
    }
    
    private func tearDownAudio() {
        player?.stop()
        player = nil
    }
}
