# 獨立審計（新 agent）— 2026-11-28，commit `0130e93`

用戶要求「改完用新 agent 審計」。審計 agent 沒看過 Claude 的推理，只讀代碼和文件、自己寫腳本驗證，工作目錄在 `/tmp` 的副本，倉庫沒有被它改動。下表是它的發現和處理結果（處理提交見本文件所在提交）。

## 發現與處理

| # | 級別 | 發現 | 處理 |
|---|---|---|---|
| P0-1 | P0 | `prepare_assets.sh` 用 `pnpm@9`，但 `pnpm-workspace.yaml` 的 `allowBuilds` 是 pnpm 10.26 以上才有的設定，CI 很可能裝不起來；也缺 README 寫的 `--ignore-scripts` | **已修**：改為 `npx --yes pnpm@10.28.0 install --frozen-lockfile --ignore-scripts`，和 README、本機版本一致 |
| P1-1 | P1 | 設定裡「關卡測試（獨立沙盒）」在 App 裡會打開 404 頁，又關掉了返回手勢，只能強制關 App；沙盒有無限測試道具，不該上架 | **已修**：殼載入 `index.html?shell=app`；`examples/play.js` 看到這個參數就不顯示沙盒按鈕，也隱藏頁尾的沙盒連結（C-17） |
| P1-2 | P1 | 部署目標 iOS 15.0，但打包後的 JS 用到 class static block（Safari 16.4 起才支援），舊系統會整片空白 | **已修**：`IPHONEOS_DEPLOYMENT_TARGET = 16.4`（三個設定） |
| P1-3 | P1 | 沒處理 WKWebView 內容進程被系統殺掉，回前台會變白 | **已修**：`NavigationDelegate.onWebResourceError` 收到 `webContentProcessTerminated` 就重新載入 |
| P1-4 | P1 | TestFlight 拿到的是一份沒人在瀏覽器跑過的新打包檔（這台機器無法重建） | **部分處理**：`prepare_assets.sh` 在 CI 重建後先跑 `node --test test/*.test.js`，有一項失敗就停止出包。瀏覽器冒煙測試仍沒做，TestFlight 版就是第一次在真環境跑，要靠真機試玩 |
| P2 | P2 | `winrate-neighborhood-5.json` 第 11–20 關的數字是調整中途留下的 | **已修**：重跑 |
| P2 | P2 | `src/stage-tuning.js` 註解說有「件數」欄位，其實沒有；校驗只看件數和排列，同件數的內容改動檢查不到 | **已修註解**，並寫明關卡檔改動後要重跑調關；內容雜湊校驗未做 |
| P2 | P2 | 勝率比較用的是調關器自己對著調的同一個模擬玩家、同一串亂數，不是獨立量測 | **已在 `LEVEL-TUNING-20261128.md` 註明**，並附審計 agent 用三個沒參與調關的玩家量到的結果 |
| P2 | P2 | `mirror.mjs` 一被 import 就寫 probe 檔，並行跑時會讀到寫一半的檔 | **已修**：先寫暫存檔再改名 |
| P2 | P2 | 回前台重新綁定伺服器沒有 try/catch；固定埠被占用時會停在啟動頁 | **已修**：最多重試 5 次；仍失敗就顯示「無法啟動，請重開」。改用自訂 scheme 是長期做法，未做 |
| P2 | P2 | 長按會跳系統選單、雙指可以縮放整頁 | **已修**：殼在頁面載入後注入 `-webkit-touch-callout:none`、`user-select:none`，並把 viewport 設成不可縮放 |
| P2 | P2 | 沒有提交 `pubspec.lock` | **未修**：這台機器沒有 Flutter，無法產生；CI 會解析版本。第一次出包成功後應把 lock 檔加回倉庫 |
| P2 | P2 | 商店頁「購買暫未開放」、震動設定在 WKWebView 裡不起作用，送審可能被當成功能未完成（指南 2.1） | **未修**：屬於 CR-17（原生 StoreKit、觸覺），TestFlight 內測不受影響，正式送審前要做 |
| P2 | P2 | `presentation/american-v1/manifest.json` 含開發者本機路徑 `/Users/…/.codex/…`，會被打進 App | **轉 Codex**（美術資料檔） |
| P2 | P2 | SafeArea 留白是米色，遊戲頂部是深綠，上下各有一條色帶 | **轉 Codex**（視覺） |
| P2 | P2 | 文件數字小出入：「容易 100／難 9」重算是 101／11（41、91 剛好卡在 5 個百分點的門檻）；81–100 段 0.41 重算是 0.40；資料檔是 95,694 bytes 不是 97 KB | 已在 `LEVEL-TUNING-20261128.md` 更正 |

## 審計 agent 確認正確的部分

- `verify-tuned-stages.mjs` 重跑：160/160 通關，輸出和倉庫裡的檔逐位元組相同。測試 94/94。
- 它另寫腳本，走遊戲實際的載入路徑（`readCampaignStage` → `balanceStage` → `applyAmericanArt` → `SortingSession`）重放 140 份解，全部通關，每一步都是有效點擊。
- 透過 `Playthrough` 跑第 21、36、117、119、160 關，中途存檔再讀回，都能完成並結算。
- `neighborhood-4` 和 `neighborhood-5` 逐關比較：物品（含美術換算後的座標）、需求、評分、房間、外形全部相同，只差疊放順序；第 1–20 關完全相同。
- 版本不會混用：進行中的局綁定自己的版本，存檔有內容雜湊校驗；成就、相冊、活動不依賴物品索引。
- 沒有湊不齊的需求，也沒有需求物品被永遠壓在誘餌下面。
- iOS 殼：複製 641 個檔、88 MB；用模仿 Dart 伺服器的 Chrome 測試，首頁、各分頁、商店、第 1 關都能載入，18 個請求全部 200，MIME 正確；19 個圖示都沒有透明度；Info.plist 設定正確；Dart 的 API 用法沒發現錯誤。

## 無法驗證

pnpm 在 CI 的實際執行、Flutter／Xcode 編譯簽名、WKWebView 真機行為（localStorage 7 天清除規則、埠被回收）、新打包檔在瀏覽器的實際表現、真人難度。
