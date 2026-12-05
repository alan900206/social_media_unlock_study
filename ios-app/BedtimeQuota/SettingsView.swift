import SwiftUI
import FamilyControls

struct SettingsView: View {
    @Environment(\.scenePhase) private var scenePhase

    @State private var settings = SharedStore.loadSettings()
    @State private var selection = SharedStore.loadSelection()
    @State private var isPickerPresented = false
    @State private var usedMinutes = SharedStore.usedMinutes
    @State private var isLocked = SharedStore.isLocked
    @State private var message: String?

    /// 今晚已鎖定時不給改設定，避免「關掉功能再打開」繞過鎖定。
    private var isEditingFrozen: Bool {
        isLocked && SharedStore.loadSettings().isInBedtimeWindow()
    }

    var body: some View {
        NavigationStack {
            Form {
                tonightSection
                appsSection
                timeSection
                quotaSection
                Section {
                    Toggle("啟用睡前額度", isOn: $settings.isEnabled)
                    Button("儲存並套用", action: save)
                        .frame(maxWidth: .infinity)
                } footer: {
                    if let message { Text(message) }
                }
            }
            .disabled(isEditingFrozen)
            .navigationTitle("睡前額度")
            .familyActivityPicker(isPresented: $isPickerPresented, selection: $selection)
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { refreshTonight() }
            }
        }
    }

    // MARK: Sections

    private var tonightSection: some View {
        Section("今晚狀態") {
            if !settings.isEnabled {
                Text("尚未啟用").foregroundStyle(.secondary)
            } else if isLocked {
                Label("額度已用完，明天 \(settings.unlockText) 解鎖", systemImage: "lock.fill")
                    .foregroundStyle(.indigo)
            } else {
                let remaining = max(0, settings.quotaMinutes - usedMinutes)
                LabeledContent("已使用（約）", value: "\(usedMinutes) 分鐘")
                LabeledContent("剩餘（約）", value: "\(remaining) 分鐘")
                ProgressView(value: Double(usedMinutes), total: Double(max(settings.quotaMinutes, 1)))
            }
            if isEditingFrozen {
                Text("今晚已鎖定，明天 \(settings.unlockText) 後才能修改設定。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var appsSection: some View {
        Section {
            Button("選擇要限制的 app") { isPickerPresented = true }
            ForEach(Array(selection.applicationTokens), id: \.self) { token in
                Label(token)
            }
            ForEach(Array(selection.categoryTokens), id: \.self) { token in
                Label(token)
            }
        } header: {
            Text("要限制的 app")
        } footer: {
            Text("已選 \(selection.applicationTokens.count) 個 app、\(selection.categoryTokens.count) 個類別")
        }
    }

    private var timeSection: some View {
        Section("時間") {
            DatePicker("睡前時段開始", selection: timeBinding(\.startHour, \.startMinute), displayedComponents: .hourAndMinute)
            DatePicker("隔天解鎖時間", selection: timeBinding(\.unlockHour, \.unlockMinute), displayedComponents: .hourAndMinute)
        }
    }

    private var quotaSection: some View {
        Section {
            Stepper("可用 \(settings.quotaMinutes) 分鐘", value: $settings.quotaMinutes, in: 5...120, step: 5)
        } header: {
            Text("今晚額度")
        } footer: {
            Text("時段內所有被選 app 的使用時間合計，用完就全部上鎖。")
        }
    }

    // MARK: Actions

    private func save() {
        if settings.isEnabled && selection.applicationTokens.isEmpty && selection.categoryTokens.isEmpty {
            message = "請先選擇至少一個要限制的 app。"
            return
        }
        SharedStore.saveSettings(settings)
        SharedStore.saveSelection(selection)
        do {
            try ScheduleManager.apply(settings: settings, selection: selection)
            message = settings.isEnabled
                ? "已套用：每晚 \(settings.startText) 起可用 \(settings.quotaMinutes) 分鐘，\(settings.unlockText) 解鎖。"
                : "已停用。"
        } catch {
            message = "套用失敗：\(error.localizedDescription)"
        }
        refreshTonight()
    }

    private func refreshTonight() {
        usedMinutes = SharedStore.usedMinutes
        isLocked = SharedStore.isLocked
    }

    /// 把 (hour, minute) 兩個 Int 欄位綁到 DatePicker 用的 Date。
    private func timeBinding(_ hour: WritableKeyPath<BedtimeSettings, Int>,
                             _ minute: WritableKeyPath<BedtimeSettings, Int>) -> Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: settings[keyPath: hour],
                                  minute: settings[keyPath: minute],
                                  second: 0, of: Date()) ?? Date()
        } set: { newValue in
            let c = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            settings[keyPath: hour] = c.hour ?? 0
            settings[keyPath: minute] = c.minute ?? 0
        }
    }
}
