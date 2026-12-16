# HANDOFF — lite 精簡分支交接文件

> 建立日期：2026-12-16。供下一位 agent／開發者接手。請先讀 `AGENTS.md`
> （專案慣例＋Agent 備註區）與 `FEATURE_REVIEW.md`（功能盤點與狀態）。
> 注意：本文件屬於 `lite` 分支；黑名單／作者熱區問題的舊 HANDOFF.md 在
> `blacklist-feature` 分支上，是不同內容的檔案，勿混淆。

## 1. 分支目的與策略

- **`lite` 分支目的**：推出**精簡功能版本的 Welly**——保留核心 BBS 功能
  （Telnet／SSH／WebSocket 連線、終端模擬、站台管理、多分頁、
  發文工作流、滑鼠熱區、代理、三語系），移除過時、損壞或體積過大的非核心功能。
- **分支策略**：
  - `master`：完整功能線。HEAD `435eb87`（含 C-6 清理與黑名單擱置記錄）。
  - `lite`：精簡線，自 master `435eb87` 分出，後續精簡工作皆在此進行。
    目前 HEAD `658b1ea`（表情符號移除已完成於工作區，待 commit）。
  - `blacklist-feature`：擱置的黑名單功能程式碼（HEAD `efed013`，含該分支
    自己的 HANDOFF.md 診斷文件）。暫不合并。
- 發布形式：個人 fork、非 MAS、直接發布（目前 ad-hoc 簽章，可本機執行）。

## 2. 已完成工作總結（2026-12-16）

| 項目 | 結果 | 位置 |
|---|---|---|
| 黑名單功能（D-9）擱置 | master 退回黑名單之前；程式碼全數保存 | `blacklist-feature` 分支 |
| C-2 Keychain 遷移實測 | 三項全數通過 | FEATURE_REVIEW「待實測清單」 |
| B-1／B-2／B-3 回歸確認 | 全數確認通過 | 同上 |
| C-4 WebSocket 內建站台 | `wss://ws.ptt.cc/bbs` 存活、保留；websocat 原生化降為可選 | FEATURE_REVIEW C-4 |
| C-6 右鍵選單清理 | 移除 Spotlight（Carbon 私有 API）；搜索引擎僅留 Google/Bing、三語對齊；其餘右鍵選單盤點後保留 | master `435eb87` |
| C-5 IP 地理位置功能移除 | 刪 QQWry.dat（25.7MB）、IPSeeker、WLIPAddrHotspotHandler、hover 高亮框、pbxproj 參照、LQ* 字串 | lite `7eeb41a` |
| 表情符號功能移除 | 刪 WLEmoticonsPanelController、YLEmoticon、EmoticonsPanel.xib/strings；MainMenu.xib 選單／工具列／Touch Bar 三處入口、右鍵選單「Save as Emoticon」、三語字串與孤兒條目、pbxproj 參照 | lite 工作區（待 commit） |

**IP 移除的調研結論**：社群繁體重製版 `qqwry_zh-hant.dat`
（github.com/nmgliangwei/qqwry，2026-12-09 版）實測——(1) 台灣位置標註為
「中國–臺灣–…」，不可接受；(2) 用字雖全繁體（「臺北」43 處、「台北」0 處），
但台灣 IP 資料全錯：168.95.192.1（實際＝台北中華電信 dns.hinet.net）顯示
上海教育網、60.250.1.1（實際＝台北中華電信）顯示新澤西 Merck（ipinfo.io
交叉驗證），新舊兩版同錯。純真庫以中國 IP 為主，對台灣使用者無價值，
故移除而非換檔。

## 3. 目前狀態

- `lite` 工作區含表情符號移除變更（未 commit）；`xcodebuild` Debug **BUILD SUCCEEDED**。
- Bundle 體積減少約 25.7MB（QQWry.dat）。
- 三个分支皆未推送（僅本地）。
- FEATURE_REVIEW 剩餘待處理：**C-3**（通知遷移 UNUserNotificationCenter）、
  **D-1～D-8**（新功能提議，D-1 Scrollback 內搜尋 ⌘F 最推薦）。

## 4. 下一步（精簡線候選，建議順序）

1. **lite 版實測回歸**：登入（telnet／ssh／ws）、滑鼠熱區（文章條目／空白
   背景／作者）、右鍵選單、代理、通知 badge——確認移除 IP／表情符號功能
   無波及（含表情符號移除後右鍵選單、工具列、Touch Bar 正常）。
   目前只通過 build 驗證，尚未實測。
2. **剩餘死代码評估**（皆為 PTT 上已確定的死代码，詳見 AGENTS.md 備註區）：
   - 作者熱區選單＋Author mode：原作者 2009 年刻意對 Maple BBS 停用
     （7720afd），在 PTT 上選單與點擊皆為死代码；使用者目前選保留（E-c），
     精簡線可重新考慮移除。
   - `WLClickEntryHotspotHandler`：2009 年硬編碼 magic numbers（代碼自注
     `TODO: fix magic numbers`），現代 PTT 排版大概率失效——移除或現代化。
   - 兩者同根因（熱區偵測依賴 2009 年畫面解析），建議整併為一個
     「熱區偵測」工作項處理。
3. **决定是否要在精簡版加入新功能**：FEATURE_REVIEW D-1～D-8（如 D-1 ⌘F
   搜尋、D-2 滚动缓冲匯出、D-5 站台清單匯出／匯入）——精簡不等于不增加，
   由使用者決定取捨。
4. **C-3 通知遷移**（UNUserNotificationCenter）：屬相容性修復而非精簡，
   决定做不做。
5. **發布準備**：README（fork 說明與功能列表）更新、版本號／build 號
   （Info.plist）、ad-hoc 簽章確認、發布管道（直接下載／GitHub Releases）。

## 5. 重要知識與陷阱（快速參考）

- Build：`xcodebuild -project Welly.xcodeproj -scheme Welly -configuration
  Debug build -derivedDataPath build`（`build/` 已 gitignore；
  `-derivedDataPath` 必須搭配 `-scheme`，不能與 `-target` 並用）。
- xib／pbxproj 為手工高風險檔：動完務必 build 驗證；新刪檔案務必同步
  pbxproj（本分支已實例：IP Seeker 群組整塊移除）。
- UI 字串三處同步：Base／zh-Hans／zh-Hant。
- ARC 環境：勿引入手動 retain/release。
- Commit：簡短英文祈使句，結尾附
  `Co-Authored-By: Codex <noreply@openai.com>`；未經使用者確認不 commit/push。
- KVO 陷阱：`WLGlobalConfig` 的 setter 不觸發 KVO 通知，勿假設 observers
  會被觸發（詳見 AGENTS.md）。
- 黑名單恢復：由 `blacklist-feature` merge 或 cherry-pick；fc43cc6 與黑名單
  commit 改到同一檔案（`WLAuthorAreaHotspotHandler.m`），個別 cherry-pick 會
  衝突，建議整段撈回。

## 6. 未解問題

- PTT 上作者右鍵沒反應（既有 bug，舊版 Welly 就沒動過；移除 Maple guard
  亦未解）——診斷細節與剩余嫌疑在 `blacklist-feature:HANDOFF.md`。
- lite 版尚未實測（僅 build 驗證）。
- 三个分支未推送；推送與否、推送何處由使用者决定。
