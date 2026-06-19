import Foundation

/// 游戏全局配置（调试时修改此处即可快速走完流程）
/// ⚠️ 此文件需同时添加到 iOS 和 watchOS 两个 Target
enum GameConfig {

    /// 每日基础机缘次数
    static let dailyBaseStamina: Int = 10

    /// 灵力基础值（用于云游、剧情等奖励计算）
    static let baseQiGain: Int = 20

    /// 灵力全局倍率（仅影响获得量，不影响突破所需值）
    /// 设为 1.0 = 正常；设为 10.0 = 十倍速测试
    static let qiMultiplier: Double = 1.0

    enum Ad {
        /// 广告 SDK AppID
        static let appID = "5459d02ccc0d0e87"
        /// 开屏广告位
        static let splashSlotID = "8a4c9d861f5285f8"
        /// 激励视频广告位
        static let rewardedSlotID = "455f0f039a8c773e"
        /// 每次进入前台后，允许开屏广告触发的最大窗口（秒）
        /// 超过该时长仍未获取到广告，则本轮直接放弃展示
        static let splashActivationWindow: TimeInterval = 3.0
        /// 启动页最大停留时长（秒），到时无论广告处于何种状态都进入首页
        static let launchScreenMaximumDuration: TimeInterval = 5.0
        /// 前后台切回的开屏广告最小展示间隔（秒）
        static let splashResumeInterval: TimeInterval = 4 * 60 * 60
        /// 首次使用 App 后，延迟多久才允许展示开屏广告（秒）
        static let splashFirstEligibleDelay: TimeInterval = 24 * 60 * 60
        /// 调试开关：模拟散修礼包 7 天免开屏（仅本地测试）
        static let debugSimulateSanXiuGiftAdFree: Bool = false
    }

    enum IAP {
        /// 散修礼包（一次性内购）SKU，占位值，上线前请替换
        static let sanXiuGiftProductID = "com.10m.cultivation.sanxiulibao"
        /// 散修礼包默认文案价格（商品未拉取到时兜底显示）
        static let sanXiuGiftFallbackPrice = "¥3"
        /// 散修礼包免开屏广告时长（天）
        static let sanXiuGiftAdFreeDays = 7
    }

    enum Wechat {
        /// 微信开放平台 AppID，同时需要与 Info.plist 中的 URL Scheme 保持一致。
        static let appID = "wx98766778d22ac0a7"
        /// 微信开放平台配置的 Universal Link，同时需要服务器侧 AASA 文件支持该域名。
        static let universalLink = "https://www.10m.com.cn/game/share/Cultivation/"
        static let appStoreURL = "https://apps.apple.com/app/id6758002661"
        static let shareDescription = "运动养生修仙 RPG，快来和我一起修炼吧！"
        static let spiritRootShareRewardPills = 3
        static let refinePillInventoryLimit = 10
    }
}
