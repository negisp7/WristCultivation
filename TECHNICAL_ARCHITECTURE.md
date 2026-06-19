# 腕上修仙技术架构文档（iOS + watchOS）

## 1. 项目目标与边界

本工程是一个**双端协同**修仙游戏：
- 手表端（watchOS）是主游戏端，负责完整玩法状态机与核心结算。
- 手机端（iOS）是展示 + 可操作副端，支持独立任务玩法、动画播放、会员与数据同步。
- 双端通过 `WatchConnectivity` 同步进度，存在冲突时执行“高境界/高灵力优先”策略。

---

## 2. 工程结构（按功能模块）

### 2.1 启动与入口层
- iOS: `Cultivation/CultivationApp.swift`, `Cultivation/ContentView.swift`
- watchOS: `Cultivation Watch App/CultivationApp.swift`, `Cultivation Watch App/ContentView.swift`

职责：
- 初始化同步管理器（`PhoneSyncManager` / `WatchSyncManager`）。
- 初始化健康权限与音频会话。
- 挂载全局状态（iOS 将 `CultivationState` 注入环境）。

### 2.2 核心领域模型层
- iOS/Watch 均有领域定义：`SpiritRoot`, `Realm`, `TaskType`, `CultivationTask`, `Monster`, `CloudItem`, `StoryEvent`
- 文件：
  - Watch: `Cultivation Watch App/CultivationSystem.swift`
  - iOS: `Cultivation/PhoneGameSystem.swift` 与 `HomePageView.swift` 中的 `SpiritRoot/Realm`

职责：
- 定义修仙境界、灵根、任务类型、剧情事件和战斗怪物。
- 提供权重抽样数据源（云游道具、剧情事件）。

### 2.3 游戏状态与业务规则层（核心）
- Watch 主状态机：`Cultivation Watch App/CultivationState.swift`
- iOS 副状态机：`Cultivation/CultivationState.swift`

职责：
- 管理修炼生命周期、任务刷新、战斗结算、剧情结算、境界突破、渡劫与轮回。
- 管理浮动数值文本、弹窗、音效、机缘消耗、每日刷新。
- 管理跨端同步前后的本地应用与冲突规则。

### 2.4 UI 展示层
- Watch 关键视图：`ContentView.swift`（多 phase 切换）、`VideoBackgroundView.swift`
- iOS 关键视图：`HomePageView.swift`, `RealmStatusCard.swift`, `PhoneTaskOverlay.swift`, `TribulationOverlayView.swift`

职责：
- 根据状态机渲染阶段页面。
- 渲染任务按钮、战斗覆盖层、渡劫动画、轮回结算、浮动文本、Toast。

### 2.5 同步通信层（Phone <-> Watch）
- iOS: `Cultivation/PhoneSyncManager.swift`
- watchOS: `Cultivation Watch App/WatchSyncManager.swift`
- DTO: `CultivationSyncDTO`

职责：
- 消息同步（`sendMessage`）+ 上下文同步（`updateApplicationContext`）。
- 渡劫结果即时同步（`tribulationResult`）。
- 会员状态双端同步（防环回更新）。
- 进度冲突处理（iOS 接收时比较境界/灵力，必要时反向回写）。

### 2.6 本地持久化层
- Watch: `Cultivation Watch App/PlayerStorage.swift`（`PlayerState`, `HealthUsageState`）
- iOS: `CultivationStorage`（定义于 `PhoneSyncManager.swift`）

职责：
- 保存/恢复玩家进度、日期、头像、昵称、渡劫结果。
- Watch 支持“杀进程恢复至结算页”的关键字段持久化。

### 2.7 健康数据层
- iOS: `Cultivation/HealthDataManager.swift`
- watchOS: `Cultivation Watch App/HealthKitManager.swift`

职责：
- 拉取步数、冥想、卡路里、睡眠。
- Watch 将健康数据转化为额外机缘（`extraRefreshes`）。
- 管理每日健康消耗进度与跨天重置。

### 2.8 会员与支付层
- iOS: `Cultivation/MembershipManager.swift`
- watchOS: `Cultivation Watch App/WatchMembershipManager.swift`

职责：
- StoreKit 非消耗型买断。
- 本地 entitlement 缓存与交易校验。
- 双端会员状态同步。

### 2.9 网络上报层
- iOS: `Cultivation/AnalyticsTracker.swift`
- watchOS: `Cultivation Watch App/AnalyticsTracker.swift`

职责：
- 启动/支付事件上报。
- 收集设备标识、系统版本、语言等上下文。

---

## 3. 核心状态机

### 3.1 Watch 状态机（主状态机）

`CultivationState.Phase`：
- `start` -> `scanning` -> `gachaSuccess/fail` -> `game`
- `game` -> `breakthrough` -> `game`
- 达到巅峰后 `end`
- 渡劫确认后 `tribulation(isSuccess)` -> `summary(isSuccess)` -> `start`
- 任务子流程：`waitingForPunch`, `waitingForSlash`, `cloudTravelResult`

特性：
- 渡劫结果在开始动画前即随机并持久化。
- 重启恢复时如存在 `lastTribulationResult`，可直接恢复到 `summary`。

### 3.2 iOS 状态表示（轻状态机）

iOS 没有完整 `Phase enum`，通过字段组合表示：
- `phaseIdentifier`（`start/game/end`）+ 灵根/境界/灵力
- 手机任务子状态：
  - `phoneBattleActive`
  - `phoneResultTitle != nil`（结果弹窗）
  - `toastMessage != nil`
  - `floatTexts`（浮动数值）

---

## 4. 关键业务规则

### 4.1 任务刷新规则
- 云游约 20%
- 剩余任务中：剧情与战斗按分支随机（当前实现近似 40/40）
- 任务消耗来源：`baseTasksRemaining + extraRefreshes`

### 4.2 灵力增长规则
- 基础奖励来自战斗/云游/剧情。
- 实际奖励受渡劫失败加成影响：`actual = base * (1 + failCount * 0.10)`。
- 超过当前境界上限：
  - 非最高境界：突破并进下一境界（灵力清零）
  - 最高境界：进入终点（待渡劫）

### 4.3 渡劫规则（Watch 主导）
- 触发条件：最高境界 + 灵力满。
- 结果概率：成功 70%，失败 30%。
- 结果一经确定立即：
  1) 更新累计成功/失败次数；
  2) 持久化 `lastTribulationResult`；
  3) 同步到手机端；
  4) 进入渡劫动画阶段。

### 4.4 双端冲突规则
- 比较维度：先境界，再灵力。
- 当地数据更高则拒绝覆盖，并反向同步到对端。
- Watch 端仅在 `game` 阶段接收手机覆盖，避免覆盖渡劫/结算中间态。

---

## 5. 数据契约（跨端 DTO）

`CultivationSyncDTO` 字段：
- `spiritRootID`, `realmID`, `qi`
- `ascensionCount`
- `tribulationSuccessCount`, `tribulationFailureCount`
- `baseTasksRemaining`, `extraRefreshes`
- `taskCounter`, `currentTask`
- `phaseIdentifier`, `lastSavedDate`

消息键：
- `cultivation.sync.dto`
- `cultivation.sync.tribulationResult`
- `cultivation.sync.membershipUnlocked`

---

## 6. 持久化策略

### 6.1 Watch
- 玩家状态：`PlayerState`
- 健康消耗：`HealthUsageState`
- 恢复逻辑：
  - 跨天重置每日资源
  - 若处于 `end` 且存在渡劫结果，重启直接进 `summary`

### 6.2 iOS
- 同步镜像状态：`CultivationStorage.save/load(CultivationSyncDTO)`
- 头像/昵称辅助存储

---

## 7. 媒体、交互与反馈

- 背景音乐：iOS `BackgroundAudioManager`（可开关，循环播放）
- 战斗音效：`punch.mp3` / `slash.mp3`（双端一致文件名）
- 渡劫动画：成功/失败 MP4 分支
- 震动反馈：Watch 在渡劫阶段按时间点触发
- 浮动数值：双端均有“灵力 +N / 灵力暴涨 +N / 灵力 -N”

---

## 8. 架构优点与当前技术债

### 优点
- 玩法主线完整，渡劫-结算-轮回闭环稳定。
- 双端同步策略已具备冲突裁决，不依赖绝对主从。
- 关键中断恢复（渡劫动画中杀进程）已被数据化解决。

### 技术债
- 领域模型在 iOS/watchOS 存在重复定义，需抽取共享模块。
- iOS 状态机以字段组合表达，可进一步统一为显式 `sealed` 状态。
- 同步冲突规则目前仅比较境界/灵力，未引入版本号/事件序列号。

---

## 9. 面向 Android 迁移的结论（摘要）

迁移时建议把现有架构拆成：
- `core-domain`（模型 + 规则）
- `feature-gameplay`（任务/战斗/剧情/渡劫）
- `core-sync`（Phone-Wear 同步）
- `core-storage`（本地持久化）
- `feature-membership`（支付）
- `feature-health`（Health Connect）

这样可最大程度保留当前规则语义，并便于 AI 逐模块转换。
