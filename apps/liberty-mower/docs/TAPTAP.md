# 暴走割草机 — TapTap 國內 H5 小遊戲版

個人開發者、無版號 → 不能內購，只用激勵視頻變現；形態是 H5 小遊戲 + 小遊戲備案。規則來源：`codex-handoff-test` skill 九之一。

## 怎麼出包

```
cd apps/liberty-mower
ESBUILD=… ACORN=… SPIN_TAPTAP_PORTRAIT_UNIT=<豎屏推廣位> SPIN_TAPTAP_LANDSCAPE_UNIT=<橫屏推廣位> python3 tools/build_taptap.py V1.0.2
```

- 產物：`dist/taptap-h5/spin-mower/`（index.html、game.js、c-*.js）和 `dist/spin-mower-taptap-h5-V1.0.2.zip`（解壓只有 `spin-mower/` 一個資料夾，路徑全 ASCII）。
- 每次上傳換版本號；設定頁底部顯示「版本 V1.0.x」，真機先看這行確認是新包。
- CI：`.github/workflows/build-mower-taptap.yml`（推 `claude/spin-mower-taptap` 或手動觸發）。產物 `spin-mower-taptap-h5-<版本>` 下載下來就是上傳包。廣告位 ID 放 repo 變數 `SPIN_TAPTAP_PORTRAIT_UNIT`、`SPIN_TAPTAP_LANDSCAPE_UNIT`；兩個都空 = 所有「看視頻」按鈕自動隱藏，可以先送審。

## 和 iOS／網頁版的差別（只在 TapTap 包裡）

| 項目 | 做法 |
|---|---|
| 平台層 | `src/platform/host.js`（網頁/iOS，空）在出包時被 esbuild 插件換成 `host-taptap.js`；ui.js 的 App Store 代碼包在 `__TAP__` 裡，TapTap 包整段移除。網頁/iOS 的 index.html 重建後逐位元組不變（CI 會檢查）。 |
| 去掉的 | StoreKit 內購、「特惠」「金幣」付費分頁、恢復購買、系統評分、App Store 字樣；出包腳本掃描，帶了就失敗。用金幣買的道具、車型、塗裝、「升級寶刀」卡保留（寶刀卡移到「道具」頁頂）。 |
| 激勵視頻 | `tap.createRewardedVideoAd`，每個廣告位一個實例；只有 `onClose` 回 `isEnded` 才發獎；180 秒超時；判上限 + 憑據 + 發獎同一次存檔。點位見下表。 |
| 免費來源 | 簽到改 TapTap 週表（多了經驗書 ×4、技能書 ×1、復活卡 +1）；每領一次任務多給經驗書 1 本（首領任務再加技能書 1 本）。 |
| 存檔 | `tap.setStorageSync` 為準、localStorage 為鏡像；寫完讀回比對，失敗重試一次，再失敗記「待補寫」下次啟動補；單鍵 ≤900 KB，超過自動分塊；多存檔位都在同一份存檔裡一起搬。 |
| 畫質 | 首次預設低檔 `html[data-tier=lite]`：不畫陰影、不跑後期、像素比 ≤1.5。設定「特效」切全開後下次開遊戲生效。 |
| 啟動 | ES2017 經典腳本：頁首內嵌 boot，game.js 動態載入 c-*.js（Three.js 與特效，約 1 MB）。移除 Rapier WASM 與裝飾碎塊物理，保留粒子、戰鬥與碰撞。模型按需建立，首屏不再編譯整個場景。 |
| 載入與診斷 | 進度按兩個檔案大小計算，首頁和 3D 就緒且「開始割草」可點才到 100%。15 秒仍未就緒會顯示診斷，3D 腳本請求 20 秒逾時。啟動失敗可點按鈕重看詳情或重新載入。設定底部連點 5 次「版本 V1.0.2」可看本次啟動時間、分包大小、已建模型數、畫質、像素比、WebGL、裝置與 Tap 存檔同步狀態。 |
| 語言 | 預設簡體中文，其他 8 種保留。美國國慶題材改「夏夜」：國慶煙火→夏夜煙火、星條刃→流星刃、星條巨像→流星巨像、自由之刃→疾風之刃…（每種語言都改）；美國國旗換成黑白格賽車旗。 |
| 膠囊 | 豎屏：所有頂欄移到膠囊下面；橫屏：首頁頂欄、頁面標題列、局內右上角那排往左讓開膠囊。 |

### 激勵視頻點位（`src/platform/tap-rewards.js`）

| 點位 | 在哪 | 給什麼 | 每日上限 |
|---|---|---|---|
| revive | 倒下時「看視頻復活」，每局 1 次，不用復活卡 | 原地復活 | 3 |
| double | 結算「看視頻 金幣翻倍」，每次結算 1 次 | 這局入帳的金幣再給一次 | 5 |
| coins | 商店「免費」頁 | 1,500 + 400 × 最遠關（最多算 40 關） | 6 |
| xbooks | 商店「免費」頁 | 經驗書 ×2 | 3 |
| books | 商店「免費」頁 | 技能書 ×1 | 2 |
| card | 商店「免費」頁 | 復活卡 ×1 | 2 |

## 後台要做的事（用戶）

TapTap 開發者後台（星嶼遊戲）和 Dirichlet 媒體平台，按順序：

1. 實名認證、收款資料（已完成就跳過）。
2. TapTap 後台新建遊戲「暴走割草机」（已有遊戲，準備上線；聯網／內購／代理發行／AI 生成都選「否」）。
3. 激勵計劃：這款新遊戲要再簽一次。
4. 小遊戲備案：上傳 H5 包後，「小遊戲備案」選這個包體提交（不占首發額度，可以和版本審核並行）。
5. 遊戲上線後，Dirichlet 新建媒體（小遊戲 / Tap 小遊戲，媒體資質選「暴走割草机」）→ 建**兩個**激勵視頻推廣位：豎屏一個、橫屏一個（先建「測試」），把 ID 填進 repo 變數 `SPIN_TAPTAP_PORTRAIT_UNIT` / `SPIN_TAPTAP_LANDSCAPE_UNIT`，重新出包。
6. 手機加進 Dirichlet「測試工具」→ 真機看一次視頻 → 錄屏截圖 → 推廣位轉「正式」送審。

上傳 H5 包時「屏幕適配方式」要對應橫豎屏都支援（看後台當時的選項）。
