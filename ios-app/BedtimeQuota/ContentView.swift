import SwiftUI
import FamilyControls

/// 第一次開啟先要求螢幕使用時間授權，通過後進入設定畫面。
struct ContentView: View {
    @ObservedObject private var center = AuthorizationCenter.shared
    @State private var errorMessage: String?
    /// 模擬器通常拿不到螢幕使用時間授權，提供略過按鈕方便看設定畫面。
    @State private var skipForPreview = false

    var body: some View {
        if center.authorizationStatus == .approved || skipForPreview {
            SettingsView()
        } else {
            onboarding
        }
    }

    private var onboarding: some View {
        VStack(spacing: 20) {
            Image(systemName: "moon.zzz.fill")
                .font(.system(size: 64))
                .foregroundStyle(.indigo)
            Text("睡前額度")
                .font(.largeTitle.bold())
            Text("設定睡前可以滑社群的分鐘數，用完就鎖到隔天早上。\n需要先允許「螢幕使用時間」權限。")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button("允許螢幕使用時間權限") {
                Task { await requestAuthorization() }
            }
            .buttonStyle(.borderedProminent)
            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
            #if targetEnvironment(simulator)
            Button("略過授權（模擬器預覽用）") { skipForPreview = true }
                .font(.footnote)
            #endif
        }
        .padding(32)
    }

    private func requestAuthorization() async {
        do {
            // .individual：使用者限制自己的裝置（不需要家人共享）。
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            errorMessage = nil
        } catch {
            errorMessage = "授權失敗：\(error.localizedDescription)"
        }
    }
}
