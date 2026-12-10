---
name: "noobclaw-seo-writer"
description: "Write, upgrade and publish NoobClaw blog articles (en, zh, ja, de, es, vi) that win Google and Bing clicks — audience gate, GSC + Bing driven topic choice, research, writing standards, de-AI audit, review and publishing."
---

# NoobClaw SEO writer

Goal: **clicks from the right readers, from both Google and Bing.** Bing is now the bigger click source (Aug–Nov 2026: 1.6K Bing clicks at ~2.1% CTR, ~70% from mainland China, plus 25K Copilot citations); for zh pieces weigh Bing data above GSC. The site already has tens of thousands of Google impressions at ~0.6% CTR.

**This skill overrides the scheduled task's prompt** wherever they differ (the prompt itself says so): even if the prompt only mentions Google/GSC, always do the Bing check in section 0; if GSC can't be opened or isn't logged in, tell the user and continue with the Bing report instead of stopping. The news column's auto-generation was switched off on 2026-11-14 (system_config `seo_news_enabled=false`): don't write news-type pieces and never turn it back on. The Weibo hot-search list is still read every zh run, but only as a topic signal (see "Hot-search signal" in section 1); that never reopens /cn/news/. More impressions on zero-click or off-audience topics are worthless. Every piece must (1) be searched by someone who could use NoobClaw, (2) give that searcher a reason to click that an AI Overview can't satisfy, and (3) meet the quality bar below. **If a piece can't meet the bar, don't publish it** — skipping a language for a day is fine; filler hurts the whole domain (Google "scaled content abuse").

Built from NoobClaw's own rulebook (kb2, Aug–Sep 2026: 内容标准与创作路径, 写作手册, 关键词策略, 每日任务流程, 小语种写作规范, 产品事实, 一手来源清单, ai-tell-check/validate-drafts), its GSC data (Oct 2026), and AgriciDaniel/claude-blog, claude-seo (MIT), coreyhaines31/marketingskills (MIT), aaron-he-zhu/aaron-marketing-skills (Apache-2.0).

## Hard rules (never break)

- **No fabrication.** No invented experience ("we tested 5 accounts for 90 days"), numbers, cases, quotes, users ("小王是一名宝妈…", "某客户"). First person only for things actually done in this run ("we checked the pricing page on 2026-10-19").
- **Every external fact links to a primary source you opened**, on first mention, inline: `<a href="…" rel="noopener" target="_blank">`. Platform newsroom/blog/policy page, developer docs, government text, original research — not reposts. A fact you can't link is cut. Date volatile facts ("as of Oct 2026"). "Not on their pricing page" ≠ "doesn't exist".
- **Stat admission bar:** percentages like "organic reach fell N%", "algorithm version X", "abandon rate" are written only if the platform itself published them or a study with sample + method did. Watch for numbers that a batch of sites copy from each other.
- **NoobClaw effect wording:** say *what* happens, never *how much*. No first-party numbers (followers gained, %, ×, hours saved, user counts, success rates) and no pseudo-stats ("most users", "实测平均"). Allowed: describing the workflow, conditionals ("if you post daily on three accounts, then…"), hedges, sourced third-party data.
- **Product facts only from** https://noobclaw.com/llms-full.txt, the /guides/ pages, docs.noobclaw.com and section 0 below. Never quote: the number of skills/scenarios (versions conflict — say "automation for 15+ platforms"), referral/rebate terms, which AI model is used (say "supports several mainstream LLMs"), membership prices beyond "from $9.90/month (¥69), check /pricing/".
- **One intent = one URL per language.** If a page exists (even ranking #40), upgrade it (`overwrite:true`) instead of writing a near-duplicate.
- **YMYL topics** (income/monetisation, crypto, account bans, law/regulation):
  - Income: only platform-published rules and ranges; no "月入 X 万"; state preconditions and the chance of failure.
  - Crypto: no price talk or coin picks; end with "不构成投资建议 / Not investment advice" (localised).
  - Law/regulation: cite article numbers and effective dates, link the original, say "以原文为准".
  - Bans/risk control: explain the rule boundary and compliant practice; never teach detection evasion.
- **Never frame around evasion or fake engagement** (see Avoid list). Don't write fear topics (crackdowns, arrests, criminal cases, gang "群控" busts) — log them as background only. Adjacent tool categories (cloud phones, antidetect browsers, 群控/云控 software, phone farms) are allowed as category/comparison content — see "Adjacent tool categories" below.
- **Commercially neutral about NoobClaw.** Never write that NoobClaw breaches a platform's terms or single out a NoobClaw workflow as risky; keep it neutral ("as with any third-party tool, check the platform's current rules"). Never claim a platform "allows multi-account automation" or that "unique content makes it compliant". Scope statements ("NoobClaw is not a scheduling calendar") are fine. The product appears only where it genuinely helps the reader.
- Never print or paste the admin token. Never change GSC settings.
- **Common GitHub-skill advice we reject:** keyword density %, `<meta name="keywords">`, FAQPage/HowTo for rich results (FAQ retired for all sites 2026-05-07, HowTo 2023), llms.txt as a ranking factor, unsourced CTR-uplift tables, parasite SEO, fixed word-count or internal-link quotas, date bumping, fake authors/headshots.

## Access

- Admin API: **Don't script inside the admin SPA — it freezes the tab.** Open the lightweight same-origin page `https://api.noobclaw.com/api/admin/seo/status` in Chrome and call APIs there. Auth, in this order:
  1. **SEO key (preferred, long-lived):** if `localStorage.getItem('seo_api_key')` is set, send it as a header: `fetch(path,{headers:{'X-SEO-Key':localStorage.getItem('seo_api_key'),'Content-Type':'application/json'}})`. It works only on `/api/admin/seo/*` (other admin paths return 403 — that's expected). A 401 with the key means it was rotated or removed on the server: stop and tell the user to put the current key into Chrome again.
  2. **Fallback:** if there is no `seo_api_key`, use the admin login token: `headers:{Authorization:'Bearer '+localStorage.getItem('admin_token'),…}`. Admin tokens expire after 8 hours, so on a 401 or a missing token, stop and ask the user to log in to `https://api.noobclaw.com/admin` (or to set up the SEO key).
  Never read, print, log or copy either value — only pass the `localStorage.getItem(...)` expression into the header.
- Long calls: start in the background (`window.__r=null;(async()=>{…window.__r=…})();'started'`), then poll `window.__r`; one tool call times out after ~45 s. One article payload per call.
- `GET /api/admin/seo/gsc-report` → `reports[0].report`: `queries[]` {q, clicks, impressions, ctr, position}, `pages[]` (28 days, daily refresh). Don't sum query rows to compute CTR (anonymous queries are dropped); exclude brand queries (noobclaw, noob claw, noob2claw…).
- `GET /api/admin/seo/bing-report?days=28` (add `&refresh=1` to bypass the 1h cache) → `{ok, totals, queries[] {q, clicks, impressions, ctr, position}, pages[] {page, …}}` from the Bing Webmaster API, same shape as GSC. If `ok:false` with `seo_bing_api_key not configured`, tell the user once and continue with GSC only. Bing data is weekly-bucketed; the newest days may be missing. Bing is the larger click source for zh (≈70% of Bing clicks are from mainland China, Oct–Nov 2026), so for zh weigh Bing above GSC.
- Copilot citations (Bing "AI Performance" → Grounding Queries) have no API: once a week, read `https://www.bing.com/webmasters/aiperformance?siteUrl=https://noobclaw.com/` in Chrome (`get_page_text`) and note the top grounding queries; they are GEO demand (e.g. 矩阵账号, 矩阵运营, 小红书养号技巧).
- `GET /api/admin/seo/articles?limit=2000` → {id, slug, lang, title, keyword, status, noindex, google_noindex, redirect_to, created_at, author}.
- `GET /api/admin/seo/articles/near-duplicates?lang=xx` → duplicate clusters.
- `POST /api/admin/seo/articles/import` `{author:'claude', articles:[{lang,title,seo_title,description,keyword,slug,html,tldr:[…], overwrite?}]}` → `{imported, errors, rejected}`. Without `overwrite`, an existing slug gets a random suffix (a new page!) — always set `overwrite:true` for upgrades. `rejected[]` = near-duplicate of `of_slug`: re-import onto that slug with `overwrite:true` only if yours is better for the same intent; otherwise choose another topic.
- `POST /api/admin/seo/retitle` with `overrides` changes **title and H1** and clears `seo_title`. To change only seo_title/description, use import + `overwrite:true` with the body unchanged.
- `POST /api/admin/seo/articles/redirect` `{items:[{lang, from_slug, to_slug}]}` (301 merge; `to_slug:null` undoes) — for merges, publish the upgraded target first, then redirect the others. `POST /api/admin/seo/articles/noindex {ids, noindex:true, scope?:'google'}` (scope google = googlebot-only noindex + out of sitemap).
- `POST /api/admin/seo/media/rehost` `{data_base64, license:'own-chart'|'own-screenshot'}` or `{url, license, credit, source_url}` for licensed stock → hosted noobclaw.com URL. `GET /api/admin/seo/docs-media/urls` = product screenshots + registered licensed images.
- Search Console (read-only + Request indexing, ~10/day): `https://search.google.com/u/1/search-console?resource_id=sc-domain:noobclaw.com`.

Blog roots: en `/blog/`, zh `/cn/blog/`, ja `/ja/blog/`, de `/de/blog/`, es `/es/blog/`, vi `/vi/blog/`.

## 0. Product, audience and keyword strategy (read first)

### What NoobClaw is (and is not)
Desktop app (Windows/macOS): **batch AI content creation** (posts, images, script→video), **multi-account management** with a separate niche/persona/keyword profile per account, and publishing/engagement workflows that run in the operator's own logged-in browser (no passwords handed over). Not an API scheduling calendar, analytics suite or approval tool — say so in comparisons. Free download + free credits; paid from $9.90/month (¥69 on /cn/). App UI: en, zh, ja, de, vi and others — **no Spanish UI yet** (es articles must say the interface is in English and other languages). No Zalo, no LinkedIn support.

Platform coverage (from the product's capability matrix, Aug 2026): video publishing on Douyin, Xiaohongshu, Kuaishou, Bilibili, WeChat Channels, Toutiao, TikTok, X, YouTube, Facebook, Instagram, Binance Square, Gate/Bitget/Bybit; image-text posts on Douyin, Xiaohongshu, Channels, Toutiao; text posts on X, Facebook, Instagram, Reddit (API), Binance Square, OKX; fan-reply on Douyin/Xiaohongshu/Kuaishou/Bilibili/Channels/Toutiao. Topics about unsupported platforms don't get written.

Real platform UI quirks (usable as concrete how-to detail, all verified in the product's drivers): Toutiao silently ignores Publish without a cover/declaration and pre-fills the title with the filename; Channels' Publish button lights before upload finishes (wait for the preview to show a duration); X truncates at line breaks and double-clicking Publish posts twice; Douyin hashtags only count when picked from the suggestion pill, max 5; Kuaishou merges title+description+tags into 150 characters; Bilibili blocks posts without tags and transcodes slowly; YouTube forces title + "made for kids" + three Next steps; Bybit video ≤200 MB.

Safe positioning lines (the only claims about how it runs): runs in your local browser on your own accounts · never asks for passwords · each account's content is different · keep human review · human-paced. **Don't use** "AI 拟真人 / simulates real people" — Xiaohongshu (2026-03) and China's CAC 清朗 campaign target "模拟真人批量运营", and TikTok bans "automation… designed to bypass our systems".

Useful sourced background: X developer policy forbids tools that ask for X passwords (https://docs.x.com/developer-terms/policy); TikTok's guidelines both allow multiple accounts ("not to deceive others or break the rules") and list "using automation to run many accounts" under spam — always quote both together, never one alone; TikTok's 2026-09-24 version adds "including associated accounts" to account bans; Pinterest bans multiple accounts only "with the purpose of manipulating" the platform.

### Audience gate (before any scoring — fail either question → don't write)
1. **Is the searcher our user?** Core: (a) matrix operators / studios running many accounts, (b) faceless / automation channel creators (TikTok, Shorts), (c) Web3/crypto KOLs and projects on X/Binance Square. Side-hustlers and small merchants count only when the topic is multi-account, batch publishing, automation or AI batch content. Generic creator questions (new-feature explainers, industry stats, generic monetisation Q&A) don't count.
2. **Is there a real path from the article to a supported product capability / money page?**
Counter-examples (don't repeat): linkedin-verification-badge-2026, content-creators-using-ai-statistics-2026, youtube-shorts-series-2026. Good: blotato-vs-buffer-2026, youtube-circumvention-policy-multiple-channels-2026.

### Product clusters → money pages (each article links to exactly one primary money page)
| Cluster | What readers want | Primary money page |
|---|---|---|
| A. Script/text → AI video (9:16, AI voice, subtitles) | faceless shorts; InVideo/Pictory/Fliki/Revid/AutoShorts/CapCut comparisons | /features/script-to-video/ (how-to: /guides/script-to-video/) |
| B. 抖音图文 | 图文怎么发、长图文、图文带货 | /cn/guides/douyin-image-text/ |
| C. 小红书笔记仿写 / 副业 | 爆款仿写、提示词模板、新号起步 | /cn/guides/xhs-side-hustle/ |
| D. X drafts | rewrite viral posts in own voice, Web3 news drafts | /guides/x-viral-rewrite/, /guides/x-auto-post/ (draft/manual framing — X bans non-API automation since Apr 2026) |
| E. Binance Square | how to post, repost from X, earning basics (YMYL) | /guides/binance-square-auto-post/, /guides/binance-from-x-repost/ |
| F. Engagement workflows | (sensitive) | /guides/*-engage-grow/ — never a primary target, never evasion framing |
| G. Multi-account management | several accounts/niches with a separate persona each | / and /pricing/ |
| H. Free TikTok tools | money & engagement calculators, caption/hook/script/hashtag/username/idea generators, shadowban checker | /tools/<tool>/ (/cn/tools/<tool>/) |
| I. Comparisons/alternatives | X vs Y, X alternative, pricing | /compare/noobclaw-vs-{buffer,blotato,hootsuite,hypefury,predis,publer,vista-social}/; /cn/compare/noobclaw-vs-{juzhentong,rongmeibao,yimeizhushou,yixiaoer}/ |

Money pages exist only in en and zh; ja/de/es/vi articles link to the English page and say it's in English. Known product-doc gaps worth covering in zh/en: video-creation engines, auto-reply to fans, watermark-free download, Kuaishou/Bilibili/Channels/Toutiao how-tos, pricing explainer.

### Long-tail keyword rules
- One primary phrase (`keyword`, 3–8 words, exact wording in that language) + 2–4 close variants used naturally in H2s. Primary phrase in seo_title (first), H1, first paragraph, one H2.
- Evidence = GSC queries, Google autocomplete / related / People-also-ask, top-result titles (use `hl=<lang>&gl=<country>` thinking: ja→jp, de→de, es→es/mx, vi→vn; seed in the native phrasing, never translated English). Never invent volumes.
- Click earners: comparisons ("A vs B" beats "X alternative" — vendors own their alternatives SERPs), pricing, choosing a tool, alternatives, cluster H calculators/templates, cluster A tools. Write the asset in the article (table/template/examples), then send readers to the tool.
- **Zero-click patterns — don't target:** queries containing "official"/"官方"/quoted strings (searchers want the source, not us); a concept asked a dozen ways where we already rank top 10 with zero clicks; one-line definitions/errors an AI Overview answers; SERPs where >60% of page one is tool/product pages (a blog post won't rank — strengthen a money page instead).
- **Family full → stop.** When the top-10 autocomplete variants of a family are all covered, add nothing new. Treated as full now: Blotato/Postiz/Metricool comparisons, multi-account matrix (zh), Twitter auto-post (zh), Metricool (en, 19 pages).
- A vs B and B vs A share one page; "alternative" and "alternatives" may be separate pages.

### Adjacent tool categories are allowed (decision 2026-10-28)
NoobClaw does not target mainland China, so CAC 清朗 rules are background, not a constraint. Cloud phones (云手机), antidetect/fingerprint browsers (指纹浏览器), 云控/群控 software and phone farms may be targeted **when the Keyword Map shows demand**: vendor pricing, X vs Y, alternatives, reviews, "best N", "what is / how it works / what it costs", cloud phone vs emulator vs antidetect, hardware/price explainers. Rules for these pages: facts from vendors' own pages (prices fetched that day), what each platform's terms say about multiple accounts and automation (quoted from the platform), no claims that a tool makes accounts undetectable or ban-proof, and never present NoobClaw as one of these tools (it runs your own accounts in your own browser). The content limits in the Avoid list below still apply inside these pages: no step-by-step for evading detection, linking, bans or verification, no fake-engagement or account-farming how-tos.

### Avoid (never target, never frame around)
Growth-demand rule (decision 2026-11-14): when queries from this list (e.g. 抖音刷粉) bring clicks or Copilot citations, treat them as signals of the user's real need — more followers and traffic — and serve that need: write about 涨粉 / getting followers and traffic (title, keyword, H1 and body all about 涨粉), centred on the user's goal and on how NoobClaw's multi-account matrix + AI engagement workflow gives them a better way to grow (link the money page). Do not write about the listed practice itself at all — not its name in title/keyword/headings, no how-to, vendors, prices, risks discussion or evasion tips.
Buying followers/likes/views (刷粉/买粉, Follower kaufen, comprar seguidores, フォロワー購入, tăng follow ảo, buff view); avoiding detection/bans/linking (防封/防检测/防关联, バレない方法/凍結回避, Shadowban umgehen, evitar que TikTok vincule, né checkpoint, nuôi nick ảo); bot auto-like/follow/comment and DM blasting; X posting bots without the API; airdrop multi-account / sybil evasion (撸毛女巫规避); 洗稿/伪原创/reup lách bản quyền; hiding AI labels; 无人直播防封; mass account creation; SMS-verification bypass. Legacy articles with this framing (jarvee-alternative-safe-2026, manage-50-twitter-accounts-crypto-airdrop-no-shadowban, tiktok-ghost-live-loop-video-anti-ban …) get reviewed, never expanded.

### Hub-and-spoke (pillars)
Every new article links **up** to its language's pillar (once it exists) and to its money page; pillars link down to all spokes.
- en: Script to Video guide (new /blog/script-to-video-ai-guide/ → /features/script-to-video/); Managing multiple social accounts (upgrade manage-multiple-social-media-accounts-free-2026 → /); Free TikTok tools (upgrade free-tiktok-tools-complete-list-2026 → /tools/).
- zh: 社媒矩阵运营指南 (expand /cn/what-is-social-media-matrix/; merge the ~73 matrix near-duplicates with redirects); AI 图文与短视频内容生产（抖音图文/小红书笔记/文案成片）; 币安广场 & 推特 加密创作者指南 (also home for 热宝/KOL traffic).
- ja: SNS複数アカウント運用ガイド (grow sns-multi-account-tool-hikaku-ja); AIショート動画制作ガイド（台本→動画）; TikTok無料ツール集.
- de: Social Media für kleine Unternehmen: Tools, Kosten, DSGVO (grow social-media-tool-dsgvo-vergleich); Mehrere Social-Media-Accounts verwalten; KI-Kurzvideos & TikTok-Tools.
- es: Herramientas TikTok gratis; Crear videos con IA: de guion a video vertical; Gestionar varias cuentas (grow herramientas-gestionar-varias-redes-sociales-es-2026).
- vi: Công cụ TikTok miễn phí; Làm video AI từ văn bản; Quản lý nhiều tài khoản (grow phan-mem-hen-gio-dang-bai-nhieu-tai-khoan-vi-2026).

### Language notes
- zh: Google zh SERPs are weak (woshipm/csdn/sohu/36kr) — concrete tables/templates win. 蚁小二-type tool comparisons and 小红书新号/养号 already have several pages. Check duplicates with **English slug roots too** (Chinese queries don't match English slugs). Don't hand-write a Bilibili `<iframe>` — the backend appends the matching video block automatically and skips it if one exists.
- ja: です/ます; X/LINE/TikTok/YouTube; yen where vendors list it; ~1,600+ characters is typical but length follows the SERP.
- de: Sie; small-business + DSGVO angle; never claim EU hosting/AVV for NoobClaw (not stated in product docs).
- es: "video" (LATAM) in titles, "vídeo" only for Spain pieces; celular/computadora vs móvil/ordenador; "guion"; USD and €; no Spanish UI claim.
- vi: TikTok Shop sellers, Facebook pages; correct diacritics; VND only when the vendor lists it; no Zalo.
- ja/de/es/vi: **never translate an en/zh article.** Reusing a method (e.g. per-account price math) is fine; topic, examples and opening scene must come from that language's own SERP. Prefer the platform's help/policy page in that language. Slugs: English kebab-case with a language suffix (`…-ja-2026`).

### Topic queue (legacy, Aug–Sep 2026 — background only; new topics come from the Keyword Map, see section 1)
**en** (merges/upgrades first — they unblock queries that already have impressions):
1. Merge Instagram multi-account posting pages (post-to-two-instagram-accounts-at-once-2026, post-on-multiple-instagram-accounts-at-once-2026, how-to-bulk-post-on-instagram-2026, bulk-instagram-post-scheduler-2026) into the strongest; 301 the rest; add a native-vs-tools table.
2. Merge TikTok same-video pages (post-same-video-twice-tiktok-2026, delete-and-repost-tiktok-2026, same-video-multiple-tiktok-accounts-2026, same-video-two-tiktok-accounts-2026) into two (same account / two accounts).
3. Upgrade repurpose-io-alternatives-2026 with a repurpose-vs-create table and a real script-to-video run in the app.
4. invideo ai alternative → /features/script-to-video/
5. how much does tiktok pay per 1000 views → /tools/tiktok-money-calculator/
6. fliki vs pictory (NoobClaw as 3rd column) → /features/script-to-video/
7. multiple tiktok accounts different niches — per-account persona brief template → /
8. Pillar: Script to Video guide → /features/script-to-video/
9. pictory alternative → /features/script-to-video/
10. tiktok hook examples (12 types × 3) → /tools/tiktok-hook-generator/
11. AI voiceover video for YouTube Shorts with subtitles → /guides/script-to-video/
12. tiktok script template 15/30/60s → /tools/tiktok-script-generator/
13. manage multiple tiktok/instagram accounts on PC — rules-aware → /
14. autoshorts ai alternative → /features/script-to-video/
15. Pillar upgrade: free-tiktok-tools-complete-list-2026 → /tools/

**zh**: 1 抖音图文怎么发才有流量 → /cn/guides/douyin-image-text/ · 2 抖音长图文 · 3 小红书爆款笔记仿写（拆解→仿结构→原创替换，附相似度自查表）→ /cn/guides/xhs-side-hustle/ · 4 小红书爆文提示词模板（8 套）· 5 币安广场怎么发帖（新手）→ /cn/guides/binance-square-auto-post/ · 6 推特同步到币安广场 → /cn/guides/binance-from-x-repost/ · 7 推特爆款推文改写（改写与洗稿的边界）→ /cn/guides/x-viral-rewrite/ · 8 文案生成视频 一键成片 6 款工具对比 → /guides/script-to-video/ · 9 抖音图文带货（结构模板+违禁词）· 10 TikTok 出海矩阵运营（4 种结构+账号档案表）→ / · 11 TikTok 一万播放多少钱 → /cn/tools/tiktok-money-calculator/ · 12 Web3 快讯推文模板 → /cn/guides/x-auto-post/ · 13 小红书新号前 14 天（链接已有养号文）· 14 多账号人设与关键词配置表 → / · 15 币安广场发帖赚钱（收入来源拆解，不承诺收益）

**ja**: 1 youtube サブチャンネル 作り方/バレる（既存記事を強化）· 2 TikTok 収益化 1再生 いくら → /tools/tiktok-money-calculator/ · 3 台本から動画 AI → /features/script-to-video/ · 4 AI ショート動画 作成ツール 比較 · 5 X バズ投稿 リライト AI → /guides/x-viral-rewrite/ · 6 TikTok エンゲージメント率 計算 → /tools/tiktok-engagement-calculator/ · 7 X 予約投稿 ツール 無料（API有料化後）→ /guides/x-auto-post/ · 8 TikTok ハッシュタグ 生成 無料 · 9 TikTok シャドウバン 確認方法 → /tools/shadowban-checker/ · 10 TikTok 台本 テンプレート · 11 X 凍結 2026 原因（自動化ルール早見表）· 12 Buffer 代替 日本語 → /compare/noobclaw-vs-buffer/ · 13 ショート動画 量産 AI（再利用コンテンツ注意）· 14 TikTok フック 例 冒頭3秒 · 15 SNS予約投稿ツール おすすめ 個人・副業 → /pricing/

**de**: 1 TikTok Geld Rechner / Verdienst pro 1000 Aufrufe · 2 Skript zu Video KI · 3 Buffer Alternative (DSGVO, günstig) · 4 Hootsuite Alternative günstig → /compare/noobclaw-vs-hootsuite/ · 5 TikTok Engagement Rate berechnen · 6 mehrere Instagram Accounts verwalten Tool → / · 7 KI TikTok Video Generator Vergleich · 8 TikTok Hashtag Generator kostenlos · 9 KI Tools Social Media kleine Unternehmen · 10 TikTok Hook Beispiele deutsch · 11 mehrere TikTok Accounts gleiche Handynummer · 12 zweiten YouTube Kanal erstellen · 13 TikTok Shadowban prüfen · 14 Social Media Tool für Agenturen / mehrere Kunden · 15 TikTok Skript Vorlage

**es**: 1 cuánto paga TikTok por 1000 visitas (ES/MX/CO/AR) → /tools/tiktok-money-calculator/ · 2 de guion a video con IA → /guides/script-to-video/ · 3 frases gancho para TikTok · 4 cómo gestionar varias cuentas de TikTok → / · 5 alternativas a Hootsuite → /compare/noobclaw-vs-hootsuite/ · 6 videos con IA para TikTok sin mostrar la cara · 7 generador de guiones para TikTok gratis · 8 cómo saber si tengo shadowban en TikTok · 9 calculadora de engagement TikTok · 10 convertir texto a video con IA gratis · 11 Metricool vs Hootsuite vs Buffer · 12 programar publicaciones en TikTok desde la PC · 13 generador de hashtags para TikTok · 14 ideas de contenido para TikTok (calendario 30 días) · 15 generador de nombres para TikTok. Also refresh cuantos-canales-youtube-mismo-correo-es-2026.

**vi**: 1 đăng lại TikTok (repost vs đăng lại video) · 2 1000 view TikTok bao nhiêu tiền → /tools/tiktok-money-calculator/ · 3 tạo video từ văn bản bằng AI miễn phí → /features/script-to-video/ · 4 caption TikTok bán hàng → /tools/tiktok-caption-generator/ · 5 kiểm tra TikTok bị bóp tương tác → /tools/shadowban-checker/ · 6 viết kịch bản video TikTok bằng AI · 7 quản lý nhiều tài khoản TikTok trên máy tính (đúng luật) → / · 8 hashtag TikTok theo ngành · 9 câu mở đầu video TikTok 3 giây đầu · 10 làm video TikTok Shop affiliate bằng AI · 11 phần mềm quản lý nhiều tài khoản Facebook · 12 cách tính tỷ lệ tương tác TikTok · 13 Buffer/Hootsuite/Publer thay thế · 14 ý tưởng video TikTok không lộ mặt · 15 giọng đọc AI tiếng Việt cho video. Also refresh su-dung-lai-noi-dung-tiktok-vi-2026 and nick-tiktok-moi-khong-follow-duoc-vi-2026.

When reporting what was published, also list the next Keyword Map row (`validated`, or best `candidate`) per language.

## 0. Daily GSC + Bing check (every run, before choosing anything)

Look at Search Console and the Bing report first; what they show decides the day's work. Pull `bing-report` (28 days) alongside the GSC steps below, and once a week (Monday, or if >7 days since the last read) the Copilot grounding queries from Bing AI Performance (see Access). The briefing opens with separate GSC and Bing lines (and the weekly Copilot highlights). Bing line: total clicks/impressions/CTR, top 10 queries and pages by clicks, and pages at Bing position 5–12 with ≥60 impressions and low CTR.

1. **Trend, last 7 days vs the 7 before.** GSC data lags ~2 days, so the latest week ends 2 days before today. In Chrome, open `https://search.google.com/u/1/search-console/performance/search-analytics?resource_id=sc-domain:noobclaw.com&start_date=YYYYMMDD&end_date=YYYYMMDD` for each week and read the four cards (clicks, impressions, CTR, position) from `document.body.innerText`. Also read the daily numbers for the last 7 days (one-day ranges). The newest 1–2 days are provisional; don't treat them as a drop.
2. **Pages that lost clicks.** Use the same URL with `&breakdown=page` for both weeks; the table is in the DOM (`table tbody tr`). List pages whose clicks fell by ≥3 or to 0, with impressions and position for both weeks. Also list pages whose position fell by ≥3.
3. **Read the cause before reacting:** impressions up but CTR down (new zero-click queries, e.g. `site:`/quoted queries or one-line "what does X mean" questions) is mix, not a loss; position drop on a page = ranking problem → candidate for a ranking-push upgrade today; page with no impressions at all → open it and check status, robots, canonical and redirects.
4. **Report it first.** The daily briefing opens with this check: weekly table, daily clicks, pages that lost clicks, and the likely cause.
5. **Alert.** If non-provisional weekly clicks fell ≥30% vs the previous week, or a page that had ≥5 clicks/week went to 0, push-notify the user right away with the numbers, then continue.
6. Feed it into section 1: a page from step 2 that passes the audience gate is a ranking-push candidate (and one with clicks down >30% vs its own previous period is a refresh, per section 6).

## 1. Pick the day's piece (per language, in this order)

Cadence: **en, ja, de, es, vi: one piece per language per day. zh: up to 10 per day** (decision 2026-11-14), split over two runs of up to 5 each — the main daily task does all languages + zh batch 1; the second task (its prompt says "zh batch 2") does zh only. An upgrade counts. Quality gate beats quota: 10 is a ceiling, never a target — publish fewer when fewer pass.

**zh volume rules:**
- **New articles first (decision 2026-11-17).** Each zh batch publishes new pieces first; at most 1 upgrade per batch (the strongest Bing/GSC ranking-push candidate: position 5–12 with impressions and low CTR, or a page with Copilot citations but no NoobClaw mention). Fill the rest of the batch with new pieces from validated, uncovered queries. For zh this overrides "Ranking push first" in step 1 below. Batch 2 re-reads the article list first and never touches a page batch 1 published or upgraded that day.
- **Where new zh topics come from when the Keyword Map has no validated zh row:** run the topic grid below through Baidu autocomplete (`https://www.baidu.com/sugrec?prod=pc&wd=<seed>`, fetched same-origin from a baidu.com tab in Chrome; if a 安全验证 page appears, stop using Baidu — never bypass it) and read the cn.bing.com SERP for the chosen query. Then run both duplicate gates. A query whose suggestions show a specific question and whose SERP is mostly 知道/知乎/content farms counts as validated for that day; add it to the Keyword Map as `written` after publishing.
- Topic grid: platform (抖音 · 小红书 · 快手 · 视频号 · B站 · 头条 · 微博) × need (涨粉 · 互动 · 引流获客 · 规则红线 · 限流排查 · 多账号矩阵 · 发布规格). One specific question = one page; duplicate gates apply to every piece.
- One writer agent per piece and a separate reviewer agent (the writer never scores its own piece). All five QA gates stay.
- Brake: once a week check Bing (网址检查/索引) and GSC index coverage for /cn/. If "crawled/discovered – not indexed" share rises two checks in a row, drop zh to 5/day and tell the user; restore only after it recovers.

**Writing for Bing and Copilot (zh especially):**
1. Title and H1 start with the searcher's exact phrasing (e.g. 「小红书一个手机号可以绑几个账号」); Bing rewards exact match in title/H1 more than Google.
2. Answer first: 2–3 sentences that directly answer the query, then a short key-points list — written so a passage can be quoted on its own (Copilot grounds on such passages).
3. Mention NoobClaw naturally inside an answer passage where it genuinely helps (e.g. how the matrix workflow handles it), so citations carry the brand — never a sales block.
4. H2s phrased as the questions users ask; cover the next 3–5 related questions on the same page.
5. Tables and checklists for specs, limits, steps and comparisons.
6. Freshness: year in the title where natural, visible "更新于" date, and upgrade the page when the platform rule changes (IndexNow pushes updates).
7. Write the meta description as the snippet you want shown — Bing often uses it verbatim.
8. Stay on 涨粉 / 互动引流 / 规则 / 矩阵 topics and link the matrix pillar plus one money page.

1. **Ranking push first.** From gsc-report and bing-report (merge by page URL; a page qualifies if it meets the rule in either engine), blog pages at average position 5.5–12 with ≥60 impressions in 28 days and low CTR → upgrade that page (`overwrite:true`): answer its top 3 real queries in the first screen, add primary data/a case, cut unsourced claims, sharpen seo_title/description. If there's a candidate, it's the day's piece.
2. **Converting queries** (CTR ≥5% with clicks, non-brand, in GSC or Bing; often few impressions — demand is real). Check which page receives them: a money page/tool page → strengthen that page (website repo, facts from section 0; tell the user to deploy) instead of a new post; a blog post → upgrade that post. Write new only when a variant in that family has zero coverage and no page ranks.
3. **Keyword Map** (replaces the topic queue as the source of new topics). Read the Keyword Map — artifact `https://claude.ai/artifact/YFiJHffWuqYrhNjQ3RR39L`, collection `keywords`, via the `ArtifactData` tool — and take, per language, the `validated` row with the lowest `priority`. If none is validated, follow the `noobclaw-keyword-research` skill's step 4 (local SERP read in the user's Chrome + duplicate check) on up to three of that language's best `candidate` rows; write the first that passes. Never write a row whose class is C or whose status is `hold`/`avoid`. After publishing, update that row (`if_version` pinned): `status: written`, `page`, `updated`. If no row passes, skip the language and say why. The old topic queue in section 0 is background only; use an item from it only after it has been added to the Keyword Map and validated.
4. **Scoring** for ties (100): click evidence 30 · product fit 30 · SERP enterability 25 (0 if official-type query; page-type of the SERP must match ours) · family gap 15. Prefer comparison/pricing/tool-choice/alternative intents; at most one pure policy/"what does X mean" piece per language per week, and it must pass the audience gate.
5. **Don't stack one cluster.** Don't publish the same topic cluster in more than two languages on one day, and never expand a cluster the Keyword Map has on `hold`.

**Hot-search signal (zh, decision 2026-11-16).** Hot topics are a signal for choosing a topic, never the topic itself. Data behind this (28 days to 2026-11-15): /cn/news/ got 11,243 Bing impressions and 28 clicks (0.25% CTR), 9,993 of those impressions from one crime story; on Google, 85 news pages got 2 clicks; /cn/hot-topics/ pages got 0 Google clicks from 2,026 impressions; /cn/blog/ ran at 2.30% (Bing) and 1.48% (Google).
1. **Screen every zh run.** Read today's `/cn/hot-topics/<YYYY-MM-DD>/` (Weibo, plus Douyin/Baidu/Zhihu/Bilibili rankings) and screen every entry.
2. **Keep only entries in these categories:**
   - a platform rule, policy or feature change on a supported platform (抖音 · 小红书 · 快手 · 视频号 · B站 · 头条 · 微博 · X · TikTok · Binance Square);
   - an enforcement wave the platform itself announced (封号/限流/治理公告);
   - a change to a creator monetisation or traffic programme;
   - e-commerce/带货 rules for a sales event;
   - AI-content labelling or regulation that affects creators.
3. **Drop everything else:** celebrity, society, crime, disasters, politics, generic product launches, fear topics.
4. **The kept entry must pass the audience gate and have a primary source opened that day:** the platform's announcement, its official account, or the regulation text. Media reports give context only and are attributed as 据××报道; the core claim needs the primary source.
5. **Write the entry as a normal /cn/blog/ article, never /cn/news/:**
   - title and H1 use what people will search after the news (e.g. 「小红书11月新规 哪些笔记会限流」), answer first;
   - asset table: what changed · who is affected · what to do now · source with date;
   - link the money page and the zh pillar; all five QA gates apply.
   - If an existing page already covers that rule, upgrade it (`overwrite:true`, with an "更新于" line) instead of writing a new page.
6. **Timing and quantity:** publish within 24 hours of the entry first ranking, then request indexing the same day. 0–1 per day; it counts toward the zh daily cap. No qualifying entry = write nothing.
7. **Record the source:** on the Keyword Map row set `source: "hot-search"`, `evidence:` the hot-list date + entry.
8. **Briefing line every run:** "热搜筛选：采用 X 条 / 未采用 Y 条", naming the top 3 rejected entries with the reason.
9. **Review:**
   - at 14 and 28 days, compare these pieces with the /cn/blog/ average;
   - if their combined CTR over 4 weeks is below half the /cn/blog/ average, or their index rate falls behind other zh pieces, report it and pause the signal until the user decides.

**Duplicate check — both gates, in order:** (1) exact match of your planned slug and keyword in the article list; (2) fuzzy root match on slugs, titles and keywords (for zh also the English roots: e.g. B站充电计划 → `bilibili-charge`), plus `near-duplicates`. Only "zero" on both = new page. When writing several languages in parallel, de-duplicate slugs across the day's drafts before publishing.

**Zero-click pages** (high impressions, CTR <0.3%, answerable in one line): don't polish titles — either consolidate the near-duplicates into one canonical guide, or add something an AI Overview can't reproduce (a checklist, calculator table, template, a real UI walk-through).

Before writing, fill the **information-gain sentence**: "Ours adds ___ that the current top 5 don't." If you can't, choose another topic.

## 2. Research (write a short brief per piece)

1. **SERP**: read the top 5 for the query; note their structure and what they miss.
2. **Primary sources**, ≥3, each with URL, publish date, key quote/number. Fetchability notes (Sept 2026): support.tiktok.com, help.instagram.com, help.x.com/blog.x.com, x.com, Douyin rule pages and Xiaohongshu web rules are JS shells or blocked → use instead: TikTok Newsroom (`?lang=en-150`), TikTok Community Guidelines (HTML embeds URL-encoded JSON — fetch and decode), developers.tiktok.com, about.fb.com/news, transparency.meta.com and creators.instagram.com (WebFetch), Mosseri's Threads posts (state as "said they plan to", not as live rules), blog.youtube and support.google.com/youtube, docs.x.com (stable source for X policy), redditinc.com (curl), newsroom.snap.com, policy.pinterest.com, cnsa.cn reposts of Douyin notices (http://), Xiaohongshu community norms via the oacontract endpoint, weixin.qq.com Channels rules. If only a repost exists, write "据××转载的平台公告".
3. **Data list**: every number in the draft — value / source URL / date / unit, labelled **Measured** (we observed it), **Confirmed** (primary source says it) or **Inference** (our reasoning). Anything without a source is struck or marked `[needs source]` until fixed; nothing marked that way gets published. "We didn't see it" ≠ "it doesn't exist" — say "not listed / not observed as of <date>".
4. **Thesis**: one-sentence conclusion + 3 supports (each tied to data or a case) + 1 counter-view and where the advice stops applying.
5. **Unique assets** to give the piece something nobody else has (cite with scope, date range, link, and a one-line limitation — it's a convenience sample, never "the whole platform"):
   - /viral-examples/ (Binance Square, ~600+ posts with views/likes/comments + breakdowns) and /cn/viral-examples/ (Xiaohongshu, ~1,800 with likes/comments + original links);
   - /hot-topics/<YYYY-MM-DD>/ (HN/Reddit/Google Trends daily since 2026-07-10) and /cn/hot-topics/<date>/ (Weibo/Douyin/Baidu/Zhihu/Bilibili/Xueqiu rankings);
   - /kols/ (500+ crypto KOL profiles with follower counts);
   - a real run in the NoobClaw app with screenshots (describe steps and observations, no effect numbers).
6. **Comparison / pricing discipline** (any competitor number in a table):
   - Re-fetch every price **the same day**; if you can't fetch it, describe the structure without the number.
   - Before using a pricing unit as a denominator, confirm what it counts (a "social set" bundles several platforms; "channel", "profile", "seat", "workspace" differ).
   - **Find the second number first**: every plan has a hidden second limit (seats, posts per profile, accounts, fair-use caps). Always compute **price ÷ accounts** and, where posts are capped, **price ÷ post cap** — plans with equal per-account prices can differ 6× per post.
   - Ask where the gate sits: seat-gated tools suit agencies; post/profile-gated tools choke multi-account operators — a fixed differentiator no listicle covers.
   - "Unlimited" usually differs by footnote; add-on prices are not always below plan averages — calculate each cell; vendor "effective rate" figures aren't comparable across vendors; currencies with regional pricing aren't convertible.
   - Read the non-price text on pricing pages (when quotas are charged, refunds on failure).
   - Include "When X is the better choice" and "who shouldn't switch" honestly.

## 3. Write

**Format by query family.** Before outlining, load the `noobclaw-keyword-research` skill and read its `references/writing-playbook.md`: put the keyword in one of the seven families (limits & rules · symptoms · tool choice & cost · category explainers · workflows · content variety & monetization · Web3 programs) and use that family's winning format and angle. Tool-intent queries ("… tool / app / software / manager") go to the product landing pages (/features/manage-multiple-tiktok-accounts/, /features/manage-multiple-instagram-accounts/, /features/multi-account-management/ once deployed); a blog post on the same intent links to them instead of competing.

**Seven standards (all required):**
1. Depth — explain why and under what conditions; cover the reader's next question.
2. Analysis — conclusion first, reasoning shown; mark judgement ("our read is…") vs fact.
3. Data — ≥3 specific data points, each traceable to a primary source or our own checkable data.
4. Case — ≥1 concrete, checkable case (real account/brand/event or a linked viral-examples post).
5. Support — every claim followed by its evidence; include a counter-view and limits.
6. Accurate & restrained — numbers/dates/policy names match the source; title no more sensational than the body.
7. Unique value — the information-gain sentence is delivered in the body.

**Search card (decides the click):**
- `seo_title`: primary phrase first; ≤60 characters (en/de/es/vi; the backend cuts longer ones at the last ", / : ") or ≤30 CJK characters (zh/ja). Lead with the decision or the asset and one concrete specific (price unit, limit, verdict, "(2026)" only for current prices/rules, "official text" type promises only if delivered). For yes/no and "can I / how many" queries, don't put a bare yes/no in the title (an AI Overview repeats it and the click is lost — our 2026-10 data: "Same Video on Two TikTok Accounts: Allowed, With Limits" got 1 click from 1,401 impressions); promise what only the page has (the per-case table, the limits by platform, the cost math) and give the yes/no in the first paragraph. No invented numbers, no clickbait. Unique on the site; no brand suffix (added automatically).
  Formulas: `[A] vs [B]: [verdict/price unit]` · `[Tool] Alternatives: [N] Options Compared on Price & Limits` · `[Task] on [Platform]: [path/limit]` · `Free [template/checklist]: [outcome]`.
- `title` (H1, ≤120): may be slightly longer, may carry the reader's situation, must promise the same thing.
- `description`: en/de/es/vi ≤155 characters, zh ≤80, ja ≤90. First clause answers the query; second names what only this page gives (table, template, steps). No NoobClaw effect numbers.
- Google rewrites many snippets from the opening paragraph — so the first paragraph must also work as a snippet (answer + what the page gives).
- No templated titles: don't stamp the same pattern across many URLs (a scaled-content signal). Never unsourced "CTR uplift" tricks (brackets/emoji/"+38%" tables).

**Body (HTML; allowed: p h2 h3 ul ol li strong em a blockquote table thead tbody tr td th caption br figure figcaption img; no class/style/id, no h1, no iframe):**
1. Opening (2–4 sentences): enter straight into the reader's concrete situation or the answer — no era-setting ("随着…的发展", "In today's digital landscape"). The promise of the title is delivered in the first 30% of the page.
2. The decision asset near the top: dated comparison table with source links, checklist, template or calculator table.
3. 3–6 H2s phrased the way people search; numbered steps with exact UI paths where relevant; one idea per paragraph; vary sentence and paragraph length; single-sentence paragraphs are fine.
4. One product section only where NoobClaw genuinely fits, linking its money page; never a pitch in every section.
5. Internal links: the money page, the pillar, plus 2–4 live same-language articles (check they exist and aren't noindex/redirected).
6. A short FAQ (h3 questions) only when the SERP shows real follow-up questions — it's for readers, not rich results. A pull-quote `<blockquote>` only if it carries the key judgement.
7. Sources section at the end: `<h2>` Sources / 参考来源 / 参考資料 / Quellen / Fuentes / Nguồn tham khảo with an `<ol>`: "title — organisation — date — link". ≥2 non-noobclaw primary sources. Crypto pieces end with the not-investment-advice line.

**Images (optional, never decorative):** own data charts (render PNG → rehost `own-chart`), product screenshots (docs-media/urls or rehost `own-screenshot`), or licensed stock from Pexels/Unsplash/Pixabay/Wikimedia Commons (CC0/PD/CC-BY/CC-BY-SA with credit) via rehost with `credit` + `source_url`. Never Google Images, news photos or other people's content in platform screenshots. Markup: `<figure><img src="…" alt="<title> · <what it shows>"><figcaption>…(credit/licence)</figcaption></figure>`, placed after the related H2, alt in the article's language.

**Length:** as long as needed to beat the top 5 — no padding, no fixed word counts.

**Language:** write natively (zh 简体; ja です/ます; de "Sie"; es neutral "tú"; vi natural with correct diacritics); localise examples, currency and platforms.

Dates: a year in the title only if the page is actually maintained; on upgrades say what changed (a short "Updated <date>: …" line) — never bump dates without substantive edits.

`keyword`: the exact main query (used for duplicate detection). `slug`: ASCII kebab-case, short, no year unless time-bound (minor languages add the language suffix). `tldr`: 3–4 one-line takeaways.

## 4. QA before publishing (all gates must pass)

**Gate 1 — automatic check.** Save each draft as JSON `{lang,title,seo_title,description,keyword,slug,html,tldr}` and run this script (node) on the files; fix until 0 FAIL, then fix WARN items by hand.

```js
// check-draft.js  — usage: node check-draft.js draft1.json draft2.json
const fs=require('fs');const LIM={st:{cjk:30,lat:60},d:{zh:80,ja:90,lat:155}};
const SRC=/<h2[^>]*>\s*(参考来源|参考資料|Sources|Quellen|Fuentes|Nguồn tham khảo)/i;
const ZH=[[/在当今[^,，。]{0,12}(时代|环境|背景下)/g,3],[/随着[^,，。]{0,15}的(不断|快速|飞速|日益)(发展|普及|进步)/g,3],[/总(的)?(来说|而言之)|综上所述|总而言之/g,2],[/值得(注意|一提|关注)的是/g,2],[/不得不说|毋庸置疑|众所周知|不言而喻/g,2],[/让我们(一起)?(来)?(看看|深入|探讨)/g,2],[/希望(本文|这篇文章)(能|可以)(对你|帮助)/g,3],[/(扮演|发挥)着?(重要|关键|举足轻重)的?(角色|作用)/g,2],[/(赋能|抓手|闭环|底层逻辑|颗粒度|心智)/g,1],[/(重磅|炸裂|颠覆|史诗级|王炸|天花板|yyds|绝绝子)/g,3],[/(一站式|全方位|多维度|全链路|无缝)/g,2],[/(很多人|大部分人|大多数|不少人|据统计|研究表明|有数据显示|业内人士)/g,2]];
const EN=[[/\bin today'?s (fast-paced|digital|ever-changing|competitive)/gi,3],[/\bdelv(e|es|ing)\b/gi,3],[/\b(tapestry|testament to|realm of|ever-evolving|navigate the (complex|ever))\b/gi,2],[/\bit'?s (worth|important) (noting|to note)\b/gi,2],[/\b(in conclusion|to sum up|in summary|all in all)\b/gi,2],[/\b(game[- ]chang(er|ing)|revolutioni[sz]e|unlock (the|your) (full )?potential|supercharge|skyrocket)\b/gi,3],[/\b(seamless(ly)?|robust|leverage|elevate|empower|streamline|cutting-edge|holistic|synergy)\b/gi,1],[/\b(moreover|furthermore|additionally)\b/gi,1],[/\b(let'?s dive in|let'?s explore|without further ado)\b/gi,3],[/\bwhether you'?re a [^.]{1,40} or a /gi,2],[/\bi hope (this|you) (article|found|helps)/gi,3],[/\b(many people|most people|studies show|research shows|experts say)\b/gi,2]];
const txt=h=>String(h||'').replace(/<[^>]+>/g,' ').replace(/&[a-z#0-9]+;/gi,' ').replace(/\s+/g,' ').trim();
let bad=0;for(const f of process.argv.slice(2)){const a=JSON.parse(fs.readFileSync(f,'utf8'));const e=[],w=[];const cjk=a.lang==='zh'||a.lang==='ja';const h=a.html||'';const t=txt(h);
for(const k of['lang','title','seo_title','description','keyword','slug','html','tldr'])if(!a[k])e.push('missing '+k);
if(!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(a.slug||''))e.push('bad slug');
const st=(a.seo_title||'').length;if(st>(cjk?LIM.st.cjk:LIM.st.lat))e.push('seo_title '+st);
const dl=(a.description||'').length,dm=a.lang==='zh'?LIM.d.zh:a.lang==='ja'?LIM.d.ja:LIM.d.lat;if(dl>dm)e.push('description '+dl+'>'+dm);
if(!Array.isArray(a.tldr)||a.tldr.length<3||a.tldr.length>4)e.push('tldr count');
if(/<h1[\s>]|<iframe|<script/i.test(h))e.push('h1/iframe/script in html');
const h2=(h.match(/<h2[\s>]/g)||[]).length;if(h2<3)e.push('h2 count '+h2);
if(!SRC.test(h))e.push('no Sources h2');
const ext=new Set([...h.matchAll(/href="(https?:\/\/[^"]+)"/g)].map(m=>m[1]).filter(u=>!/^https?:\/\/([a-z0-9-]+\.)*noobclaw\.com/i.test(u)));if(ext.size<2)e.push('external primary links '+ext.size);
const intl=[...h.matchAll(/href="(?:https:\/\/noobclaw\.com)?(\/[^"]*)"/g)].length;if(intl<3)e.push('internal links '+intl+' (money page + pillar/related)');
[...h.matchAll(/<img[^>]*>/g)].forEach(m=>{if(!/src="https:\/\/([a-z0-9-]+\.)*noobclaw\.com/.test(m[0]))e.push('img not on noobclaw.com');if(!/alt="[^"]+"/.test(m[0]))e.push('img without alt')});
if(!t.toLowerCase().includes(String(a.keyword||'').toLowerCase()))w.push('exact keyword not in body');
if(!(a.seo_title||'').toLowerCase().includes(String(a.keyword||'').toLowerCase().split(' ')[0]))w.push('seo_title may not start with keyword');
if(/sk-[A-Za-z0-9]{16,}|api[_-]?key\s*[:=]/i.test(h))e.push('possible secret');
// de-AI score
let s=0;const hit=[];const add=(n,why)=>{if(n){s+=n;hit.push(why+' +'+n)}};
for(const[re,wt]of(cjk?ZH:EN)){const n=(t.match(re)||[]).length;if(n)add(wt*n,String(re).slice(0,28))}
const li=txt((h.match(/<li[\s\S]*?<\/li>/gi)||[]).join(' ')).length/(t.length||1);if(li>.45)add(3,'list-heavy '+Math.round(li*100)+'%');
const size=cjk?t.replace(/\s/g,'').length:t.split(' ').length;const sn=(h.match(/<strong>/gi)||[]).length;if(sn>Math.max(6,Math.round(size/(cjk?400:200))))add(2,'bold x'+sn);
const ps=(h.match(/<p[^>]*>[\s\S]*?<\/p>/gi)||[]).map(txt).filter(p=>p.length>20).map(p=>cjk?p.replace(/\s/g,'').length:p.split(' ').length);
if(ps.length>=8){const m=ps.reduce((x,y)=>x+y,0)/ps.length;const sd=Math.sqrt(ps.reduce((x,y)=>x+(y-m)**2,0)/ps.length);if(sd/m<.25)add(3,'uniform paragraphs')}
if(!cjk){const d=(t.match(/—/g)||[]).length;if(d/size>1/120)add(2,'em-dash x'+d)}
if((t.match(/\d[\d,.]*/g)||[]).length<3)add(2,'<3 numbers');
if(s>=12)e.push('AI-tell score '+s+': '+hit.join('; '));else if(s>=6)w.push('AI-tell score '+s+': '+hit.join('; '));
console.log((e.length?'FAIL':'ok  ')+' '+a.lang+' '+a.slug+' size='+size+' h2='+h2+' ext='+ext.size+' seo='+st+' desc='+dl+(e.length?'\n  - '+e.join('\n  - '):'')+(w.length?'\n  ~ '+w.join('\n  ~ '):''));if(e.length)bad++}
process.exit(bad?1:0);
```

**Gate 2 — links open.** Fetch every external link once; replace dead ones with a reachable primary source; 403s from bot-blocking sites need a manual look (e.g. in Chrome).

**Gate 3 — de-AI read-through** (what the script can't catch):
1. A human is present: at least one first-hand observation ("on the pricing page we noticed…", "comparing the two policies…").
2. Each H2's conclusion sentence can be disagreed with; delete unfalsifiable lines ("quality matters").
3. No false balance: "it depends" is followed by "choose A if…, B if…".
4. Every example clicks through to a real source.
5. Rhythm varies; not every section is "claim + three bullets + summary".
6. Delete any sentence whose removal costs the reader nothing.
7. Opening enters the problem; ending gives an action or verdict — no "hope this helps".
8. The title's promise is delivered in the first 30%.

**Gate 4 — score (each 0/1/2; publish only at ≥11/14 with no 0):** depth · analysis · data (2 = ≥5 primary + our own data) · case (2 = ≥2 incl. our library or a real run) · support (2 = every claim + counter-view) · accuracy & restraint · unique value.

**Gate 5 — independent review.** A separate subagent that didn't write the draft gets only the draft(s) and their source links. It: (1) marks every factual sentence and finds it in the sources, listing any it can't; (2) scores the seven standards and the 14-point table independently; (3) runs the 8 de-AI checks; (4) checks hard rules — YMYL, evasion framing, effect numbers, NoobClaw neutrality, product facts vs llms-full.txt, native language quality; (5) aligns the same fact to the same value across the day's articles. Unsupported fact sentences are cut or sourced; a score <11 or any 0 → rewrite and review again.

## 5. Publish and follow up

- Parallel writing works: one subagent per language produces a validated JSON file (subagents can't use Chrome/the admin API) → gates 1–5 → you publish.
- Import one article per call (background + poll). Handle `rejected` / `errors`.
- Open each new URL: 200, `<html lang>`, title, H1, canonical, breadcrumb topic, related reading.
- Request indexing in Search Console for new URLs (≤10/day; upgrades of indexed pages don't need it).
- **Daily report to the user in Chinese**, CTR first: blog CTR (non-brand) and changes on converting queries; then per language — title, URL, target query, why it should earn clicks, upgrade or new; gate results (what the reviewer rejected and why); merges/301s/noindex done; next queue item per language; anything needing the user's decision.

## 6. Ongoing maintenance

- **Weekly CTR retitle** (Saturday or the week's first run): blog pages in the top 30 by impressions with CTR <1% and position 3–15 → new seo_title + description by the rules above, body untouched. Show the user a list (old → new, impressions/CTR/position) and apply only after they confirm (import `overwrite:true` with unchanged body — `retitle` overrides also change the H1). Re-check the same pages two weeks later.
- **Cannibalisation**: when two pages compete for one query, keep the one with the most clicks/links, upgrade it and 301 the others (`articles/redirect`); then update internal links in other articles to point at the canonical URL instead of relying on the redirect.
- **Legacy pruning** (~1,900 old mass-produced pages): keep (has impressions and meets the bar) / rewrite (has impressions, below the bar → overwrite, same URL) / noindex (zero impressions and below the bar, or a duplicate of a better page). noindex keeps the URL; restore once rewritten.
- **Index health**: watch the "Discovered – currently not indexed" share and index rate per language. If they worsen for two consecutive checks, report it and don't add volume; a GSC manual action means stop new publishing and report the same day.
- **Measuring changes:** change one variable per page per test (title, or body — not both); read at 14 and 28 days against a few similar untouched pages as a control; check position held steady before crediting the title. Separate the causes of a CTR change: snippet, rank change, seasonality, or an AI Overview appearing.
- **Refresh vs rewrite:** a page whose clicks fall >30% vs its own previous 28 days → refresh (facts, prices, asset); a page that never met the bar → rewrite on the same URL.
- **28-day review** per article (gsc-report `pages`): positions 8–20 → upgrade with data/cases; impressions without clicks → retitle or merge; stop writing topic types that keep getting zero clicks.