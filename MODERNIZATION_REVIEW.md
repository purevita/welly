# Welly 現代化評估（貼合 macOS 27）

> 分支：`author-minimal`（基點：上游作者最後版本 `9ff2f7f`）。
> 方法：靜態程式碼掃描＋既有實測記錄；標「目前可用」者以現行 build 可執行為據，
> 未逐項做執行期驗證。最後更新：2026-12-18。
> 關聯文件：`MEMORY_COLOR_NOTES.md`（洩漏修復與色域對齊記錄）。

## A. Deprecated API（直接可換）

### A-1. 私有 API `HISearchWindowShow` — ✅ 已完成（2026-12-19，`cleanup-a1-spotlight` 分支）
- 位置：`Welly/WLContextualMenuManager.m`（右鍵選單「Search in Spotlight」）。
- 問題：私有 API——App Store 拒收風險；新系統可能已失效。
- 參照：master `435eb87`（C-6）已移除，含三語字串清理。
- 工作量：小。
- **完成記錄**：移除 Carbon import、Spotlight 選單項、`+spotlight:` 方法，
  及三語 `Localizable.strings` 的 `"Search in Spotlight"` 字串；
  `contextualMenuItems.plist` 未動（master 該 commit 順手刪 DuckDuckGo
  屬功能精簡、與私有 API 無關，不跟進）。A-7 的
  `WLContextualMenuManager.m` Carbon import 一併清除（`WLTerminalView.m`
  的未使用 import 仍留待 A-7）。xcodebuild 通過；使用者 GUI 實測通過
  （右鍵選單無 Spotlight、其餘項目正常）。

### A-2. `SecKeychain*` 舊 Keychain API — ✅ 已完成（2026-12-19，`migrate-secitem` 分支）
- 位置：`Welly/WLConnection.m`（findPassword）、`Welly/WLSitesPanelController.m`（confirmPassword:）。
- 問題：SecKeychain 系列為遠古 API（10.6 前主流），僅靠相容性存活。
- 參照：master `9db107f` 已驗證迁移到 `SecItemCopyMatching/Add/Delete`
  （service="Welly"、account=站台位址的約定不變，舊密碼免迁移）。
- 工作量：小中（master 有現成 patch 可移植）。
- **完成記錄**：移植 master `9db107f` patch。
  `findPassword` 改 `SecItemCopyMatching`（`kSecClassGenericPassword`＋
  `kSecReturnData`＋`kSecMatchLimitOne`，`__bridge_transfer` 將 CFData 所有權
  交 ARC）；`confirmPassword:` 改 `SecItemDelete`(query) → 密碼非空時
  `SecItemAdd`（保留「先刪後加」語義；留空＝只刪除，等同清除 stored 密碼）。
  Keychain 約定不變：service=`"Welly"`、account=站台位址精確字串，
  舊密碼免遷移直接可讀；`_password` 仍為 NSData，`WLConnection.m` 的
  >60 bytes 私鑰 heuristic 不受影響。全專案已無 `SecKeychain` 引用。
  xcodebuild Debug BUILD SUCCEEDED；使用者 GUI 實測通過（2026-12-19）。

### A-3. LaunchServices 舊 API — ✅ 已完成（2026-12-19，直接於 `author-minimal` 施工）
- 位置：`Welly/DBPrefsWindowController.m`（`LSSetDefaultHandlerForURLScheme` 等）。
- 問題：「Default Telnet/SSH Client」為死功能（新系統早已無效）。
- 參照：master `44694f4`（B-1）已整段移除。
- 工作量：小。
- **完成記錄**：移植 master `44694f4` 之 A-3 部分（同 commit 的 Auto Reply
  移除不跟進——fork 保留該功能）。
  `DBPrefsWindowController.h`：移除 `_telnetPopUpButton`／`_sshPopUpButton`
  IBOutlet 與 `setDefaultTelnetClient:`／`setDefaultSSHClient:` IBAction。
  `DBPrefsWindowController.m`：移除 `ApplicationServices` import、Private
  interface、`applicationIdentifierArrayForURLScheme:`、
  `setupMenuOfURLScheme:forPopUpButton:`、`awakeFromNib`（僅做此二選單設置）、
  兩個 setDefault IBAction；`LS*` 呼叫全在这些方法内、無其他引用。
  `Preferences.xib`：General 頁兩個 popUpButton 與兩個標籤及 outlet 連接移除；
  General 視圖高度 220→150（剩餘最高控件「Restore connections on startup」
  顶缘 138，不裁切）。zh-Hant／zh-Hans `Preferences.strings` 各移除
  0F3-V6-Ysd／2Qo-1J-2zV／A9A-D1-QO5／NDI-uz-aTV／QQN-zZ-D2q／yTK-Wu-UOS
  六筆孤兒條目。總計 +1/-181 行。
  xcodebuild Debug BUILD SUCCEEDED；使用者 GUI 實測通過（2026-12-19：
  General 頁僅剩四個 checkbox、位置正常；其他分頁正常開啟）。

### A-4. `NSKeyedArchiver archivedDataWithRootObject:`／`NSUnarchiver unarchiveObjectWithData:` — ✅ 已完成（2026-12-19，直接於 `author-minimal` 施工）
- 位置：`Welly/WLGlobalConfig.m`（myColorSupport 分類，存色）、`Welly/WLSitesPanelController.m`（站台資料存檔）。
- 問題：10.14 起 deprecated；未来方向是 secure coding 強制化。
- 風險：更換時須處理舊存色／舊站台資料的遷移路徑（NSColor 支援 NSSecureCoding，
  但 defaults 中既有資料為舊格式归档）。
- 工作量：小中（含遷移測試）。
- **完成記錄**：4 处呼叫全部換 secure coding API，**方案 B（不留遷移路徑）**：
  `WLGlobalConfig.m` myColorSupport：寫入改
  `archivedDataWithRootObject:requiringSecureCoding:error:`（失敗不存）、
  讀取改 `unarchivedObjectOfClass:NSColor.class fromData:error:`；
  `WLSitesPanelController.m` 拖放：寫入改 `requiringSecureCoding:YES`、
  讀取改 `unarchivedObjectOfClass:NSIndexSet.class fromData:error:`＋nil 守衛。
  **前置實測（小工具 clang 驗證，關鍵發現）**：色盤原用 `NSArchiver` 寫入——
  其輸出為 10.2 前「streamtyped」legacy 格式（非 keyed 格式），新 API
  `unarchivedObjectOfClass:` **讀不了**（"not in the correct format"）；
  旧 NSKeyedArchiver 格式則可被新 API 正常讀回（等值驗證）。拖放資料
  （NSIndexSet，keyed 格式）新舊 API 完全相容。
  **裁示（使用者）**：選方案 B——直接換新 API、接受自訂颜色可能重置、
  不留保底。使用者從未自訂颜色（defaults 無旧資料），實際無損失；
  各颜色 setter 有 nil 預設值 fallback，最壞情况僅重置為預設色盤、不崩潰。
  **更正原評估兩处敘述**：① WLSitesPanelController 的實際用途是拖放
  pasteboard 資料、非「站台資料存檔」（站台持久化走其他機制）；
  ② WLGlobalConfig 實際用 NSArchiver／NSUnarchiver、非 NSKeyedArchiver。
  xcodebuild Debug BUILD SUCCEEDED（A-4 相關兩条警告消除；剩餘警告為
  範圍外既存項：`colorUsingColorSpaceName:`（A-5 不動清單）、10.10 sheet API）；
  使用者 GUI 實測通過（2026-12-19：改色→重開→保存成功，一切正常）。

### A-5. `NSCalibratedRGBColorSpace` — ⚠️ 切勿動
- 位置：`Welly/WLGlobalConfig.m`、`Welly/WLAnsiColorOperationManager.m`。
- 說明：虽 deprecated，但目前顏色路徑正依賴它：色盤存 calibrated 值、
  繪製時 raw 分量寫入 sRGB context ＝ 舊版實際外觀（見 `MEMORY_COLOR_NOTES.md`）。
  改它＝改外觀。除非重新設計顏色，否則保留。

### A-6. `lockFocus` 殘餘 — 可忽略
- 位置：`Welly/WLEditingCursorMoveHotspotHandler.m`（僅 `+initialize` 執行一次，洩漏約 1KB）。
- 主要洩漏熱點（WLTermView／WLAsciiArtRender）已於 `1c52ecd` 清除。

### A-7. Carbon import 清理 — ✅ 已完成（2026-12-19）
- `Welly/WLTerminalView.m`：只 import 未使用 → 已刪除 `#import <Carbon/Carbon.h>`
  （覆查檔案內無任何 Carbon 符號使用；xcodebuild Debug BUILD SUCCEEDED）。
- `Welly/WLContextualMenuManager.m`：為私有 API 而 import，隨 A-1 一併移除。

### A-8. `NSUserNotificationCenter` → `UNUserNotificationCenter` — ⏸ 往後排（2026-12-19 登記）
- 現況：新消息通知鏈使用舊 API——`WLMessageDelegate.m` 送通知、
  `WLUserNotificationCenterDelegate.h/.m` 處理點擊切分頁與顯示與否。
- 棄用狀態：SDK 27.3 headers 對 `NSUserNotification`、`NSUserNotificationCenter`、
  `NSUserNotificationCenterDelegate` 均標
  `API_DEPRECATED("All NSUserNotifications API should be replaced with UserNotifications.frameworks API", macos(10.8, 11.0))`
  ——自 macOS 11（2020）棄用，官方指定替代為 `UNUserNotificationCenter`。
  macOS 27 仍隨系統發放，實測通知功能正常（系統設定→通知 可見 Welly）。
- 附帶影響：deployment target 26.6，build 時會產生 deprecation warning
  （目前被 build 指令的 grep 濾掉，未察）。
- 遷移要點：`UNMutableNotificationContent`＋`UNNotificationRequest` 送通知；
  delegate 改實作 `UNUserNotificationCenterDelegate`（`didReceiveNotificationResponse:`、
  `willPresentNotification:`）；需先 `requestAuthorizationWithOptions:`
  （可放 `WLMainFrameController` 的 `applicationDidFinishLaunching:`，xib 已指定它當
  app delegate）；`userInfo` 塞 `_connection` 指標切分頁的技巧可經
  `UNNotificationRequest.userInfo` 原樣沿用。
- 風險：沙盒 app 的 `UNUserNotificationCenter` 需有效 code signature 才能向系統註冊；
  ad-hoc／development 簽名 build 需 GUI 實測確認；首次啟動會跳出一次通知權限請求。
- 處置：往後排（2026-12-19 使用者裁示）——因涉及簽名註冊不確定性，
  建議與 C-4（公證／簽名）一併處理。工時：小（三個檔案＋實測）。

## B. 架構層（大改，依需求評估）

### B-1. 核心架構：外部程序＋pty 封装（2008 年設計）——✅ 已完成（2026-12-19，見 §E 完成記錄）
- 現狀（`Welly/WLPTY.m`）：fork＋`execve`＋`ioctl(TIOCPKT)`＋`cfmakeraw` 直操 tty，
  以 detached NSThread readLoop 讀取：
  - Telnet → `/usr/bin/nc`
  - SSH → bundled `plink`（或 `/usr/bin/ssh`）
  - WebSocket → bundled `websocat`
- ⚠️ **安全發現**：`WLPTY.m:94` 的 `ssh://` 路徑使用
  `StrictHostKeyChecking=no` —— 有 MITM 風險。
- **建議（優先高）**：移植 master `44694f4` 的 SSH 重构：
  統一用系統 `/usr/bin/ssh`＋`StrictHostKeyChecking=accept-new`＋
  持久 known_hosts（Application Support/tmp），移除 vendored plink 與 ssh1 邏輯。
- 工作量：中。

### B-2. `websocat` → 原生 `URLSessionWebSocketTask`（優先中）——✅ 已完成（2026-12-19，見 §E 完成記錄）
- 理由：WebSocket 是 PTT 現在的主要連線方式；移除外部二進位可简化
  沙盒、公證、散布（見 C-4），並 better 整合代理設定。
- 工作量：大（須整合進 WLPTY/連線層）。目前能用，可 xếp 後。

### B-3. `nc`＋pty → 原生 TCP（`NWConnection`）（優先低中）
- 最徹底的現代化，但觸動連線核心（WLPTY/feeds 全鏈），工作量極大。
- 注意：依赖 `/usr/bin/nc` 本身是脆弱假設（Apple 已整簡 nc 功能）。
- 建議：僅在 B-1/B-2 完成後、且愿意承担回归風險時考慮。

### B-4. `MMTabBarView.framework` — 觀察
- 2008 年閉源第三方框架（內嵌 `Welly/Frameworks/`），無法修改；
  若在新系統出現問題只能替換（工作量極大：整個 tab UI）。
- 另：`WLConnection.h` import MMTabBarView——連線層耦合 tab 框架（架構瑕疵，cosmetic）。

## C. 系統功能與散布

### C-1. Help Book — ✅ 已完成（2026-12-19，直接於 `author-minimal` 施工）
- 位置：`Welly/Info.plist`（`CFBundleHelpBook*`）＋ `Welly/Help/`（約 40 檔）＋ Help 選單。
- 理由：legacy 技術；內容為 2008 年文件，多半過時。master `44694f4`（B-3）已移除。
- 工作量：小。
- **完成記錄**：移植 master `44694f4` 之 Help Book 部分：
  `Info.plist` 移除 `CFBundleHelpBookFolder`／`CFBundleHelpBookName` 鍵；
  刪除 `Welly/Help/` 全目錄（49 檔）；pbxproj 移除四處資源參照
  （PBXBuildFile／PBXFileReference／group 成員／Resources phase）；
  `MainMenu.xib` 移除 Help 選單項（id 103，含 `showHelp:`）；
  zh-Hant／zh-Hans `MainMenu.strings` 清除 103／106／111 孤兒條目
  （master 當時未清，此次一併清理）。
  **未動**：`WLButtonAreaHotspotHandler` 的站台內「求助[h]」按鈕
  （BBS 站台功能，與 Help Book 無關）；master 同 commit 的 Auto Reply
  移除屬其他項目，不跟進。xcodebuild Debug BUILD SUCCEEDED；
  使用者 GUI 實測通過（2026-12-19：選單列無 Help、其餘選單正常）。

### C-2. Touch Bar — ✅ 已完成（2026-12-19，直接於 `author-minimal` 施工）
- 位置：`Welly/WLTouchBarController.*`。硬體已停產（2022 後 Mac 皆無 Touch Bar）。
- **完成記錄**（949 行刪除、0 行新增、20 檔）：
  - 刪除 `WLTouchBarController.h/.m`（singleton＋19 outlets＋resetItems＋10 IBActions）；
    pbxproj 移除 6 處參照（build file／file reference×2／group×2／Sources phase）。
  - 程式碼：`WLMainFrameController.m`（import＋resetItems 呼叫）；
    `WLSitesPanelController.h/.m`（2 outlets＋table selection observer＋
    updateSiteNameTouchBarItem）；`WLEmoticonsPanelController.h/.m`（outlet＋observer＋
    updateEmoticonTouchBarItem）。
  - xib（4 檔，590 行）：MainMenu（touchBar 區塊＋控制器 customObject＋13 張模板圖）、
    SitesPanel（兩區塊：主面板＋密碼窗）、EmoticonsPanel、ComposePanel（textView 內嵌區塊）；
    各檔「the Touch Bar」capability 宣言移除。
  - strings（8 檔，66 行）：11 個 ObjectID 的孤兒條目（註解＋譯文＋空行）清除。
  - 保留並驗證：`add:`/`remove:` 為 NSArrayController 原生 action（target 接線完好）；
    confirmPassword:/cancelPassword:/closeSitesPanel:/closeEmoticonsPanel:/
    inputSelectedEmoticon:/commitCompose:/cancelCompose: 實作與正常按鈕接線完好；
    4 個通知常數真定義在各屬檔，不影響連結；NSAdd/NSRemove/NSRefreshTemplate
    等一般圖片仍被使用，保留。
- 檢閱驗證：xmllint 4 xib 通過；6 xib 懸空引用零（195 個被刪 id 逐一檢查）；
  全專案殘留符號零；plutil lint 8 strings＋pbxproj 通過；xcodebuild Debug
  BUILD SUCCEEDED；使用者 GUI 實測通過（2026-12-19：主窗口／站台面板／密碼窗／
  表情面板／撰寫面板）。
- 預期損失：僅存於 Touch Bar 的入口（URL 模式按鈕群、Firebird 模式鍵等）
  隨硬體消失，屬計劃內。

### C-3. Dark mode／NSAppearance — 用戶有感（優先中）
- 現狀：無暗色模式支援（xib 固定顏色＋自訂終端色盤）。
- 參照：master 有夜間模式／color scheme 的未提交 WIP（`WLColorSchemeManager`）可參考。
- 工作量：中到大。注意與色盤資料（存色）的互動——見 master 的教訓
  （夜間模式下改色會把夜間色存為新基準，需警告或禁用）。

### C-4. 公證／散布 — 視目標而定
- Entitlements 現僅 `app-sandbox`＋`network.client`：本機執行 OK。
- 若欲上 MAS／公證散布：需 hardened runtime。
- 2026-12-19 更新：原「bundled plink／websocat 二進位是公證痛點」已不成立——
  B-1／B-2／B-3 後全數改原生／系統實作，套件內無外部命令二進位
  （僅剩 MMTabBarView.framework 一個內嵌項，見 B-4），公證難度下降。
  A-8（UNUserNotificationCenter）的簽名註冊問題同屬此範疇，建議一併處理。

### C-5. SF Symbols 圖標 — ✅ 已完成（2026-12-19，直接於 `author-minimal` 施工）
- master `9771350` 已做 Preferences 工具列；可移植。純外觀。
- **完成記錄**（移植 master `9771350` 之 `DBPrefsWindowController.m` 部分，+26/−4，
  與 master 版本逐字節一致已驗證）：
  - 偏好設置工具列四圖標：General→`gearshape`、Connection→`terminal`、
    Colors→`paintpalette`（SF Symbols，macOS 11+；deployment target 26.6 無需判斷）。
  - 新增 `WellyFontsSymbolImage()`：Fonts 分頁手繪 16×16 template "A" glyph——
    SF Symbols `textformat` 為文字型符號、工具列會以在地語文字樣渲染
    （中文環境顯示「格式」），故改語言無關手繪 A。
  - 原 commit 之 AGENTS.md／README.md 變更未移植；A-3 曾改過同檔，但
    `setupToolbar` 區域與 master 變更前版本一致，直接移植無衝突。
- 驗證：xcodebuild Debug BUILD SUCCEEDED；使用者 GUI 實測通過（2026-12-19：
  四圖標正確、Fonts 顯示「A」非「格式」、分頁切換正常）。
- 附帶發現（範圍外）：master `2ae62b4` 之 `restoreDefaultColors:`（恢復傳統 ANSI
  色盤＋重繪洩漏修復）不存在於基點 `9ff2f7f`，屬 master 獨有功能；兩分支另有
  實質功能差異（master 含移除表情、移除 IP 定位、app icon 更新等），
  整併與否為獨立議題。

## D. 程式碼模式（低優先，cosmetic）

- `SynthesizeSingleton.h`：`@synchronized` 巨集 → `dispatch_once`。
- 舊式手動 `@synthesize`／手写 accessor：約 8 檔、各數處——局部一致性優先，不大改。
- `WLGlobalConfig` KVO 機制失效（setter 不 fire willChange/didChange，
  observeKeys 還有 `showHiddenText` 拼寫錯誤）：現代化＝改通知模式或修 setter。
  注意：多處observer（含 WLTermView）依賴它，修改前需全鏈盤點。
- `WLPTY.m` detached NSThread readLoop／`TIOCPKT`：老式但穩定，可隨 B 組重構一併處理。

## 建議執行順序

| # | 項目 | 工作量 | 優先 | 狀態（2026-12-19） |
|---|---|---|---|---|
| 1 | B-1 SSH 重构（含修 `StrictHostKeyChecking=no`、移除 plink） | 中 | 高 | ✅ 完成 |
| 2 | A-1 移除私有 API Spotlight | 小 | 高 | ✅ 完成 |
| 3 | A-2 SecItem 遷移 | 小中 | 高 | ✅ 完成 |
| 4 | C-1 移除 Help Book | 小 | 中 | ✅ 完成 |
| 5 | A-3 移除 Default Client 死功能 | 小 | 中 | ✅ 完成 |
| 6 | A-4 NSKeyedArchiver 更換（含遷移） | 小中 | 中 | ✅ 完成（方案 B：直接換新、不遷移） |
| 7 | C-3 Dark mode | 中大 | 中 | ⏳ 待辦 |
| 8 | C-2 Touch Bar 移除／C-5 SF Symbols | 小 | 低 | ✅ C-2／C-5 完成 |
| 9 | B-2 websocat 原生／B-4 MMTabBarView 替換／B-3 原生 TCP | 大 | 觀察 | B-2 ✅、B-3 ✅；B-4 續觀察 |
| 10 | A-8 NSUserNotificationCenter 遷移 | 小 | 往後排（連動 C-4） | ⏸ 往後排 |

**不動清單**：A-5（calibrated 色路径＝目前外觀的基礎）、
`MEMORY_COLOR_NOTES.md` 記載的渲染機制（已現代化完成）。

## E. 架構層施工規劃（B 組）

### 施工原則
- 先修安全、再動主路徑、最後碰核心；每階段独立成支、build＋實測通過才進下一階段。
- 分支流程：自 `author-minimal` 另開主題分支（如 `modernize-ssh`）施工，
  完成並通過實測後以 `git merge --no-ff` 併回 `author-minimal`（保留分支記錄）。

### 階段與工時
| 階段 | 項目 | 工時估計 | 備註 |
|---|---|---|---|
| 1 | B-1 SSH 重构（系統 ssh＋accept-new） | 2–4 h | master `44694f4` 有已驗證 patch |
| 2 | B-2 websocat → URLSessionWebSocketTask | 8–16 h | 保留 websocat 後備路徑 until 實測穩定 |
| 3 | B-3 nc＋pty → 原生 TCP（NWConnection） | 16–32 h | 全連線型別回归測試 |
| 順手 | WLConnection.h 耦合清理 | 0.5 h | 先確認無隱性依赖 |

### B-1 詳細計畫（SSH 重构，移植 master `44694f4` 之 SSH 部分）

**問題陳述**
- `WLPTY.m:94`：`StrictHostKeyChecking=no` → MITM 風險。
- 密碼經 plink `-pw` 走命令列 → `ps` 可见（另一風險）。
- vendored `plink` 為 2008 年二進位；ssh1 邏輯過時。

**修改範圍**
1. `Welly/WLPTY.m`：
   - `ssh://`／`ssh1://`／`ssh2://` 統一導向系統 ssh（ssh1:// 僅保留前缀辨識，
     相容舊站台資料；系統 ssh 只会 negotiate SSH-2）。
   - 指令改 `/usr/bin/ssh -o StrictHostKeyChecking=accept-new`
     （有 identity file 時加 `-i <file>`）；fmt 改 `%@%@ -p %4$@ -x %3$@`。
   - 子程序內：取代 plink 的 `-proxycmd` 區塊為 ssh 的
     `-o ProxyCommand=<proxyCommand>`；新增
     `-o UserKnownHostsFile="<tmpDirectory>/known_hosts"`（跨啟動持久驗證）。
   - 移除 `-pw <password>` 命令列密碼。
   - envp：`PUTTYDIR=...` → `PATH=/usr/bin:/bin:/usr/sbin:/sbin`。
2. `Welly/WLConnection.m`：
   - `connect` 后的 login 呼叫：移除「ssh 跳過 login」條件（master 同構），
     改由 login 内部判斷。
   - `login`：ssh 跳過送用户名（用户名来自位址如 `bbs@ptt.cc`）；
     密码改經連線送出（`sendMessage:`＋CR；pty 為 raw mode 無本地 echo，
     緩衝至 ssh 讀取）。
   - **保留**作者版 SecKeychain `findPassword`（SecItem 遷移為獨立項 A-2）。
3. `Welly.xcodeproj/project.pbxproj`：移除 plink 資源參照。
4. 刪除 `Welly/Resources/plink`。

**不在 B-1 範圍**（獨立項目）：SecItem 遷移（A-2）、自動回覆移除、
Default Client 移除、Help Book 移除、代理設定 UI 变更。

**驗證**
- xcodebuild Debug BUILD SUCCEEDED。
- 實測（使用者）：`ssh://bbs@ptt.cc` 密码登入（master 曾於 2026-12-16 驗證同機制）；
  重開 app 後 second login 應免再次確認 host key（known_hosts 持久）；
  `ps aux | grep ssh` 確認命令列無密碼。

### B-1 完成記錄（2026-12-19）

**狀態**：✅ 完成。`modernize-ssh` 分支以 `--no-ff` 併回 `author-minimal`
（merge commit `0bfbdc8`；分支內 commits：`71c52d9` 系統 ssh、`1b33103` 移除 plink、
`b992888` 版本號 2026.12）。

**驗證結果**（2026-12-19 使用者實測）
- xcodebuild Debug BUILD SUCCEEDED。
- `ssh://bbs@ptt.cc` 連線＋密碼登入成功。
- `ps aux | grep ssh` 命令列無密碼。
- `known_hosts` 自動建立於容器內並跨啟動持久：
  `~/Library/Containers/com.purevita.Welly/Data/Library/Application Support/Welly/tmp/known_hosts`。
- `accept-new` 於連線建立（key exchange）當下寫入 host key（非斷線時）；
  後續連線靜默比對、不會再問；僅當伺服器更換 host key 時 ssh 拒絕連線並顯示
  `REMOTE HOST IDENTIFICATION HAS CHANGED`（此即 MITM 保護生效；
  刪除該 known_hosts 檔案即可重新接受）。

**知識與陷阱**
1. **路徑空格**：known_hosts 路徑含 `Application Support`（有空格），用 `ls` 檢查時
   必須整段加引號，否則會誤報「檔案不存在」（2026-12-19 實際排查即卡在此）。
2. **TCC 保護**：其他程序無法讀取沙盒容器 `~/Library/Containers/*/Data`
   （即使提高權限亦 Operation not permitted）；驗證容器內檔案需由使用者本人的
   Terminal 或 Finder 進行。
3. **引號處理**：WLPTY 的 argv 走 `execve` 無 shell，`UserKnownHostsFile="路徑"`
   的引號是字元；但 OpenSSH 的 `-o` 解析器會自行剝掉引號
   （OpenSSH 10.5p1 以 `ssh -G` 實測：含空格＋引號路徑解析正確）。
4. **tmpDirectory**（`WLGlobalConfig.m:582`）會於子程序 execve 前自動建立
   `Application Support/Welly/tmp`，失敗時退回 `NSTemporaryDirectory()`
   （可由此判斷：ps 路徑為容器路徑＝建立成功）。
5. **README 同步**：第 7 行 "SSH (Version 1 & 2)" 改為 "SSH"
   （ssh1:// 僅保留前綴辨識相容舊站台資料；系統 ssh 只講 SSH-2）。

### B-2 完成記錄（2026-12-19）

**狀態**：✅ 完成。`modernize-websocket` 分支以 `--no-ff` 併回 `author-minimal`
（merge commit `ac7ed72`；分支內 commits：`93103bd` 原生 WebSocket 傳輸、
`6e9acc7` 移除 websocat 二進位與舊路徑）。

**驗證結果**（2026-12-19 使用者實測，全部通過）
- xcodebuild Debug BUILD SUCCEEDED。
- `wss://puritylife@ws.ptt.cc/bbs` 自動登入成功、畫面顯示正常。
- `ps aux | grep websocat` 無 websocat 程序（證明走原生路徑）。
- Cmd+R 重連正常。
- 後備切換測試通過（切回 websocat 再切回原生；`NativeWebSocket` 鍵確認已自
  domain 刪除）。
- Idle soak 通過（連線閒置無異常斷線）。
- R1 風險（Origin header 是否為閘門必要條件）解除：`Origin: app://welly`
  獲得 ptt.cc 閘門接受。

**實作要點**（`Welly/WLPTY.m`）
1. ObjC API 命名陷阱：SDK 內為 `NSURLSessionWebSocketTask`／
   `NSURLSessionWebSocketMessage`／`NSURLSession`（非 Swift 風格的
   `URLSession`／`NSWebSocketTask`）；close code 列舉為
   `NSURLSessionWebSocketCloseCodeNormalClosure`。
2. 此 SDK 無 `sendMessageWithData:`：須以
   `[[NSURLSessionWebSocketMessage alloc] initWithData:]` 包裝後走
   `sendMessage:completionHandler:`。
3. 回呼生命週期：weak/strong capture 避免 retain cycle；以 generation 檢查
   （`task != strongSelf->_wsTask`）忽略 close/reconnect 後的過期回呼。
4. 送出序列化：marshal 至主執行緒確保順序。
5. 使用 ephemeral session ＋顯式 `connectionProxyDictionary`
   （空字典＝直接連線，不使用系統代理），行為對齊原 websocat 路徑。
6. 用户名由 WLConnection 的 login 當連線數據送出，閘門不使用 userinfo。

**後續處置**
- 原生路徑經實測穩定後，已將 websocat **整套移除**（`6e9acc7`）：
  vendored 二進位（3.9MB）、pbxproj 資源參照、parse 的 SC_WEBSOCKET 路徑、
  `nativeWebSocketEnabled` 開關、Credits.rtf 致謝（三份 lproj）。
  **不再保留後備路徑**；若未來 WebSocket 連線異常，應修復原生路徑，
  或自 git 歷史（`93103bd` 時期）還原 websocat 後備。
- 容器 plist 孤兒鍵清理：`BlacklistEnabled`（黑名單版本殘留）與
  `ConvertFullwidthToHalfwidth`（兩分支代碼均已不讀取）已刪除；
  `FullToHalf`／`NightMode`／`SoftColor` 為 master 分支功能鍵，保留。

### B-3 施工記錄（2026-12-19，`modernize-telnet` 分支）

**狀態**：✅ 主體驗證通過（2026-12-19 使用者實測：mysmth 連線／輸入／
Cmd+R 重連連續 6 次正常、wss 回歸正常）；SSH 回歸與 `ps` 檢查待補
（該路徑程式碼未動，風險低）。

**範圍**：Telnet 路徑由 `/usr/bin/nc`＋forkpty 改為原生 `NWConnection` TCP
（Network.framework **C API**，無 ObjC 類別）。SSH（系統 ssh＋pty）與
WebSocket（原生 WS）路徑零改動。

**實作要點**（`Welly/WLPTY.m`）
1. `connect:` 三分支：`ws://`/`wss://` → 原生 WS（不动）；
   `ssh://`/`ssh1://`/`ssh2://` → 現有 forkpty 路徑（不动，僅此路徑會抵達）；
   其餘（含無前綴、`telnet://`）→ 新增 `connectNativeTCP:`。
2. 位址解析：去 scheme 前綴、去 `user@`（與舊 nc 路徑一致，用户名由
   WLConnection login 送出）、拆 `host:port`、預設 port 23。
   **行為變更**：空格 separated 的 option tokens（原為 nc flags）現在被忽略，
   與 WS 路徑一致。
3. API 陷阱：Network.framework 在 ObjC 下是純 C API（`nw_connection_create`、
   `nw_endpoint_create_host`、`nw_connection_receive/send`），**沒有**
   `NWConnection` ObjC 類別（B-2 的 `NSURLSessionWebSocketTask` 是 ObjC，
   兩者不同）。nw 物件在 ARC 下自動管理記憶體（OS_OBJECT_DECL），
   不可手動 `nw_release`。
4. 連線：`nw_parameters_create_secure_tcp(NW_PARAMETERS_DISABLE_PROTOCOL,
   NW_PARAMETERS_DEFAULT_CONFIGURATION)`（明文 TCP、明確停用 TLS；
   空的 `nw_parameters_create()` 不可用，見除錯記錄）＋`nw_connection_set_queue`
   ＋`nw_connection_start`；state handler 於 `ready` 後啟動接收循環、
   `failed/cancelled` 回主執行緒 `close`，並以 `_tcpGeneration` 世代計數
   過濾重連後的舊回呼。
5. 接收：`nw_connection_receive(1, 4096)` 循環 re-arm；`dispatch_data_apply`
   複製內容後回主執行緒交付 `recv:`；error 或 FIN（content 空＋is_complete）
   → 主執行緒 `close`。以 `_tcpConnection` 指標比對忽略過期回呼（同 B-2 模式）。
6. 送出：主執行緒序列化；`dispatch_data_create`＋`DISPATCH_DATA_DESTRUCTOR_DEFAULT`
   （會複製 buffer，可安全使用暫態 NSData）；`NW_CONNECTION_DEFAULT_STREAM_CONTEXT`、
   `is_complete=false`（TCP 串流，不送 FIN）。
7. `close`：`_tcpMode` 分支 cancel connection＋`protocolDidClose`，模式對齊 WS 分支。
8. `parse:` 簡化為僅組 SSH 指令（Telnet 分支移除，`/usr/bin/nc` 不復存在）；
   已確認 `parse:` 無外部呼叫者。
9. 對齊現況（非回退）：proxy 設定本来就不作用于 telnet/nc（僅 ssh/WS 使用），
   原生路徑同樣忽略；NAWS／終端機尺寸回報全專案本來就沒有，列為未來改進。

**驗證**
- [x] xcodebuild Debug `BUILD SUCCEEDED`（2026-12-19）。
- [x] 首次實測失败（bbs.zixia.net／107.23.37.111／bbs.mysmth.net 皆無法連線）
      → 根因一：未呼叫 `nw_connection_set_queue`，事件回呼完全不被派發
      （連線即使建立也永遠不會開始讀取）。已修復：建立 serial queue
      `_tcpQueue` 並於 `start` 前設定；`close` 時釋放。
- [x] 第二次實測失败（mysmth 也失敗，app log：`state=2 → state=1
      Invalid argument`）→ 根因二：`nw_parameters_create()` 為空
      protocol stack。已修復：改用 `nw_parameters_create_secure_tcp`
      ＋`NW_PARAMETERS_DISABLE_PROTOCOL`。
- [x] 第三次實測：mysmth 可連線；但第一次 Cmd+R「有畫面沒反應」、
      第二次才成功 → 根因三：重連竞態——舊連線的 `cancelled` 回呼异步送達
      時 `_tcpConnection` 已是新連線，旧 guard 挡不住而誤殺新連線。
      已修復：`_tcpGeneration` 世代計數過濾旧回呼。
- [x] 使用者 GUI 實測（2026-12-19）：mysmth 畫面／輸入正常；Cmd+R 重連
      連續 6 次全部 ready（log `gen=1→3→5→7→9→11→13`，每輪
      `state=5 旧 cancelled → state=2 新 preparing → state=3 ready`）；
      wss（PTT WebSocket）回歸正常。
- [x] `ssh://bbs@ptt.cc` 回歸（2026-12-19 補記：B-3 後使用者實連已達站台閘門、
      完成密碼設定流程，ssh 路徑經實際使用驗證正常）。
- [x] nc 程序確認（2026-12-19 補記：`WLPTY.m` 原始碼已零引用 `/usr/bin/nc`，
      不可能於執行期啟動；檢查時 Welly 未執行，app 執行中可隨時以
      `ps aux | grep /usr/bin/nc` 複驗）。
- [x] 废站台處置：bbs.zixia.net 已 CNAME 至 zixia.github.io（GitHub Pages，
      無 telnet）、107.23.37.111（AWS EC2）23 端口無回應——自
      `loadDefaultSites` 移除「未名空间」「大话西游BBS」两筆
      （`Welly/WLSitesPanelController.m`；僅影響無已存站台時的新啟動，
      使用者既有地址簿需手動刪除）。

**風險**
- 無後備路徑（與 B-2 相同處置）：異常時修復原生路徑或自 git 歷史
  （`e10b24a` 時期）還原 nc 路徑。
- IPv6 字面值（`[::1]:23`）的 colon 拆分與舊 nc 路徑同樣有缺陷，未惡化。

**除錯記錄（2026-12-19 首次實測失敗）**
1. **根因**：Network.framework C API 的事件回呼（state handler、receive/send
   completion）派發到「client callback queue」，必須用
   `nw_connection_set_queue()` 在 `nw_connection_start()` 前顯式設定；
   未設定時回呼完全不會送達（實測：無任何 state 回呼）。Swift 版
   `NWConnection` 初始化時自動建立 queue，C API 不會——與 B-2 的
   ObjC API 命名同屬「平台 API 直覺陷阱」。
2. **環境偽象**：agent 的 exec 環境（即使升級權限）TCP 出站受限——
   CLI 測試連 127.0.0.1 與 www.apple.com:443 都失败
   （state=waiting、error=Invalid argument），故 CLI 探测結果
   不能用來判斷站台可達性或程式碼正確性；連線驗證必須在 app 內進行。
   （注意：app 內随后也出現過真正的 `Invalid argument`，即根因二，
   雨者需區分：環境偽象連 loopback 都失败；根因二只影响特定參數用法。）
3. **DNS 觀察**：bbs.zixia.net 為 CNAME → zixia.github.io，記錄以 IPv6 為主；
   與本次失敗無直接關係（根因為 1），留作後續觀察。
4. **三個陷阱總整理**（Network.framework C API，ObjC）：
   a. 回呼需 `nw_connection_set_queue()` 於 `start` 前顯式設定，否則
      事件回呼完全不出現（Swift 版 `NWConnection` 會自動建 queue）。
   b. `nw_parameters_create()` 是空 protocol stack，connection 必以
      `Invalid argument` 失敗、停在 waiting（畫面永遠轉圈）；明文 TCP
      標準做法：`nw_parameters_create_secure_tcp(NW_PARAMETERS_DISABLE_PROTOCOL,
      NW_PARAMETERS_DEFAULT_CONFIGURATION)`。
   c. 重連時舊連線的 `cancelled` 回呼為异步送達，需 generation／identity
      檢查挡下，否則會誤殺新連線（竞態症状：重連時好時坏）。
5. 临时狀態日誌已於驗證通過後移除（generation 檢查本身保留）。
