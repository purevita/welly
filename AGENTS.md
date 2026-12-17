# AGENTS.md — Welly 專案說明（給 Codex Agent）

> 本文件供 AI agent（Codex CLI / Codex 任務等）在修改本專案時閱讀，是本
> 專案唯一的 agent 文件。完成任何非 trivial 的修改後，請將學到的新知識補充到
> 文末「Agent 備註區」，讓後續 agent 受益。

## 專案概覽

**Welly** 是一款 macOS 原生（Objective-C / Cocoa）的 Telnet BBS 用戶端，同時支援
SSH 與 WebSocket 連線。主要用途是連接各級 BBS 站台（ptt、批踢踢等）。

- **上游來源**：本 repo 是 `purevita` 從 [`ytang/welly`](https://github.com/ytang/welly)
  fork 而來（origin remote: `https://github.com/purevita/welly.git`）。
- **歷史起源**：commit 歷史可追溯到 2008-07-07，由作者 KOed 從 Google Code SVN
  （`https://welly.googlecode.com/svn/trunk`）以 git-svn 匯入。官方網站為
  wellybbs.com，曾上架 Mac App Store（id1521402269）。
- **上游 issue tracker**：`github.com/ytang/welly/issues`。
- 無 tags；分支為 `master`。

## 建置與執行

- 使用 **Xcode 專案** `Welly.xcodeproj`，僅一個 native target：`Welly`。
- 沒有 command-line build 腳本、沒有 Package.swift、沒有單元測試 target。
- 建置方式：用 Xcode 開啟 `Welly.xcodeproj`，選 `Welly` scheme 直接 Build & Run；
  或指令列 `xcodebuild -project Welly.xcodeproj -target Welly build`（未經驗證，
  Xcode GUI 最穩）。
- 關鍵 build settings（見 `project.pbxproj`）：
  - Deployment target: **project 層 10.9、Welly target 層 26.6**（target 層優先、
    commit 9c3f016 所改；本檔舊述「10.9」僅指 project 層）；SDKROOT=macosx
  - **ARC 已啟用**（`CLANG_ENABLE_OBJC_ARC = YES`）——程式碼不可有手動
    retain/release
  - `CLANG_ENABLE_MODULES = YES`、`ALWAYS_SEARCH_USER_PATHS = NO`、
    `ONLY_ACTIVE_ARCH = YES`
- **連結的系統 framework**：Cocoa、SystemConfiguration、Quartz、Security、Carbon、
  AppKit、Foundation、IOKit。
- **內嵌 framework**：`Welly/Frameworks/MMTabBarView.framework`（多分頁 tab UI），
  執行期透過 `LD_RUNPATH_SEARCH_PATHS = @executable_path/../Frameworks` 載入。

## 目錄結構

```
welly/
├── AGENTS.md               ← 本檔（Codex agent 說明）
├── CLAUDE.md               Claude Code agent 說明（內容與本檔同步）
├── README.md               專案說明（含 wellybbs.com 連結、MAS badge）
├── LICENSE                 授權條款
├── ReleaseNotes.html       版號說明
├── .gitignore              忽略 .DS_Store、xcworkspace、xcuserdata、build
├── Welly.xcodeproj/        Xcode 專案定義
└── Welly/                  所有原始碼與資源
    ├── main.m              進入點
    ├── Welly_Prefix.pch    前置標頭（ARC 環境下仍沿用舊式 pch）
    ├── Info.plist          bundle 設定（URL schemes、Help Book、版本變數）
    ├── Welly.entitlements  沙箱/權限設定
    ├── CommonType.h/m      共用型別定義
    ├── SynthesizeSingleton.h  單例宏
    ├── WLNotifications.h   全域通知名稱常數
    ├── Images.xcassets/    圖示資源
    ├── Help/               Help Book（Info.plist 註冊 "Welly Help"）
    ├── Frameworks/         MMTabBarView.framework
    ├── Resources/          內嵌外部工具與資料（見下方說明）
    ├── Base.lproj/ zh-Hans.lproj/ zh-Hant.lproj/   在地化字串與 xib
    └── *.h/*.m             應用程式碼（前綴慣例見下）
```

### 命名慣例（重要）

- **`WL*`** 前綴：Welly 應用層類別（站台管理、連線、視圖控制器等）。
- **`YL*`** 前綴：較底層的視圖元件（如 `YLSimpleDataSource`、`YLEmoticon`、
  `YLMarkedTextView`、`YLDataSourceProtocol`）。
- 修改時遵循各自前綴與現有類別結構，不要混用。

### 核心架構分層

| 層 | 主要類別 | 職責 |
|---|---|---|
| Telnet 協定 | `WLTelnetProcessor` | Telnet IAC 指令解析、協定狀態機 |
| 終端模擬 | `WLTerminal`、`WLTerminalFeeder`、`WLTerminalView`、`WLTermView`、`WLPTY` | 字元緩衝、終端機模擬、渲染 |
| 連線 | `WLConnection`、`WLProxy`、`WLEncoder`、`WLPostDownloadDelegate` | TCP 連線、HTTP/HTTPS/SOCKS 代理、編碼、下載串流 |
| 站台管理 | `WLSite`、`WLSitesPanelController`、`WLURLManager` | 站台資料、站台清單 UI、URL 處理（telnet/bbs/ssh scheme） |
| 顯示效果 | `WLAnsiColorOperationManager`、`WLAsciiArtRender` | ANSI 顏色解析、ASCII 圖渲染 |
| 主介面 | `WLMainFrameController`（+`+FullScreen`、+`+TabControl` categories） | 主視窗、全螢幕、分頁控制 |
| 編輯/輸入 | `WLComposePanelController`、`WLPreviewController` | 發文編輯、預覽 |
| 面板 UI | `WLEmoticonsPanelController`、`WLTouchBarController`、`WLTabBarControl`/`WLTabBarDummyItem`/`WLTabView` | 表情符號、快捷列、tab 列 |
| 滑鼠熱區 | `WLMouseHotspotHandler` 家族（`WLAuthorAreaHotspotHandler`、`WLButtonAreaHotspotHandler`、`WLClickEntryHotspotHandler`、`WLEditingCursorMoveHotspotHandler`、`WLMovingAreaHotspotHandler`） | BBS 畫面中的可點擊熱區處理 |
| 設定 | `WLGlobalConfig`、`DBPrefsWindowController` | 全域設定、偏好設定視窗 |
| 提示 | `WLPopUpMessage`、`WLMessageDelegate` | 快顯訊息 |

### 內嵌外部工具（`Welly/Resources/`）

| 檔案 | 用途 |
|---|---|
| `plink` | PuTTY 的 SSH client 二進位檔，SSH 連線透過它執行 |
| `websocat` | WebSocket↔TCP 隧道工具，供 WebSocket 型連線使用 |
| `Whit.aiff` | 音效資源 |

修改或升級這些二進位檔時注意：它們是 vendored 進 repo 的，不是 build 產物。

### URL Schemes（Info.plist 註冊）

- `telnet://`、`bbs://` → Telnet 連線
- `ssh://` → SSH 連線

### 在地化

`Base.lproj`（英文）、`zh-Hans.lproj`（簡體中文）、`zh-Hant.lproj`（繁體中文）。
新增字串時三個 lproj 都要補，避免只改英文。

## 修改專案注意事項

1. **ARC 環境**：勿引入 MRC 風格的 retain/release 程式碼。
2. **老式程式碼風格**：此 codebase 源自 2008 年，部分檔案使用舊式手写 accessor、
   `SynthesizeSingleton` 巨集等；修改相鄰程式碼時保持局部一致，不做大規模重構，
   除非使用者要求。
3. **pbxproj 同步**：新增/刪除檔案需要同時更新 `Welly.xcodeproj/project.pbxproj`
   （Xcode 或手動），否則 build 會漏檔。
4. **不要 commit** 除非使用者要求。commit 訊息結尾需附：
   `Co-Authored-By: Codex <noreply@openai.com>`
5. 近期 commit 風格：簡短英文祈使句（如 "Update credits"、
   "Update QQWry.dat to 2024-09-25"）。

## Agent 備註區（後續 agent 請在此追加）

- 2026-12-15：建立本檔（內容整理自 `CLAUDE.md`）。目前尚無其他備註。
- 2026-12-15：新增「全形轉半形」功能（Full to Half）。轉換點在
  `WLTerminalView.m` 的 `insertText:replacementRange:`（鍵盤/IME 路徑），
  貼上路徑（`performPaste`/`performPasteWrap`）直接呼叫 `insertText:withDelay:`
  故天然不受轉換影響。開關為 NSUserDefaults key `FullToHalf`（預設關），
  在 `MainMenu.xib` 以 binding 加到 View 選單與工具列（同 Anti Idle 模式，
  無 action 程式碼）。anti-idle 現在送 `IAC DO TIMING-MARK`（0xFF 0xFD 0x06）。
- 2026-12-15：修復「Show Hidden Text 選單勾選狀態重啟後不同步」舊 bug。
  根因：NSMenuItem 不支援 `name="value"` binding（KVC 抛異常，實測確認），
  正確 key 是 `state`；且 `WLGlobalConfig` 所有 setter 直接assign ivar、
  不呼叫 willChange/didChange，故 `WLMainFrameController.m` awakeFromNib 裡
  的「Trigger KVO」行是 dead code（observeKeys 還有 `showHiddenText` 拼寫
  錯誤，正確屬性名是 `showsHiddenText`）。修法：Show Hidden / Anti Idle /
  Full to Half 三個選單項目改用 `name="state"` binding 直接跟 NSUserDefaults
  同步（工具列 NSButton 維持 `value`，NSButton 支援）。遗留隱患：WLGlobalConfig
  的 KVO 通知機制整体失效，所有依賴 KVO 的 observers（含 WLTermView）
  實質上不會被觸發，修改時勿假設 KVO 可用。
- 2026-12-15：接續修復選單項目變灰：View 選單 autoenablesItems 預設為 YES，
  「沒有 action」的選單項目會被 auto-enabling 停用（變灰）。已為 Anti Idle
  與 Full to Half 選單項目加上 `toggleAntiIdle:`／`toggleFullToHalf:` action
  （target 207，實作是直接反轉對應 NSUserDefaults key）。結論：Welly 的
  可點擊勾選選單項目需要「action + target + state binding」三件套才會
  同時滿足可點擊與打勾同步。
- 2026-12-15：修復新版 macOS（26/27）主視窗標題列變黑。根因：
  `WLMainFrameController.m` awakeFromNib 的 2008 年老寫法
  `setOpaque:NO` + `backgroundColor = clearColor`，新版 macOS 下非
  opaque 視窗的標題列失去系統 material 而渲染成黑色。修法：
  `setOpaque:YES` + `NSColor.windowBackgroundColor`。contentView 已被
  `WLTabView`（576pt）+ 頂部 22pt `WLTabBarControl` 完全覆蓋，視窗
  背景色實際只影響標題列，故此改動無其他視覺副作用。
  `WLMainFrameController+FullScreen.m` 的 `windowWillExitFullScreen`
  也有 `setOpaque:NO`，已同步改為 YES，否則進出全螢幕後問題復現。
  注意：`WLEffectView` 只是 CALayer 熱區覆層（非 NSVisualEffectView），
  視窗本身不需要透明，切勿因「熱區半透明效果」而改回 clear color。
- 2026-12-15：全專案記憶體審查結果與兩個修正。修正：(1)
  `WLIPAddrHotspotHandler.m` 的 IP tooltip 悬空指標——`addToolTipRect:`
  不 retain userData，原本把 autoreleased 區域字串以 `__bridge` 登記，
  滑鼠 hover 時 `stringForToolTip:` 會讀到已释放記憶體（use-after-free）；
  修法為 handler 以 strong 陣列 `_tooltipStrings` 保存字串、`clear` 時清空。
  (2) `IPSeeker.m` 的 `m_cache` 只增不减，已加上限（10000 筆時清空，约 2MB）。
  审查確認安全（勿重複排查）：三個 repeating timer（blink/activity/scroll）
  雖 retain target，但 `_terminalView` 是 `WLTabView` IBOutlet 的
  all-tabs-single-instance（app 寿命），非 per-tab 洩漏；IPSeeker 以
  NSFileHandle 随机读取、不載入 25.7MB QQWry.dat；WLTerminal/
  WLTerminalFeeder 的 malloc grid 在 dealloc 释放且無引用環
  （feeder 不持有 connection、WLTerminal.connection 为 weak）；
  WLEffectView/WLGlobalConfig/DBPrefsWindowController 的 CF create
  皆有對應 release；WLEncoder 轉換表為 static（约 384KB 一次性）。
- 2026-12-15：CLAUDE.md 已移除，本檔（AGENTS.md）為唯一的 agent 文件；
  后续 agent 請勿再建立或同步 CLAUDE.md。
- 2026-12-15：新增 `FEATURE_REVIEW.md`（repo 根目錄）：功能審查與移除／
  修改／新功能的逐條追蹤清單（B-1~B-4 移除、C-1~C-6 修改、D-1~D-8 新功能）。
  处理其中任何一项后请同步更新该文件的 checkbox 状态，并将结论摘要追加到本区。
- 2026-12-15：FEATURE_REVIEW.md 執行順序決定：逐項處理（B-1→B-3→B-2→C-1），
  一項一個 commit 並逐項 build 驗證；B-4（ssh1:// 分支）已併入 C-1（SSH 重構）
  一起處理，不单独执行（標記為 [-]）。
- 2026-12-15：完成 FEATURE_REVIEW.md 第 1–4 項（未 commit）：
  B-1 移除 Default Telnet/SSH Client 偏好（LSSetDefaultHandlerForURLScheme 死功能，
  含 DBPrefsWindowController 全部 LaunchServices 代码）；B-3 移除 Help Book
  （Welly/Help/、Info.plist CFBundleHelpBook*、整個 Help 選單、pbxproj 4 處參照）；
  B-2 移除 Auto Reply 全功能（WLMessageDelegate 自動回覆與未讀視窗機制、WLSite 欄位、
  MainMenu/Preferences/SitesPanel xib、三語字串）——**保留**了未聚焦時的新訊息
  NSUserNotification 與 messageCount/Dock badge；C-1+B-4 SSH 重構：統一用系統
  /usr/bin/ssh（StrictHostKeyChecking=accept-new，known_hosts 存於持久的
  Application Support/tmp，可跨啟動驗證）、刪除 vendored plink 與 ssh1 version 邏輯
  （ssh1:// 前綴仍辨識、等同 ssh://）、SSH 密碼改為經連線送出（login 對 ssh 跳過
  用户名；pty 為 raw mode 無本地 echo，密碼緩衝至 ssh 讀取）、子程序環境變數
  PUTTYDIR 改 PATH。四項皆通過 xcodebuild Debug。**待實測：SSH 密碼登入。**
  另驗證可用 build 指令：`xcodebuild -project Welly.xcodeproj -scheme Welly
  -configuration Debug build -derivedDataPath build`（build/ 已在 .gitignore；
  注意 -derivedDataPath 必須搭配 -scheme，不能用 -target）。
- 2026-12-16：斷電後復核第 1–4 項工作區（build 通過、檔案無損），補兩處 B-2 殘留：
  (1) `WLConnection.m` `didReceiveNewMessage:` 的過時注釋（仍寫 auto-reply delegate）；
  (2) `zh-Hans/zh-Hant.lproj` 的 `MainMenu.strings`／`SitesPanel.strings` 中已刪 UI 的
  孤兒條目（ObjectID 972/976/1089/64）。知識：xib 在地化 `.strings` 以 ObjectID 為 key，
  從 xib 刪物件後其條目不會自動消失，須手動清（build 不報錯，純死資料）。
  四項（B-1／B-3／B-2／C-1 含 B-4）已合併為一笔 commit（含本檔與 FEATURE_REVIEW.md）。
  SSH 密碼登入其後已實測通過（見檔末新條目）。
- 2026-12-16：C-1 待實測項完成：使用者以 `ssh://bbs@ptt.cc` 密碼登入成功，
  「密碼經連線送出＋raw mode pty 緩衝＋系統 ssh accept-new」新機制驗證通過。
  C-1（含 B-4）至此全部完成。
- 2026-12-16：簽章問題根因與修正（取代同日早些時候的 keychain 推測）：repo 歷史上
  pbxproj 有 `"CODE_SIGN_IDENTITY[sdk=macosx*]" = "Apple Development"`（上游 ca8db01
  時代遺留），在 macOS 上覆蓋通用的 `CODE_SIGN_IDENTITY = "-"`，故指令列 xcodebuild
  會去 keychain 找 team VHJQ68X693 的真憑證，本機沒有（或斷電重開機後不可用）就報
  "No signing certificate 'Mac Development' found"。2026-12-16 使用者在 Xcode 把
  sdk 條件式 identity 改為 "-"（Sign to Run Locally），專案現在全 ad-hoc；一般指令列
  build（不需要 CODE_SIGNING_ALLOWED=NO）已驗證 BUILD SUCCEEDED，產物 ad-hoc 可本機執行。
  教訓：簽章報錯先查 sdk 條件式設定（如 `[sdk=macosx*]`），它會覆蓋通用值。
- 2026-12-16：完成 FEATURE_REVIEW C-2（Keychain 迁移）：`WLConnection.m` `findPassword`
  與 `WLSitesPanelController.m` `confirmPassword:` 的 4 個 `SecKeychain*` 呼叫全改
  `SecItemCopyMatching`／`SecItemDelete`／`SecItemAdd`。要點：service="Welly"、
  account=站台位址的約定不變，舊密碼免迁移；密碼以 UTF-8 CFData 儲存（>60 bytes
  私鍵 heuristic 保留）；`SecItem*` 系 10.6+ 可用，且經 pch 的 Cocoa+Carbon 鏈即有
  宣告，無需額外 import Security。另更正本檔舊述：Welly target 層
  MACOSX_DEPLOYMENT_TARGET 實為 26.6（10.9 僅 project 層），故 C-3
  （UNUserNotificationCenter 需 10.14）與 D-3（dark mode）無需再升 deployment target。
  待實測：舊密碼讀取、站台面板存密碼→重連自動登入。
- 2026-12-16：C-6 右键选单盘点与清理（含代码变更）：
  (1) 移除 Search in Spotlight——`WLContextualMenuManager.m` 删选单项目、
  `spotlight:` 方法与 `#import "Carbon/Carbon.h"`（Carbon 仅用于私有 API
  HISearchWindowShow），三语 Localizable.strings 同步删字串。
  (2) `contextualMenuItems.plist` 搜索引擎仅留 Google/Bing：Base／zh-Hans 删
  DuckDuckGo；zh-Hant 删 DuckDuckGo／0rz.tw／tinyurl.com，三份对齐
  （0rz.tw 是原作者 2009 年为 Maple BBS 加的，见 7720afd）。
  (3) 右键派发链（重要知识）：`WLTerminalView.menuForEvent:` 未连线回 nil；
  **有选取文字时由 WLContextualMenuManager 选取选单独占**（热区选单不会出现）；
  无选取时 `WLMouseBehaviorManager.menuForEvent:` 依 active／background
  tracking area 找 handler 的 `menuForEvent:`；所有热区受站台层
  `shouldEnableMouse` 控制；分页 tab 列（MMTabBarView）无右键选单。
  (4) 作者热区选单／Author mode 维持现状（使用者决定）：git 考古确认
  原作者 KOed 2009-02-16 加入（cf7c437／8af411b），2009-03-03 刻意对
  Maple BBS 停用（7720afd「disable the author area for Maple BBS」，
  WLMaple guard 源头）——在 PTT 上选单与点击均为死代码，勿再重复排查。
  (5) 文章条目热区（WLClickEntryHotspotHandler）侦测用 2009 年各站台
  硬编码 magic numbers（代码自注 TODO: fix magic numbers），现代 PTT 排版
  大概率失效；与「作者热区失效」同根因，未来若修建议整并「热区侦测
  现代化」工作项。
- 2026-12-16：D-9 黑名單功能已**擱置**：應使用者要求，master 以
  `git reset --hard 5be3c0d` 退回黑名單引入之前。黑名單 4 筆 commit
  （3ff6fc5 WLBlacklist 管理器、8cc3f4a 偏好設定位置選擇、3607290 右鍵選單＋
  推文熱區、6817e92 變暗渲染＋開關 UI）與後續 3 筆——98e78df（C-2 實測註記）、
  fc43cc6（移除 Maple guard）、efed013（HANDOFF.md）——一併退回，全部保存在
  本地分支 `blacklist-feature`（HEAD=efed013，未推送）。恢復方式：由該分支
  merge 或 cherry-pick；注意 fc43cc6 與黑名單 commit 改到同一檔案
  `WLAuthorAreaHotspotHandler.m`，個別 cherry-pick 會衝突，建議整段撈回。
  退回後已驗證 xcodebuild Debug BUILD SUCCEEDED。黑名單「右鍵作者沒反應」
  問題仍未解決，恢復開發時請先讀分支上的 HANDOFF.md。
- 2026-12-16：建立 `lite` 精簡分支（自 master 435eb87＝C-6 commit 之後分出），
  並移除整個 IP 地理位置顯示功能（C-5 采 (b)，使用者決定）：刪 `QQWry.dat`
  （25.7MB）、`IPSeeker.h/.m`、`WLIPAddrHotspotHandler.h/.m`；
  `WLMouseBehaviorManager` handler 清單與 import、`WLTerminalView` 的 IPSeeker
  import、`WLEffectView` 的 `_ipAddrLayer`／`setIPAddrBox`／`drawIPAddrBox:`／
  `clearIPAddrBox`（滑鼠移入的高亮框）、pbxproj 16 行參照（含「IP Seeker」
  群組整塊與父群組參照行）、三語 Localizable 的 4 個 LQ* 孤兒鍵全部清除。
  `isMouseActive` 保留（其他三個 handler 共用）。移除依據：社群繁體版
  qqwry_zh-hant.dat 實測標註「中國–臺灣–…」且台灣 IP 資料全錯（詳見
  FEATURE_REVIEW C-5）。README「Changes in this fork」同步更新（移除 IP 相關
  兩條舊記載、新增移除項目；並清掉 B-2 移除 Auto Reply 後殘留的過時叙述）。
- 2026-12-16：`lite` 分支建立 `HANDOFF.md`（repo 根目錄）：精簡分支交接
  文件——分支目的（推出精簡功能版本的 Welly）、已完成工作總結、目前狀態、
  下一步候選、知識陷阱速查。注意：與 `blacklist-feature` 分支上的
  HANDOFF.md（黑名單／作者熱區診斷）為不同內容的檔案，勿混淆。
- 2026-12-16：`lite` 分支移除表情符號功能（工作區完成、未 commit，
  xcodebuild Debug BUILD SUCCEEDED）。刪除：`WLEmoticonsPanelController.h/.m`、
  `YLEmoticon.h/.m`、`EmoticonsPanel.xib`（Base）與 zh-Hans/zh-Hant 的
  `EmoticonsPanel.strings`。修改：`WLContextualMenuManager.m`（刪右鍵選單
  「Save as Emoticon」項目與 `saveAsEmoticon:` 方法）、`WLMainFrameController`
  （刪 `openEmoticonsPanel:`）、`WLTouchBarController`（刪 `_emoticonsPanelButton`
  outlet、自 `_composePostItems` 移除）、`MainMenu.xib`（刪選單項目 id=836、
  工具列項目 id=831＋defaultToolbarItems reference、Touch Bar item
  tIq-8J-cv6、outlet 連接）、三語 `Localizable.strings` 的 "Save as Emoticon"、
  Hans/Hant `MainMenu.strings` 的 831/836 孤兒條目、pbxproj 全部參照。
  知識：(1) 表情符號儲存 key 為 NSUserDefaults `Emoticons`，移除後舊資料
  殘留無害、未清除；(2) `Credits.rtf` 三語隱私聲明仍提及 emoticons，屬歷史
  文件叙述，刻意不改；(3) 順帶修正 README 遺漏——C-5 移除 IP 功能時
  Features 清單的 "Welly can tell you where an IP address resides." 一行
  未刪，本次一併移除。
- 2026-12-17：修復 idle 記憶體持續成長（死洩漏）。根因：此 macOS 版本
  （27.2.1/ARM64）上 `NSImage lockFocus` 每次呼叫會洩漏一整塊與圖片等大的
  CGImage 緩衝，且為死洩漏（NSImage 釋放、run loop 空轉皆不回收）；實測
  960×576 的圖每次空 lockFocus 洩漏 2.13MB、60 次累積 128MB。Welly 的洩漏
  呼叫點：`WLTermView.m` 的 `updateBackedImage`（每收到 PTT 資料即執行，
  主洩漏源）、雙色字路徑、`WLAsciiArtRender.m` 的 ASCII 符號繪製；vmmap
  可見約 30 個 50.5MB 的 CG Image 區域（大部分已換出 swap）。修法：上開
  檔案改用持久 `CGBitmapContext`＋`CGBitmapContextCreateImage` 快照，新
  緩衝為 Retina（`backingScaleFactor`）；`updateBackedImage` 以
  `NSGraphicsContext` 包裹 context、沿用既有繪製程式碼；`drawRect` 用
  `CGContextClipToRect`＋`CGContextDrawImage`；`dealloc` 釋放 CG 物件。
  已驗證事實（勿重複實驗）：(1) `CGBitmapContextCreateImage` 回傳獨立
  拷貝（可安全自我繪製）；(2) bitmap buffer 第 0 列＝影像頂部；(3)
  context→CGImage→context round-trip 保持座標方向（y-up、無需翻轉）；
  (4) **`CGBitmapContextRef` 型別不存在，bitmap context 的型別就是
  `CGContextRef`**（本次編譯錯誤教訓）；(5) Apple 文件雖建議以
  `NSImage(size:flipped:drawingHandler:)` 取代 lockFocus，但 drawingHandler
  為拉模型、不適合 Welly 的持久增量畫布，故採 CGBitmapContext。刻意未修：
  `shouldSmoothFonts`（「次像素文字描繪」）路徑原封保留；
  `WLEditingCursorMoveHotspotHandler.m`（+initialize 僅執行一次、~1KB）；
  `MMTabBarView.framework`（閉源、無法修改，修復後觀察）。待觀察：實測發現
  「使用 Welly 後記憶體下降」——約 1GB 的 50.5MB 區域在使用後被釋放（疑似
  系統層視窗快取，非死洩漏）；若新 build 下 50.5MB 區域仍成長需另行追查。
- 2026-12-17：洩漏修復後續——使用者回報新版彩色文字比舊版更鮮豔刺眼。
  實測結論：(1) 舊路徑 lockFocus 在此 macOS 產生 **1x** 的
  `NSCGImageSnapshotRep`（即洩漏源；舊版畫面較柔淡是因為 1x 渲染後被
  放大到 Retina），新版為原生 2x，銳利度本身就會讓彩色小字看起來更飽和；
  (2) Welly 字元路徑存在**既有**色彩管理缺陷：色彩表建於
  NSCalibratedRGBColorSpace，但 `CGContextSetRGBFillColor` 直接傳原始
  calibrated 分量、不做轉換，而舊 lockFocus snapshot rep 與新
  CGBitmapContext 皆為 sRGB 空間 → 值被誤讀為 sRGB（實測亮綠存成
  (34,255,6)，正確應為 (5,249,0)）。新舊寫入值相同，缺陷舊版即有、只是
  被 1x 放大柔化掩蓋；背景路徑走 `[color set]`（受管理）新舊一致；
  (3) 修法：`WLTermView.m` 兩處（主要 run 路徑與雙色路徑）改用
  `CGContextSetFillColorWithColor(ctx, color.CGColor)`（受管理轉換，
  實測得到正確值）。教訓：`CGContextSetRGBFillColor` 是 raw 值不轉空間，
  受管理的 CG 層 API 是 `CGContextSetFillColorWithColor`；探測程式在
  `/private/tmp/welly_color_probe*.m`。
- 2026-12-17：完成「色彩表統一 sRGB（Case 1）＋柔和色功能」。決定與實作：
  (1) **Case 1**：色彩表建立端統一改用 `colorWithSRGBRed:`（原
  `colorWithDeviceRed:`，22 處），ANSI raw 數值直接視為 sRGB 定義；離線
  探測實測 Case 2（calibrated→sRGB 轉換）會讓亮紅偏橘 (255,38,0)、亮綠
  變體，故不採转换重標記路線。所有入表路徑（init 色彩塊、`setColor:
  hilite:atIndex:`、各 `setColorXxx:`、灰/白特例）一律經新增的
  `- (NSColor *)tableColor:`：先 `colorUsingColorSpace:sRGBColorSpace`
  （nil 時原樣返回），SoftColor 開啟時 RGB×`kSoftColorFactor`(0.85)、
  alpha 保留。`WLTermView` 直接存取 `gConfig->_colorTable` 繞過
  `colorAtIndex:`，故柔化採「入表時」（store-time）而非繪製端。
  (2) **柔和色開關**：NSUserDefaults key `SoftColor`，**預設開**（init 時
  若無 key 則註冊 YES）。`WLGlobalConfig` 新增 `- (void)rebuildColorTable`
  （＝`loadColorsFromDefaults`＋`refreshFont`；後者會用 `_colorTable` 重建
  CT attributes，故順序不可倒）。UI：View 選單「Soft Color／柔和色」（xib
  id `ScM-01-menu`，action `toggleSoftColor:` target 207＋state binding
  `values.SoftColor`，三件套模式同 Full to Half）；`WLMainFrameController`
  的 toggle 反轉 key 後 rebuild 並 post
  `WLNotificationColorTableDidChange`，`WLTermView` 於 init 註冊 observer
  呼叫既有 `refreshDisplay`（setAllDirty＋重繪）即時生效。
  (3) `WLAnsiColorOperationManager.m` 亮度偵測的
  `colorUsingColorSpaceName:@"NSCalibratedRGBColorSpace"` 同步改 sRGB。
  (4) 已撤銷的過渡方案：繪製端 `kGlyphFillAlpha=0.85`（使用者要求改
  palette 層做法）、方案 B 回 1x 渲染（字變糊、使用者否決）。xcodebuild
  Debug BUILD SUCCEEDED。待實測：選單開/關即時比對、預設開的視覺效果。
- 2026-12-17：夜間模式（Night Mode）功能，取代並移除柔和色（×0.85）方案。
  背景考古：使用者比對舊版（偏好 domain `org.net9.Welly`，與新版
  `com.purevita.Welly` 不同；新版是沙箱 app，prefs 在
  ~/Library/Containers/ 下）。用探測程式
  `/private/tmp/welly_oldpalette_probe.m`（legacy NSArchiver/NSUnarchiver 解
  舊存色）證實：舊版存的是純標準 ANSI 值（與程式碼預設相同），但舊版表格存
  calibrated 轉換值、繪製時 raw 塞進 sRGB context（既有缺陷）→ 舊版實際像素
  ＝calibrated 分量：亮紅(251,0,7)、亮綠(34,255,6)、亮黃(255,255,11)、亮青
  (33,255,255)、亮洋紅(251,0,255)、普通紅(107,0,1)等。使用者決定：ANSI 0-15
  程式預設值直接改成這些舊版有效值（`WLGlobalConfig.m` 各 setter 的 `if (!c)`
  預設，4 位小數 sRGB 分量）；×0.85 全移除（前景背景都不調暗），tableColor:
  只剩 sRGB 轉換。
  夜間模式設計（核心原則：只切換色盤、絕不改寫使用者存色資料）：
  key `NightMode`（預設關）。UI＝View 選單項目（id `ScM-01-menu`，
  `toggleNightMode:` target 207＋state binding `values.NightMode`）＋工具列
  項目（`ScT-01-item`，moon.fill，value binding）。toggle→
  `rebuildColorTable`＋post `WLNotificationColorTableDidChange`→WLTermView
  `refreshDisplay` 即時重繪。夜間映射 `applyNightPalette`（在
  `loadColorsFromDefaults` 尾端、NightMode 開時呼叫；只改 `_colorTable`）：
  ANSI 0-7×2 亮度級→HSB 飽和×0.75、明度×0.80（`nightColorFromColor`，手工
  HSB→RGB、用 sector 奇偶代替 fmod 避免依賴 math.h）；預設文字 [0][8]/[1][8]
  →#D8DCE2/#ECEFF2；終端背景 [0][9]/[1][9]→#181A1D/#232629；alpha 保留。
  ANSI 背景色（PTT 區塊/表格）走色盤映射不强制改灰。系數與特調值為試調
  起點，待實測微調。
  `restoreDefaultColors`（設定＞顏色頁「恢復預設值」按鈕 `Rst-01-btn`，
  target File's Owner）：删 18 個 Color* keys→rebuildColorTable（setter 會以
  新預設重新存檔）→**手動 fire willChange/didChangeValueForKey** 18 個屬性
  key（setter 不 fire KVO 的舊問題；讓 prefs colorWell binding 與 WLTermView
  observer 刷新）→post 通知。夜間警告：Colors 頁高 375→430，新增
  `NmW-01-lbl`（systemOrange、預設 hidden；`DBPrefsWindowController` 於
  windowDidLoad/showWindow 更新＋觀察通知即時更新）；設定視窗高度會隨頁面
  自動調整（`frameForView:`）。已知邊緣：夜間模式下在設定改色會把夜間色存為
  新基準（警告提示已涵蓋，使用者決定只警告不防）。xcodebuild Debug BUILD
  SUCCEEDED。待實測：夜間切換即時生效、恢復預設值按鈕、選單/工具列項目、
  新預設的舊版外觀、夜間色盤舒適度。
- 2026-12-17：夜間模式依使用者回饋三項調整。(1) **夜間映射改逐色 OKLCH**
  （取代統一 HSB×0.75/×0.80）：`kNightChromaFactor`/`kNightBrightnessFactor`/
  `kNightHueShift[8][2]`（per ANSI index×hilite）。原則：normal（暗色）級以
  降彩度為主、尽量保住明度（否則 dim 文字在深底上不可讀，實測第一版參數
  讓暗紅/暗藍對比掉到 1.0~1.2 已修正）；hilite（亮色）級才積極降明度；
  綠/黃降彩度最多（知覺最亮），黃再加 -4°/-8° 暖色相移；藍保彩度維持辨識；
  紅降明度避免變粉紅；灰階只調明度。實作＝OKLab 轉換（Ottosson 矩陣）＋
  sRGB gamma，結果 clamp、alpha 保留、不碰存色資料、不碰 ANSI 解碼、不用
  alpha  hack。參數探測器 `/private/tmp/welly_oklch_probe.c`（含 WCAG 對比
  計算）：亮綠→#67B260、亮黃→#C4B860（貼近使用者示意 #55B96A/#C7B85C）、
  亮紅→#C10004(2.9)、亮藍→#0015DD(1.9)、亮白→#CACACA(11.5)、亮青→#67BDBC
  (8.5)、亮洋紅→#A745A7(3.6)。(2) 夜間背景 #181A1D 太灰→**#101215**、
  BGHilite→#1A1D20。(3) 設定＞顏色頁間距：頁面改**動態高度**——夜間關
  375（原始高度、無空白帶）、夜間開 413（警告標籤 y=363 h=46，距 BG 列
  8pt）；`updateNightModeWarning` 改 `_colorsPrefView.bounds`，若頁面正在
  顯示一併重設 window frame（`displayViewForIdentifier` 每次以 bounds 定位，
  天然同步）。(4) `WLGlobalConfig.m` 加 `#import <math.h>`（Cocoa 未傳遞
  提供 pow/cbrt，實測 implicit declaration 會編譯失敗）。BUILD SUCCEEDED。
  待實測：夜間色盤觀感與對比、背景深淺、顏色頁間距與動態高度。
- 2026-12-17：夜間模式三項修正（使用者實測回報）。(1) **工具列夜間按鈕無效**：
  根因＝`ScT-01-btn` 只有 value binding 沒有 action——binding 點擊時會把新值
  寫進 NSUserDefaults（所以選單打勾有連動），但不呼叫 `toggleNightMode:`→
  不 rebuildColorTable、不發通知→終端不重繪。知識：**binding-only 工具列按鈕
  只適用作業端即時讀 default 的開關**（FullToHalf/AntiIdle 如此佻作有效）；
  任何需要 rebuild/通知的開關一定要 action＋binding 並存。修法：xib 帮按鈕加
  `toggleNightMode:` action（target 207），並把 `toggleNightMode:` 改成
  sender-aware——選單項目反転 default、按鈕直接取 `[sender state]`（cell 點擊
  時已自我 flip；與 `toggleShowsHiddenText:` 同構），此寫法對「binding 與
  action 誰先寫」時序問題免疫（冪等）。(2) **夜間紅色太突出**：原參數只降
  彩度 0.82，是全色盤殘留彩度最高者，高飽和純紅在近黑底上有色彩震動感
  （chromostereopsis）視覺浮出。採方案 A：hilite kC 0.82→0.55、kB 0.82→0.90、
  dH 0→+10 → #B6512F（對比 3.77，與洋紅 3.62 齊平）；normal kC 0.90→0.60、
  dH 0→+8 → #582415（對比 1.49≈舊值 1.46，無可讀性退步）。候選探測器
  `/private/tmp/welly_red_probe2.c`。(3) **設定＞顏色頁夜間整頁禁用**：
  使用者決定從「只警告」改為「不給修改」。`DBPrefsWindowController` 新增
  `setControlsEnabled:inView:` 遞迴對 `_colorsPrefView` 所有 NSControl
  setEnabled:NO（排除 `NmW-01-lbl`），`updateNightModeWarning` 在高度 early-
  return **之前**呼叫；disabled 控制項自動變灰＋停止互動（原生行為）。陷阱：
  NSView 沒有 `setEnabled:`，recursion 內必須 cast 成 NSControl（實測編譯錯誤）。
  警告文字三語改為「夜間模式啟用中，無法修改顏色設定…」（.strings 以 ObjectID
  為 key，只改 value 與註解）。前註「夜間改色會把夜間色存為新基準」的邊緣問題
  至此由整頁禁用解決。README「Changes in this fork」已補夜間模式、色盤預設、
  恢復預設值、記憶體洩漏四條。BUILD SUCCEEDED。待實測：工具列按鈕、夜間紅、
  顏色頁禁用/恢復。
- 2026-12-17：夜間模式**全數移除**（使用者實測後決定「問題很多，先全部拔掉」）。
  移除範圍：`NightMode` key 的所有消費端——MainMenu.xib 選單項目 ScM-01/工具列
  ScT-01＋reference、Hans/Hant MainMenu.strings 孤兒條目、`toggleNightMode:`
  （.h/.m）、WLGlobalConfig 的 kNight* 三張參數表＋wlSRGBToLinear/
  wlLinearToSRGB＋`nightColorFromColor:...`＋`applyNightPalette`＋
  loadColorsFromDefaults 尾端的 NightMode 呼叫＋`#import <math.h>`（僅夜間
  程式使用）、DBPrefsWindowController 的 `_nightModeWarningLabel` outlet／
  `setControlsEnabled:inView:`／`updateNightModeWarning`／kColorsPane* 常數／
  windowDidLoad 觀察者／showWindow 呼叫／WLNotifications import、Preferences.xib
  的 NmW-01 標籤與 outlet、Hans/Hant Preferences.strings 的 NmW-01-cel 條目。
  **保留**（非夜間專屬）：`rebuildColorTable`、`WLNotificationColorTableDidChange`、
  WLTermView 對該通知的 observer、`restoreDefaultColors`＋Restore Defaults 按鈕
  （恢復預設值的刷新鏈靠這三者）；記憶體修復與舊版 ANSI 色盤預設值亦保留。
  移除後 MainMenu.xib、WLMainFrameController.h/.m、MainMenu.strings×2、
  DBPrefsWindowController.h 與 HEAD 完全一致（脱离 diff）。xcodebuild Debug
  BUILD SUCCEEDED，全專案 grep 夜間殘留為 0。注意：夜間模式程式**未曾 commit**，
  本次移除後即消失；若日後重做，設計與參數見前兩則備註（逐色 OKLCH、sender-aware
  toggle、binding-only 按鈕陷阱、NSView 無 setEnabled: 需 cast NSControl）。
  README「Changes in this fork」已同步移除夜間模式條目。
- 2026-12-17：精簡計畫正式結束，**lite 已併回 master**（fast-forward，兩者同指
  42035eb）。本輪 commit：2ae62b4（舊版 ANSI 色盤預設＋重繪記憶體修復＋
  Restore Defaults 按鈕，即本檔前數則備註的所有工作）、42035eb（删除
  HANDOFF.md——lite 精簡交接文件，精簡既廢故移除）。master 現為唯一主線，
  狀態＝無 IP 地理位置、無表情符號（使用者確認接受）＋本輪新工作。
  `lite` 分支保留未删（與 master 同指）；`blacklist-feature` 不受影響。
  本機 master 領先 origin/master 11 個 commit，**未推送**。後續開發請直接
  在 master 進行。
- 2026-12-18：App 圖標更新（v11 深色版定案整合）。設計迭代 v2–v11 與預覽圖在
  /tmp/welly_icons/（v11 腳本 /tmp/welly_icon_v11.swift、正式渲染
  /tmp/welly_icon_v11_final.swift，須 `swift -module-cache-path` 執行）。定案設計：
  使用者提供參考圖取樣的深青藍漸層底（#2D5466→#081D2C）＋紅圖釘鉚住的磨砂白紙
  ＋約 9° 斜的 `#`（BBS 佈告欄符號）。整合方式：向量原生渲染 16–1024 後覆蓋
  `AppIcon.appiconset` 10 個 PNG（Contents.json／pbxproj／Info.plist 皆不動；圖標
  全由 asset catalog 提供，無 CFBundleIconFile）。設定視窗 Connection 頁圖標為
  `[NSImage imageNamed:@"NSApplicationIcon"]`（DBPrefsWindowController.m:141），
  自動跟新、無需另改。舊圖備份 /tmp/welly_icons/old_appicon_backup/（git 亦可
  回復）。xcodebuild Debug BUILD SUCCEEDED。注意：16px 靠白卡＋紅針輪廓辨識，
  實機若嫌細可再渲染加粗切割版只覆蓋 16/32。README「Changes in this fork」
  已加一行。
- 2026-12-18：設定視窗四頁圖標改 SF Symbols（使用者定案，取代前一則備註中
  Connection 頁 NSApplicationIcon 的現況）：`DBPrefsWindowController.m` addView 由
  legacy `imageNamed:` 改為 `[NSImage imageWithSystemSymbolName:accessibilityDescription:]`：
  gearshape／terminal／textformat／paintpalette，template image 自動適配深淺色。
  陷阱：Obj-C 類別方法為 `imageWithSystemSymbolName:accessibilityDescription:`，**沒有**
  `initWithSystemSymbolName:`（Swift `NSImage(systemSymbolName:)` 才對映 init 形式；Obj-C
  用 init 名會報 no visible @interface）。預覽 /tmp/welly_icons/prefs_sf4_{light,dark}.png
  僅 Raster 比對用；實機 toolbar 向量 Retina 渲染。BUILD SUCCEEDED。
- 2026-12-18：修正設定視窗「字型」頁圖標顯示「格式」二字。根因：SF Symbols
  `textformat` 為文字類符號，NSToolbar 渲染時示例文字隨系統語言在地化（中文環境
  顯示「格式」；影像本身實為 "Aa"，headless 渲染已證實）。修法：新增靜態 helper
  `WellyFontsSymbolImage`（drawingHandler 描邊 "A"、template=YES，深淺色自動適配、
  純圖形不受語言影響，線寬 1.5 比照 SF Symbols 風格）；其餘三頁維持 SF Symbols。
  xcodebuild Debug BUILD SUCCEEDED。
