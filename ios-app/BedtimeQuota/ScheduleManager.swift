import Foundation
import FamilyControls
import DeviceActivity
import ManagedSettings

/// 把使用者設定轉成 DeviceActivity 排程與門檻事件。
///
/// 流程（對照「核心二：睡前額度」流程圖）：
/// 1. 每晚 startHour:startMinute → 隔天 unlockHour:unlockMinute 為一個監控時段（repeats）。
/// 2. 時段內，被選的 app 累計使用滿 quotaMinutes → 系統呼叫 Monitor extension 的
///    eventDidReachThreshold(.quotaReached) → 套上 shield（「明天見」畫面）。
/// 3. 時段結束（隔天解鎖時間）→ intervalDidEnd → 解除 shield，回到一般模式。
enum ScheduleManager {
    private static let center = DeviceActivityCenter()

    /// 進度事件間隔（分鐘）。額度短就每分鐘回報，長則最多約 10 個事件。
    static func progressStep(for quota: Int) -> Int {
        max(1, quota / 10)
    }

    static func apply(settings: BedtimeSettings, selection: FamilyActivitySelection) throws {
        center.stopMonitoring([.bedtime])

        guard settings.isEnabled else {
            ManagedSettingsStore(named: .bedtime).clearAllSettings()
            SharedStore.resetTonight()
            return
        }

        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: settings.startHour, minute: settings.startMinute),
            intervalEnd: DateComponents(hour: settings.unlockHour, minute: settings.unlockMinute),
            repeats: true
        )

        func event(after minutes: Int) -> DeviceActivityEvent {
            DeviceActivityEvent(
                applications: selection.applicationTokens,
                categories: selection.categoryTokens,
                webDomains: selection.webDomainTokens,
                threshold: DateComponents(minute: minutes)
            )
        }

        var events: [DeviceActivityEvent.Name: DeviceActivityEvent] = [
            .quotaReached: event(after: settings.quotaMinutes)
        ]
        let step = progressStep(for: settings.quotaMinutes)
        for minutes in stride(from: step, to: settings.quotaMinutes, by: step) {
            events[.progress(minutes)] = event(after: minutes)
        }

        try center.startMonitoring(.bedtime, during: schedule, events: events)
    }
}
