# Cozy Days 桌面版 · Steam 上架準備狀態

更新：2026-11-30（太平洋時間）· 分支 `claude/cozy-days-steam` · 證據分支 `claude/cozy-days-steam-evidence`
狀態用語：**已完成**＝有證據；**待用戶**＝需要你本人操作；**未驗證**＝還沒有證據，不算通過。
沒有提交審核、沒有發布、沒有付款。

## 1. 構建與實測（CI：`.github/workflows/cozy-days-desktop.yml`）

| 項目 | 狀態 | 證據 |
|---|---|---|
| Windows x64 構建（`dist/win-unpacked`，490 MB） | 已完成 | CI 產物 `CozyDays-win-build`；exe 屬性 ProductName/FileDescription = Cozy Days，版本 1.0.0 |
| Windows 實測（Windows Server 2022、軟體繪圖） | 9/10 通過；道具一項是測試腳本等待問題，已修，待下一輪複驗 | `qa-win/win/report.json` |
| macOS 通用包（Apple 晶片 + Intel，`lipo` = x86_64 arm64，643 MB） | 已完成（未簽名預覽） | `qa-mac/mac-arm64/bundle.txt` |
| macOS Apple 晶片實測 | 10/10 通過 | `qa-mac/mac-arm64/report.json` |
| macOS Intel 實測（同一個通用包，Intel 機器） | 10/10 通過 | `qa-mac-intel/mac-intel/report.json` |
| 實測內容 | Logo 顯示、無選單列與開發者工具、11 種語言無 Game Center/排行榜/體力/商店字樣、滑鼠點開始與點棋盤物品、鍵盤玩到過關（3 星）、暫停選單、退出重開存檔仍在、道具 ∞ 且提示/裝箱/移回/擦除/增加需求箱都生效、第 30/90/160 關載入可玩 | 同上 |
| 真實 Windows 電腦（有顯卡）實測 | **未驗證** | CI 是虛擬機軟體繪圖；Windows Explorer 圖示也要在真機看一眼 |
| 真實 Mac 實測（從 Steam 啟動） | **未驗證** | 需要正式簽名後的包 |
| 低配機幀率、30 分鐘連玩記憶體 | **未驗證** | 系統需求的最低配置還是估計值 |

### Claude 這輪修的代碼
- 第二次啟動不再因 47322 埠被佔而崩潰（單實例鎖 + 喚回舊視窗）；埠被別的程式佔用時給中英文錯誤提示。
- Windows 去掉選單列（含 Reload、DevTools）；打包版禁用 DevTools；Mac 只留標準應用選單。
- F11 / Alt+Enter 全螢幕，記住視窗大小與全螢幕狀態；存檔資料夾固定為「Cozy Days」並自動搬移預覽版存檔。
- Windows exe 版本資訊改成 Cozy Days（原本顯示 Electron）。
- 移除桌面版 Game Center 排行榜頁、活動頁的所有入口與代碼路徑（你要求的；Steam 排行榜未接入，保持隱藏）。
- 日、韓、德、法、西、義、葡、阿 8 種語言原本還顯示「重新開始 · 1 體力」「去商店買道具」「道具按餘額」等文案，已全部改成桌面版說法。
- `prepare.mjs` 在 Windows 上找不到 pnpm 會直接失敗，已修。
- 測試：`apps/cozy-days-desktop/test/`（9 項，含 11 種語言文案掃描與 Game Center 入口掃描）＋ `qa/e2e.mjs`（打包版實測）。

## 2. macOS 簽名與公證 — 已完成（2026-11-30 23:10，CI run 46596068008）

| 項目 | 狀態 | 證據 |
|---|---|---|
| Developer ID Application 證書 | 已完成：2026-11-30 新建「tao wen (5D7Q94WC2A)」，到期 2027-12-30；私鑰在用戶的 Mac 鑰匙圈，.p12 存在 laura 倉庫 Secrets | 開發者網站證書頁 |
| 簽名 | 已完成：Authority = Developer ID Application: tao wen (5D7Q94WC2A)，hardened runtime（flags=runtime），安全時間戳；`codesign --verify --deep --strict` 通過 | `qa-mac-release/mac-release/signing.txt` |
| Entitlements | allow-jit、allow-unsigned-executable-memory、disable-library-validation（Steam 覆蓋層用） | 同上 |
| Apple 公證 + staple | 已完成：notarization successful；`stapler validate` 通過 | 同上 |
| Gatekeeper | `spctl` accepted，source=Notarized Developer ID（Apple 晶片；Intel 機上加上「從網路下載」隔離標記後同樣 accepted） | 同上、`mac-release-intel/signing.txt` |
| 通用包 | x86_64 + arm64，最低 macOS 11 | 同上 |
| 簽名後實測 | Apple 晶片 10/10、Intel 10/10 | `report.json` |
| 產物 | `CozyDays-mac-universal-1.0.0-signed-6404bf2.zip`（352 MB，Actions 產物保留 30 天；用 `ditto -x -k` 解壓） | https://github.com/noobclaw/laura/actions/runs/46596068008 |
| 從 Steam 實際下載啟動 | **未驗證**（要等 App ID 和 depot） | — |

重簽：`.github/workflows/cozy-days-mac-release.yml`（手動觸發即可）。上傳 Mac depot 要在 Mac 或 macOS CI 上做（見 `steampipe/README.md`）。

## 3. Steamworks（2026-11-30 用 Chrome 只讀查看，帳號 chriswen2026）

| 項目 | 狀態 |
|---|---|
| 公司名稱與地址、Steam 分銷協議 SDA | 已完成 |
| Steam Direct 費（每款 100 美元） | **待用戶**：入駐流程停在「付費」這一步 |
| 收款與稅務資料、身份驗證 | **待用戶**（付費後的下一步；Valve 說審核 15–30 天） |
| 遊戲 App ID | 還沒有（帳號下沒有任何應用） |
| 商店頁、構建審核狀態 | 還不存在 |
| Steamworks SDK 存取協議 | 未簽（不接成就/雲端存檔時不影響上架） |

用戶 20:51 說已換登入另一個帳號、該帳號還在審核中：**未查看**，等你說可以再查。

時間限制：付費後至少 30 天才能發布；發布前「即將推出」頁面要公開至少兩週。

## 4. 商店素材

| 項目 | 狀態 | 位置 |
|---|---|---|
| 商店文案（英、簡中、繁中完整；其他 8 種語言簡短描述） | 草稿，待你審 | `store/steam/listing.md` |
| 系統需求 | 草稿，最低配置未在真機量過 | 同上 |
| 價格建議 | 4.99 美元（見下） | 本文件第 5 節 |
| 截圖（≥1920×1080、16:9、最終構建實拍） | 進行中：Linux 1920×1080 一組＋Mac HiDPI 一組 | 證據分支 `store-*` |
| 膠囊圖 | **草稿**（只用現有遊戲美術 + 從 App 圖示摳出的 Logo） | `store/steam/capsules/*-DRAFT.png` |
| Library Hero 3840×1240 | 草稿太糊（原畫只有 1086 px 寬），需要新原畫 | ART-FIX AF-D02 |
| 預告片 | 剪輯腳本已完成；用最終構建實錄的畫面剪草稿，**沒有音樂** | `store/steam/trailer/make_trailer.py` |
| AI 生成內容揭露 | **待用戶**：遊戲美術是 AI 生成（素材表寫明），Steam 內容問卷必須如實勾選並描述 | — |

## 5. 價格建議（最終由你拍板）

同類 Steam 遊戲現價（2026 年 11 月查）：A Little to the Left 14.99、Hozy 14.99、COZY MOVING DAY 7.99、Cozy Cleaner 6.99、Toy Shop Tidy Up 4.99、Cozy Designer 4.99、Cozy Organizer 3.99、Cozy Time 2.99、Tidy Up 1.99（美元）。

建議 **4.99 美元**，首發折扣 10–15%，其他地區用 Valve 建議價：
- 我們是 160 關的手機式整理消除玩法、桌面移植、無知名度，不和 14.99 的手工解謎精品比；
- 和 4.99 檔的同類同價；比 1.99–3.99 的小品內容多（160 關、相冊、成就、11 種語言）；
- Steam 分成 70/30，4.99 一份到手約 3.49 美元（稅、退款前）；Steam Direct 100 美元在該作收入滿 1,000 美元後退回。

## 6. 需要你決定

1. **道具無限**：桌面版「裝箱」也無限，每關都能一路裝箱過關，三星和「不用道具通關」類成就失去意義。建議改成每關各道具限用 N 次（N 待定，關卡間重置，不要錢）。這是規則改動，等你拍板。
2. **首頁在 1920×1080 是手機直欄**（ART-FIX AF-D01，交 Codex）。不修也能上架，但商店截圖和玩家第一眼會像手機移植。
3. Steam 版要不要接 Steam 成就／雲端存檔（目前都沒有，商店頁不能勾）。
4. 商店名用 `Cozy Days: Sort & Tidy Up`（和 App Store 同名）還是只用 `Cozy Days`。

## 7. 給 Codex 的事
`qa/ART-FIX-20261130-1.md`：桌面首頁版面、Library Hero 原畫、正式膠囊圖與透明 Logo 原檔、∞ 徽章、Windows 字型、預告片音樂。
