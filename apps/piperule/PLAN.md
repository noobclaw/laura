# PipeRule — PLAN（tool-app-sop 統一產品方案）

> 狀態：⚪排隊（待用戶拍板進 UI 雙方案 PK）　路線：**iOS（原生 SwiftUI，iOS 17+）+ Android（原生 Kotlin / Jetpack Compose，API 26+）雙端同步開工（絕不套舊 Flutter 殼，追求高定級精美質感）**
> Bundle / Package：`com.laura.piperule`（雙端統一一次買斷商品 ID：`com.laura.piperule.pro_unlock`）
> 關聯文檔：[VALIDATION.md](file:///C:/Users/KCadmin/.gemini/antigravity/brain/996ba72d-0279-4bec-8f51-02bdd5b25a95/VALIDATION.md) · [gemini_vs_codex_research_battle.md](file:///C:/Users/KCadmin/.gemini/antigravity/brain/996ba72d-0279-4bec-8f51-02bdd5b25a95/gemini_vs_codex_research_battle.md)

---

## 1. 一句話定位
美國管工（Pipefitter）、暖通水電與營建師傅在無網路的工地現場，用它單手快速完成英制分數計算、管道滾轉偏移、彎頭切割與下料查表，**100% 離線、一次買斷、永不訂閱**。
- **英文副標題草案（≤30 字符）**：`Pipefitter & Feet-Inch Calc`（27 字符）
- **App Store 標題草案（Title-First）**：`PipeRule — Pipefitter Calc`（26 字符）

---

## 2. 差異化楔子
**用戶為什麼選 PipeRule 而不是 `Pipe Trades Pro` / `Construction Master Pro` / `BuildCalc`**：
龍頭有的核心英制分數引擎、滾轉偏移（Rolling Offset）、管件扣長（Fitting Take-Off）與樓梯/椽條幾何我們全部精準對齊；**龍頭沒有的**——實時按比例縮放的幾何切割示意圖、ASME 標準管徑/法蘭/螺栓查表直接一鍵帶入算式、以及一鍵生成 1080×1350 工地下料單分享給搭檔；**龍頭做砸的**——我們徹底砍掉 \$40/年訂閱與免費試用扣費陷阱、**零聯網權限（斷網工地永遠打得開）**、基礎英制分數與 45° 偏移永久免費讓用戶先驗準度再買斷。

---

## 3. 目標用戶

| 人群 | 高頻場景 | 證據 |
| :--- | :--- | :--- |
| **管道工 / 焊工（Pipefitters & Steamfitters）** | 廠房、機房、地下管道井內現場算 45°/任意角度偏移、滾轉偏移、彎頭扣長（Take-Off）、鞍型/魚嘴切割下料 | `Pipe Trades Pro` 4,477 評（57.6% 低星罵訂閱與無網鎖死）；`Piping DataBase` 312 評停更 11 年 |
| **木工 / 營建承包商（Carpenters & Contractors）** | 戴手套在工地做英尺-英寸-分數（`ft-in-1/16"`）加減乘除、樓梯踏步、屋頂椽條放樣 | `Construction Master Pro` 41,020 評（39% 低星罵 \$40/年訂閱）；`BuildCalc` \$24.99 介面老舊 |
| **水電 / 暖通技師（Plumbers & HVAC Techs）** | 查公稱管徑 OD/ID/壁厚、換算坡度（Grade/Slope % 與 `in/ft`）、保存單個專案下料清單 | `r/pipefitter`、`r/Construction` 實證原話 |

---

## 4. 功能對照表（對標 `Pipe Trades Pro` + `Piping DataBase` + `BuildCalc`）

| 編號 | 競品功能 | 我們 | 做法 |
| :--- | :--- | :---: | :--- |
| C1 | 英尺-英寸-分數鍵盤與加減乘除 | **＝** | 自研高精度有理數分數引擎，支援 `ft / in / 1/2..1/64"` 混合運算與即時小數/公制雙顯 |
| C2 | 簡單偏移（45° / 任意角 Offset） | **↑** | 輸入 Run/Rise 即刻出 Travel 與切長，同步繪製**實時比例幾何示意圖**標註各邊與角度 |
| C3 | 滾轉偏移（Rolling Offset） | **↑** | 支援 Roll + Offset + 彎頭角度，自動計算真斜長（True Travel）、扣減彎頭 Take-Off 後直接出「實際下料切長（Cut Length）」 |
| C4 | 管件扣長（Fitting Take-Off）與彎頭角度切割（Cutback） | **↑** | 內建 ASME B16.9 長半徑（LR 1.5D）/ 短半徑（SR 1.0D）彎頭參數，一鍵帶入偏移算式，免手動翻表 |
| C5 | 管道／法蘭規格資料庫（OD/ID/壁厚/法蘭螺栓） | **↑** | 內建 ASME B36.10M（Sch 10/40/80/160）與 B16.5（150#/300# 法蘭孔數、螺栓直徑與長度），解決 `Piping DataBase` 11 年停更與缺螺栓尺寸差評 |
| C6 | 魚嘴／鞍型管口展開（Pipe Coping / Saddle） | **↑** | 依主管徑、支管徑、相交角與等分數（8/12/16/32 等分）輸出精確放樣座標表與可縮放展開曲線 |
| C7 | 坡度計算（Slope / Grade / Drop） | **＝** | 支援 `in/ft`、百分比 `%`、角度 `°` 三向即時互算與管線總落差 |
| C8 | 工地通用幾何（樓梯 / 椽條 / 勾股斜邊） | **＝** | 涵蓋常見樓梯踏步數/踢面高與屋頂斜邊放樣，承接 `Construction Master` 逃離用戶 |
| C9 | 年付訂閱 + 聯網收據校驗 | **✕** | **堅決不做**：改為純離線一次買斷，零聯網權限，絕不鎖死工地使用 |
| C10 | 強制登入 / 雲端帳號 / 廣告 | **✕** | **堅決不做**：冷啟動 0 登入直接算 |

---

## 5. 創新

| 編號 | 創新點 | 解決什麼痛點 | 里程碑 |
| :--- | :--- | :--- | :---: |
| I1 | **實時動態比例工程圖（Live Blueprint Canvas）** | 解決傳統計算器只給冷冰冰數字、工地易看錯邊/算反角（`BuildCalc` 被罵不直觀） | M1 |
| I2 | **查表 → 扣長 → 切長一鍵聯動（Spec-to-Cut）** | 選管徑（如 `4" Sch 40`）與彎頭類型，自動扣除兩端 Take-Off 並給出精確下料切長，解決管工要在兩個 App 間來回切換 | M1 |
| I3 | **工地下料單與 1080×1350 切割圖卡分享（Cut List Card）** | 把多段計算結果存成當日工單，一鍵生成高清帶示意圖的切割卡發給焊工搭檔（iMessage/WhatsApp/AirDrop） | M2 |
| I4 | **戴手套高對比觸感鍵盤（Glove-Ready Keypad）** | 加大鍵距、清晰雙色鍵帽分區、分級觸感反饋，並提供「強光戶外高對比模式」與「暗室機房深色模式」 | M1 |

---

## 6. 核心循環、功能與頁面

**核心循環**：冷啟動直達計算器 → 輸入英制尺寸或選管件偏移模式 → 實時看到幾何圖與精確切長 → 存入下料單或分享給搭檔。

| 功能 | 免費版（永久可用，無廣告、無強彈窗） | Pro 一次買斷（\$14.99 永久解鎖） |
| :--- | :--- | :--- |
| 英尺-英寸-分數（`1/2..1/64"`）四則與公英制互轉 | ✅ 無限次 | ✅ 無限次 |
| 45° 簡單偏移（Simple Offset）+ 實時幾何圖 | ✅ 無限次 | ✅ 無限次 |
| 坡度（Slope / Grade）基礎計算 | ✅ 無限次 | ✅ 無限次 |
| 常用管徑查表（`1/2"`–`4"` Sch 40） | ✅ 僅查閱 | ✅ 全量 `1/2"`–`24"`（Sch 10/40/80/160 + 法蘭/螺栓表）並一鍵帶入算式 |
| **滾轉偏移（Rolling Offset）+ 任意角度彎頭扣長** | 預覽示範（鎖定自訂輸入，點擊觸發 Paywall） | ✅ 無限次 |
| **魚嘴／鞍型切割展開（Pipe Coping）座標與展開圖** | 預覽示範 | ✅ 無限次 |
| **樓梯 / 椽條工地幾何模組** | 預覽示範 | ✅ 無限次 |
| **工地下料單（Cut List）與 1080×1350 分享卡** | 最多保存 **3 條**計算記錄 | ✅ 無限條記錄 + 多專案分組 + 無浮水印圖卡/CSV 導出 |

**頁面清單（極簡 4 頁，首屏 = 工具本身）**：
1. **首屏 `Calc`（工具主屏）**：頂部雙行高精度算式顯示 + 可摺疊「實時幾何圖條」+ 模式快切膠囊（`Ft-In` / `Offset` / `Rolling` / `Coping` / `Trade`）+ 底部拇指區大按鍵鍵盤；右上角齒輪進設定、分享圖示進下料卡。
2. **`Specs`（ASME 管件與法蘭查表）**：按公稱管徑（NPS）與壁厚（Schedule）一秒查 OD/ID/壁厚/彎頭 Take-Off/法蘭螺栓，點「Apply to Calc」直接回填算式。
3. **`Cut List`（工地下料單）**：記錄當日各段切長、標註備註（如 `Boiler Room #2`）、勾選已切、一鍵生成 1080×1350 切割圖卡分享。
4. **`Settings`（設定頁）**：頂部 Pro 買斷卡片（已購顯示「Pro Unlocked · Offline Forever」）；其下**第一行「語言（Language）」**、**第二行「隱私政策（Privacy Policy）」**；其下分數精度（`1/8"` / `1/16"` / `1/32"` / `1/64"`）、公英制預設、戶外高對比模式、評分入口與恢復購買。

### 6.1 設計簡報（14 格完整版）

1. **一句話**：管工／工地師傅在戶外強光或昏暗機房，單手（甚至戴薄手套）在 5 秒內算完英制尺寸或滾轉偏移並確認精確下料切長。
2. **首屏是什麼**：就是「工程計算器本體 + 頂部實時幾何圖條」（絕不做卡片列表）；主操作（數字、`ft`/`in`/`/`、模式鍵與 `=`）全部落在下半屏拇指區。
3. **3 秒首勝**：冷啟動零設定，頂部預設帶入一組可即時體驗的範例狀態（切到 `Offset` 即預填 `Run = 3' 6"`, `45°`, `4" Sch 40 LR`），≤1 次點擊即可看到完整幾何圖與精確切長 `4' 11-3/8"`（扣彎頭後 `3' 11-3/8"`）。
4. **原型**：工業儀表與精密鍵盤型（Industrial Precision Instrument）；與現有 App（SiteStamp/PicWorks/Orbit）完全區隔；硬朗切角按鍵、等寬工程數字與藍圖線條。
5. **色彩**：策略 **Committed（工業冷鋼 + 焊花安全橙）**；主色相 **24°（焊花安全橙）**，輔色冷鋼灰。
   - **淺色（戶外強光高對比模式）**：`bg #F2F3F5` · `surface #FFFFFF` · `ink #111418` · `accent #E85D04` · `signal #1D6FA5`
   - **深色（機房深鋼模式，預設推薦）**：`bg #0E1115` · `surface #1A1F26` · `ink #F4F6F8` · `accent #FF6B1A` · `signal #38BDF8`
6. **字體**：展示字 `Space Grotesk`（OFL，SemiBold/Bold，~45KB）/ 數字字體 `JetBrains Mono`（OFL，Medium/Bold，啟用 `tabular-nums`，~60KB）/ 正文 = 系統 SF Pro / CJK 回退 = PingFang / Hiragino / Apple SD Gothic Neo。
7. **形狀**：3 個圓角值 `6 / 10 / 16` pt；分隔方式 `1px` 蝕刻工程線；基準間距 `8pt`；行高 `20pt`。
8. **圖形語言**：獨有自繪 **Live Blueprint 向量幾何圖**，根據用戶輸入的真實 Run / Rise / Roll / 管徑與彎頭半徑動態縮放線段比例，標註中心線、彎頭 Take-Off 區間與淨切長。
9. **Signature 場景**：當用戶調整偏移角度或切換 `LR/SR` 彎頭時，頂部藍圖幾何圖平滑重繪折線與標註數值並同步跳動淨切長；開啟「減少動態效果」時改為即時無動畫重繪。
10. **空狀態**：`Cut List` 空狀態展示一張半透明示範下料單（`4" Sch 40 · 45° Rolling Offset · Cut: 3' 11-3/8"`），底部一個安全橙按鈕「Save Current Calc」。
11. **觸感映射**：① 數字/運算鍵按下 = `UIImpactFeedbackGenerator(.light)`；② `=` 得出結果或存入下料單 = `.medium`；③ 錯誤輸入（如除以 0 或無效管徑）= `UINotificationFeedbackGenerator(.error)`。
12. **首屏線框（ASCII）**：
```text
┌──────────────────────────────────┐
│ PipeRule       [CutList] [⚙]     │
│ [Ft-In] [Offset] [Roll] [Cope]   │
│ ┌──────────────────────────────┐ │
│ │  ↗ Live Blueprint (45° LR)  │ │
│ │  Travel: 4' 11-3/8"         │ │
│ │  Cut:    3' 11-3/8" (4" S40)│ │
│ └──────────────────────────────┘ │
│ [ ft ] [ in ] [ / ] [1/16][ CLR ]│
│ [ 7 ]  [ 8 ]  [ 9 ] [ ÷ ] [ ± ]  │
│ [ 4 ]  [ 5 ]  [ 6 ] [ × ] [Run]  │
│ [ 1 ]  [ 2 ]  [ 3 ] [ − ] [Rise] │
│ [ 0 ]  [ . ]  [ ⌫ ] [ + ] [ = ]  │
└──────────────────────────────────┘
```
13. **自檢**：「換一個普通計算器會不會做一樣？」不會——頂部實時比例管道幾何圖、管徑/彎頭 Take-Off 直接扣長與工地下料單分享卡，全是管工專屬工作流。
14. **用戶拍板偏離**：無（完全符合 03-UIUX 規範）。

---

## 7. 關鍵流程（直接轉成端到端用例）

1. **流程 1（英制分數基礎計算）**：冷啟動 → 輸入 `3 ft 7 in 3/8 + 2 ft 5 in 3/4 =` → 驗證結果精確顯示 `6' 1-1/8"` 且同步顯示小數英寸 `73.125"` 與公制 `1857.4 mm`。
2. **流程 2（45° 簡單偏移 + 彎頭扣長）**：切至 `Offset` → 設 `Run = 3' 6"`、`Angle = 45°` → 驗證 `Travel = 4' 11-3/8"`，幾何圖隨數據重繪；開啟管件扣長（免費試用 `4" Sch 40 LR`）驗證 `Take-Off = 6"` × 2，淨切長正確扣除。
3. **流程 3（滾轉偏移 Pro 解鎖與無網驗證）**：切至 `Rolling` → 觸發買斷 Paywall → 沙盒購買 `com.laura.piperule.pro_unlock` → **開啟飛行模式並重啟 App** → 驗證滾轉偏移（如 `Roll = 12"`, `Offset = 16"`, `45°` → 真偏移 `20"` → `Travel = 28-5/16"`）100% 離線可用。
4. **流程 4（下料單保存與 1080×1350 圖卡分享）**：將算例保存進 `Cut List`（免費上限 3 條，第 4 條觸發 Paywall）→ Pro 狀態保存第 4 條並生成 1080×1350 分享圖卡，驗證無排版溢出與無隱私外洩。

---

## 8. 招牌功能架構

- **高精度有理數分數引擎（`ImperialMathEngine`）**：內部全部以 `Int64` 基準單位（1/64 英寸或雙精度 `Double` + 最近分數化簡演算法）運算，嚴格提供「四捨五入至指定分母（1/8、1/16、1/32、1/64）」並附誤差指示（`+` / `-` 微差符號），與實體 `Construction Master` / `Pipe Trades Pro` 進位邏輯對齊。
- **ASME 工業標準靜態常量庫（`PipeSpecCatalog`）**：純本地 JSON/Swift 常量表，收錄公開標準 **ASME B36.10M**（1/2"–24" 管材 OD/壁厚/ID）、**ASME B16.9**（90°/45° LR & SR 彎頭中心距 Take-Off）、**ASME B16.5**（150#/300# 法蘭外徑、螺栓孔數與尺寸）。
- **離線權益持久層**：原生 **StoreKit 2** 本地加密收據驗證（`Transaction.currentEntitlements`）+ 本地狀態緩存，確保無網狀態永不鎖死。

---

## 9. 權限

| 權限 | 何時請求 | 用途說明（英文源） | 拒絕後 |
| :--- | :--- | :--- | :--- |
| **零系統敏感權限** | 不請求網路、定位、相機、麥克風、通訊錄、相冊讀取 | 僅在用戶主動點擊「保存圖片到相冊」時透過系統 `UIActivityViewController` / `ShareLink` 處理，**無需任何隱私彈窗** | 零影響，全部核心功能 100% 離線可用 |

---

## 10. 變現（iOS StoreKit 2 + Android Google Play Billing 雙端同步一次買斷，拒絕訂閱反噬）

- **商品 ID（雙端統一）**：`com.laura.piperule.pro_unlock`（iOS Non-Consumable + Android Google Play One-Time Managed Product）
- **定價**：**\$14.99（美區）**，各區按雙商店等效階梯定價；**明確不設訂閱**，把「**Pay Once. Works Offline Forever. No Subscription.**」做成 Paywall 頭號大標題。
- **免費額度計數規則**：基礎英制計算、45° 簡單偏移、基礎坡度永久無限免費；`Cut List` 免費最多保存 **3 條**（刪除後釋放額度，保存失敗不計數）；點擊滾轉偏移、魚嘴切割、全量 ASME 查表或第 4 條下料記錄時精準彈出 Paywall。
- **Paywall 結構**：頂部直擊痛點對比（「Buy Once \$14.99 vs. \$40/yr Competitors」），中段 4 條核心解鎖清單，底部主按鈕 + `Restore Purchases` + `Privacy Policy` + `Terms of Use`；Android 端同時完整處理 `PENDING`（待付款）、取消與重裝自動 `queryPurchasesAsync` 恢復權益。

---

## 11. 好評引導

- **觸發時機**：用戶累計完成 **≥5 次有效計算且至少保存過 1 條下料單** 後（絕不在冷啟動、算錯或剛關 Paywall 時打擾）。
- **兩步法**：先出輕量原生感詢問條（「Finding PipeRule accurate on the job?」→「Yes」觸發系統 `SKStoreReviewController`；「Needs work」引導複製問題反饋郵箱）。
- **頻控**：兩次彈出間隔 ≥30 天；設定頁常駐「Rate PipeRule」入口。

---

## 12. 分享

- **首屏入口**：頂部結果區右側一鍵分享圖示 + `Cut List` 頁「Share Cut Sheet」。
- **1080×1350 分享卡內容**：標題（專案/工位名）+ 高清藍圖幾何示意圖 + 管徑/彎頭規格 + `Travel` / `Take-Off` / `Cut Length` 粗體大字 + 底部低調 `Calculated with PipeRule` 品牌標。
- **隱私預設**：不含任何 GPS 座標、用戶名或設備資訊。

---

## 13. 立項評分（評分日期：2026-12-11）

| 科 | 分數 | 依據 |
| :--- | :---: | :--- |
| 訊號持續性 /40 | **35** | 龍頭 4.5 萬+ 累積評分、Reddit 多職業 sub 跨年討論 |
| 付費驗證 /25 | **24** | 付費榜與美區真實原話直接要求買斷（\$19.99–\$25 價格帶已驗證） |
| 開發可行性 /20 | **17** | 純原生 SwiftUI + 離線數學與向量繪圖，零後端零 API 成本 |
| 競品缺口 /15 | **13** | `Pipe Trades Pro` 57.6% 低星反噬、`Pipe Fitter Calc` 9 年停更、`Piping DB` 11 年停更 |
| **四科總分 /100** | **89** | **雙硬門（缺口 ≥5 且 付費 ≥15）大幅通過** |
| 分發 /10 | **8** | `pipe fitter calculator` 主詞無免費高分真同類 + `r/pipefitter` 精準社群 |
| 熱度/競爭 /10 | **8** | 高意圖職業工具主詞，非免費巨頭紅海 |

- **最危險假設**：計算結果（特別是滾轉偏移扣彎頭長度、英制分數 1/16" 進位、魚嘴 16 等分展開座標）若有一處與實體 `Pipe Trades Pro` 對不上，會立刻在專業圈子裡被 1★ 判死刑。
- **1 天驗證實驗**：Codex 先寫獨立公式驗證腳本，跑通 **15 道經典管工與營建算例**（含滾轉偏移、雙 45°、任意角切背、魚嘴展開、樓梯踏步）並與公開工業公式手算結果 100% 核對；同時檢查 UI 雙方案並排體驗。

---

## 14. 技術方案（雙端原生高定工藝，絕不套舊 Flutter 殼）

| 模組 | iOS 原生技術 | Android 原生技術 | 許可證 |
| :--- | :--- | :--- | :--- |
| UI 與互動 | SwiftUI（iOS 17+，自訂工業精密鍵盤與微動效） | Kotlin + Jetpack Compose（Material 3 深度客製，零預設模板感） | Apple / Apache 2.0 |
| 幾何藍圖繪製 | SwiftUI `Canvas` / `Path` | Compose `Canvas`（同源幾何參數規格） | Apple / Apache 2.0 |
| 離線數據持久 | SwiftData / Codable JSON（純本地） | Room / DataStore（純本地） | Apple / Apache 2.0 |
| 內購買斷 | StoreKit 2（Non-Consumable） | Google Play Billing Library v7+（One-Time Product） | Apple / Google SDK |
| 分享圖卡渲染 | SwiftUI `ImageRenderer`（1080×1350 PNG） | Compose / Android `Canvas` 離屏渲染（1080×1350 PNG） | Apple / Apache 2.0 |

*雙端共用同一份數學規格與 15 道標準算例 JSON 測試集，確保 iOS 與 Android 每一道算式輸出逐字完全一致；零 GPL/LGPL 風險。*

---

## 15. 術語表（10 語言核心術語）

| EN（源） | zh-Hans | zh-Hant | ja | ko | de | fr | es | pt | it |
|---|---|---|---|---|---|---|---|---|---|
| Pipefitter | 管工 | 管工 | 配管工 | 배관공 | Rohrleitungsbauer | Tuyauteur | Tubero | Encanador industrial | Tubista |
| Rolling Offset | 滚转偏移 | 滾轉偏移 | ローリングオフセット | 롤링 오프셋 | Raumversatz | Dévoiement en biais | Desplazamiento compuesto | Desvio composto | Scostamento composto |
| Take-Off | 弯头扣长 | 彎頭扣長 | 継手差し引き | 피팅 공제 | Abzugsmaß | Déduction coude | Descuento de codo | Desconto de curva | Detrazione curva |
| Cut Length | 下料切长 | 下料切長 | 切断長さ | 절단 길이 | Schnittlänge | Longueur de coupe | Longitud de corte | Comprimento de corte | Lunghezza di taglio |
| Pipe Coping | 鱼嘴切割 | 魚嘴切割 | パイプ相貫展開 | 파이프 코핑 | Rohrausklinkung | Gueule de loup | Boca de pescado | Boca de lobo | Bocca di lupo |

---

## 16. 里程碑（嚴格執行 Gemini × Codex 五條鐵律）

- **M0（UI 雙方案 PK + 算例核驗）**：Gemini 與 Codex (`gpt-6.3-astra`, high) 各自獨立出完整高保真 UI 視覺稿（A 套 vs B 套）同台由用戶拍板；同步跑通 15 道管工/工地算例精度單元測試。
- **M1（核心引擎與主介面）**：Codex 實作 `ImperialMathEngine`、45°/滾轉偏移、實時藍圖 Canvas、ASME 標準查表與戴手套大鍵盤；Gemini 獨立核對 Diff、單元測試全綠與模擬器實跑截圖對圖驗收。
- **M2（魚嘴展開、下料單、買斷與 10 語本地化）**：Codex 補齊魚嘴座標展開、樓梯/椽條、下料單 + 1080×1350 分享卡、StoreKit 2 買斷 Paywall 與 10 語本地化；Gemini 獨立驗收。
- **M3（真機斷網驗收與上架準備）**：全量 E2E 測試（en + zh）、飛行模式斷網買斷驗證、美區 ASO 截圖與 Review Notes 定稿。

---

## 17. 真機驗收清單

- [ ] **D1 飛行模式冷啟動**：斷網狀態打開 App，執行英制加減乘除與 45° 偏移，0 報錯、0 轉圈。
- [ ] **D2 算例對齊**：手測 5 道典型管工滾轉偏移與彎頭扣長，與標準公式 100% 吻合。
- [ ] **D3 沙盒買斷 + 斷網重啟**：沙盒購買 `com.laura.piperule.pro_unlock` 後徹底殺進程、開飛行模式重啟，確認 Pro 功能全部保持解鎖且可點 `Restore Purchases`。
- [ ] **D4 1080×1350 圖卡分享**：匯出下料卡至系統分享面板並檢視原圖無截斷、無重疊。
- [ ] **D5 語言切換與隱私頁**：設定頁切繁/簡/英/德/日，檢視鍵盤與術語無溢出，點擊隱私政策正常打開。

---

## 18. 隱私與審核（防 Apple 4.2 / 4.3 紅線）

- **隱私頁**：`https://256btc.com/privacy/piperule/`（10 語言同頁，`?lang=` 切換）；App Store 隱私營養標籤填 **Data Not Collected（不收集任何數據）**。
- **防 4.2 / 4.3 審核說明（Review Notes）**：明確說明本 App 是面向專業管工與營建師傅的離線工程工具，內含實時比例幾何藍圖 Canvas、ASME B36.10M/B16.9/B16.5 標準查表直算聯動、魚嘴切割展開與工地下料單圖卡導出，非通用計算器；並附上 1 組滾轉偏移驗證操作步驟。
- **年齡分級**：4+。

---

## 19. 參考實現分析
全量演算法基於公開三角函數與美國機械工程師學會（ASME）公開管材／彎頭／法蘭標準公式淨室原創實作，不引用任何開源計算器代碼庫，無許可證衝突。
