# CODEX-REQUESTS：請 Codex 修改的清單（代碼、玩法、功能）

- 對應版本：`codex/cozy-days-web` @ `ba26dc1`；Claude 修改在 `claude/cozy-days-qa`（先合併，見 `CHANGELOG-claude.md`）
- 美術和動效的修改要求另見 `ART-FIX-20261128-1.md`
- 每一項都附證據。修完請在總表把狀態改成「已修待複驗」，附提交號和證據，Claude 會按「驗收方法」複驗
- 先做 P0，再做 P1，再做 P2

## 總表

| ID | 嚴重度 | 項目 | 狀態 |
|---|---|---|---|
| CR-00 | P0 | 補齊策劃文件（`INTAKE.md` 第二節的 8 項） | 待修 |
| CR-01 | P0 | 25 關不用道具一定過不了、39 關未定（第二輪更正：不是 21–160 全部；用戶已確認範圍） | **可解性已複驗通過**（第三輪）；難度曲線轉 AUD-20（P1） |
| CR-02 | P1 | 體力「勝利返還」 | **Claude 已修**（C-07），Codex 不用處理 |
| CR-03 | P1 | 上架版移除「關卡測試（獨立沙盒）」入口 | 待修 |
| CR-04 | P1 | 分享功能 | 待修 |
| CR-05 | P1 | 引導評論（2026-11-28 更正：只用官方評分 API，不先問喜不喜歡） | 待修 |
| CR-06 | P1 | 共 9 種語言（現有 3 + 新增 6） | 待修 |
| CR-07 | P1 | 變現：首版不接廣告；道具的免費來源、恢復購買、付費頁 | 待修 |
| CR-08 | P1 | 設定加「震動」「減少閃光」 | 待修 |
| CR-09 | P1 | 英文道具按鈕和導覽文字截斷 | 待修 |
| CR-10 | P2 | 失敗彈窗說明原因並提供「救一局」 | 待修 |
| CR-11 | P2 | `PlayerJournal` 補欄位型別驗證 | 待修 |
| CR-12 | P2 | 重跑 `pnpm run build` | 待修 |
| CR-13 | P1 | Steam 版：買斷制，關掉體力和內購，橫屏版面 | 待修 |
| CR-14 | P2 | 新手工具包每個玩家限購 1 次 | 待修 |
| CR-15 | P2 | 舊存檔時區遷移；`Playthrough` 預設時區改成玩家本地 | 待修 |
| CR-16 | P2 | 重玩已過關卡免費後，活動積分可以重複刷（見 `SELF-AUDIT-claude.md`） | 待用戶決定 |
| CR-17 | P1 | iOS 原生殼：bundle id `com.laura.cozydays`，接 StoreKit，商品 ID 與 App Store Connect 的 4 個一致 | 待修 |

## CR-00 補齊策劃文件

- 證據：`INTAKE.md` 第一節清點表。
- 要求：照 `INTAKE.md` 第二節，在 `apps/cozy-days/design/` 補 `GDD.md`、`NUMBERS.md`、`LEVELS.md`、`ORIGINAL-MAP.md`、`INNOVATION.md`、`ART-SPEC.md`、`SELF-REVIEW.md`，並說明生圖為什麼沒有用 gameartstyle.loopyhop.com 的提示詞。
- 驗收方法：Claude 逐份讀，並按 `GDD.md` 重寫 `TEST-CASES-claude.md`。

## CR-01 25 關不用道具一定過不了、39 關未定（P0，2026-11-28 第二輪更正）

- **更正**：第一輪寫「第 21–160 關不用道具過不了」，依據的 `solver.mjs` 會把不同狀態當成同一個，結論不成立（Codex 指出，Claude 接受）。第二輪用 `qa/tools/solver2.mjs` 重跑全部 160 關，方法和核對見 `AUDIT.md`「AUD-04 第二輪」。
- 證據：`qa/evidence/solver2-summary.json`（逐關結果）、`qa/evidence/solver2/`（窮舉）、`qa/evidence/solver2-beam/`（束搜索）；每個可解關卡的檔案裡都有 `solution`（可回放的點擊序列）。
- 結果：96 關可解；**25 關已證明無解**：21、23、24、25、33、34、35、39、102、106–110、121、126、132、134、136、141、143、145、150、152、156；**39 關未定**：22、28、31、37、38、62、64、68、71、98、99、101、103、105、111、113、114、117–120、122–125、127–131、133、135、137–140、142、144、159。
- 原因：`balanceStage` 只重排第 1–20 關（`openingCounts` 只有 20 個數字），後面沿用舊排布。
- 要求：
  1. **只重排 25 關無解的**；39 關未定的請 Codex 先用自己的求解器找解，找不到再重排。可解的 96 關不用動排布。
  2. 每一關交一份可回放的不用道具點擊序列（格式同 `solver2/stage-NNN.json` 的 `solution`），Claude 用真內核重放驗收。
  3. 難度曲線（AUD-20）：第 1–20 關暫存欄峰值都是 0，可解關卡裡又有 59 關要正確放 11 次以上暫存欄。請把「需要放暫存欄的次數」隨關卡逐步拉高，不要從 0 直接跳到 20 多次。
  4. 道具只能「省時間」或「救一局」，不能是「不用就過不了」。
- 驗收方法：`node qa/tools/solver2.mjs --all`（未定的再加 `--beam 3000`）160 關全部 `solved`，而且每一關都能在真內核重放通關。**不再要求貪心機器人 160/160**：貪心過不了不等於關卡壞了（Codex 的意見，Claude 接受）。
- **用戶決定（2026-11-28 07:30，取代原「21–160 全部重排」）**：用戶回覆「按你的要求重排」，即按上面的範圍做：只重排 25 關已證明無解的；39 關未定的先找解，找不到再重排；可解的 96 關排布不動。每關交可回放的不用道具點擊序列，Claude 用真內核重放驗收。

## CR-02 體力「勝利返還」（Claude 已修）

- 用戶決定：改代碼，每次勝利都返還 1 點，只有輸才扣。
- Claude 已修：`src/progress.js` completeRound（提交 `9416991`），並手改 `build/`；回歸測試 `test/claude-qa.test.js` AUD-05 兩項。
- Codex 不用處理；重新構建（CR-12）時會從源碼產生。

## CR-03 移除玩家可見的沙盒入口（P1）

- 證據：`qa/evidence/m-settings-zh.jpg`、`m-settings-zhTW.jpg`（設定頁「關卡測試（獨立沙盒）」按鈕）；`index.html` 頁尾 `#lab-link`。
- 要求：上架構建不顯示這兩個入口（例如只在 `?lab=1` 或開發構建出現）；`lab.html` 不打包進商店版。
- 驗收方法：正式入口的設定頁和頁尾沒有沙盒入口；直接打開 `lab.html` 在商店構建中不存在。

## CR-04 分享（P1）

- 證據：`qa/evidence/browser-check.json` TC-FUN-02（結算頁按鈕只有下一關、重來、回首頁）；`metrics.sharesCaptured` 為空。
- 要求（skill 4.5 節）：結算頁和成就時刻有明顯的分享按鈕，叫起系統分享（Web Share API；不支援時下載圖片）；分享 1080×1350 成果卡（遊戲名、關卡、星級、用時、一個好笑的統計、商店連結，不含個人資料）；首頁或設定有「分享遊戲」。成果卡的視覺屬於美術，由 Codex 設計。
- 驗收方法：Claude 攔截 `navigator.share` 檢查傳入內容；把成果卡存到 `qa/evidence/` 打開看。

## CR-05 引導評論（P1）

- 證據：`qa/evidence/browser-check.json` TC-FUN-06（設定只有語言、音效、減少動效、沙盒）。
- 要求（2026-11-28 更正，見 `CLAUDE-REPLY-20261128.md` 第二節）：成就時刻觸發（首次三星、過第 N 關、集齊一頁相冊）；不在失敗後、不在首次開啟、不打斷一局；同一玩家間隔至少 30 天。**只呼叫平台官方評分 API**（iOS `requestReview`，Android Play In-App Review），**不先問玩家喜不喜歡、不按回答篩選**（Google Play 明文禁止；Apple 要求用官方提示）；不給獎勵。設定裡另放「意見回饋」和「去商店評分」兩個獨立入口。
- 驗收方法：Claude 用固定時鐘和存檔驗觸發條件；檢查設定項。

## CR-06 共 9 種語言（P1）

- 證據：`examples/strings.js` 每個鍵只有 [簡中, 繁中, 英文]。
- 另外：`web/scenes.jsx` 第 15 行（圖形中斷提示）和第 281 行（主頁玩具提示）的文案寫在字串表外，要搬進 `examples/strings.js`。
- 要求：現有 zh-CN、zh-TW、en，補 ar、ja、ko、de、fr、es，共 9 種（2026-11-28 更正：原標題「7 種」算錯），阿拉伯語要由右至左、和數字混排正確；設定的語言選單用各語言自己的名字；每種語言截圖檢查溢出。
- 驗收方法：Claude 逐語言截全部畫面檢查。

## CR-07 變現（P1）

- 用戶 2026-11-28 決定：**首版不接廣告**（不放插頁、不放獎勵廣告、不做去廣告商品）。`cozy.noads` 已從 App Store Connect 刪除。無廣告證據：`qa/evidence/no-ads-scan.json`。
- 證據：`src/shop.js` 有 4 個道具商品；`src/progress.js` 道具的唯一來源是 `grantReceipt`（購買）和一次性贈送。
- 要求：道具的免費來源（每日、成就、活動、相冊集齊一頁）；設定和商店都有恢復購買入口；每個付費入口先出付費頁（內容、商店本地價、購買、恢復購買）。不要接任何廣告 SDK。
- 驗收方法：`MONETIZATION.md` 的核對表。

## CR-08 設定加震動與減少閃光（P1）

- 證據：`browser-check.json` TC-SET-TOGGLES。
- 要求：casual 手感規則要求音效、震動、減少閃光、減少動態四個開關；減少動態已有且有效（`motion-reduced-pick-and-win.jpg`）。
- 驗收方法：四個開關都在，且真的生效。

## CR-09 英文文字截斷（P1）

- 證據：`qa/evidence/m-stage-001-start.jpg`（道具按鈕「Fill reques t」「Retur 3」「Find a object」「Eras an object」）；`m-result-001.jpg`（導覽「Achievemen ts」）。
- 要求：所有語言的按鈕文字完整顯示、不在單字中間斷行；可以縮短英文文案（例如 Fill / Return / Find / Erase）或調整按鈕排版。
- 驗收方法：三語（之後七語）× 390×844 截圖沒有截斷。

## CR-10 失敗彈窗（P2）

- 證據：`m-stage-021-end.jpg`、第一輪 `m-result-001.jpg`（失敗時顯示的是道具操作說明）。
- 要求：說明為什麼輸（暫存欄滿）和下次怎麼避免；有餘額時提供「用移回／擴充暫存欄救一局」。
- 驗收方法：截圖檢查。

## CR-11 存檔欄位驗證（P2）

- 證據：`kernel-cases.json` TC-SAVE-02（ratings 為字串、道具餘額為負數都被接受）。
- 要求：`PlayerJournal` 構造時驗證 ratings、durations、credits、gifts 的型別和範圍；不合法時交給開機修復流程（C-03 已會備份並重開）。
- 驗收方法：TC-SAVE-02 全部 rejected。

## CR-13 Steam 版（買斷制）

- 用戶決定（2026-11-28）：Steam 走買斷制。
- 要求：桌面殼（Electron 或 Tauri）+ Steamworks SDK；Steam 構建關掉體力、商店和所有付費入口（道具改成局內或成就獲得）；橫屏版面（見 ART-FIX AF-05）；Steam 成就可以對應遊戲內 23 項成就；雲存檔。
- 驗收方法：Steam 構建中找不到任何付費入口和體力限制；1920×1080 和 1280×720 截圖。

## CR-14 新手工具包限購一次

- 依據：同類遊戲的新手包通常限購（`MONETIZATION.md` 第三節）。
- 要求：`cozy.toolbox.welcome` 每個玩家只能買一次，買過後從商店消失；恢復購買不重複發放消耗型道具。
- 驗收方法：購買一次後商店不再出現該商品。

## CR-15 時區

- 證據：`qa/evidence/verify-zone.json`；`src/playthrough.js` 構造參數 `zone = 'Asia/Shanghai'`。
- Claude 已修 C-09：正式入口建立新存檔時傳入玩家時區。
- 要求：`Playthrough` 的預設值改成 `Intl.DateTimeFormat().resolvedOptions().timeZone`（不依賴呼叫方）；決定已有存檔要不要遷移到本地時區（建議在當前每日、每週週期結束後遷移，避免重複或少發獎勵）。
- 驗收方法：`qa/tools/verify-zone.mjs`。

## CR-17 iOS 原生殼與 StoreKit

- 依據：Claude 已在 App Store Connect 建好 App 記錄和 5 個內購（`MONETIZATION.md` 第六節）。
- 要求：iOS 殼的 bundle id 必須是 `com.laura.cozydays`（遊戲一律 `com.laura.*`）；StoreKit 商品 ID 用（2026-11-28 起共 4 個，`cozy.noads` 已刪除）`cozy.toolbox.welcome`、`cozy.toolbox.helpers`、`cozy.space.bundle`、`cozy.energy.refill`；價格從 StoreKit 取，不寫死；恢復購買；只發 iPhone 直屏。
- 驗收方法：沙盒帳號在真機買到每個商品並恢復購買，Claude 拍審核截圖上傳。

## CR-12 重新構建

- 要求：合併 `claude/cozy-days-qa` 後跑 `pnpm install --frozen-lockfile --ignore-scripts && pnpm run build`，讓 `build/` 從源碼重新產生（包含 C-02，並取代 C-05 的手改）。
- 驗收方法：Claude 重跑 `verify-fixes.mjs` 和 `kernel-cases.mjs`。


## Codex 本地进展（2026-11-28，尚未提交/推送）

CR-01：neighborhood-4已完成64关保守叠放修复，96关布局不动，160份真实内核无道具通关回放验证成功；旧版存档继续旧关卡。39关追加限时搜索未找到仍为unknown，再采用备用重排。详见CODEX-LEVEL-REPAIR-20261128.md；难度仍需玩家测试，待Claude复验，不据此关闭整体验收。

## 2026-11-29 Codex 状态补充（保留以上历史要求）

本轮交付与未完成项逐项见 [CODEX-HANDOFF-20261129.md](CODEX-HANDOFF-20261129.md)。状态为「已实施，待Claude复验」，并非全部CR/AF完成。当前11语言、独立背景音乐/音效、自然家具布局和160关实际内核回放已实施；AUD-20难度曲线、全部高清素材/逐档来源审计、分享/评分/支付等未完成项继续保留。
