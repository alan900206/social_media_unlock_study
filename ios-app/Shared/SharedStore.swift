//  SharedStore.swift
//  主 app、DeviceActivityMonitor extension、Shield extension 三方共用。
//  透過 App Group 的 UserDefaults 交換設定與今晚狀態。

import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

/// ⚠️ 若改了 Bundle ID，這裡的 App Group 也要一起改，並同步修改三個 .entitlements 檔。
enum AppGroup {
    static let id = "group.com.alan900206.BedtimeQuota"
    static var defaults: UserDefaults {
        UserDefaults(suiteName: id) ?? .standard
    }
}

/// 使用者設定：睡前開始時間、可用分鐘數、隔天解鎖時間。
struct BedtimeSettings: Codable, Equatable {
    var startHour = 23
    var startMinute = 0
    var unlockHour = 7
    var unlockMinute = 0
    var quotaMinutes = 20
    var isEnabled = false

    var startText: String { String(format: "%02d:%02d", startHour, startMinute) }
    var unlockText: String { String(format: "%02d:%02d", unlockHour, unlockMinute) }

    /// 現在是否落在睡前時段內（時段可跨午夜，例如 23:00 → 07:00）。
    func isInBedtimeWindow(_ date: Date = Date(), calendar: Calendar = .current) -> Bool {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        let now = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let start = startHour * 60 + startMinute
        let end = unlockHour * 60 + unlockMinute
        if start == end { return false }
        return start < end ? (now >= start && now < end) : (now >= start || now < end)
    }
}

enum SharedStore {
    private enum Key {
        static let selection = "selection"
        static let settings = "settings"
        static let usedMinutes = "usedMinutes"
        static let isLocked = "isLocked"
    }

    private static let defaults = AppGroup.defaults

    // MARK: 要限制的 app（FamilyActivitySelection 本身是 Codable）

    static func loadSelection() -> FamilyActivitySelection {
        guard let data = defaults.data(forKey: Key.selection),
              let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data)
        else { return FamilyActivitySelection() }
        return selection
    }

    static func saveSelection(_ selection: FamilyActivitySelection) {
        if let data = try? JSONEncoder().encode(selection) {
            defaults.set(data, forKey: Key.selection)
        }
    }

    // MARK: 設定

    static func loadSettings() -> BedtimeSettings {
        guard let data = defaults.data(forKey: Key.settings),
              let settings = try? JSONDecoder().decode(BedtimeSettings.self, from: data)
        else { return BedtimeSettings() }
        return settings
    }

    static func saveSettings(_ settings: BedtimeSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: Key.settings)
        }
    }

    // MARK: 今晚狀態（由 Monitor extension 寫入，主 app 讀取顯示）

    /// 今晚已用分鐘數（以進度事件估算，粒度見 ScheduleManager.progressStep）。
    static var usedMinutes: Int {
        get { defaults.integer(forKey: Key.usedMinutes) }
        set { defaults.set(newValue, forKey: Key.usedMinutes) }
    }

    /// 今晚額度是否已用完、已上鎖。
    static var isLocked: Bool {
        get { defaults.bool(forKey: Key.isLocked) }
        set { defaults.set(newValue, forKey: Key.isLocked) }
    }

    static func resetTonight() {
        usedMinutes = 0
        isLocked = false
    }
}

// MARK: - 共用名稱

extension DeviceActivityName {
    /// 每晚重複的睡前時段。
    static let bedtime = Self("bedtime")
}

extension DeviceActivityEvent.Name {
    /// 額度用完 → 上鎖。
    static let quotaReached = Self("quotaReached")

    /// 進度事件：累計使用到 n 分鐘時觸發，用來更新「已用分鐘數」。
    static func progress(_ minutes: Int) -> Self { Self("progress.\(minutes)") }

    var progressMinutes: Int? {
        guard rawValue.hasPrefix("progress.") else { return nil }
        return Int(rawValue.dropFirst("progress.".count))
    }
}

extension ManagedSettingsStore.Name {
    static let bedtime = Self("bedtime")
}
