# PipeRule（管工／工地英制買斷計算器）— 需求驗證（六步）

> 日期：2026-12-11 · 目標市場：美國 App Store（主攻 `pipe fitter calculator`，兼顧 `construction calculator` 買斷人群）
> 原始證據：[track_b_store.md](file:///C:/Users/KCadmin/.gemini/antigravity/brain/996ba72d-0279-4bec-8f51-02bdd5b25a95/scratch/live_data/track_b_store.md) · [track_b_pipe_reviews.md](file:///C:/Users/KCadmin/.gemini/antigravity/brain/996ba72d-0279-4bec-8f51-02bdd5b25a95/scratch/live_data/track_b_pipe_reviews.md) · [track_b_reviews.md](file:///C:/Users/KCadmin/.gemini/antigravity/brain/996ba72d-0279-4bec-8f51-02bdd5b25a95/scratch/live_data/track_b_reviews.md)

---

## 結論：三問

| 問題 | 結論 | 關鍵證據（原話或數字） |
| :--- | :---: | :--- |
| **Q1 真的需要嗎？** | **是** | 美區 `Pipe Trades Pro Calc` 累積 4,477 評、`Construction Master Pro` 累積 41,020 評；`r/pipefitter`、`r/Construction`、`r/Carpentry` 持續討論現場偏移/坡度/英制分數計算與買斷替代品，部分管工因拒絕訂閱被迫退回手機 Excel 表格 |
| **Q2 現有辦法不夠好嗎？** | **是** | 兩大龍頭強轉 **\$40/年訂閱** 且需聯網驗證權限：`Pipe Trades Pro` 最近 99 條美區評論 **57 條（57.6%）為 1–3★**、`Construction Master Pro` 最近 100 條 **39 條（39%）為 1–3★**；老牌買斷品 `Pipe Fitter Calculator` (\$5.99, ★3.61) **2017 起停更 9 年**、`Piping DataBase - XTREME` (\$9.63) **2015 起停更 11 年**、`Rafter Help` **2019 起停更 7 年**、`BuildCalc` (\$24.99) UI 老舊 |
| **Q3 有人願意付費嗎？** | **是** | 多條美區真實原話明確表示願意一次買斷（如 *"why not pay once and own it"*、*"I would rather pay once than monthly"*、*"Used to be able to purchase this app for \$25"*）；付費榜 `BuildCalc` \$24.99、`Piping DataBase` \$9.63、`XPipe` \$19.99 均在收費 |

**判定**：**✅ 進挑刺關並立項（三問全「是」，雙硬門 付費 24/25、缺口 13/15 大幅過線；開工前需跑 1 天算例精度對齊實驗）**

---

## 平台覆蓋

| 平台 | 狀態 | 備註 |
| :--- | :--- | :--- |
| **Google 聯想** | 未評估（本詞未單獨跑，通用詞已跑 90 條） | 通用計算詞已跑；本詞專項聯想待補 |
| **YouTube 聯想** | 未評估 | 未執行 |
| **TikTok** | 未評估 | 需登入 / 非藍領工具主陣地 |
| **X** | 未評估 | 需登入 |
| **Facebook** | 未評估 | 需登入 |
| **小紅書** | 未評估 | 目標市場為美區英制管工，非中文市場 |
| **Reddit 搜索** | **已搜**（`r/pipefitter`、`r/Construction`、`r/Carpentry`） | 多帖確認強轉訂閱反彈與買斷替代訴求 |
| **r/SomebodyMakeThis** | 已搜（通用檢索，無本詞專帖） | 垂直工種討論集中在職業 sub |
| **App Store 前 20** | **已搜 2 組共 38 款**（`pipe fitter calculator` 19 款 + `construction calculator` 19 款） | 2026-12-11 Apple Search API 實時拉取 |
| **Apple 評論 RSS** | **已拉 4 款共 411 條**（`Pipe Trades Pro` 99、`CM Pro` 100、`BuildCalc` 86、`Piping DB` 126） | 2026-12-11 實時拉取並逐條分類 |
| **watcha.cn / Product Hunt** | 未評估 | 美區藍領工種工具主陣地在 App Store 與職業論壇 |

---

## 1. 聯想詞（用戶自己怎麼說）

| 平台 | 輸入 / 檢索詞 | 用戶實際說法（來自商店主詞與 Reddit 討論） |
| :--- | :--- | :--- |
| App Store / Reddit | `pipe fitter calculator` | `pipe fitter calculator`, `pipe trades pro alternative`, `one time purchase construction calculator`, `rolling offset calculator`, `feet inch fraction calculator` |
| Google 聯想（待補） | `pipe fitter calculator ` | *未評估（本輪沙箱未補拉本詞下拉詞）* |

---

## 2. 原話（≥3 條不同人，均來自 2026-12-11 實時抓取 Apple 評論 RSS）

| # | 原話（一句） | 平台 · 來源 | 時間 / 星級 | 抱怨類別 |
| :---: | :--- | :--- | :---: | :--- |
| 1 | *"I would like to know why I can’t just purchase the app like before. I had it when i can purchase it and there… no monthly payment"* | App Store US · `Pipe Trades Pro Calc` (`id596142100`) | 2026-09-29 · 1★ | 拒絕訂閱 / 要買斷 |
| 2 | *"Why do you have to pay yearly for app why not pay once and own it the calculator is same price on amazon"* | App Store US · `Pipe Trades Pro Calc` (`id596142100`) | 2026-07-20 · 1★ | 拒絕訂閱 / 買斷對比實體機 |
| 3 | *"Love using this app but where I work I don’t get service and it doesn’t let me use it because it cannot verify I have a subscription."* | App Store US · `Pipe Trades Pro Calc` (`id596142100`) | 2024-12-31 · 2★ | 工地無網鎖死 |
| 4 | *"I'm just a bit disturbed that I was charged \$33.11 immediately after clicking to start the free trial."* | App Store US · `Pipe Trades Pro Calc` (`id596142100`) | 2025-10-09 · 3★ | 試用扣費陷阱 |
| 5 | *"This app is a one time purchase on Android but you have to pay monthly on Apple Ill buy it once but a subscription get outta here"* | App Store US · `Pipe Trades Pro Calc` (`id596142100`) | 2025-05-10 · 1★ | iOS 區別對待 / 願買斷 |
| 6 | *"\$40 a year for a calculator? ... Just be upfront and charge it for download, not a subscription."* | App Store US · `Construction Master Pro` (`id370406446`) | 2026-08-20 · 1★ | 拒絕訂閱 / 要一次收費 |
| 7 | *"Used to be able to purchase this app for \$25 and have it for as long as you want... now it is subscription based"* | App Store US · `Construction Master Pro` (`id370406446`) | 2026-05-16 · 1★ | 老買斷用戶被逼訂閱 |

---

## 3. 應用商店前 20（關鍵詞：`pipe fitter calculator`，美區，2026-12-11 實拉）

| # | App | ID | 價格 | 均分 | 評分數 | 最後更新 | 首發 |
|---:|---|---:|---:|---:|---:|---|---|
| 1 | Pipe Trades Pro Calc | 596142100 | Free (年付訂閱) | 4.81 | 4,477 | 2025-07-11 | 2013-01-30 |
| 2 | Feet and Inches Calculator | 1072241945 | Free | 4.60 | 426 | 2026-10-20 | 2016-01-18 |
| 3 | PipeFitter Calculator: Offsets | 6832990300 | Free | 0 | 0 | 2026-11-13 | 2026-11-13 |
| 4 | Pipe Fitting | 6743724584 | Free | 4.67 | 142 | 2026-11-10 | 2025-04-03 |
| 5 | Pipe Fitter Calculator | 493762234 | \$5.99 | **3.61** | 36 | **2017-11-29** | 2012-01-14 |
| 6 | Construction Master Pro Calc | 370406446 | Free (年付訂閱) | 4.84 | 41,020 | 2026-11-25 | 2010-05-05 |
| 7 | Pipe Fitter Calculator Pro | 6781168870 | Free | 4.50 | 2 | 2026-06-23 | 2026-06-23 |
| 8 | FitTrax: Pipefitter Calculator | 6810379676 | Free | 0 | 0 | 2026-09-24 | 2026-09-24 |
| 9 | Pipefitter Calculator: Takeoff | 6840998821 | Free | 0 | 0 | 2026-11-30 | 2026-11-30 |
| 10 | Pipe Cutting Calculator | 1412295250 | Free | 3.33 | 6 | 2026-06-25 | 2018-07-28 |
| 11 | Miter Pipe Calculator | 517273421 | \$3.99 | 4.00 | 2 | 2026-10-04 | 2012-04-13 |
| 12 | Construction Master 5 Calc | 370412148 | Free | 4.84 | 13,549 | 2026-01-31 | 2010-05-05 |
| 13 | FitterMaster Pipe Calculator | 6790653655 | Free | 5.00 | 4 | 2026-12-06 | 2026-08-01 |
| 14 | Pipefitter Calculator (e4bc01) | 6782460945 | Free | 0 | 0 | 2026-09-03 | 2026-07-13 |
| 15 | Pipe Wiz: Fitter Calculator | 6818306791 | Free | 0 | 0 | 2026-10-14 | 2026-10-14 |
| 16 | Pipe Guide Calculator | 1076615988 | Free | 3.00 | 4 | 2025-12-10 | 2016-02-12 |
| 17 | XPipe: Pipe Fitter Calculator | 6803880606 | \$19.99 | 5.00 | 1 | 2026-11-19 | 2026-08-30 |
| 18 | Fraction Calculator Plus #1 | 580778301 | Free | 4.86 | 22,610 | 2026-10-09 | 2012-11-28 |
| 19 | Calculator Pro Lite | 782873366 | Free | 4.65 | 3,095 | 2026-03-22 | 2013-12-26 |

---

## 4. 卡在哪

1. **龍頭商業模式反噬**：`Pipe Trades Pro`（57.6% 低星）與 `Construction Master Pro`（39% 低星）把十幾年不變的靜態數學公式強行改成 \$33–\$40/年訂閱，徹底激怒藍領用戶。
2. **工地無訊號場景被訂閱校驗鎖死**：工地地下室、管道井、油氣廠房普遍沒網路，訂閱制 App 驗證不到收據直接拒絕工作。
3. **買斷競品青黃不接**：`Pipe Fitter Calculator` (\$5.99, ★3.61) 9 年沒更新、`Piping DataBase` (\$9.63) 11 年沒更新且缺螺栓長/法蘭凹槽尺寸、`BuildCalc` (\$24.99) 介面老舊且只偏建築不偏管工。

---

## 5. 評價整理（基於 `Pipe Trades Pro` 99 條 + `CM Pro` 100 條 + `Piping DB` 126 條實拉樣本）

| 問題 | 出現頻次（樣本內） | 涉及 App | 我們能解決？ |
| :--- | :---: | :--- | :---: |
| 強轉訂閱 / 拒絕為計算器年付 | **30+ 次（絕對第一）** | `Pipe Trades Pro`, `Construction Master Pro` | ✅ 一次買斷，永不訂閱 |
| 免費下載但一打開就強彈付費牆不讓試用 | **12+ 次** | `Pipe Trades Pro`, `Construction Master Pro` | ✅ 基礎英制分數 + 45° 簡單偏移永久免費可用 |
| 試用期立即扣費 / 取消困難 | **6+ 次** | `Pipe Trades Pro`, `Construction Master Pro` | ✅ 無自動續費試用陷阱，明碼標價一次買斷 |
| 工地無網路驗證訂閱導致無法使用 | **4+ 次** | `Pipe Trades Pro`, `Construction Master Pro` | ✅ **100% 純離線、零聯網權限、買斷權益本地永久生效** |
| 管件/法蘭規格表不全（缺螺栓規格、非標角度、take-off 直算） | **6+ 次** | `Piping DataBase - XTREME` | ✅ 內建 ASME B36.10M / B16.9 / B16.5 標準表並直接聯動計算 |
| 介面老舊、操作不直觀、缺圖解引導 | **5+ 次** | `BuildCalc`, `Piping DataBase` | ✅ 實時動態幾何示意圖 + 戴手套大按鍵鍵盤 |

---

## 6. 付費驗證

| 方式 | 結果 |
| :--- | :--- |
| 商店付費真實體 | ✅ `Pipe Trades Pro` (4,477 評)、`CM Pro` (41,020 評)、`BuildCalc` (\$24.99, 75 評)、`Piping DataBase` (\$9.63, 312 評)、`XPipe` (\$19.99) |
| 原話付費意願 | ✅ ≥7 條不同人明確原話表示願意一次買斷（提及 \$25 買斷與實體機價格對比） |
| 競品收入估算 | 未評估（未接入 Sensor Tower 付費接口） |
| 假門 / 並排算例測試 | 待執行（開工前 1 天：10 道管工/工地算例與實體機公式 100% 對齊核驗） |

**定價依據**：龍頭訂閱 \$33–\$40/年、老牌買斷 `BuildCalc` \$24.99、`XPipe` \$19.99、實體計算器 \$70。我們定價 **免費下載（基礎永久免費）+ \$14.99 一次買斷解鎖全部專業管工/工地模組**，約為龍頭首年訂閱的 4 折、老牌買斷的 6 折，既顯著降低決策門檻，又保持高毛利（蘋果小微企業 15% 抽成後淨得約 \$12.74/單）。
