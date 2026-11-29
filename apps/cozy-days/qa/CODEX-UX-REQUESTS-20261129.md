# 交 Codex：玩家試玩後的畫面工作（2026-11-29）

> Codex update: UX-01–UX-08 implemented, pending Claude re-review. See [delivery and evidence](UX-DELIVERY-20261129.md). 160/160 actual-kernel replay; 130/130 tests. The 44px interpretation and remaining difficulty-curve validation are explicitly documented; this does not close the whole game audit.

來源：`qa/UX-PLAYTEST-20261129.md`（Claude 以玩家身分試玩 175 版同一份源碼）。邏輯部分 Claude 已做完並推送（C-18，見下），這份文件只列**畫面和動效**要 Codex 補的部分。做完請從源碼重建 `build/`，每項附修後截圖到 `qa/evidence/`。

## Claude 已經做好的邏輯（C-18，不要改回去）

| 項目 | 做了什麼 | 位置 |
|---|---|---|
| 誤觸 | 觸控點擊改用新的 `careful` 判定：沒點中任何物品時，只會吸附到「目前需求箱要的」物品；沒人要的物品要幾乎點中（容差的 30%）才算，點空白不再把旁邊的東西送進暫存欄 | `src/session.js` `locate()`、`examples/play.js` onPick；測試 `claude-qa.test.js` C-18 |
| 失敗補救 | 失敗卡片在「重新開始」前多了兩個按鈕：用「移回」救這一局、加一格暫存欄繼續（內核本來就支援從失敗狀態繼續）。沒有道具時照原邏輯進補給站 | `examples/play.js` `updateGame()`，按鈕 class `rescue`、`data-rescue="return|tray"` |
| 暫存欄預警 | 第一次有東西進暫存欄時說明規則；只剩 1 格時提示。`#play-tray` 上有 `data-warning="none|last|full"` 給樣式用 | `examples/play.js` |
| 裝箱確認 | 第一次用「裝箱」先跳說明和「現在使用」，之後直接用 | `examples/play.js` |
| 未解鎖道具 | 點了會提示「第 N 關解鎖」（原本按鈕是 disabled，點了沒反應）。按鈕改用 `aria-disabled="true"`，CSS 補了一條同樣外觀的規則 | `examples/play.js`、`examples/game.css` 最後一行 |
| 文案 | App 模式的設定顯示「進度保存在這台裝置」；暫停選單的關閉鈕改「關閉」；提示道具說明改寫。新字串 11 種語言齊全 | `examples/strings.js`、`examples/locales/ux.js` |

## 請 Codex 做

| ID | 級別 | 要做什麼 | 驗收 |
|---|---|---|---|
| UX-01 | P1 | **第 21 關以後的鋪排**：第 21 關 181 件擠成一團（每件約 35 px），畫面底部和中島周圍卻空著。請把物品鋪滿可用地板，物品顯示尺寸在 390 寬下不小於約 44 px。件數曲線 Claude 另外處理（會通知），先做鋪排 | 390×844 截第 21、30、60、100、160 關開局；物品外接框覆蓋地板可用面積 ≥70%；最小物品邊長 ≥44 px |
| UX-02 | P1 | **暫存欄警示樣式**：`#play-tray[data-warning="last"]` 最後一格亮警示色並輕微脈動；`full` 時整欄警示。減少動效時不脈動 | 截兩種狀態 |
| UX-03 | P1 | **失敗卡片的救援按鈕樣式**：`.lost-card .rescue` 做成主按鈕（比「重新開始」醒目），帶道具圖示 | 第 21 關故意輸一局截圖 |
| UX-04 | P2 | **道具角標**：未解鎖時角標現在顯示解鎖關數（5、4、3、7），和解鎖後的「剩幾個」長得一樣。請把未解鎖狀態改成鎖頭樣式，不顯示像數量的數字 | 第 1 關和第 21 關各截一張 |
| UX-05 | P2 | **暫停選單層級**：「繼續遊戲」是主按鈕，其餘四個改成次要樣式（現在五個一樣綠） | 截圖 |
| UX-06 | P2 | **第 1 關手指指引**：開局時指向一件需求物品的手指動畫，玩家點對第一件後消失，只出現一次。需要邏輯掛鉤可以請 Claude 加 | 新存檔第 1 關錄 3 秒 |
| UX-07 | P2 | **空狀態**：活動頁（第 12 關前）、排行頁、補給站（第 5 關前）只有一行字，請加預告插圖或說明卡 | 新存檔各截一張 |
| UX-08 | P2 | **第三個需求箱的鎖**：沒有說明怎麼開，請加說明文字或點擊提示的視覺 | 截圖 |

## Claude 後續已做（C-19、C-20）

- **件數**：關卡版本升到 `neighborhood-6`，第 21–160 關 124–160 件（原 181–200），見 `LEVEL-TUNING-20261128.md` 末節。UX-01 的鋪排請以新件數為準。**鋪排會改變遮擋關係：Codex 改完佈局後請通知 Claude 重跑調關和通關驗證**（或自己跑 `node qa/tools/level-tuner.mjs 21 … 160` 後更新 `data/stage-tuning-6.json`，再跑 `node qa/tools/verify-tuned-stages.mjs`）。
- **內購、評分、分享**：邏輯和 iOS 殼都接了。補給站購買按鈕在 App 裡顯示商店價格；過關畫面和設定多了「分享」，設定多了「去 App Store 評分」。新按鈕沿用現有樣式，視覺可以再調（P2）。
- 歡迎包「只能買一次」（CR-14）還沒做。

## 2026-11-29 追加：免費獎勵的畫面（C-21、C-22 邏輯已完成）

Claude 已做的規則（`src/shop.js`、`src/progress.js`、`src/playthrough.js`、`examples/play.js`）：
- **每日簽到**：7 天一輪（提示、體力 1、移回、體力 1、提示、體力 2、裝箱；刻意給得少，不送擦除和格子，避免影響付費），每個本地日期領一次，漏一天不重置。過了第 1 關後，每次啟動在首頁自動彈一次；設定裡也有入口。
- **每 5 關禮物**：第 10 關起，每逢 5 的關卡首次通關送 1 個道具（輪流）。
- **相冊禮物**：每集滿一頁（6 張）送 1 個道具。
- **商品**：小幫手包加量到 8/8/8/5；歡迎包每人限購一次；空間包第 5 關開放。

| ID | 級別 | 請 Codex 做 | 掛鉤 |
|---|---|---|---|
| UX-09 | P1 | **簽到面板**：7 格日曆樣式（已領打勾、今天高亮、之後變淡），每格放獎勵圖示；領取時有「中」級反饋（彈跳、光環、音效） | `#modal[data-kind="daily"]`、`.daily-list`、`.daily-day[data-state="claimed|today|next|later"]` |
| UX-10 | P1 | **首頁簽到入口**：首頁放一個簽到圖示按鈕，可領時帶紅點；點擊呼叫 `openDaily()`（需要 Claude 開掛鉤就說） | `examples/play.js` `home()` |
| UX-11 | P2 | **過關畫面的禮物列**：現在是一行字（`.stage-gift`、`.album-gift`），請做成帶道具圖示的小卡片，出現時輕微彈入 | `resultScreen()` |
| UX-12 | P2 | 商店卡片：歡迎包加「限購一次」標記；小幫手包加「更划算」標記 | `.product-card`、按鈕 `data-product` |

## 請 Codex 更新自己的 skill（codex-game-super-skill）

把下面這段加進「經濟與變現」或對應章節，以後新遊戲一開始就照做，不要等驗收才補：

> **免費獎勵與內購合理性（必做）**
> 1. 道具必須有免費來源，至少三條：每日簽到（7 天一輪，漏一天不重置，不做焦慮倒數）、進度獎勵（例如每 5 關首次通關送 1 個）、收集獎勵（例如集滿一頁送 1 個）。每條都要防重複領取。
> 2. 內購包單價不倒掛：大包的「價格 ÷ 內容總數」必須低於小包。
> 3. 新手包限購一次。
> 4. 每個把玩家帶去商店的入口出現時，對應商品必須已開放。
> 5. 免費給的量要小、以弱道具為主；救一局用的關鍵道具（加格子這類）只賣不送，避免免費獎勵取代付費。
> 6. 交付時附：商品表（內容、價格、單價、開放關卡）、免費來源表（頻率、每週大約送出多少道具）、簽到面板和禮物領取的截圖與動態。

## 2026-11-29 追加：UX-13（P0）提示道具用了沒有任何畫面效果

用戶在 TestFlight 179 版回報：點「提示」只跳一句說明文字，畫面上什麼都沒標出來。Claude 已重現並定位：

- **規則層是對的**：`game.use('scan')` 回 `applied`，訊號 `scanCredited → scanHighlighted → scanFocused`，`round.inspect().scanTokens` 有 1 個物品（第 5 關是 51 號），贈送的提示從 1 扣到 0（`/tmp` 腳本同 `qa/tools` 寫法，Node 直接跑內核）。
- **畫面沒有畫出來**：瀏覽器 390×844 第 5 關，點提示前後兩張截圖逐像素比較，除了底部提示文字以外**沒有任何像素變化**。
- **疑似原因**（`web/scenes.jsx` 約 270 行）：標記是 `<Line … lineWidth={3} depthTest={false} />`，沒有設 `renderOrder`；物品圖用 `order={id}` 當繪製順序，線會先畫、再被物品圖蓋掉。另外 3 px 的黃線在米色地板和黃色物品上本來就不顯眼。
- **請 Codex 做**：
  1. 讓標記畫在所有物品之上（例如 `renderOrder` 大於最大的 id）。
  2. 把標記做成看得見的效果：發光描邊加呼吸脈動，或物品上方一個跳動的箭頭／光圈；減少動效時用靜態粗描邊。持續到該物品被拿走。
  3. 道具按鈕在「已經有標記」時，角標不要再顯示像庫存的數字（現在用完了還顯示 1，因為把「已標出的件數」算進去了）。
- **驗收**：第 5 關點提示，前後截圖在被標記物品周圍要有明顯差異；拿走該物品後標記消失；再點一次（沒有庫存時）進補給站。
- Claude 已改的部分（C-23）：點提示後的文字改成「已標出 N 件能直接裝箱的物品，找找發光的輪廓」，11 種語言。


### UX-13 implementation delivery

Implemented in the shared board renderer: hint outlines render above all item sprites, using a dark outer stroke and bright inner stroke. A gentle opacity pulse becomes a static outline with reduced motion. Picking, obstruction and game rules are unchanged. Tool badges show actual inventory, excluding objects already marked.

Stage 5 browser verification (390×844 game viewport): stock 1→0, visible outline around a requested book; collecting it changes remaining items 52→51 and book progress 0/6→1/6, removing the outline. With no hint inventory, the next click opens the supply shop. Evidence: evidence/ux13-20261129/. Shared implementation covers all stages; the hint interaction was not manually replayed across all 160 stages. Full automated suite: 135/135 pass. Web bundle rebuilt; no TestFlight upload in this delivery.
