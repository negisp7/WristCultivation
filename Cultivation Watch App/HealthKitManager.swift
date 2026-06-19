//
//  HealthKitManager.swift
//  Cultivation Watch App
//
//  Created by Anting Li on 2026/1/7.
//

import Foundation
import HealthKit

final class HealthKitManager: NSObject {
    static let shared = HealthKitManager()
    private static let initialAuthorizationCompletedKey = "watch_healthkit_initial_authorization_completed"

    private let store = HKHealthStore()
    private var session: HKWorkoutSession?

    private(set) var lastUsedMeditationMinutes: Double = 0
    private(set) var lastUsedActiveEnergy: Double = 0
    private(set) var lastUsedSleepHours: Double = 0
    private(set) var lastUsedSteps: Int = 0
    
    private override init() {}
    
    var isActive: Bool {
        session != nil
    }

    var hasCompletedInitialAuthorizationFlow: Bool {
        UserDefaults.standard.bool(forKey: Self.initialAuthorizationCompletedKey)
    }

    func markInitialAuthorizationFlowCompleted() {
        UserDefaults.standard.set(true, forKey: Self.initialAuthorizationCompletedKey)
    }

    func requestAuthorizationIfNeeded(completion: @escaping (Bool) -> Void) {
        guard HKHealthStore.isHealthDataAvailable() else {
            completion(false)
            return
        }
        
        let mindful = HKObjectType.categoryType(forIdentifier: .mindfulSession)!
        let calories = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!
        let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
        let steps = HKObjectType.quantityType(forIdentifier: .stepCount)!
        
        let readTypes: Set<HKObjectType> = [mindful, calories, sleep, steps]
        
        store.requestAuthorization(toShare: [], read: readTypes) { success, _ in
            DispatchQueue.main.async {
                completion(success)
            }
        }
    }
    
    func startIfNeeded() {
        guard session == nil else { return }
        
        let config = HKWorkoutConfiguration()
        config.activityType = .other
        config.locationType = .unknown
        
        do {
            let session = try HKWorkoutSession(
                healthStore: store,
                configuration: config
            )
            session.delegate = self
            self.session = session
            session.startActivity(with: Date())
        } catch {
            print("WorkoutSession start failed:", error)
        }
    }
    
    func stopIfNeeded() {
        session?.end()
        session = nil
    }
    
    private func todayStart() -> Date {
        Calendar.current.startOfDay(for: Date())
    }
    
    /// 获取睡眠查询的时间范围：昨天晚上8点到今天晚上8点
    private func sleepQueryTimeRange() -> (start: Date, end: Date) {
        let calendar = Calendar.current
        let now = Date()
        
        // 今天晚上8点
        let today8PM = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: now) ?? now
        
        // 昨天晚上8点
        let yesterday8PM = calendar.date(byAdding: .day, value: -1, to: today8PM) ?? today8PM
        
        // 查询范围：昨天晚上8点到今天晚上8点（最迟今天晚上8点）
        // 如果当前时间还没到今天晚上8点，end设为now；如果已经过了，end设为今天晚上8点
        let endDate = now < today8PM ? now : today8PM
        
        return (start: yesterday8PM, end: endDate)
    }
    
    func fetchTodayMindfulSession(completion: @escaping (Double) -> Void) {
        guard let mindfulType = HKObjectType.categoryType(forIdentifier: .mindfulSession) else {
            completion(0)
            return
        }
        let start = todayStart()
        let pred = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let query = HKSampleQuery(sampleType: mindfulType, predicate: pred, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
            let total = (samples as? [HKCategorySample])?
                .reduce(0.0) { sum, s in
                    sum + s.endDate.timeIntervalSince(s.startDate) / 60.0
                } ?? 0
            DispatchQueue.main.async { completion(total) }
        }
        store.execute(query)
    }
    
    func fetchTodayActiveEnergy(completion: @escaping (Double) -> Void) {
        guard let energyType = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) else {
            completion(0)
            return
        }
        let start = todayStart()
        let pred = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let query = HKStatisticsQuery(quantityType: energyType, quantitySamplePredicate: pred, options: .cumulativeSum) { _, stats, _ in
            let total = stats?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
            DispatchQueue.main.async { completion(total) }
        }
        store.execute(query)
    }
    
    func fetchTodaySleep(completion: @escaping (Double) -> Void) {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            completion(0)
            return
        }
        let timeRange = sleepQueryTimeRange()
        let pred = HKQuery.predicateForSamples(withStart: timeRange.start, end: timeRange.end, options: .strictStartDate)
        let query = HKSampleQuery(sampleType: sleepType, predicate: pred, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
            // 计算在查询时间范围内的睡眠时长
            // 只计算睡眠状态为 asleep 的数据（包括 asleepUnspecified, asleepDeep, asleepCore, asleepREM）
            // 这样能更准确地匹配健康App显示的睡眠时长
            let totalHours = (samples as? [HKCategorySample])?
                .filter { sample in
                    // 只计算睡眠状态，排除 awake 和 inBed 状态
                    // HKCategoryValueSleepAnalysis 的值：
                    // asleepUnspecified = 1, asleepDeep = 4, asleepCore = 5, asleepREM = 6
                    let value = sample.value
                    return value == HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue ||
                           value == HKCategoryValueSleepAnalysis.asleepDeep.rawValue ||
                           value == HKCategoryValueSleepAnalysis.asleepCore.rawValue ||
                           value == HKCategoryValueSleepAnalysis.asleepREM.rawValue
                }
                .reduce(0.0) { sum, s in
                    // 计算睡眠样本在查询时间范围内的实际时长
                    let actualStart = max(s.startDate, timeRange.start)
                    let actualEnd = min(s.endDate, timeRange.end)
                    if actualStart < actualEnd {
                        return sum + actualEnd.timeIntervalSince(actualStart) / 3600.0
                    }
                    return sum
                } ?? 0
            DispatchQueue.main.async { completion(totalHours) }
        }
        store.execute(query)
    }
    
    func fetchTodaySteps(completion: @escaping (Int) -> Void) {
        guard let stepsType = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            completion(0)
            return
        }
        let start = todayStart()
        let pred = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let query = HKStatisticsQuery(quantityType: stepsType, quantitySamplePredicate: pred, options: .cumulativeSum) { _, stats, _ in
            let total = Int(stats?.sumQuantity()?.doubleValue(for: .count()) ?? 0)
            DispatchQueue.main.async { completion(total) }
        }
        store.execute(query)
    }
    
    /// 获取当天相对于已使用步数的增量（用于换算额外机缘）
    func fetchTodayStepsDelta(completion: @escaping (Int) -> Void) {
        guard let stepsType = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            completion(0)
            return
        }
        let start = todayStart()
        let pred = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let query = HKStatisticsQuery(quantityType: stepsType, quantitySamplePredicate: pred, options: .cumulativeSum) { _, stats, _ in
            let total = Int(stats?.sumQuantity()?.doubleValue(for: .count()) ?? 0)
            let delta = max(0, total - self.lastUsedSteps)
            DispatchQueue.main.async { completion(delta) }
        }
        store.execute(query)
    }
    
    func consumeMeditation(_ minutes: Double) {
        lastUsedMeditationMinutes += minutes
    }
    
    func consumeActiveEnergy(_ kcal: Double) {
        lastUsedActiveEnergy += kcal
    }
    
    func consumeSleep(_ hours: Double) {
        lastUsedSleepHours += hours
    }
    
    func consumeSteps(_ steps: Int) {
        lastUsedSteps += steps
    }

    // MARK: - 本地化持久化支持
    
    func makeUsageState() -> HealthUsageState {
        HealthUsageState(
            meditationMinutes: lastUsedMeditationMinutes,
            activeEnergy: lastUsedActiveEnergy,
            sleepHours: lastUsedSleepHours,
            steps: lastUsedSteps,
            lastSavedDate: PlayerStorage.currentDateString()
        )
    }
    
    func applyUsageState(_ state: HealthUsageState) {
        lastUsedMeditationMinutes = state.meditationMinutes
        lastUsedActiveEnergy = state.activeEnergy
        lastUsedSleepHours = state.sleepHours
        lastUsedSteps = state.steps
    }
    
    /// 重置每日健康数据消耗进度（跨天时调用）
    func resetDailyUsage() {
        lastUsedMeditationMinutes = 0
        lastUsedActiveEnergy = 0
        lastUsedSleepHours = 0
        lastUsedSteps = 0
    }
}

extension HealthKitManager: HKWorkoutSessionDelegate {
    func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {}

    func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didFailWithError error: Error
    ) {
        session = nil
    }
}
