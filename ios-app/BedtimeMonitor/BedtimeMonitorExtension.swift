import DeviceActivity
import ManagedSettings
import FamilyControls
import Foundation

/// 系統在背景呼叫這個 extension（主 app 不需要開著）。
/// 注意：extension 記憶體上限很小（約 6MB），這裡只做最少的事。
class BedtimeMonitorExtension: DeviceActivityMonitor {
    private let store = ManagedSettingsStore(named: .bedtime)

    /// 進入睡前時段：歸零今晚額度、確保沒有殘留的鎖。
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        guard activity == .bedtime else { return }
        SharedStore.resetTonight()
        store.clearAllSettings()
    }

    /// 到了隔天解鎖時間：解除鎖定，回到一般模式。
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        guard activity == .bedtime else { return }
        store.clearAllSettings()
        SharedStore.resetTonight()
    }

    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name,
                                         activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        guard activity == .bedtime else { return }

        if event == .quotaReached {
            lockUntilMorning()
        } else if let minutes = event.progressMinutes {
            SharedStore.usedMinutes = max(SharedStore.usedMinutes, minutes)
        }
    }

    /// 額度用完：把所有被選的 app / 類別 / 網站套上 shield。
    private func lockUntilMorning() {
        let selection = SharedStore.loadSelection()
        store.shield.applications = selection.applicationTokens.isEmpty ? nil : selection.applicationTokens
        store.shield.applicationCategories = selection.categoryTokens.isEmpty
            ? nil : .specific(selection.categoryTokens)
        store.shield.webDomains = selection.webDomainTokens.isEmpty ? nil : selection.webDomainTokens
        store.shield.webDomainCategories = selection.categoryTokens.isEmpty
            ? nil : .specific(selection.categoryTokens)

        SharedStore.usedMinutes = SharedStore.loadSettings().quotaMinutes
        SharedStore.isLocked = true
    }
}
