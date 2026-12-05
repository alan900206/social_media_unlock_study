import ManagedSettings
import ManagedSettingsUI
import UIKit

/// 自訂被鎖住時看到的畫面：「明天見」。
class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        goodnight()
    }

    override func configuration(shielding application: Application,
                                in category: ActivityCategory) -> ShieldConfiguration {
        goodnight()
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        goodnight()
    }

    override func configuration(shielding webDomain: WebDomain,
                                in category: ActivityCategory) -> ShieldConfiguration {
        goodnight()
    }

    private func goodnight() -> ShieldConfiguration {
        let settings = SharedStore.loadSettings()
        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialDark,
            backgroundColor: UIColor(red: 0.08, green: 0.09, blue: 0.20, alpha: 1),
            icon: UIImage(systemName: "moon.zzz.fill"),
            title: ShieldConfiguration.Label(text: "明天見 🌙", color: .white),
            subtitle: ShieldConfiguration.Label(
                text: "今晚的 \(settings.quotaMinutes) 分鐘已經用完了。\n明天 \(settings.unlockText) 自動解鎖，去睡覺吧！",
                color: UIColor.white.withAlphaComponent(0.8)
            ),
            primaryButtonLabel: ShieldConfiguration.Label(text: "好，去睡覺", color: .white),
            primaryButtonBackgroundColor: .systemIndigo
        )
    }
}
