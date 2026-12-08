# STORE-BRIEF 2026-12-08：Spin Mower: Blade Clash 的 taptap.io 商店素材（交 Codex 做）

- **對應：** taptap.io 遊戲 34301938，版本 V-20261204。這個版本已被拒 3 次（12-04 04:03、12-04 20:36、12-05 23:23）。
- **分工：**
  - Codex 做全部圖片與視頻。
  - Claude 核對成品並上傳。
  - 依據：`.claude/skills/claude-codex-test` 九之一 1之二「商店素材由 Codex 做」。

## 被拒原因（後台原文）

> All visual materials such as images and videos must be clear with no obvious blurring, stretching, compression, black edges, white edges, etc. Visual materials cannot be made up of overly simple patterns such as solid colors and gradients.

## 現有素材的問題（Claude 檢查，2026-12-08）

| 位置 | 現狀 | 問題 |
|---|---|---|
| 截圖 1、2 | 1566×881、1570×883 | 從大圖裁出再放大，邊緣糊，尺寸也不是標準 16:9 |
| 截圖 3～4 | 1920×1080 | 泛光太強，畫面發白；縮圖幾乎看不清遊戲 |
| 詳情頁／論壇頁頂部圖、推廣圖 | 待確認 | 舊版是 Claude 自己拼的漸層底加 logo，正好違反「純色、漸層、簡單圖案」 |
| 圖標 | 512×512 | 帶美國國旗配色的帽子；國際版可以保留，但不要自己切圓角 |

## 要交的東西

成品放 `apps/liberty-mower/store-tapio/`，檔名照下表。

| 檔名 | 後台位置 | 規格 | 要求 |
|---|---|---|---|
| `icon-512.png` | 基礎信息：圖標 | 512×512 PNG，滿版方圖 | 不切圓角；不用白、黑、透明底；主角加割草機，縮到 48 px 還認得出 |
| `top-1920x1080.jpg` | 推廣資料：詳情頁／論壇頁頂部圖 | 1920×1080，≤20 MB | 主角或核心場景的完整插畫，畫面上只有遊戲名或 logo「Spin Mower: Blade Clash」。不放其他文字，不用純色或漸層當底，不放圖標 |
| `promo-1920x1080.jpg` | 推廣資料：推廣圖 | 1920×1080 | 遊戲卡片和首頁智能推薦用，要求同上，可以和頂部圖換一個構圖 |
| `shot-1.jpg`～`shot-5.jpg` | 推廣資料：截圖 | **1920×1080 原生擷取**，至少 3 張，建議 5 張 | 真實遊戲畫面，不裁切後放大、不拉伸、不留黑邊白邊。把泛光、粒子亮度壓到看得清主角和刀片。英文介面。前兩張放最有代表性的戰鬥：刀片圈、首領 |
| `gameplay.mp4` | 視頻 | 1920×1080，H.264，30 到 60 秒 | 實機錄屏，遊戲佔滿畫面，前 5 秒就進戰鬥；不加片頭、字幕、浮層；畫質清楚、不糊 |

**後台有 7 個語言分頁**（英、繁中、日、韓、西、法、德）：
- 圖片可以共用一套。
- logo 一律用英文名，各語言統一，不要逐語言翻譯成不同名字。

## 驗收方法（Claude 收到成品後逐條做，不過就退回）

1. 每張用 100% 原尺寸打開看：沒有糊、拉伸、壓縮塊、黑白邊。用腳本量尺寸：截圖每張都是 1920×1080，圖標 512×512。
2. 頂部圖和推廣圖：除了遊戲名或 logo 以外沒有任何文字；背景不是純色或漸層。
3. 截圖縮到 320 px 寬，還看得出主角、刀片和敵人。
4. 和 taptap.io 同品類頭部遊戲的詳情頁頂部圖並排，存 `qa/evidence/tapio-store-vs-top-<日期>.jpg`；看得出差一截就不上傳。

## 可用的原始素材

- 遊戲網頁版（英文）可以直接開 `apps/liberty-mower/index.html` 擷取，語言用 `localStorage.spin_lang='en'`。
- `tools/taptap/store_shots.py` 的擷取方式可以參考：假時鐘逐幀、無頭 Chrome 加 swiftshader。它是給國服中文包用的，國際版要改成英文、要用完整畫質（`fx` 不用 lite）。
