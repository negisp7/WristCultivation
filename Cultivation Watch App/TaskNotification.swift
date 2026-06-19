//
//  TaskNotification.swift
//  Cultivation Watch App
//
//  Created by Anting Li on 2026/1/9.
//

import Foundation
import UserNotifications

enum DailyTaskNotificationType {
    case notFinished
    case finished
}

func notificationType(
    currentTaskCount: Int,
    maxTaskCount: Int,
    completedCount: Int,
    maxCompletedCount: Int
) -> DailyTaskNotificationType {
    if completedCount < maxCompletedCount {
        return .notFinished
    }
    
    return .finished
}

func notificationBody(for type: DailyTaskNotificationType) -> String {
    switch type {
    case .notFinished:
        return L.text("notification.not_finished")
    case .finished:
        return L.text("notification.finished")
    }
}

func scheduleDailyStatusNotification(body: String) {
    let center = UNUserNotificationCenter.current()
    
    center.removePendingNotificationRequests(
        withIdentifiers: ["daily_status_19"]
    )
    
    let content = UNMutableNotificationContent()
    content.title = L.text("notification.title")
    content.body = body
    content.sound = .default
    
    var dateComponents = Calendar.current.dateComponents(
        [.year, .month, .day],
        from: Date()
    )
    dateComponents.hour = 19
    dateComponents.minute = 0
    
    let trigger = UNCalendarNotificationTrigger(
        dateMatching: dateComponents,
        repeats: false
    )
    
    let request = UNNotificationRequest(
        identifier: "daily_status_19",
        content: content,
        trigger: trigger
    )
    
    center.add(request)
}
