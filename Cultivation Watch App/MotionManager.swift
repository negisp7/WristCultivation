//
//  MotionManager.swift
//  Cultivation Watch App
//
//  Created by Anting Li on 2026/1/7.
//

import Foundation
import CoreMotion
import WatchKit

final class MotionManager {
    static let shared = MotionManager()
    private let motion = CMMotionManager()
    private let queue = OperationQueue()
    private var punchCount = 0
    private var targetCount = 5
    private var lastPunchTrigger: TimeInterval = 0.0
    private let triggerInterval: TimeInterval = 0.5
    private var punchCompletion: ((Bool) -> Void)?
    private var punchProgress: ((Int) -> Void)?
    private var innerDemonCompletion: ((Bool) -> Void)?
    private var innerDemonProgress: ((Int) -> Void)?
    private var innerDemonHoldStart: TimeInterval?
    private var innerDemonLastRemaining: Int = 3
    private var innerDemonHasSeenNonPushPose = false
    private var innerDemonUsesDeviceMotion = false
    private var lastInnerDemonPoseLog: TimeInterval = 0
    private var hapticTimer: DispatchSourceTimer?
    
    private init() {
        queue.maxConcurrentOperationCount = 1
    }
    
    func startPunchRecognition(target: Int = 5, progress: ((Int) -> Void)? = nil, completion: @escaping (Bool) -> Void) {
        punchCompletion = completion
        punchProgress = progress
        targetCount = max(1, target)
        punchCount = 0
        lastPunchTrigger = 0.0
        
        HealthKitManager.shared.startIfNeeded()
        
        startAccelIfNeeded()
    }

    func startInnerDemonPushRecognition(
        progress: ((Int) -> Void)? = nil,
        completion: @escaping (Bool) -> Void
    ) {
        innerDemonCompletion = completion
        innerDemonProgress = progress
        innerDemonHoldStart = nil
        innerDemonLastRemaining = 3
        innerDemonHasSeenNonPushPose = false
        innerDemonUsesDeviceMotion = motion.isDeviceMotionAvailable
        lastInnerDemonPoseLog = 0
        stopInnerDemonHapticLoop()

        HealthKitManager.shared.startIfNeeded()

        startAccelIfNeeded()
        startDeviceMotionIfNeeded()
    }

    func cancelInnerDemonPushRecognition() {
        finishInnerDemon(success: false)
    }

    func startInnerDemonHapticLoop() {
        guard hapticTimer == nil else { return }
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now(), repeating: 0.45)
        timer.setEventHandler {
            WKInterfaceDevice.current().play(.directionUp)
        }
        hapticTimer = timer
        timer.resume()
    }

    func stopInnerDemonHapticLoop() {
        hapticTimer?.cancel()
        hapticTimer = nil
    }
    
    private func startAccelIfNeeded() {
        guard motion.isAccelerometerAvailable else {
            finishAll(success: false)
            return
        }
        if motion.isAccelerometerActive { return }
        
        motion.accelerometerUpdateInterval = 1.0 / 20
        motion.startAccelerometerUpdates(to: queue) { [weak self] data, _ in
            guard let self, let data else { return }
            let magnitude = sqrt(data.acceleration.x * data.acceleration.x +
                                 data.acceleration.y * data.acceleration.y +
                                 data.acceleration.z * data.acceleration.z)
            let now = Date().timeIntervalSince1970
            if magnitude > 2.0 {
                if self.punchCompletion != nil, now - self.lastPunchTrigger > self.triggerInterval {
                    self.lastPunchTrigger = now
                    self.punchCount += 1
                    let count = self.punchCount
                    DispatchQueue.main.async {
                        self.punchProgress?(count)
                    }
                    if self.punchCount >= self.targetCount {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            self.finishPunch(success: true)
                        }
                    }
                }
            }

            if self.innerDemonCompletion != nil, !self.innerDemonUsesDeviceMotion {
                self.handleInnerDemonPose(
                    x: data.acceleration.x,
                    y: data.acceleration.y,
                    z: data.acceleration.z,
                    now: now
                )
            }
        }
    }

    private func startDeviceMotionIfNeeded() {
        guard innerDemonCompletion != nil else { return }
        guard motion.isDeviceMotionAvailable else { return }
        if motion.isDeviceMotionActive { return }

        motion.deviceMotionUpdateInterval = 1.0 / 20
        motion.startDeviceMotionUpdates(to: queue) { [weak self] data, _ in
            guard let self, let data else { return }
            let gravity = data.gravity
            self.handleInnerDemonPose(
                x: gravity.x,
                y: gravity.y,
                z: gravity.z,
                now: Date().timeIntervalSince1970
            )
        }
    }

    private func handleInnerDemonPose(x: Double, y: Double, z: Double, now: TimeInterval) {
        guard innerDemonCompletion != nil else { return }
        let magnitude = sqrt(x * x + y * y + z * z)
        guard magnitude > 0.65 else { return }

        let normalizedX = x / magnitude
        let normalizedY = y / magnitude
        let normalizedZ = z / magnitude
        let isRaisedPose = isInnerDemonRaisedPose(x: normalizedX, y: normalizedY, z: normalizedZ)

        #if DEBUG
        if now - lastInnerDemonPoseLog > 0.8 {
            lastInnerDemonPoseLog = now
            print(String(format: "[InnerDemon][Pose] x=%.2f y=%.2f z=%.2f raised=%@ ready=%@", normalizedX, normalizedY, normalizedZ, isRaisedPose ? "YES" : "NO", innerDemonHasSeenNonPushPose ? "YES" : "NO"))
        }
        #endif

        guard innerDemonHasSeenNonPushPose else {
            if !isRaisedPose {
                innerDemonHasSeenNonPushPose = true
            }
            return
        }

        if isRaisedPose {
            if innerDemonHoldStart == nil {
                innerDemonHoldStart = now
                innerDemonLastRemaining = 3
                startInnerDemonHapticLoop()
                DispatchQueue.main.async {
                    self.innerDemonProgress?(3)
                }
                return
            }

            guard let holdStart = innerDemonHoldStart else { return }
            let elapsed = max(0, now - holdStart)
            let remaining = max(0, Int(ceil(3.0 - elapsed)))
            if remaining != innerDemonLastRemaining {
                innerDemonLastRemaining = remaining
                DispatchQueue.main.async {
                    self.innerDemonProgress?(remaining)
                }
            }
            if elapsed >= 3.0 {
                finishInnerDemon(success: true)
            }
        } else if innerDemonHoldStart != nil {
            innerDemonHoldStart = nil
            innerDemonLastRemaining = 3
            stopInnerDemonHapticLoop()
            DispatchQueue.main.async {
                self.innerDemonProgress?(3)
            }
        }
    }

    private func isInnerDemonRaisedPose(x: Double, y: Double, z: Double) -> Bool {
        // 静态抬手不能靠陀螺仪判断；这里看重力方向在手表坐标系的投影。
        // 不同佩戴方向、表冠方向会让正负号不同，所以优先使用绝对值更稳。
        let screenNormalIsTiltedUp = abs(z) >= 0.72
        let topAxisIsNearHorizontal = abs(y) <= 0.58
        let sideAxisIsNotDominant = abs(x) <= 0.58
        return screenNormalIsTiltedUp && topAxisIsNearHorizontal && sideAxisIsNotDominant
    }
    
    private func finishPunch(success: Bool) {
        let completion = punchCompletion
        punchCompletion = nil
        punchProgress = nil
        punchCount = 0
        lastPunchTrigger = 0.0
        DispatchQueue.main.async {
            completion?(success)
        }
        stopIfNoTask()
    }
    
    private func finishAll(success: Bool) {
        finishPunch(success: success)
        finishInnerDemon(success: success)
    }

    private func finishInnerDemon(success: Bool) {
        let completion = innerDemonCompletion
        innerDemonCompletion = nil
        innerDemonProgress = nil
        innerDemonHoldStart = nil
        innerDemonLastRemaining = 3
        innerDemonHasSeenNonPushPose = false
        innerDemonUsesDeviceMotion = false
        lastInnerDemonPoseLog = 0
        stopInnerDemonHapticLoop()
        DispatchQueue.main.async {
            completion?(success)
        }
        stopIfNoTask()
    }
    
    private func stopIfNoTask() {
        if punchCompletion == nil && innerDemonCompletion == nil {
            motion.stopAccelerometerUpdates()
            motion.stopDeviceMotionUpdates()
            
            HealthKitManager.shared.stopIfNeeded()
        }
    }
}
