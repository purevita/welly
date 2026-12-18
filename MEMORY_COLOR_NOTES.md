# 記憶體洩漏與色彩空間對齊紀錄

> 分支：`author-minimal`（上游作者最後版本 `9ff2f7f` 為基點）。
> 本文件記錄在此版本上發現的記憶體洩漏問題、修補方式，以及相連的色彩空間（色域）對齊工作。
> 最後更新：2026-12-18。

## 1. 記憶體洩漏問題

### 現象
- 使用期間（持續收到 BBS 資料時）記憶體不斷成長，嚴重時達約 2GB。
- _idle_（無資料流入）時不成長——洩漏由資料接收觸發。
- 現場量測（`footprint`）：total 492MB，其中 **CG Image 類別 354MB**（40 個區域，含 8 個 50.5MB 大區域）。

### 根因
- 作者原始碼 `WLTermView.m` 的 `updateBackedImage`（以及雙色字路徑、`WLAsciiArtRender.m`）
  使用 `NSImage lockFocus` / `unlockFocus` 繪製終端畫面。
- 在此 macOS 版本（27.2.1 / ARM64）上，**每次 lockFocus 迴圈會產生一個
  `NSCGImageSnapshotRep` 並洩漏一個與圖片等大的 CGImage 緩衝**，且為死洩漏：
  NSImage 釋放、run loop 空轉皆不回收。
- 觸發頻率：每批網路資料到達 → `feedGrid:` → `notifyObservers` →
  `terminalDidUpdate:` → `tick` → `updateBackedImage` → 一次 lockFocus → 一次洩漏。
- 大視窗的終端快照每張約 50.5MB，因此約 40 次觸發即累積到 2GB。

### 實測數據（探測程式，960×576 圖形、60 次迴圈、量 phys_footprint）
| 用法 | 每次呼叫洩漏 |
|---|---|
| NSImage lockFocus（作者用法） | 2.132 MB |
| 預先掛上 NSBitmapImageRep 再 lockFocus | 2.130 MB（照樣洩） |
| 直接對 NSBitmapImageRep lockFocus | 不可行——繼承鏈 NSBitmapImageRep → NSImageRep → NSObject，不回應 lockFocus |
| CGBitmapContext ＋ CGBitmapContextCreateImage | 0.000 MB |

結論：**lockFocus 用法內無補救**；唯一乾淨路徑是顯式 CG context。

### 修補（本分支 commit `1c52ecd`）
- `WLTermView.m`：`_backedImage`（NSImage）→ 持久 `_backingContext`（CGBitmapContext）
  ＋ `_backingImage`（CGImageRef 快照）；`configure`／`drawRect`／
  `extendTop/BottomFrom`／`updateBackedImage`／雙色字路徑全部改為快照機制；
  新增 `dealloc` 釋放 CG 物件。
- `WLAsciiArtRender.m`：`gLeftImage`／`gSymbolImage` → context＋快照（3 處 lockFocus）。
- context 尺寸乘上 `backingScaleFactor`、CTM 等比縮放 → 同時達成**原生 Retina 2x 渲染**
  （舊版是 1x 渲染後由系統放大，觀感柔淡）。
- 所有 lockFocus 呼叫移除 → 洩漏消失。
- 修補後實測：footprint **167MB**，CG Image ≈ 0（對比修補前 354MB）。

## 2. 色彩空間（色域）對齊

### 背景：舊版的顏色管理缺陷
- 舊版色盤以 `NSCalibratedRGBColorSpace` 建立（作者程式以 `colorUsingColorSpaceName:` 轉換入表），
  但繪製時用 `CGContextSetRGBFillColor` 把 **raw 分量直接寫入 context，不做色彩空間轉換**。
- 舊版 lockFocus 快照 rep 實際是 sRGB 空間 → calibrated 分量被「誤讀」為 sRGB。
  這正是舊版實際外觀的由來（「舊版有效值」：例如亮綠存成 (34,255,6)，
  而非理論正確值 (5,249,0)）。

### 本分支的對齊過程
1. 2x 渲染移植初期，context 採 `CGColorSpaceCreateDeviceRGB()`
   （沿用 master `2ae62b4` 的寫法）→ 使用者觀察到**細微色偏**。
2. 改用 `CGColorSpaceCreateWithName(kCGColorSpaceSRGB)`
   （`WLTermView.m:63`、`WLAsciiArtRender.m:503`）→ raw 分量與舊版快照一樣被當 sRGB 解讀。
3. 填色呼叫保留作者原始 raw `CGContextSetRGBFillColor`（未改用受管理的
   `CGContextSetFillColorWithColor`）；raw 填色 ＋ sRGB context ＝ 舊版像素值。
4. **使用者實測確認：外觀與舊版一模一樣，僅剩 2x 原生渲染的銳利度差異。**

### 與 master 分支做法的對照
| | master（`2ae62b4`） | 本分支（`1c52ecd`） |
|---|---|---|
| 填色 | 受管理 `SetFillColorWithColor` | raw `SetRGBFillColor`（作者原版） |
| 色盤預設 | 「舊版有效值」sRGB 色盤 | 作者原版 device 色盤 |
| context 色彩空間 | DeviceRGB | **sRGB** |
| 最終外觀 | 與舊版一致 | 與舊版一致（已確認） |

兩條路徑外觀一致但數值路徑不同；**日后若要改色／調色盤，切勿混用兩套做法**。

### 遗留注意
- master 的 `WLAsciiArtRender.m` 仍是 DeviceRGB＋raw 填色（未套用 sRGB 修正），
  理論上 ASCII 圖路徑可能有類似微偏；可用同一行修正對齊。

## 3. 相關檔案與驗證
- `Welly/WLTermView.m`、`Welly/WLAsciiArtRender.m`（commit `1c52ecd`）
- 探測程式（暫檔、未入 repo）：`/private/tmp/welly_lockfocus_probe*.m`
- 驗證：xcodebuild Debug BUILD SUCCEEDED；footprint 實測 167MB
  （Malloc Small 61MB、IOSurface 59MB、CoreAnimation 17MB、CG Image ≈ 0）。
