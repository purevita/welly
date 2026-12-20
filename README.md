# Welly

終端機 BBS（Bulletin Board System）用戶端，支援 PTT、NewSMTH 等站台，可透過 Telnet、SSH 與 WebSocket 連線。相較於一般終端機程式，Welly 針對 BBS 使用情境設計了許多專屬功能。

## 關於此版本

本版本基於原作者 Yang Tang（ytang，[ytang/welly](https://github.com/ytang/welly)）的最後版本（`9ff2f7f`）修改與維護，由 purevita 進行現代化改寫，包含安全強化、效能改進與舊功能清理。

**系統需求**：macOS 26.6 或更新版本；Apple Silicon（arm64）原生，不再支援 Intel Mac。

## 介面與圖標

相較於原版，本版的外觀全面煥新：

<p align="center">
  <img src="Welly/Images.xcassets/AppIcon.appiconset/welly_1024x1024.png" width="128" alt="Welly 圖標">
</p>

### 主視窗

全新 liquid-glass 風格工具列與地址欄，搭配原生 Retina 2x 渲染，畫面更銳利：

![Welly 主視窗](Screenshots/main-window.png)

### 偏好設定

現代化設定視窗，採用 SF Symbols 工具列與分頁式設定：

![Welly 偏好設定](Screenshots/preferences.png)

## 本版重點改進

### 安全性

- SSH 連線改用系統內建 OpenSSH：主機金鑰驗證由原本不驗證（`StrictHostKeyChecking=no`，具中間人攻擊風險）改為 `accept-new`，並跨工作階段持久化 `known_hosts`；移除 2008 年 vendored 的 plink 二進位；密碼不再經命令列傳遞（避免 `ps` 可見）。
- Telnet 與 WebSocket 改為原生實作，不再啟動 nc、websocat 等外部程序；`wss://` 連線使用系統網路堆疊的 TLS。
- 鑰匙圈（Keychain）存取遷移至現代 SecItem API；歸檔資料改用 secure coding，防範反序列化攻擊。
- 移除私有 API 與早已失效的「Default Telnet/SSH Client」功能。

### 效能與記憶體

- 修復原版畫面渲染路徑的嚴重記憶體洩漏：長時間使用下記憶體不再持續累積，實際占用明顯下降。
- 終端機渲染改為原生 Retina 2x，畫面更銳利（原版為 1x 渲染再由系統放大）。
- 原生連線層減少外部程序的記憶體與啟動開銷；修正連線／重連的競態問題，重連更穩定。

### 整理

- 移除 2008 年文件的 Help Book。
- 移除初始地址簿中已停服務的站台。

## 功能

### 瀏覽

- 以滑鼠或觸控板手勢瀏覽 BBS。
- 一般模式或矩形模式選取、複製文字。
- 擷取當前頁面畫面，或下載文章全文。
- 自訂顏色調色盤，或使用透明背景。
- 英文與中文文字可分別自訂字型。
- ASCII 圖形平滑無縫渲染，並具原生 Retina 2x 銳利度。
- 防閒置（anti-idle）支援，避免因久未輸入而中斷連線。
- 支援 macOS 原生全螢幕模式。
- 可顯示隱藏文字（例如黑底黑字）。
- 可查詢 IP 位置。

### 撰寫文章

- 以富文本撰寫文章，支援顏色、拼字檢查與復原／重做。
- 貼上富文本時，可自動折行或將顏色轉換為 ANSI 跳脫序列，無需背誦。
- 在非撰寫畫面的地方誤貼時提出警告。
- 可儲存並重複使用喜愛的表情符號。

### 附件

- 在 Welly 內預覽圖片，並顯示 EXIF 資訊。
- 以快捷鍵開啟附件與 URL。

### 站內消息

- 有新消息時透過 macOS 通知中心提醒。
- 閒置時可自動回覆消息。

### 連線

- 可儲存密碼或 SSH 私鑰以自動登入（密碼存放於系統鑰匙圈）。
- 可使用 HTTP、HTTPS 或 SOCKS 代理伺服器（適用於 SSH 與 WebSocket 連線）。

## 隱私

我們完全尊重你的隱私。你的所有資料，例如密碼、書籤與表情符號，都儲存於本機。Welly 作為 BBS 用戶端，不蒐集任何資訊。不過，當你用 Welly 連線到 BBS 站台時，須受該站台隱私政策約束。

## 支援

若需要協助，請 [建立 issue](https://github.com/purevita/welly/issues)。

## 聲明

Welly 為遵循標準網路通訊協定的第三方用戶端，與任何 BBS 站台均無關聯。
