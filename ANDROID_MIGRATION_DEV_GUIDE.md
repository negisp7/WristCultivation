# 腕上修仙 Android 迁移开发文档

## 1. 文档目标

本文件用于指导将当前 iOS + watchOS 工程迁移为 Android Phone + Wear OS 工程，要求：
- 功能等价（玩法、数值、同步、恢复逻辑一致）
- 模块清晰（适合 AI 分阶段生成）
- 可测试（核心规则可单测）

---

## 2. 推荐 Android 工程拆分

建议采用多模块结构（Gradle）：

- `app-phone`：手机主应用（Jetpack Compose）
- `app-wear`：手表主应用（Compose for Wear OS）
- `core-domain`：纯 Kotlin 领域模型 + 规则（无平台依赖）
- `core-storage`：DataStore/Room 持久化实现
- `core-sync`：Phone-Wear 数据同步（Wearable Data Layer）
- `feature-gameplay`：任务/战斗/剧情/突破/渡劫业务编排
- `feature-membership`：Google Play Billing
- `feature-health`：Health Connect + Wear Health Services
- `feature-media`：音频/视频/震动反馈
- `feature-analytics`：激活上报

原则：
- 业务规则优先放 `core-domain`，保证 iOS 与 Android 规则可对齐。
- UI 层只持有状态，不直接写业务逻辑。

---

## 3. iOS/watchOS -> Android 技术映射

### 3.1 UI 与状态
- SwiftUI `@Observable` -> `ViewModel + StateFlow`
- SwiftUI 多 phase 切换 -> Kotlin `sealed class UiPhase`
- 浮动文本/弹窗/Overlay -> Compose `AnimatedVisibility` + `LaunchedEffect`

### 3.2 双端通信
- `WatchConnectivity.sendMessage/updateApplicationContext`
  -> `MessageClient.sendMessage` + `DataClient.putDataItem`

建议：
- 即时事件（如渡劫结果）走 `MessageClient`
- 状态镜像（DTO）走 `DataClient`

### 3.3 本地存储
- `UserDefaults` -> `DataStore Preferences`
- 结构化对象（PlayerState）可用 `Proto DataStore` 或 `Room`

### 3.4 健康数据
- iOS HealthKit / watchOS HealthKit
  -> Android `Health Connect`（手机）+ `Health Services`（手表）

### 3.5 震动与音视频
- `WKInterfaceDevice.play(...)` -> Wear OS `Vibrator` + `VibrationEffect`
- `AVAudioPlayer` -> `ExoPlayer` / `SoundPool`
- `VideoPlayer(AVPlayer)` -> `androidx.media3` Player + Compose 容器

### 3.6 会员支付
- `StoreKit` 非消耗型商品
  -> `Google Play Billing` 一次性商品/非消耗型权益

---

## 4. 领域模型迁移清单（必须 1:1）

建议在 `core-domain` 建立以下模型：
- `SpiritRoot`
- `Realm`
- `TaskType`（fightPunch/fightSlash/cloudTravel/storyEvent）
- `CultivationTask`
- `Monster`
- `CloudItem`
- `StoryEvent`
- `PlayerProgress`（合并 DTO + 本地状态）

关键常量（按代码对齐）：
- 每日基础体力：`kDailyBaseStamina = 1000`
- 渡劫概率：成功 `0.7`，失败 `0.3`
- 失败转生加成：每次失败 +10%

---

## 5. 状态机定义（Android 必做）

### 5.1 Wear 主状态机（完整）

```kotlin
sealed class WearPhase {
  data object Start : WearPhase()
  data object Scanning : WearPhase()
  data class GachaSuccess(val rootId: String) : WearPhase()
  data class GachaFail(val rootId: String) : WearPhase()
  data object Game : WearPhase()
  data object Breakthrough : WearPhase()
  data object End : WearPhase()
  data class Tribulation(val isSuccess: Boolean) : WearPhase()
  data class Summary(val isSuccess: Boolean) : WearPhase()
  data object WaitingForPunch : WearPhase()
  data object WaitingForSlash : WearPhase()
}
```

### 5.2 Phone 状态（轻状态机）
- 使用 `PhoneUiState`：
  - `phaseIdentifier`（start/game/end）
  - `phoneBattleActive`
  - `phoneResultDialog`
  - `toastMessage`
  - `floatTexts`

---

## 6. 同步协议与冲突解决

### 6.1 DTO 契约

字段必须包含：
- `spiritRootID`, `realmID`, `qi`
- `ascensionCount`
- `tribulationSuccessCount`, `tribulationFailureCount`
- `baseTasksRemaining`, `extraRefreshes`
- `taskCounter`, `currentTask`
- `phaseIdentifier`, `lastSavedDate`

### 6.2 冲突规则（必须保留）

```text
1) 先比较 realmIndex（境界高者优先）
2) realmIndex 相同再比较 qi（灵力高者优先）
3) 若本地更高：拒绝对端覆盖，并回推本地全量 DTO
```

### 6.3 事件通道
- 渡劫结果：即时消息键 `tribulationResult`（success/failure）
- 会员状态：即时消息键 `membershipUnlocked`
- 进度镜像：`syncDTO`

---

## 7. 关键流程迁移（按优先级）

### P0：核心玩法可运行
1. 建立 `core-domain` 数据模型与规则函数
2. 完成 Wear 端状态机 + 任务系统 + 渡劫结算
3. 完成 Phone 端主页卡片 + 任务按钮 + 战斗 overlay
4. 完成双端 DTO 同步 + 冲突裁决

### P1：关键可靠性
1. 持久化 `lastTribulationResult`
2. 冷启动恢复逻辑：动画中断后直接进结算页
3. 跨天重置逻辑 + 健康增量恢复

### P2：体验增强
1. 战斗音效、浮动数值、震动节奏
2. 会员支付接入与跨端状态一致性
3. 激活上报

---

## 8. AI 迁移执行方式（建议）

按“模块任务单”驱动 AI，而不是一次性全量迁移。每个任务单包含：
- 输入：原 iOS 文件范围 + 目标 Android 模块
- 输出：Kotlin 文件 + 单元测试 + 使用说明
- 验收：编译通过 + 指定测试通过 + 对照行为一致

示例任务单：
- 任务 A：迁移 `Realm/SpiritRoot/TaskType` 到 `core-domain`
- 任务 B：迁移 `addQi`、`refreshTask`、`startTribulation` 规则函数
- 任务 C：迁移 DTO + 同步服务 + 冲突裁决策略
- 任务 D：实现 Wear 游戏主界面与 phase 路由

---

## 9. 测试与验收清单

### 9.1 规则单测（必须）
- 任务概率分布有效（云游/剧情/战斗）
- 灵力增长与失败加成计算正确
- 境界突破边界条件正确
- 渡劫概率与统计字段更新正确
- 冲突裁决规则正确（高境界/高灵力优先）

### 9.2 集成测试（建议）
- Phone 发高进度 -> Wear 被覆盖（仅 game 阶段）
- Wear 发渡劫结果 -> Phone 同步播放对应动画
- 渡劫动画中杀进程 -> 重启后进入正确结算页
- 会员状态双端同步且无循环推送

### 9.3 体验验收
- 浮动数字、音效、Toast、战斗反馈一致
- 日切后体力与健康消耗重置行为一致

---

## 10. 风险点与规避策略

- 风险 1：双端模型不一致  
  规避：`core-domain` 唯一数据源；UI 禁止重复定义规则。

- 风险 2：同步回环导致频繁覆盖  
  规避：更新来源标记 + 比较后再写 + 幂等写入。

- 风险 3：渡劫恢复逻辑丢失  
  规避：在触发渡劫时立即持久化结果，再播动画。

- 风险 4：健康数据权限与口径差异  
  规避：抽象 `HealthRepository`，按平台实现并统一输出单位。

---

## 11. 最终落地建议

优先做“规则先行、UI 后补”：
1. 先迁 `core-domain` + 测试；
2. 再迁 `core-sync` + 恢复逻辑；
3. 最后做双端 UI 与媒体体验。

这样最适合 AI 协作开发，也最容易保障玩法一致性与可维护性。
