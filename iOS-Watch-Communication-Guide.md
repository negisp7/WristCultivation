# iOS 手机应用唤起 Apple Watch 开发指南

> 本文档基于 Cultivation 项目提取，详细介绍如何在 iOS 应用中实现手机唤起 Apple Watch 应用的功能。

---

## 目录

1. [技术概述](#技术概述)
2. [项目配置](#项目配置)
3. [手机端代码实现](#手机端代码实现)
4. [手表端代码实现](#手表端代码实现)
5. [数据同步机制](#数据同步机制)
6. [完整代码模板](#完整代码模板)
7. [常见问题](#常见问题)

---

## 技术概述

### 使用的框架

| 框架 | 用途 | 平台 |
|------|------|------|
| `WatchConnectivity` | 手机与手表双向通信 | iOS + watchOS |
| `HealthKit` | 主动唤醒手表 App | iOS + watchOS |

### 核心原理

1. **WatchConnectivity**: 建立手机和手表之间的通信通道
2. **HealthKit.startWatchApp()**: 通过健康锻炼配置主动启动/唤醒手表端 App

> ⚠️ 注意：`startWatchApp(with:)` 是目前 Apple 官方提供的**唯一**能够主动唤醒手表 App 的 API

---

## 项目配置

### 1. 添加 Capability

在 Xcode 中，为**手机端**和**手表端** Target 分别添加：

- **HealthKit** capability

### 2. 手机端 Entitlements

创建或编辑 `YourApp.entitlements`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.developer.healthkit</key>
    <true/>
</dict>
</plist>
```

### 3. 手表端 Entitlements

创建或编辑 `YourWatchApp.entitlements`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.developer.healthkit</key>
    <true/>
    <key>com.apple.developer.healthkit.background-delivery</key>
    <true/>
</dict>
</plist>
```

### 4. Info.plist 配置

**手机端** `Info.plist` 添加：

```xml
<key>NSHealthShareUsageDescription</key>
<string>需要读取健康数据以同步到手表</string>
<key>NSHealthUpdateUsageDescription</key>
<string>需要写入健康数据以记录活动</string>
```

**手表端** `Info.plist` 添加：

```xml
<key>NSHealthShareUsageDescription</key>
<string>需要读取健康数据</string>
<key>NSHealthUpdateUsageDescription</key>
<string>需要写入健康数据以记录活动</string>
```

---

## 手机端代码实现

### PhoneSyncManager.swift

```swift
import SwiftUI
import WatchConnectivity
import HealthKit

// MARK: - 数据传输对象（根据你的需求自定义）
struct SyncDataDTO: Codable {
    let someValue: String
    let timestamp: Date
    // 添加你需要同步的字段...
}

// MARK: - 存储 Key
enum SyncStorageKey {
    static let syncData = "app.sync.data"
}

// MARK: - 手机端同步管理器
final class PhoneSyncManager: NSObject, WCSessionDelegate {
    static let shared = PhoneSyncManager()
    
    private let healthStore = HKHealthStore()
    
    private override init() {
        super.init()
        activate()
    }
    
    // MARK: - 激活 WCSession
    private func activate() {
        guard WCSession.isSupported() else {
            print("⚠️ WCSession 不支持")
            return
        }
        
        let session = WCSession.default
        session.delegate = self
        session.activate()
        
        // 如果会话已经是激活状态，直接尝试唤醒手表端 App
        if session.activationState == .activated {
            notifyWatchToOpenApp()
        }
    }
    
    // MARK: - 🔥 核心方法：唤醒手表 App
    func notifyWatchToOpenApp() {
        guard HKHealthStore.isHealthDataAvailable() else {
            print("⚠️ HealthKit 不可用")
            return
        }
        
        let config = HKWorkoutConfiguration()
        config.activityType = .other  // 可选择合适的活动类型
        config.locationType = .unknown
        
        healthStore.startWatchApp(with: config) { success, error in
            if let error = error {
                print("⚠️ 唤醒手表失败:", error.localizedDescription)
            } else {
                print("✅ 唤醒手表请求发送: \(success)")
            }
        }
    }
    
    // MARK: - 发送数据到手表
    func sendDataToWatch(_ data: SyncDataDTO) {
        guard WCSession.default.activationState == .activated else {
            print("⚠️ WCSession 未激活")
            return
        }
        
        guard let jsonData = try? JSONEncoder().encode(data),
              let json = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any]
        else {
            print("⚠️ 数据编码失败")
            return
        }
        
        // 方式1: 实时消息（手表必须在可达状态）
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(
                [SyncStorageKey.syncData: json],
                replyHandler: nil,
                errorHandler: { error in
                    print("⚠️ 发送消息失败:", error.localizedDescription)
                }
            )
        }
        
        // 方式2: 应用上下文（手表不在可达状态时也能传递，下次打开会收到）
        try? WCSession.default.updateApplicationContext([
            SyncStorageKey.syncData: json
        ])
    }
    
    // MARK: - WCSessionDelegate
    
    func session(_ session: WCSession,
                 activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        guard activationState == .activated else {
            print("⚠️ WCSession 激活失败")
            return
        }
        
        print("✅ WCSession 激活成功")
        
        // 激活完成后，主动唤醒手表端 App
        notifyWatchToOpenApp()
        
        // 处理之前收到的数据（如果有）
        if let context = session.receivedApplicationContext[SyncStorageKey.syncData] as? [String: Any] {
            handleReceivedData(context)
        }
    }
    
    func sessionDidBecomeInactive(_ session: WCSession) {
        print("📱 WCSession 变为非活跃状态")
    }
    
    func sessionDidDeactivate(_ session: WCSession) {
        print("📱 WCSession 已停用，重新激活...")
        session.activate()
    }
    
    // 接收手表发来的实时消息
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        if let data = message[SyncStorageKey.syncData] as? [String: Any] {
            handleReceivedData(data)
        }
    }
    
    // 接收手表发来的应用上下文
    func session(_ session: WCSession,
                 didReceiveApplicationContext applicationContext: [String: Any]) {
        if let data = applicationContext[SyncStorageKey.syncData] as? [String: Any] {
            handleReceivedData(data)
        }
    }
    
    // MARK: - 处理接收到的数据
    private func handleReceivedData(_ json: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: json),
              let dto = try? JSONDecoder().decode(SyncDataDTO.self, from: data)
        else {
            print("⚠️ 数据解码失败")
            return
        }
        
        DispatchQueue.main.async {
            // 在这里处理从手表同步过来的数据
            print("📱 收到手表数据:", dto)
        }
    }
}
```

### 手机端 App 入口

```swift
import SwiftUI

@main
struct YourApp: App {
    
    init() {
        // 初始化同步管理器（单例会自动激活 WCSession）
        _ = PhoneSyncManager.shared
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
```

### 手机端 ContentView（可选：监听 App 状态）

```swift
import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    
    var body: some View {
        YourMainView()
            .onChange(of: scenePhase) { _, phase in
                handleScenePhase(phase)
            }
    }
    
    private func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            // App 进入前台时，尝试唤醒手表
            PhoneSyncManager.shared.notifyWatchToOpenApp()
        case .inactive, .background:
            break
        @unknown default:
            break
        }
    }
}
```

---

## 手表端代码实现

### WatchSyncManager.swift

```swift
import Foundation
import WatchConnectivity

// MARK: - 数据传输对象（与手机端保持一致）
struct SyncDataDTO: Codable {
    let someValue: String
    let timestamp: Date
    // 添加你需要同步的字段...
}

// MARK: - 存储 Key（与手机端保持一致）
enum SyncStorageKey {
    static let syncData = "app.sync.data"
}

// MARK: - 手表端同步管理器
final class WatchSyncManager: NSObject, WCSessionDelegate {
    static let shared = WatchSyncManager()
    
    // 数据更新回调（可选）
    var onDataReceived: ((SyncDataDTO) -> Void)?
    
    private override init() {
        super.init()
        activate()
    }
    
    // MARK: - 激活 WCSession
    private func activate() {
        guard WCSession.isSupported() else {
            print("⚠️ WCSession 不支持")
            return
        }
        
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }
    
    // MARK: - 发送数据到手机
    func sendDataToPhone(_ data: SyncDataDTO) {
        guard WCSession.default.activationState == .activated else {
            print("⚠️ WCSession 未激活")
            return
        }
        
        guard let jsonData = try? JSONEncoder().encode(data),
              let json = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any]
        else {
            print("⚠️ 数据编码失败")
            return
        }
        
        // 方式1: 实时消息（手机必须在可达状态）
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(
                [SyncStorageKey.syncData: json],
                replyHandler: nil,
                errorHandler: { error in
                    print("⚠️ 发送消息失败:", error.localizedDescription)
                }
            )
        }
        
        // 方式2: 应用上下文（手机不在可达状态时也能传递）
        try? WCSession.default.updateApplicationContext([
            SyncStorageKey.syncData: json
        ])
    }
    
    // MARK: - WCSessionDelegate
    
    func session(_ session: WCSession,
                 activationDidCompleteWith activationState: WCSessionActivationState,
                 error: Error?) {
        if activationState == .activated {
            print("⌚️ WCSession 激活成功")
        } else {
            print("⚠️ WCSession 激活失败")
        }
    }
    
    // 接收手机发来的实时消息
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        if let data = message[SyncStorageKey.syncData] as? [String: Any] {
            handleReceivedData(data)
        }
    }
    
    // 接收手机发来的应用上下文
    func session(_ session: WCSession,
                 didReceiveApplicationContext applicationContext: [String: Any]) {
        if let data = applicationContext[SyncStorageKey.syncData] as? [String: Any] {
            handleReceivedData(data)
        }
    }
    
    // MARK: - 处理接收到的数据
    private func handleReceivedData(_ json: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: json),
              let dto = try? JSONDecoder().decode(SyncDataDTO.self, from: data)
        else {
            print("⚠️ 数据解码失败")
            return
        }
        
        DispatchQueue.main.async {
            // 在这里处理从手机同步过来的数据
            print("⌚️ 收到手机数据:", dto)
            self.onDataReceived?(dto)
        }
    }
}
```

### 手表端 App 入口

```swift
import SwiftUI

@main
struct YourWatchApp: App {
    
    init() {
        // 初始化同步管理器（单例会自动激活 WCSession）
        _ = WatchSyncManager.shared
    }
    
    var body: some Scene {
        WindowGroup {
            WatchContentView()
        }
    }
}
```

---

## 数据同步机制

### 三种通信方式对比

| 方式 | 方法 | 特点 | 适用场景 |
|------|------|------|----------|
| **实时消息** | `sendMessage(_:)` | 双方 App 都必须在前台，立即传递 | 实时交互 |
| **应用上下文** | `updateApplicationContext(_:)` | 只保留最新数据，对方打开时收到 | 状态同步 |
| **用户信息传输** | `transferUserInfo(_:)` | 队列传输，保证送达 | 重要数据 |

### 推荐策略

```swift
// 同时使用两种方式，确保数据能够送达
func syncData(_ data: SyncDataDTO) {
    // 1. 如果对方可达，发送实时消息
    if WCSession.default.isReachable {
        WCSession.default.sendMessage(...)
    }
    
    // 2. 同时更新应用上下文，确保数据不丢失
    try? WCSession.default.updateApplicationContext(...)
}
```

---

## 完整代码模板

### 文件结构

```
YourProject/
├── iOS App/
│   ├── YourApp.swift              # App 入口
│   ├── ContentView.swift          # 主视图
│   ├── PhoneSyncManager.swift     # 手机端同步管理器
│   └── YourApp.entitlements       # 权限配置
│
└── Watch App/
    ├── YourWatchApp.swift         # Watch App 入口
    ├── WatchContentView.swift     # 手表主视图
    ├── WatchSyncManager.swift     # 手表端同步管理器
    └── YourWatchApp.entitlements  # 权限配置
```

### 快速检查清单

- [ ] 两端都添加了 HealthKit Capability
- [ ] 两端 Entitlements 都配置了 `com.apple.developer.healthkit`
- [ ] 手表端额外配置了 `com.apple.developer.healthkit.background-delivery`
- [ ] 两端 Info.plist 都添加了健康数据使用说明
- [ ] 手机端初始化了 `PhoneSyncManager.shared`
- [ ] 手表端初始化了 `WatchSyncManager.shared`
- [ ] 两端的 `SyncDataDTO` 和 `SyncStorageKey` 定义一致

---

## 常见问题

### Q1: 为什么手表没有被唤醒？

1. 确认 HealthKit 权限已配置
2. 确认手表已配对且在蓝牙范围内
3. 确认手表 App 已安装
4. 检查 `HKHealthStore.isHealthDataAvailable()` 返回值

### Q2: 数据没有同步过去？

1. 检查 `WCSession.default.activationState` 是否为 `.activated`
2. 使用 `isReachable` 判断实时消息是否可用
3. 使用 `updateApplicationContext` 作为备用方案

### Q3: 如何调试？

```swift
// 打印 WCSession 状态
print("激活状态:", WCSession.default.activationState.rawValue)
print("是否可达:", WCSession.default.isReachable)
print("是否配对:", WCSession.default.isPaired)
print("是否安装:", WCSession.default.isWatchAppInstalled)
```

### Q4: 活动类型选择

`HKWorkoutConfiguration.activityType` 可选值很多，常用的有：

- `.other` - 通用
- `.walking` - 步行
- `.running` - 跑步
- `.yoga` - 瑜伽
- `.taiChi` - 太极（本项目使用）

选择与你的 App 功能相关的类型即可，不影响唤醒功能。

---

## 参考资料

- [Apple WatchConnectivity 文档](https://developer.apple.com/documentation/watchconnectivity)
- [Apple HealthKit 文档](https://developer.apple.com/documentation/healthkit)
- [startWatchApp(with:completion:) API](https://developer.apple.com/documentation/healthkit/hkhealthstore/1648358-startwatchapp)

---

> 📝 本文档由 Cultivation 项目提取整理
> 
> 如有问题，请参考原项目代码：
> - `Cultivation/PhoneSyncManager.swift`
> - `Cultivation Watch App/WatchSyncManager.swift`
