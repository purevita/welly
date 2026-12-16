# Welly 功能審查清單

> 文件日期：2026-12-15
> 目的：盤點 app 所有功能、評估必要性，並逐條追蹤「移除／修改／新增」的後續處理。
> 使用方式：每完成一項，將 `[ ]` 改為 `[x]`，並在項目下補一行結論（做了什麼／为何跳過）。
> 關聯文件：`AGENTS.md`（agent 說明與技術備註）。

狀態圖例：
- `[ ]` 待處理
- `[x]` 已完成
- `[-]` 已決定不做（保留原狀）

---

## 待實測清單（使用者手動驗證）

> 彙整所有待實機驗證的項目，完成後打勾並註記日期。

- [x] **C-2 Keychain 迁移**（commit 9db107f）（2026-12-16 三项全数实测通过）
  - [x] 迁移前储存的旧密码仍可读（连线自动登录成功）
  - [x] 站台面板存密码 → 重连自动登录成功
  - [x] 砍掉站台密码 → 连线时不再送出密码
- [x] **四項移除／重構回归确认**（commit 44694f4）（2026-12-16 全数确认）
  - [x] C-1：`ssh://bbs@ptt.cc` 密码登录成功（2026-12-16 已测）
  - [x] B-1：偏好设置 General 面板已无 Default Telnet/SSH Client
  - [x] B-2：站台编辑与菜单已无 Auto Reply；未聚焦时新讯息通知与 Dock badge 仍出现
  - [x] B-3：Help 菜单已消失

---

## A. 核心功能（保留，无需动作）

以下功能为产品本体或招牌特色，审查结论为**保留**，列出仅供后续改动时参考，不需处理。

- [x] Telnet 協定與終端模擬鏈路
  - `WLPTY`（以 `/usr/bin/nc` 起程序）→ `WLTelnetProcessor`（IAC 协商）→ `WLTerminalFeeder` → `WLTerminal` → `WLTermView`（CoreText 渲染）→ `WLAnsiColorOperationManager`（ANSI 色）。
- [x] 中文編碼與自動判碼
  - `WLEncoder`（GBK/Big5 双向转换表，8,241 行）+ View 菜单「Double Bytes Detection」。连 PTT 类站台的关键，不可少。
  - 注意：转换表为 static，约 384KB 一次性开销（见 AGENTS.md 内存审查备注）。
- [x] 站台管理与多分页
  - `WLSite`／`WLSitesPanelController`（站台存 NSUserDefaults `Sites` key，明文）、`WLTabView` + MMTabBarView 多分页、启动还原连线（`WLRestoreConnectionKeyName`）、Add Current Site。
- [x] 鼠标热区与 URL 处理
  - `WLURLManager`（URL Mode、上下页切换）、Quick Look（`WLQuickLookBridge`）、各 HotspotHandler（Author/Thread/Mark/Title 模式、ClickEntry、MovingArea、IPAddr、EditingCursorMove）。Welly 区别于普通 terminal 的招牌。
- [x] BBS 发文工作流
  - Super Writer（`WLComposePanelController`）、Super Download（`WLPostDownloadDelegate`）、发文危险确认（Confirm on dangerous posting）。
  - 2026-12-16（lite 分支）：Emoticons 面板已随精简计划移除（含右键选单「Save as Emoticon」），不再属于保留功能。
- [x] 显示效果与杂项开关
  - `WLAsciiArtRender`（特殊符号渲染）、Show Hidden Text、Anti Idle（IAC DO TIMING-MARK）、Full to Half（2026-12-15 新增）、字体大小／中英字体／ANSI 16 色调色盘、Subpixel 平滑字体。
- [x] 代理支援
  - `WLProxy`（HTTP/HTTPS/SOCKS），per-site 设定。
- [x] 内建站台清单
  - `WLSitesPanelController.m` 内建批踢踢 Telnet 与 WebSocket 两条站台（WebSocket 站台存活疑议见 C-4）。
- [x] 三语文 locale（Base／zh-Hans／zh-Hant）
  - 保留；新增字串时三个 lproj 都要补（见 AGENTS.md）。

---

## B. 建议移除

- [x] **B-1. 偏好设置：Default Telnet Client / Default SSH Client**（2026-12-15 完成）
  - 位置：`DBPrefsWindowController.m:200`（`setDefaultTelnetClient:`／`setDefaultSSHClient:`）、`Preferences.xib` 对应 UI。
  - 问题：使用 `LSSetDefaultHandlerForURLScheme`，API 早已弃用，现代 macOS 无法静默生效，等于死功能。
  - 动作：移除这两个偏好面板与相关 action。
  - 结论：已移除 `DBPrefsWindowController` 的 outlets、actions、`setupMenuOfURLScheme:` 等
    全部 LaunchServices 相关代码与 `Preferences.xib` 的四个 UI 物件（含 outlet 连接），
    General 面板高度 220→150 避免留白；xcodebuild Debug 通过。
  - 备选：若仍想保留「更改默认 handler」，改用 `NSWorkspace.setDefaultHandler(_:withApplication:)`，并接受系统会跳确认框。

- [x] **B-2. Auto Reply 功能**（2026-12-15 完成）
  - 位置：`WLMessageDelegate.m:45`（自动回 idle 提示字串）、`WLSite.shouldAutoReply`／`autoReplyString`、站台编辑面板与主菜单 toggle（`WLMainFrameController.m:267`）、偏好设置 Auto Reply 页。
  - 问题：2008 年时代的产物，现代 BBS 几乎不用，且是 per-site 设定，增加 UI 噪音与心智负担。
  - 动作：整功能移除（含站台资料栏位、UI、偏好页）。
  - 结论：已移除 (1) `WLMessageDelegate` 自动回复逻辑、未读记录与 `showUnreadMessagesOnTextView:`
    （保留未聚焦时的新讯息通知与 messageCount/Dock badge）；(2) `WLSite` 的
    `shouldAutoReply`／`autoReplyString` 与序列化（旧存檔 `autoreplystring` key 忽略，相容）；
    (3) `WLMainFrameController` 的 toggle/closeMessageWindow 与 outlets；(4) MainMenu.xib 的
    Auto Reply 选单项、工具列项（含 defaultToolbarItems 参照）、Message Window panel；
    (5) Preferences.xib 的 orphaned Auto Reply 页（342 行，本来就没加进 toolbar）；
    (6) SitesPanel.xib 的 Auto Reply 栏位（key view 链 39→26→28 改为 39→28）；
    (7) 三个 lproj 的 3 个相关字串。xcodebuild Debug 通过。
  - 注意：站台资料 backwards compatibility——旧 plist 里的 `shouldAutoReply` 栏位读取时忽略即可，不需迁移。

- [x] **B-3. Help Book（过时的说明文件）**（2026-12-15 完成）
  - 位置：`Welly/Help/`（Help.helpindex、Welly Help.html、pages/）、`Info.plist` 的 `Help Book` 注册（`Help` key）、Help 菜单的「Welly Help」项。
  - 问题：2008 年内容，多半已与实际功能不符，留着反而误导。
  - 动作：移除 Help Book 与菜单项；或改写为符合现况的内容（工作量较大，倾向直接移除）。
  - 结论：已删除 `Welly/Help/` 整个目录、`Info.plist` 的 `CFBundleHelpBookFolder`／
    `CFBundleHelpBookName`、MainMenu.xib 的整个 Help 选单（仅剩 Welly Help 一项，
    故整单移除）、pbxproj 的 4 处 Help 参照；xcodebuild Debug 通过。

- [-] **B-4. ssh1:// 协议支应（已併入 C-1，不单独处理）**
  - 位置：`WLPTY.m` 的 `ssh1://` 分支（SC_SSH version 1）。
  - 问题：SSH protocol v1 早已死亡，无站台在用。
  - 结论：此分支位于 C-1 将整段重写的 `WLPTY.m` 命令构建路径内；C-1 统一改用系统
    `/usr/bin/ssh` 后此分支自然消失。单独先拆 B-4 会在 C-1 时重复动同一段程式码，
    故併入 C-1 处理。若 C-1 遭搁置，再恢复本项单独执行。
  - 执行结果：version 参数逻辑已随 plink 删除；`ssh1://` 前缀保留辨识但等同 `ssh://`
    （旧站台资料相容），详见 C-1 结论。

---

## C. 建议修改（退化或有隐患的实作）

- [x] **C-1. SSH：统一改用系统 `/usr/bin/ssh`，移除内嵌 plink**（2026-12-15 完成，含 B-4）
  - 位置：`WLPTY.m:93` 起（有 identityFile 走 `/usr/bin/ssh -o StrictHostKeyChecking=no`，否则走内嵌 `plink`）。
  - 问题：(a) 双路径不一致；(b) `StrictHostKeyChecking=no` 关掉主机金钥验证，有 MITM 风险；(c) vendored plink 2.4MB 需持续追 PuTTY 更新。
  - 动作：统一用 macOS 内建 `/usr/bin/ssh`；identity 路径的 `StrictHostKeyChecking=no` 改为 `accept-new`（首次自动接受、之后验证）；无 identity 时同样走系统 ssh（密码仍由 `WLConnection` 送，不依赖 plink 的 prompt）。移除 `Welly/Resources/plink`。
  - 含 B-4：一并移除 `ssh1://` 分支（version 参数逻辑随 plink 消失）。
  - 风险：plink 特殊参数（`-no-antispoof` 等）行为差异；需实测各站台。
  - 结论：(1) `WLPTY parse:` 的 SSH 命令统一为 `/usr/bin/ssh -o StrictHostKeyChecking=accept-new`
    （有 identity 时加 `-i <file>`），`version` 参数与 plink 路径删除；`ssh1://`／`ssh2://` 前缀
    仍辨识但一律走系统 ssh（B-4：旧站台资料不会坏，v1 协议自然消失）。(2) 子程序 `plink` 分支
    （`-proxycmd`／`-pw`）整段删除；ssh 分支的 `UserKnownHostsFile`（指向前述持久 tmp 目录，
    故 accept-new 的金钥记录可跨启动验证）与 ProxyCommand 保留。(3) 子程序环境变数
    `PUTTYDIR`（plink 专用）改为 `PATH=/usr/bin:/bin:/usr/sbin:/sbin`（ProxyCommand 需要）。
    (4) `WLConnection protocolDidConnect` 移除 ssh 排除条件、`login` 对 ssh 跳过用户名发送
    （ssh 用户名来自位址本身），密码改由连线送出——pty 已被 parent 设为 raw mode（无本地 echo），
    早期送入的密码会缓存在 pty 缓冲直到 ssh 读取，不会回显。(5) 删除 `Welly/Resources/plink`
    与 pbxproj 4 处参照。xcodebuild Debug 通过。
  - 实测（2026-12-16）：使用者以 `ssh://bbs@ptt.cc` 密碼登入成功，
    「密碼經連線送出＋raw mode pty 緩衝」新機制驗證通過。C-1 全部完成。

- [x] **C-2. 密码存储迁移到现代 Security API**（2026-12-16 完成）
  - 位置：`WLConnection.m:207` `findPassword`（`SecKeychainFindGenericPassword`，已弃用但仍可用）。
  - 动作：迁到 `SecItemCopyMatching`（`kSecClassGenericPassword`），service/account 命名沿用现行约定以相容旧资料；写密码处同步改 `SecItemAdd`／`SecItemUpdate`。
  - 注意：确认站台面板存密码的程式路径一并迁移（搜 `SecKeychain` 全部呼叫点）。
  - 结论：全专案仅两处呼叫点，皆已迁移——(1) `WLConnection.m` `findPassword` 改
    `SecItemCopyMatching`（`kSecReturnData` 取回 CFData、`__bridge_transfer` 交 ARC，
    免手动释放）；(2) `WLSitesPanelController.m` `confirmPassword:` 改
    「`SecItemDelete`(query) → 密码非空时 `SecItemAdd`」，保留原本先删后加语义。
    service="Welly"、account=站台位址约定不变，旧存密码免迁移直接可读；密码以
    UTF-8 CFData 储存，>60 bytes 私钥 heuristic（`hasPrivateKey`／`generateIdentityFile`）
    不受影响。全专案已无 `SecKeychain` 呼叫，10.10 起的 deprecated 警告随之消失。
    xcodebuild Debug 通过。
  - 待实测：旧密码读取、站台面板存密码→重连自动登录、砍密码不再送出。

- [ ] **C-3. 通知迁移到 UserNotifications framework**
  - 位置：`WLUserNotificationCenterDelegate`（`NSUserNotificationCenter`，已弃用）、`Whit.aiff` 音效与 Dock bounce 设定（`WLGlobalConfig.shouldRepeatBounce`）。
  - 前置：deployment target 目前 10.9，`UNUserNotificationCenter` 需 10.14。**建议先升 deployment target 到 10.14+**（`project.pbxproj` 的 `MACOSX_DEPLOYMENT_TARGET`），顺带解锁 dark mode API（见 D-3）。
    （2026-12-16 更正：Welly target 層實為 26.6，10.9 只是 project 層遺留值；此前置已滿足，可直接做。）
  - 动作：改用 `UNUserNotificationCenter`；沙箱下需加 `com.apple.security.personal-information` 不适用，通知无需特殊 entitlement，但需 app 有正式 bundle id 与签名才会显示（目前 fork 已改 dev team/bundle id，见 commit 9c3f016）。

- [x] **C-4. WebSocket：实测内建站台，并评估拿掉 websocat**（2026-12-16 完成）
  - 位置：`WLSitesPanelController.m:100` 内建站台 `wss://ws.ptt.cc/bbs`；`WLPTY.m:105` 以 vendored `websocat`（4MB）做隧道。
  - 结论：`wss://ws.ptt.cc/bbs` 存活（2026-12-16 使用者确认），内建站台保留、无需动作。websocat 原生化（`URLSessionWebSocketTask`）降为可选未来项，暂不排程。

- [x] **C-5. QQWry.dat 改为随取或移除（25.7MB，bundle 最大档案）**（2026-12-16 完成：采 (b) 移除，于 `lite` 精简分支执行）
  - 位置：`Welly/Resources/QQWry.dat`、`IPSeeker`（CZ8810 格式，2024-09-25 版）、`WLIPAddrHotspotHandler`（IP tooltip）。
  - 问题：只为连线时显示站台 IP 地理信息，却占 bundle 体积大头。
  - 结论：移除整个 IP 查询功能（含鼠标移入的高亮框）：删 `QQWry.dat`、`IPSeeker.h/.m`、`WLIPAddrHotspotHandler.h/.m`，并清理 pbxproj（含「IP Seeker」群组）、`WLMouseBehaviorManager` handler 清单、`WLEffectView` 的 IP box 方法与三语 LQ* 孤儿字符串。`isMouseActive` 保留（其他 handler 共用）。
  - 调研依据（2026-12-16）：社群繁体重制版 `qqwry_zh-hant.dat`（github.com/nmgliangwei/qqwry，2026-12-09 版）实测：(1) 台灣位置标注为「中國–臺灣–…」，不可接受；(2) 用字虽全繁体（「臺北」43 处、「台北」0 处），但实际查询台灣 IP（168.95.192.1＝台北中华电信 dns.hinet.net、60.250.1.1＝台北中华电信，ipinfo.io 交叉验证）结果全错（显示上海教育网／新泽西 Merck），新旧两版同错——纯真库以中国 IP 为主，对台灣使用者无价值，故移除而非换档。

- [x] **C-6. 右键选单盘点与清理**（2026-12-16 完成；原条目「右键选单搜索引擎项目」扩大为全右键选单盘点）
  - 位置：`WLContextualMenuManager.m`（选取选单）、`contextualMenuItems.plist`（搜索引擎项目）、各 HotspotHandler 的 `menuForEvent:`。
  - 结论：(1) 移除 Search in Spotlight（Carbon 私有 API `HISearchWindowShow`，含 Carbon import 与三语字串）；(2) 搜索引擎仅保留 Google/Bing——删 DuckDuckGo，并删 zh-Hant 独有的 0rz.tw／tinyurl.com，三份 plist 对齐；(3) 其余右键选单保留：选取选单（URL／Copy／字典／Save as Emoticon／搜索引擎）、文章条目热区（Download post／同主题首末篇／同主题阅读）、空白背景热区（Home／End／Quit Mode）、URL 热区（Copy URL／Open in Browser）；(4) 作者热区选单维持现状（使用者决定）——git 考古：原作者 KOed 2009-02-16 加入（cf7c437／8af411b），2009-03-03 刻意对 Maple BBS 停用（7720afd，WLMaple guard 源头），故选单与点击作者模式在 PTT 上均为死代码；(5) 文章条目热区侦测用 2009 年硬编码 magic numbers（代码自注 `TODO: fix magic numbers`），现代 PTT 排版大概率失效，与「作者热区失效」问题同根因，未来建议整并「热区侦测现代化」处理。

---

## D. 新功能提议（按性价比排序）

- [ ] **D-1. Scrollback 内搜索（⌘F）** ⭐ 最推荐
  - 现状：整个 codebase 无任何搜寻功能（grep 确认无 `performFindPanel` 等）。
  - 做法：在 `WLTerminal` 的 grid 上做字串比对与跳行；UI 可用标准的 find panel 或简单列。终端机用户最高频需求。
- [ ] **D-2. Session log／滚动缓冲汇出**
  - 做法：将目前画面缓冲存成文字档（File 菜单加 Save Scrollback…）；进阶可做成持续录档。
- [ ] **D-3. Dark mode 自适应配色**
  - 现状：codebase 完全无 `effectiveAppearance` 处理；ANSI 16 色为固定调色盘。
  - 做法：监听系统外观切换，深浅色各一组预设调色盘；用户自订色维持优先。前置同 C-3（deployment target 10.14+）。
- [ ] **D-4. UTF-8 编码选项**
  - 现状：`WLEncoder` 只有 GBK/Big5，遇 UTF-8 BBS 会乱码。
  - 做法：编码选单加「UTF-8（不转换直通）」选项，`WLEncoder` 对该模式直接 passthrough；站台资料栏位存新 enum 值。
- [ ] **D-5. 站台清单汇出／汇入**
  - 做法：File 菜单加 Export/Import Sites（plist 或 JSON）；密码不匯出（留在 Keychain）。换机备份友善。
- [ ] **D-6. 分页快捷键 ⌘1–⌘9**
  - 现状：只有 Select Next/Previous Tab。多分页时直接跳号实用。
- [ ] **D-7. 自动更新机制（Sparkle）**
  - 前提：以非 MAS 方式发布；MAS 版则由 App Store 更新。
- [ ] **D-8.（进阶）TLS 加密连线选项**
  - 做法：站台设定加「通过隧道」选项，支援 `ssh -L` 或 stunnel 包装 telnet；对重视隐私的用户是卖点。工作量较大，最后考虑。

---

## 建议执行顺序

採逐項處理、一項一個 commit，方便審查與 revert；每項完成後以
`xcodebuild -project Welly.xcodeproj -target Welly build` 驗證。

1. **B-1**（最单纯：`DBPrefsWindowController` + `Preferences.xib`）
2. **B-3**（Help Book：`Info.plist` + Help 選單 + 刪 `Welly/Help/`，同步 pbxproj）
3. **B-2**（Auto Reply：多檔 + 舊站台資料相容，中等工作量）
4. **C-1（含 B-4）**（SSH 重構，整段改寫 `WLPTY.m` 命令构建）
5. 视情况接 **C-2**（Keychain 迁移）、**C-3**（通知迁移；前置：先升 deployment target 到 10.14+）

> 2026-12-15：第 1–4 项（B-1、B-3、B-2、C-1 含 B-4）已完成并各自通过 xcodebuild Debug 验证。
> 2026-12-16：断電後復核工作區完整（xcodebuild Debug 通過），並補兩處 B-2 殘留
> （`WLConnection.m` 過時注釋、zh 語系 xib 在地化 `.strings` 的孤兒條目）；
> 四項已合併為一笔 commit。
> 2026-12-16：C-2 完成（`SecKeychain*`→`SecItem*`，兩檔四呼叫點）；另查明 Welly target 層
> `MACOSX_DEPLOYMENT_TARGET` 實為 26.6（10.9 僅 project 層），C-3 前置已滿足。

注意：xib 为手工编辑的高风险档，每动一个 xib 后务必单独 build 验证。

---

## 维护备忘

- 新增／删除档案务必同步 `Welly.xcodeproj/project.pbxproj`（见 AGENTS.md 第 3 点）。
- 涉及 UI 字串变更时，`Base.lproj`／`zh-Hans.lproj`／`zh-Hant.lproj` 三处同步。
- 完成任何一项后，将学到的知识追加到 `AGENTS.md` 文末「Agent 備註區」。
