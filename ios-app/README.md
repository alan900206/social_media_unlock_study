# 睡前額度（BedtimeQuota）iOS app MVP

自律 app「核心二：睡前額度」的最小可行版本。使用者選好要限制的 app（例如 Instagram），設定睡前時段開始時間和今晚可用分鐘數；時段內累計用完額度，所有被選的 app 就鎖到隔天早上的解鎖時間。

> 這是骨架程式碼，在雲端寫好、還沒在 Xcode 裡實際編譯過。第一次打開若有小錯誤，把 Xcode 的錯誤訊息貼回來即可修正。

## 運作方式（對照流程圖）

| 流程圖步驟 | 程式位置 |
|---|---|
| 設定：睡前時段開始時間、可用分鐘數、隔天解鎖時間 | `BedtimeQuota/SettingsView.swift` |
| 選要限制的 app | `FamilyActivityPicker`（`SettingsView.swift`） |
| 進入睡前時段，額度歸零 | `BedtimeMonitor/BedtimeMonitorExtension.swift` → `intervalDidStart` |
| 額度還有剩，直接開啟並顯示剩餘分鐘數 | 進度事件 `progress.N` 寫入已用分鐘數，主 app 顯示 |
| 額度用完，全部社群 app 上鎖 | `eventDidReachThreshold(.quotaReached)` → `ManagedSettingsStore.shield` |
| 顯示「明天見」畫面 | `BedtimeShield/ShieldConfigurationExtension.swift` |
| 到隔天解鎖時間，回到一般模式 | `intervalDidEnd` → `clearAllSettings()` |

背後用的是 Apple 的 Screen Time API 三個框架：

- **FamilyControls**：取得授權（`.individual`，限制自己的手機）、讓使用者挑 app。
- **DeviceActivity**：每晚重複的監控時段，加上「累計使用 N 分鐘」的門檻事件。系統會在背景叫醒 extension，主 app 不用開著。
- **ManagedSettings**：真正把 app 鎖起來（shield）。

主 app 和兩個 extension 透過 **App Group**（`group.com.alan900206.BedtimeQuota`）共用設定與今晚狀態，程式在 `Shared/SharedStore.swift`。

## 檔案結構

```
ios-app/
├── BedtimeQuota.xcodeproj        ← 用 Xcode 打開這個
├── BedtimeQuota/                 主 app（SwiftUI）
│   ├── BedtimeQuotaApp.swift
│   ├── ContentView.swift         授權畫面
│   ├── SettingsView.swift        設定 + 今晚狀態
│   └── ScheduleManager.swift     設定 → DeviceActivity 排程與門檻事件
├── BedtimeMonitor/               DeviceActivityMonitor extension（上鎖 / 解鎖）
├── BedtimeShield/                ShieldConfiguration extension（「明天見」畫面）
└── Shared/SharedStore.swift      App Group 共用資料（三個 target 都有編進去）
```

## 帳號限制：先看這段

Family Controls 是受限功能，**免費 Apple ID 不能用**。

| | 免費 Apple ID（Personal Team） | 付費 Apple Developer Program（US$99／年） |
|---|---|---|
| 在自己 iPhone 跑一般 app | 可以，但每 7 天要重新安裝 | 可以，一年有效 |
| Family Controls（開發用） | **不行**。Xcode 會出現 “Personal development teams … do not support the Family Controls (Development) capability” | 可以，直接在 Xcode 加 capability 就能在自己手機測試 |
| 上架 TestFlight / App Store | 不行 | 要另外向 Apple 申請 Family Controls 發佈權限（主 app 和每個 extension 都要申請） |

依據：

- Apple 開發者論壇 DTS 工程師 2025-10 回覆：Personal Team 只能用「Supported capabilities」表上列的功能，Family Controls 沒有替代做法；建議若學校有自己的開發者團隊，可以請求加入。 <https://developer.apple.com/forums/thread/803362>
- Apple 文件〈Configuring Family Controls〉：開發階段透過 Apple Developer Program 取得 entitlement，發佈前需另外申請。 <https://developer.apple.com/documentation/xcode/configuring-family-controls>

**建議**：先問老師或學校資訊單位有沒有 Apple 開發者團隊可以加入；沒有的話，期末 demo 前一兩週再付費註冊即可（註冊審核可能要一兩天）。沒有付費帳號時，可以先用下面的「假鎖」方案 demo 概念。

## 在 Mac 上跑起來

### 1. 安裝 Xcode

1. 先把 macOS 更新到最新版（系統設定 → 一般 → 軟體更新），新版 Xcode 通常要求較新的 macOS。
2. 打開 Mac App Store 搜尋「Xcode」下載（免費，檔案很大，至少預留 40GB 空間）。
3. 第一次打開 Xcode 會要求安裝額外元件，勾選 **iOS** 平台並等它下載完。

### 2. 下載這個專案

用 GitHub Desktop，或在終端機執行：

```bash
git clone https://github.com/alan900206/social_media_unlock_study.git
open social_media_unlock_study/ios-app/BedtimeQuota.xcodeproj
```

### 3. 登入 Apple ID、設定簽署

1. Xcode → Settings → **Accounts** → 左下角「+」→ Apple ID，登入你的帳號。
2. 左側點最上面的專案 **BedtimeQuota**，中間 TARGETS 有三個：`BedtimeQuota`、`BedtimeMonitor`、`BedtimeShield`。
3. **三個 target 都要**：點進去 → **Signing & Capabilities** → 勾選 *Automatically manage signing* → **Team** 選你的帳號。
4. 確認每個 target 都有 **Family Controls** 和 **App Groups**（App Group 要勾 `group.com.alan900206.BedtimeQuota`）。如果沒看到，點「+ Capability」把兩個加上去。

如果 Xcode 說 Bundle ID 已被使用，把三個 target 的 Bundle Identifier 開頭 `com.alan900206` 換成別的（例如 `tw.alan.selfcontrol`），而且：

- extension 的 ID 要以主 app 的 ID 開頭（例如 `tw.alan.selfcontrol.BedtimeQuota.BedtimeMonitor`）。
- App Group 名稱要同步改：三個 `.entitlements` 檔，以及 `Shared/SharedStore.swift` 裡的 `AppGroup.id`。

### 4. 在 iPhone 實機執行

Screen Time API 在模擬器上幾乎不能用，要用實機測試。

1. 用傳輸線把 iPhone 接上 Mac，iPhone 上按「信任這部電腦」。
2. iPhone：設定 → 隱私權與安全性 → **開發者模式** → 開啟（會重開機）。
3. Xcode 上方選擇執行目標為你的 iPhone，按 ⌘R。
4. 若 iPhone 顯示「不受信任的開發者」：設定 → 一般 → VPN 與裝置管理 → 信任你的帳號。
5. 打開 app → 允許螢幕使用時間權限（會要求 Face ID / 密碼）。

### 5. 測試方法

1. 選擇 Instagram（或任一 app）。
2. 「睡前時段開始」設成現在時間，「隔天解鎖時間」設成至少 15 分鐘後（Apple 規定監控時段最短 15 分鐘）。
3. 額度設 5 分鐘，打開「啟用」，按「儲存並套用」。
4. 去滑 IG 5 分鐘，應該會被鎖並看到「明天見 🌙」畫面；回到 app 會顯示「額度已用完」。
5. 到了解鎖時間後，IG 應自動恢復。

## 已知限制

- **門檻事件時間不一定準**：開發者論壇有不少回報，iOS 17、18 的 `DeviceActivity` 門檻事件偶爾會延遲或提早觸發。剩餘分鐘數也只是估算（進度事件約每 1/10 額度回報一次）。
- **Extension 記憶體很小**（約 6MB），只能做簡單的事，不能放大型程式庫。
- **這是自我約束，不是家長監護**：使用者仍可在「設定 → 螢幕使用時間」撤銷授權或刪掉 app。程式只做了一道防線：今晚已鎖定時，設定畫面會停用，避免「關掉再打開」繞過。
- 為求簡單，額度是所有被選 app 的**合計**使用時間。

## 沒有付費帳號時的「假鎖」方案

不用任何 entitlement，只靠 iPhone 內建的「捷徑」app。差別是它不會計算實際使用分鐘，而是「固定時間到就跳走」：例如 23:00 開始、額度 20 分鐘，就在 23:20 上鎖。

在捷徑 app → **自動化**，建立三個「個人自動化」，都選「立即執行」：

1. **23:20 上鎖**（觸發：特定時間 23:20，每天）
   - 動作：「文字」輸入 `locked` →「儲存檔案」到 `捷徑/bedtime.txt`（關閉「詢問儲存位置」、開啟「覆寫」）。
2. **07:00 解鎖**（觸發：特定時間 07:00，每天）
   - 同上，但文字改成 `open`。
3. **開 IG 就跳走**（觸發：App → 選 Instagram → 「已開啟」）
   - 動作：「取得檔案」`捷徑/bedtime.txt` →「如果」檔案內容「是」`locked` →「顯示通知」：「明天見 🌙 今晚額度用完了」→「前往主畫面」。

限制：沒辦法依實際使用時間扣額度、使用者可以直接刪掉自動化、而且開 IG 的瞬間還是會看到一下畫面。適合在拿到付費帳號前先 demo 流程，或作為報告中「為什麼需要 Screen Time API」的對照。
