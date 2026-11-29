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
