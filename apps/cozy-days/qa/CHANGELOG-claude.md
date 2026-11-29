# CHANGELOG（Claude 的每一項改動）

分支：`claude/cozy-days-qa`（從 `codex/cozy-days-web` @ `ba26dc1` 切出）。Codex 請先合併這個分支再動手，避免衝突。

| # | 提交 | 改了什麼 | 為什麼 | 證據 | 回歸測試 |
|---|---|---|---|---|---|
| C-01 | `99bd0ab` | 新增 `.claude/skills/claude-codex-test/SKILL.md` | 用戶要求的 Claude 接手驗收 skill | — | — |
| C-02 | `3884773` | `src/progress.js` `#projectPower`：恢復起點晚於現在時，夾到現在並寫回記錄 | AUD-01：時鐘回撥後體力凍住最多 24 小時 | 修前：`qa/evidence/kernel-cases.json` 首輪 TC-CHEAT-01 refillIn 37800 秒、TC-CHEAT-02 refillIn 88200 秒；修後兩項都是 1800 秒 | `test/claude-qa.test.js`（2 項，修前失敗、修後通過）；全部測試 58/58 通過 |
| C-03 | `c204268` | `examples/play.js` 開機：存檔解析或驗證失敗時，把原存檔另存到 `sorting-playthrough-v1-damaged-<時間>`，從新存檔開始並彈出提示；`examples/strings.js` 新增 `saveRecovered`（三語） | AUD-02：壞檔讓玩家永遠進不了遊戲 | 修前：`qa/evidence/m-corrupt-save-boot.jpg`；修後：`qa/evidence/fix-corrupt-save-recovered.jpg`；`qa/tools/verify-fixes.mjs` 輸出 play=true、備份鍵存在、可進入關卡 | 瀏覽器腳本 `qa/tools/verify-fixes.mjs` |
| C-04 | `c204268` | `examples/play.js`：首次啟動按 `navigator.languages` 選 zh-TW／zh-CN／en，不支援的語言用英文（原本固定 zh-CN） | AUD-03 | 修前：`qa/evidence/m-home-first-launch.jpg`（en-US 瀏覽器顯示中文）；修後：`qa/evidence/fix-first-launch-en.jpg`；`verify-fixes.mjs` 輸出 en-US→en、zh-TW→zh-TW、zh-CN→zh-CN、ar-SA→en | 同上 |
| C-05 | `c204268` | `build/game-SWW4RGOU.js`：手動套上 C-03、C-04 的同等邏輯 | 這個環境不能安裝依賴，無法跑 `pnpm run build`；手改是為了能在瀏覽器實測 | 同 C-03、C-04 | **Codex 請重跑 `pnpm run build`**，會從源碼重新產生並覆蓋這個手改版本 |
| C-07 | `9416991` | `src/progress.js` completeRound：bonus 類入場（正常闖關）每次勝利都返還入場體力，不再只限首通或星級提升；`build/` 手改同一處 | AUD-05、用戶決定（每次贏都返還） | 修前：`kernel-cases.json` TC-ECO-03（重玩三星關卡勝利不返還） | `test/claude-qa.test.js` AUD-05 兩項（修前失敗 1 項）；全部測試 60/60 |
| C-08 | 本次提交 | `examples/play.js` 每幀的 `frame()` 包上 try/catch/finally：出錯時記錄到主控台、提示玩家一次，下一幀照常排程；`strings.js` 新增 `frameError`（三語）；`build/` 手改同一處 | 原本任何一幀拋錯都會讓遊戲永久凍住（完工清單第 4 道「單幀出錯不凍住」） | 修前：`r-frame-error-before.jpg`（注入錯誤後計時停在 2 秒）；修後：`r-frame-error-after.jpg`（計時走到 7 秒、出提示），`remaining-browser.json` LIFE-06 | 瀏覽器腳本 `qa/tools/remaining-browser.mjs` |
| C-09 | 本次提交 | `examples/play.js` 建立存檔時傳入玩家的時區（`Intl.DateTimeFormat().resolvedOptions().timeZone`）；`build/` 手改同一處 | 原本新存檔一律用 `Asia/Shanghai`，美國和中東玩家的每日競速、週聯賽會在錯的時間重置 | 修前／修後：`verify-zone.json`（洛杉磯、利雅得：修前都是 Asia/Shanghai，修後是本地時區） | `qa/tools/verify-zone.mjs`；已存在的舊存檔保持原時區 |
| C-10 | 本次提交 | 自審修正（`qa/SELF-AUDIT-claude.md`）：① 開機只把解析或驗證錯誤當壞檔，下載失敗時保留存檔並顯示新的 `loadError` 畫面和重新載入按鈕；備份改成單一鍵 `sorting-playthrough-v1-damaged` 並加錯誤保護 ② 勝利返還只退入場的 1 點，超出部分只在首通或升星時給 ③ 每幀錯誤只記前 5 條 ④ 無效語言值回退到系統語言；`build/` 同步手改 | C-03、C-07 有缺陷，C-04、C-08 小修 | `verify-audit-fixes.json`、`audit-offline-boot.jpg` | `test/claude-qa.test.js` 新增 2 項；全部 62/62 |
| C-06 | `2cba9f8` | 新增 `qa/` 全部文件、`qa/tools/` 驗收腳本、`qa/evidence/` 證據 | 驗收記錄 | — | — |

**注意**：C-02 只改了 `src/progress.js`，網頁版要等 Codex 重新構建後才會生效。目前的 `build/` 手改了 C-03、C-04、C-07、C-08、C-09、C-10。

## 怎麼重現

```sh
cd apps/cozy-days
node --test                                            # 58 項
node qa/tools/kernel-cases.mjs --seeds 3 --random 5 > /tmp/k.json   # 約 10 分鐘
node qa/tools/solver.mjs 21 30 60 --beam 6 --branch 10
python3 -m http.server 18771 --bind 127.0.0.1 &
node qa/tools/browser-check.mjs     # 需要 Playwright 和 Chrome
node qa/tools/browser-check-2.mjs
node qa/tools/verify-fixes.mjs
node qa/tools/record-motion.mjs [--reduced]
```

## 2026-11-28 第二輪（Codex `9c59244` 之後）

| 編號 | 提交 | 改了什麼 | 證據 |
|---|---|---|---|
| C-11 | 本提交 | 首版不接廣告：`src/progress.js` `toolDecision` 道具用完回傳 `'shop'`（原 `'ad'`）；`examples/strings.js` `noCredit` 三語去掉「廣告」；TC-MON-05 改判；`build/` **未手改**，請 Codex 重建 | `test/claude-qa.test.js` C-11 ×2；`qa/tools/no-ads-scan.mjs` → `qa/evidence/no-ads-scan.json`、`no-ads-runtime.jpg` |
| — | — | C-03／C-10 的壞檔判斷由 Codex 的 `src/save-recovery.js`（`InvalidSaveError`）取代，Claude 接受 | `CODEX-MERGE-20261128.md`、`CLAUDE-REPLY-20261128.md` |
| C-12 | `6e6706f` | `src/progress.js`：讀體力不再改玩家記錄；時鐘回撥由 `#saveClockRepair()` 排隊寫入（Codex 對 C-02 的意見） | `test/claude-qa.test.js` C-12 ×2（修前 2 項失敗、修後通過） |
| C-13 | `6e6706f` | `examples/play.js`：連續 30 幀出錯就停止計時、保存、跳出重新載入對話框；`scheduleFrame()` 防止迴圈重複排程（Codex 對 C-08 的意見）；需要 Codex 重建後由 Claude 在瀏覽器驗 | 語法檢查；瀏覽器驗證待重建 |
| — | 本提交 | AUD-04／CR-01 更正：`qa/tools/solver2.mjs` 重跑 160 關，96 可解、25 證明無解、39 未定 | `qa/evidence/solver2-summary.json` |
| C-14 | 本提交 | `examples/feedback.js`：`cleanupFeedback()` 只有真的震動過才呼叫 `navigator.vibrate(0)`；震動預設關閉時不再碰震動 API（Chrome 會報 Blocked call） | `test/feedback-settings.test.js` 新增一項（修前失敗、修後通過）；需要 Codex 重建 |
| C-15 | 本提交 | 關卡內容版本 `neighborhood-5`：第 21–160 關疊放順序按難度曲線重排（`src/stage-tuning.js`、`data/stage-tuning.json`、`src/campaign.js`）；第 1–20 關不變；舊存檔繼續原版本 | `qa/LEVEL-TUNING-20261128.md`；`test/stage-tuning.test.js`；`qa/tools/verify-tuned-stages.mjs` 160/160 |
| C-16 | 本提交 | 新增 iOS 殼 `apps/cozy-days-ios`（Flutter + WKWebView，包名 `com.laura.cozydays`），建置時在 macOS runner 從源碼重建網頁版並打包 | `apps/cozy-days-ios/README.md` |
| C-17 | 本提交 | 審計 agent 的修正：App 殼裡隱藏關卡沙盒（`?shell=app`，`examples/play.js`）；iOS 殼部署目標 16.4、內容進程被殺自動重載、伺服器重試、禁止長按選單與縮放；`prepare_assets.sh` 改用 pnpm 10.28 並在出包前跑測試 | `qa/AUDIT-AGENT-20261128.md` |
| C-18 | `73a87d2` | 試玩修正：觸控誤觸（`careful` 判定）、失敗前可用道具救一局、裝箱首次確認、暫存欄說明與預警、未解鎖道具有提示、App 文案 | `test/claude-qa.test.js` C-18；`qa/UX-PLAYTEST-20261129.md` |
| C-19 | 本提交 | 內購、評分、分享：`src/native-bridge.js`、`Playthrough.redeem()`、`PlayerJournal.grantProduct()`、`examples/play.js` 補給站接商店價格與購買；iOS 殼 `lib/main.dart` 接 `in_app_purchase`、`in_app_review`、`share_plus`。**Dart 部分沒有在本機編譯過（沒有 Flutter），靠 CI；購買要真機沙盒驗** | `test/native-bridge.test.js` 6 項 |
| C-20 | 本提交 | 關卡版本 `neighborhood-6`：第 21–160 關降到 124–160 件並重調疊放順序 | `qa/LEVEL-TUNING-20261128.md` 末節；`test/stage-tuning.test.js`；`verify-tuned-stages.mjs` 160/160 |
| C-21 | 本提交 | 內購合理性：小幫手包 8/8/8/5、歡迎包限購一次、空間包第 5 關開放；每 5 關首次通關送 1 個道具 | `test/claude-qa.test.js` C-21 ×2 |
| C-22 | 本提交 | 每日簽到（7 天一輪）；相冊每集滿一頁送 1 個道具；11 種語言文案 | `test/claude-qa.test.js` C-22 ×2 |
| C-23 | 本提交 | 提示道具：點擊後的文字改成說明結果（已標出 N 件）；畫面沒有標記的問題定位後交 Codex（UX-13） | `qa/CODEX-UX-REQUESTS-20261129.md` UX-13 |
| C-24 | 本提交 | 背景音樂從後台回來不響：`src/background-music.js` 的 `pending` 在「resume 結束但音訊仍未啟動」和「resume 永不結束」時會卡住，之後所有恢復都被擋掉；改成每次嘗試都釋放、逾 1.2 秒可重試。`examples/music.js` 回前台時不再因頁面仍報 hidden 而停止，並在 0.3／1／2.5 秒各重試一次。需真機確認 | `test/background-music.test.js` 新增 2 項（修前失敗、修後通過） |
