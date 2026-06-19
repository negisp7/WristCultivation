//
//  PhoneMotionManager.swift
//  Cultivation
//

import Foundation
import CoreMotion

@Observable
final class PhoneMotionManager {
    static let shared = PhoneMotionManager()

    /// 每次检测到摇动 +1，View 通过 onChange 监听此值触发攻击
    private(set) var shakeCount: Int = 0

    private let motion = CMMotionManager()
    private let queue = OperationQueue()
    private var lastTrigger: TimeInterval = 0
    private let triggerInterval: TimeInterval = 0.3

    private init() {
        queue.maxConcurrentOperationCount = 1
    }

    func start() {
        lastTrigger = 0
        guard motion.isAccelerometerAvailable, !motion.isAccelerometerActive else { return }

        motion.accelerometerUpdateInterval = 1.0 / 30
        motion.startAccelerometerUpdates(to: queue) { [weak self] data, _ in
            guard let self, let data else { return }
            let mag = sqrt(
                data.acceleration.x * data.acceleration.x +
                data.acceleration.y * data.acceleration.y +
                data.acceleration.z * data.acceleration.z
            )
            let now = Date().timeIntervalSince1970
            if mag > 2, now - self.lastTrigger > self.triggerInterval {
                self.lastTrigger = now
                DispatchQueue.main.async {
                    self.shakeCount += 1
                }
            }
        }
    }

    func stop() {
        if motion.isAccelerometerActive {
            motion.stopAccelerometerUpdates()
        }
    }
}
