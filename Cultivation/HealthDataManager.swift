//
//  HealthDataManager.swift
//  Cultivation
//
//  Created by Anting Li on 2026/1/13.
//

import SwiftUI
import HealthKit

@Observable
final class HealthDataManager {
    static let shared = HealthDataManager()

    private static let initialAuthorizationCompletedKey = "healthkit_initial_authorization_completed"

    private let healthStore = HKHealthStore()
    private var isRequestingAuthorization = false
    private var authorizationCompletions: [(Bool) -> Void] = []
    
    // 显示在 UI 上的属性
    var steps: Int = 0
    var mindfulMinutes: Int = 0
    var calories: Int = 0
    var sleepHours: Double = 0.0
    
    private init() {
        requestAuthorization()
    }

    var hasCompletedInitialAuthorizationFlow: Bool {
        UserDefaults.standard.bool(forKey: Self.initialAuthorizationCompletedKey)
    }

    func requestInitialAuthorizationIfNeeded(completion: @escaping (Bool) -> Void) {
        guard !hasCompletedInitialAuthorizationFlow else {
            completion(true)
            return
        }

        requestAuthorization { success in
            UserDefaults.standard.set(true, forKey: Self.initialAuthorizationCompletedKey)
            completion(success)
        }
    }

    func requestAuthorization(completion: ((Bool) -> Void)? = nil) {
        if let completion {
            authorizationCompletions.append(completion)
        }

        guard !isRequestingAuthorization else {
            return
        }

        isRequestingAuthorization = true
        let types: Set = [
            HKObjectType.quantityType(forIdentifier: .stepCount)!,
            HKObjectType.categoryType(forIdentifier: .mindfulSession)!,
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.categoryType(forIdentifier: .sleepAnalysis)!
        ]

        healthStore.requestAuthorization(toShare: [], read: types) { success, error in
            DispatchQueue.main.async {
                self.isRequestingAuthorization = false
                if success {
                    self.fetchAll()
                } else if let error {
                    print("HealthKit授权失败: \(error)")
                }
                let completions = self.authorizationCompletions
                self.authorizationCompletions.removeAll()
                completions.forEach { $0(success) }
            }
        }
    }
    
    func fetchAll() {
        fetchSteps()
        fetchMindfulMinutes()
        fetchCalories()
        fetchSleep()
    }
    
    private func fetchSteps() {
        guard let stepsType = HKObjectType.quantityType(forIdentifier: .stepCount) else {
            return
        }
        
        let startOfDay = Calendar.current.startOfDay(for: Date())
        let pred = HKQuery.predicateForSamples(withStart: startOfDay, end: Date(), options: .strictStartDate)
        let query = HKStatisticsQuery(quantityType: stepsType, quantitySamplePredicate: pred, options: .cumulativeSum) { _, stats, _ in
            let total = Int(stats?.sumQuantity()?.doubleValue(for: .count()) ?? 0)
            DispatchQueue.main.async {
                self.steps = total
            }
        }
        
        healthStore.execute(query)
    }
    
    private func fetchMindfulMinutes() {
        guard let mindfulType = HKObjectType.categoryType(forIdentifier: .mindfulSession) else {
            return
        }
        
        let startOfDay = Calendar.current.startOfDay(for: Date())
        let pred = HKQuery.predicateForSamples(withStart: startOfDay, end: Date(), options: .strictStartDate)
        let query = HKSampleQuery(sampleType: mindfulType, predicate: pred, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
            let total = (samples as? [HKCategorySample])?
                .reduce(0.0) { sum, s in
                    sum + s.endDate.timeIntervalSince(s.startDate) / 60.0
                } ?? 0
            DispatchQueue.main.async {
                self.mindfulMinutes = Int(total)
            }
        }

        healthStore.execute(query)
    }
    
    private func fetchCalories() {
        guard let energyType = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) else {
            return
        }
        
        let startOfDay = Calendar.current.startOfDay(for: Date())
        let pred = HKQuery.predicateForSamples(withStart: startOfDay, end: Date(), options: .strictStartDate)
        let query = HKStatisticsQuery(quantityType: energyType, quantitySamplePredicate: pred, options: .cumulativeSum) { _, stats, _ in
            let total = stats?.sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
            DispatchQueue.main.async {
                self.calories = Int(total)
            }
        }

        healthStore.execute(query)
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
    
    private func fetchSleep() {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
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
            DispatchQueue.main.async {
                self.sleepHours = totalHours
            }
        }

        healthStore.execute(query)
    }
}
