# STORE-BRIEF 2026-12-08：Lantern Bay: Solitaire 的 taptap.io 商店素材（交 Codex 做）

- **對應：** taptap.io 遊戲 34302933，版本 V-20261204，已被拒。
- **分工：**
  - Codex 做全部圖片與視頻。
  - Claude 核對成品並上傳。
  - 依據：`.claude/skills/claude-codex-test` 九之一 1之二。

## 被拒原因（後台原文）

> All visual materials such as images and videos must be clear with no obvious blurring, stretching, compression, black edges, white edges, etc. Visual materials cannot be made up of overly simple patterns such as solid colors and gradients.

## 要優先排查的地方

- **圖標：** 現在那張圖標的主體帶圓角，四周露出底色，很可能被判成「白邊」。要改成滿版方圖，不切圓角，畫面鋪到四邊。
- **截圖：** 現有截圖是 402×874 @3x 的 CI 截圖，其中有些是英文 UI 畫在大面積純色背景上。要確認沒有黑邊、白邊，沒有被拉伸到別的比例，也沒有大塊純色底。
- **頂部圖和推廣圖：** 不能是「漸層底＋標題」這種簡單構圖。

## 要交的東西

遊戲是**豎屏**。成品放 `apps/lantern-bay/store-tapio/`。

| 檔名 | 後台位置 | 規格 | 要求 |
|---|---|---|---|
| `icon-512.png` | 基礎信息：圖標 | 512×512 PNG，滿版方圖 | 不切圓角，四邊沒有留白；不用白、黑、透明底；燈塔加紙牌的主視覺，縮到 48 px 還認得出 |
| `top-1920x1080.jpg` | 推廣資料：詳情頁／論壇頁頂部圖 | 1920×1080，≤20 MB | 港灣、燈塔場景的完整插畫，畫面上只有遊戲名或 logo「Lantern Bay: Solitaire」，沒有其他文字；不用純色或漸層當底，不放圖標 |
| `promo-1920x1080.jpg` | 推廣資料：推廣圖 | 1920×1080 | 要求同上，換一個構圖 |
| `shot-1.jpg`～`shot-5.jpg` | 推廣資料：截圖 | **1080×1920 原生擷取（9:16）**，至少 3 張，建議 5 張 | 真實遊戲畫面：牌局、港灣建設、航線。不裁切後放大、不拉伸、不留黑邊白邊。英文介面。第一張放牌局 |
| `gameplay.mp4` | 視頻 | 1080×1920，H.264，30 到 60 秒 | 實機錄屏，遊戲佔滿畫面，前 5 秒進牌局；不加片頭、字幕、浮層 |

**後台有多個語言分頁：**
- 圖片可以共用一套。
- logo 一律用英文名。

## 驗收方法（Claude 收到成品後逐條做，不過就退回）

1. 每張用 100% 原尺寸打開看：沒有糊、拉伸、壓縮塊、黑白邊。用腳本量尺寸。
2. 圖標四邊沒有底色露出。
3. 頂部圖和推廣圖：除了遊戲名或 logo 以外沒有任何文字；背景不是純色或漸層。
4. 和 taptap.io 同品類頭部遊戲（接龍、紙牌類）的頂部圖並排，存 `qa/evidence/tapio-store-vs-top-<日期>.jpg`；看得出差一截就不上傳。

## 可用的原始素材

- 擷取方式可以參考 `qa/claude_tools/taptap_store_shots.mjs`：用存檔造出要拍的狀態。現在是 402×874 @3x，要改成正好 1080×1920 輸出，不要再縮放。
- 也可以參考 `feature/lantern-bay-tapio` 分支的 `lantern-bay-tapio-media.yml`（各語言截圖和英文玩法視頻）。
