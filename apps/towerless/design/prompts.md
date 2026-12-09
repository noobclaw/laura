# Image generation prompts

2026-12-10. Built-in image_gen; no CLI/API fallback. The following are Codex prompts, not imported source instructions. Output encoding and aspect-preserving canvas normalisation are documented in export-verification.md.

## Icon directions

### A

Use case: logo-brand. Create production iOS App Store icon, square 1024x1024, full bleed square graphite background #0E1013 to #1A1E24, NOT rounded corners. Bold simple silhouette legible at 29pt. Only signal yellow #E6D84A and warm ivory #F3F1E8. Soft depth with top-left light, no texture/no noise. No text letters numbers brands wifi symbol lightning bolt border outer shadow transparency. A generic analog watch face, no numerals or branding, one thin second hand. Three concentric radio arcs rising from BELOW the watch, suggesting a phone underneath. Main watch disk warm ivory slender hands, yellow rising arcs. One coherent centered symbol.

### B

Use case: logo-brand. Create production iOS App Store icon, square 1024x1024, full bleed square graphite background #0E1013 to #1A1E24, NOT rounded corners. Bold simple silhouette legible at 29pt. Only signal yellow #E6D84A and warm ivory #F3F1E8. Soft depth with top-left light, no texture/no noise. No text letters numbers brands wifi symbol lightning bolt border outer shadow transparency. A single bright yellow point near lower center emits concentric ripples that form a clock face outline. Tiny radio mast abstracted entirely to a single dot: NO mast shape. Suggest time arriving from a pocket transmitter, elegant minimal concentric clock circles and two subtle clock hands.

### C (selected)

Use case: logo-brand. Create production iOS App Store icon, square 1024x1024, full bleed square graphite background #0E1013 to #1A1E24, NOT rounded corners. Bold simple silhouette legible at 29pt. Only signal yellow #E6D84A and warm ivory #F3F1E8. Soft depth with top-left light, no texture/no noise. No text letters numbers brands wifi symbol lightning bolt border outer shadow transparency. A bold flat geometric square-wave pulse train, alternating short long rectangular pulses, curved into a nearly complete circular clock bezel. One pulse highlighted ivory, others signal yellow. No clock hands needed. Make the pulse geometry very clean and balanced, one main circle shape.

## 01-transmit-idle.png

Initial prompt:

Use case: ui-mockup. Deliver a polished pixel-perfect flat iPhone app screen for Towerless, a precision long-wave time transmitter for radio-controlled watches. Output portrait 1290 x 2796 pixels, aspect 215:466. Entire image is the screen edge to edge, NO phone hardware frame, NO perspective, NO external margins or captions. iPhone safe areas: top 62pt, bottom 34pt. Logical canvas 430x932 pt at 3x. Status bar 9:41, cellular and battery. Instrument panel aesthetic, calm clear high-end lab readout, NOT generic SaaS cards. Background #0E1013, surface #171A1F, text #F3F1E8, secondary #9AA3AE, separators #30353D, single yellow accent #E6D84A, warning red #E8978F only when relevant. SF Pro/system sans body, SF Mono tabular numerals. Precise 8pt spacing, margins 24pt, radii 8/14/28pt, minimum targets 44pt. Title 28pt semibold, body 16pt, meta 12pt. Crisp vector-like UI rendering and perfectly readable exact English text. Avoid brand logos, blue, teal, decorative gradients. Top small wordmark "Towerless" with gear and share buttons. Big SF Mono time "10:42:07" 56pt, date "Tue 9 Dec · JST (UTC+9)". Pill "JJY · 60 kHz ▾". Main instrument section label "TIME CODE" and right "07 / 60". A SINGLE row of EXACTLY 60 narrow cells, each shows a short/long/marker pulse with heights 8/16/24pt; current 8th cell outlined yellow; small grouping labels "min · hour · day · year" below, tiny legend "0  1  M". Subtle grid waveform panel with clearly squared amplitude envelope. Accuracy line "+12 ms vs network time", small "Output: iPhone speaker". Placement coach card: clean diagram of generic watch face down against bottom edge of phone, no brand; header "PLACEMENT COACH", instruction "Face down at bottom speaker", next "Rotate 90° in 1:30". Huge circular 136pt action centered in lower thumb area. Bottom tab bar Transmit (selected yellow), My Watches, Guide; home indicator. IDLE state: yellow filled 136pt circle with play triangle and "Start", waveform a flat baseline, time-code inactive subdued but crisp, status "Ready to transmit". No progress ring.

Final targeted revision (previous output used as the reference image):

Recompose this design into a correctly proportioned iPhone screenshot: aspect ratio EXACTLY 1290:2796 (0.46137 width/height), matching a 430x932pt canvas. Full bleed screen, no device frame. Preserve every text and feature. Reflow layout to fill width rather than stretching shapes: circles must stay perfectly circular, letters undistorted. Use equal 24pt margins, 44pt minimum tap targets, 34pt bottom and 62pt top safe areas. DARK THEME REQUIRED: full background #0E1013 graphite black, surfaces #171A1F, warm ivory text #F3F1E8, secondary #9AA3AE, signal yellow accent #E6D84A. NO white background, NO blue, NO teal. Left-align Towerless wordmark like transmitting state. Keep Start circular at 136pt.

## 01-transmit-on.png

Initial prompt:

Use case: ui-mockup. Deliver a polished pixel-perfect flat iPhone app screen for Towerless, a precision long-wave time transmitter for radio-controlled watches. Output portrait 1290 x 2796 pixels, aspect 215:466. Entire image is the screen edge to edge, NO phone hardware frame, NO perspective, NO external margins or captions. iPhone safe areas: top 62pt, bottom 34pt. Logical canvas 430x932 pt at 3x. Status bar 9:41, cellular and battery. Instrument panel aesthetic, calm clear high-end lab readout, NOT generic SaaS cards. Background #0E1013, surface #171A1F, text #F3F1E8, secondary #9AA3AE, separators #30353D, single yellow accent #E6D84A, warning red #E8978F only when relevant. SF Pro/system sans body, SF Mono tabular numerals. Precise 8pt spacing, margins 24pt, radii 8/14/28pt, minimum targets 44pt. Title 28pt semibold, body 16pt, meta 12pt. Crisp vector-like UI rendering and perfectly readable exact English text. Avoid brand logos, blue, teal, decorative gradients. Top small wordmark "Towerless" with gear and share buttons. Big SF Mono time "10:42:07" 56pt, date "Tue 9 Dec · JST (UTC+9)". Pill "JJY · 60 kHz ▾". Main instrument section label "TIME CODE" and right "07 / 60". A SINGLE row of EXACTLY 60 narrow cells, each shows a short/long/marker pulse with heights 8/16/24pt; current 8th cell outlined yellow; small grouping labels "min · hour · day · year" below, tiny legend "0  1  M". Subtle grid waveform panel with clearly squared amplitude envelope. Accuracy line "+12 ms vs network time", small "Output: iPhone speaker". Placement coach card: clean diagram of generic watch face down against bottom edge of phone, no brand; header "PLACEMENT COACH", instruction "Face down at bottom speaker", next "Rotate 90° in 1:30". Huge circular 136pt action centered in lower thumb area. Bottom tab bar Transmit (selected yellow), My Watches, Guide; home indicator. TRANSMITTING state: active yellow square pulse waveform synchronized to current time-code cell, status "Transmitting · 00:07". Large 136pt action is graphite with yellow ring showing seven seconds of minute progress, square stop glyph and "Stop". A separate tappable "My watch synced" text button above tabs.

Final targeted revision (previous output used as the reference image):

Recompose this design into a correctly proportioned iPhone screenshot: aspect ratio EXACTLY 1290:2796 (0.46137 width/height), matching a 430x932pt canvas. Full bleed screen, no device frame. Preserve every text and feature. Reflow layout to fill width rather than stretching shapes: circles must stay perfectly circular, letters undistorted. Use equal 24pt margins, 44pt minimum tap targets, 34pt bottom and 62pt top safe areas. DARK THEME REQUIRED: full background #0E1013 graphite black, surfaces #171A1F, warm ivory text #F3F1E8, secondary #9AA3AE, signal yellow accent #E6D84A. NO white background, NO blue, NO teal. Fix minute ring: displayed time 10:42:07 and 07/60 means exactly 7/60 of ring circumference is yellow, remaining 53/60 graphite. Clockwise arc begins at 12 o'clock, goes ONLY 42 degrees clockwise. No nearly full yellow ring. Stop circle 136pt. Keep active waveform.

## 02-stations.png

Initial prompt:

Use case: ui-mockup. Deliver a polished pixel-perfect flat iPhone app screen for Towerless, a precision long-wave time transmitter for radio-controlled watches. Output portrait 1290 x 2796 pixels, aspect 215:466. Entire image is the screen edge to edge, NO phone hardware frame, NO perspective, NO external margins or captions. iPhone safe areas: top 62pt, bottom 34pt. Logical canvas 430x932 pt at 3x. Status bar 9:41, cellular and battery. Instrument panel aesthetic, calm clear high-end lab readout, NOT generic SaaS cards. Background #0E1013, surface #171A1F, text #F3F1E8, secondary #9AA3AE, separators #30353D, single yellow accent #E6D84A, warning red #E8978F only when relevant. SF Pro/system sans body, SF Mono tabular numerals. Precise 8pt spacing, margins 24pt, radii 8/14/28pt, minimum targets 44pt. Title 28pt semibold, body 16pt, meta 12pt. Crisp vector-like UI rendering and perfectly readable exact English text. Avoid brand logos, blue, teal, decorative gradients. Station picker modal sheet over a dimmed transmit screen. Rounded top corners 28pt, drag handle, title "Choose station", small "Match your watch’s home city", close x. SIX roomy rows with radio choice circles: "WWVB" / "60 kHz · United States" / "UTC−7 · MST"; "JJY 40" / "40 kHz · Japan" / "UTC+9 · JST"; "JJY 60" / "60 kHz · Japan" / "UTC+9 · JST" selected yellow plus tag "Recommended for your region"; "DCF77" / "77.5 kHz · Germany" / "UTC+1 / +2 · CET / CEST"; "MSF" / "60 kHz · United Kingdom" / "UTC+0 / +1 · GMT / BST"; "BPC" / "68.5 kHz · China" / "UTC+8 · CST". Footer note "Choose a station your watch supports." Button "Use JJY 60".

Final targeted revision (previous output used as the reference image):

Recompose this design into a correctly proportioned iPhone screenshot: aspect ratio EXACTLY 1290:2796 (0.46137 width/height), matching a 430x932pt canvas. Full bleed screen, no device frame. Preserve every text and feature. Reflow layout to fill width rather than stretching shapes: circles must stay perfectly circular, letters undistorted. Use equal 24pt margins, 44pt minimum tap targets, 34pt bottom and 62pt top safe areas. DARK THEME REQUIRED: full background #0E1013 graphite black, surfaces #171A1F, warm ivory text #F3F1E8, secondary #9AA3AE, signal yellow accent #E6D84A. NO white background, NO blue, NO teal.

## 03-watches.png

Initial prompt:

Use case: ui-mockup. Deliver a polished pixel-perfect flat iPhone app screen for Towerless, a precision long-wave time transmitter for radio-controlled watches. Output portrait 1290 x 2796 pixels, aspect 215:466. Entire image is the screen edge to edge, NO phone hardware frame, NO perspective, NO external margins or captions. iPhone safe areas: top 62pt, bottom 34pt. Logical canvas 430x932 pt at 3x. Status bar 9:41, cellular and battery. Instrument panel aesthetic, calm clear high-end lab readout, NOT generic SaaS cards. Background #0E1013, surface #171A1F, text #F3F1E8, secondary #9AA3AE, separators #30353D, single yellow accent #E6D84A, warning red #E8978F only when relevant. SF Pro/system sans body, SF Mono tabular numerals. Precise 8pt spacing, margins 24pt, radii 8/14/28pt, minimum targets 44pt. Title 28pt semibold, body 16pt, meta 12pt. Crisp vector-like UI rendering and perfectly readable exact English text. Avoid brand logos, blue, teal, decorative gradients. My Watches tab selected. Header "My Watches", yellow plus action. Small "1 watch saved · Free". One large watch card with a generic analog watch tiny illustration, "Everyday watch", "JJY · 60 kHz", "Watch zone  UTC+9", "Best position  Face down · 90°", "Last synced  3 days ago", 7 tiny history dots distinguished filled success / hollow failed and labelled "6 synced · 1 failed". Action on card "Transmit to this watch". Below a second outlined empty slot "Add another watch" with PRO badge and small "Unlimited watches with Pro". Keep much breathing space, subtle thin time-code decoration lower. Tabs Transmit, My Watches selected, Guide.

Final targeted revision (previous output used as the reference image):

Recompose this design into a correctly proportioned iPhone screenshot: aspect ratio EXACTLY 1290:2796 (0.46137 width/height), matching a 430x932pt canvas. Full bleed screen, no device frame. Preserve every text and feature. Reflow layout to fill width rather than stretching shapes: circles must stay perfectly circular, letters undistorted. Use equal 24pt margins, 44pt minimum tap targets, 34pt bottom and 62pt top safe areas. DARK THEME REQUIRED: full background #0E1013 graphite black, surfaces #171A1F, warm ivory text #F3F1E8, secondary #9AA3AE, signal yellow accent #E6D84A. NO white background, NO blue, NO teal. Remove fake date and decorative timestamp near bottom, show only a subtle inactive time-code graphic.

## 03-watches-empty.png

Initial prompt:

undefinedMy Watches empty state. Header "My Watches" with plus. Main warm empty illustration: one generic analog watch with dotted pulse line. Title "Your watch, remembered." Subtitle "Save its station and best position for next time." One intentionally ghosted example card labelled "EXAMPLE", "Everyday watch", "JJY · 60 kHz", "Face down at bottom speaker". Wide yellow "Add my watch" button. Small "Your first watch is free." Lots of breathing space. Bottom tabs My Watches selected.

Final targeted revision (previous output used as the reference image):

Recompose this design into a correctly proportioned iPhone screenshot: aspect ratio EXACTLY 1290:2796 (0.46137 width/height), matching a 430x932pt canvas. Full bleed screen, no device frame. Preserve every text and feature. Reflow layout to fill width rather than stretching shapes: circles must stay perfectly circular, letters undistorted. Use equal 24pt margins, 44pt minimum tap targets, 34pt bottom and 62pt top safe areas. DARK THEME REQUIRED: full background #0E1013 graphite black, surfaces #171A1F, warm ivory text #F3F1E8, secondary #9AA3AE, signal yellow accent #E6D84A. NO white background, NO blue, NO teal. Replace bottom tabs with correct order: Transmit, My Watches (selected yellow), Guide. Draw a clean generic ivory watch illustration with yellow signal, no brown or orange. Keep example watch card and Add my watch action.

## 04-synced.png

Initial prompt:

undefinedResult screen, no tab bar. Top "SESSION COMPLETE", close x. Big circular yellow outlined success check. Large title "Synced!" second line "Synced in 3 min 12 s". Small line "Confirmed by you". Elegant single instrument log bounded by hairline rules, rows "Station  JJY · 60 kHz", "Transmit mode  Mode 1 · Fixed", "Position  Face down · 90°", "Time source  Network · +12 ms". Below yellow wide primary "Save to watch", outlined secondary "Share", plain "Done". Small 60-pulse decorative strip above buttons. NO review stars, confetti, or rating popups.

Final targeted revision (previous output used as the reference image):

Recompose this design into a correctly proportioned iPhone screenshot: aspect ratio EXACTLY 1290:2796 (0.46137 width/height), matching a 430x932pt canvas. Full bleed screen, no device frame. Preserve every text and feature. Reflow layout to fill width rather than stretching shapes: circles must stay perfectly circular, letters undistorted. Use equal 24pt margins, 44pt minimum tap targets, 34pt bottom and 62pt top safe areas. DARK THEME REQUIRED: full background #0E1013 graphite black, surfaces #171A1F, warm ivory text #F3F1E8, secondary #9AA3AE, signal yellow accent #E6D84A. NO white background, NO blue, NO teal.

## 05-guide.png

Initial prompt:

undefinedGuide tab selected. Header "Guide". Editorial intro "A better signal starts here." First section "START MANUAL RECEIVE" with four roomy rows, title and subtitle: "Casio" / "Find manual receive on your model", "Citizen" / "Start an on-demand reception", "Seiko" / "Check your model’s receive controls", "Clocks" / "Find the receive or wave button". Second section "GET A RELIABLE SYNC", four rows: "Placement" / "Find the antenna’s best position", "Supported stations" / "Match the station to your watch", "Why Bluetooth doesn’t work" / "Use the phone speaker or wired audio", "Hearing safety" / "Keep the speaker away from your ears". Each simple line icon and chevron, no brand logos. Bottom tabs Transmit, My Watches, Guide selected.

Final targeted revision (previous output used as the reference image):

Recompose this design into a correctly proportioned iPhone screenshot: aspect ratio EXACTLY 1290:2796 (0.46137 width/height), matching a 430x932pt canvas. Full bleed screen, no device frame. Preserve every text and feature. Reflow layout to fill width rather than stretching shapes: circles must stay perfectly circular, letters undistorted. Use equal 24pt margins, 44pt minimum tap targets, 34pt bottom and 62pt top safe areas. DARK THEME REQUIRED: full background #0E1013 graphite black, surfaces #171A1F, warm ivory text #F3F1E8, secondary #9AA3AE, signal yellow accent #E6D84A. NO white background, NO blue, NO teal. Guide selected tab must be yellow, never blue.

## 06-paywall.png

Initial prompt:

Change ONLY the color theme of this paywall to DARK MODE. Background #0E1013, feature row surfaces #171A1F, all main text warm ivory #F3F1E8, secondary #9AA3AE, accent pale signal yellow #E6D84A. Yellow Unlock Pro button with graphite text. No white page background. Preserve all exact words, feature order, layout, no missing controls. Adapt to portrait 1290x2796 iPhone screen aspect 0.461, with top/bottom safe areas and balanced whitespace. Crisp instrument panel look, not glossy.

## 07-settings.png

Initial prompt:

Use case: ui-mockup. Deliver a polished pixel-perfect flat iPhone app screen for Towerless, a precision long-wave time transmitter for radio-controlled watches. Output portrait 1290 x 2796 pixels, aspect 215:466. Entire image is the screen edge to edge, NO phone hardware frame, NO perspective, NO external margins or captions. iPhone safe areas: top 62pt, bottom 34pt. Logical canvas 430x932 pt at 3x. Status bar 9:41, cellular and battery. Instrument panel aesthetic, calm clear high-end lab readout, NOT generic SaaS cards. Background #0E1013, surface #171A1F, text #F3F1E8, secondary #9AA3AE, separators #30353D, single yellow accent #E6D84A, warning red #E8978F only when relevant. SF Pro/system sans body, SF Mono tabular numerals. Precise 8pt spacing, margins 24pt, radii 8/14/28pt, minimum targets 44pt. Title 28pt semibold, body 16pt, meta 12pt. Crisp vector-like UI rendering and perfectly readable exact English text. Avoid brand logos, blue, teal, decorative gradients. Settings screen no tabs; back chevron "Transmit", title "Settings". Top compact Pro card with yellow pulse ring and "Towerless Pro" / "More control. One-time unlock." / chevron. Below ordered rows EXACTLY: "Language" value "English"; "Privacy Policy" external-link icon; "Time source" value "Network"; "Watch time zone" value "Station default" plus PRO badge; "Transmit mode" value "Automatic" plus PRO badge; "Hearing reminder" toggle ON yellow; "Rate Towerless" chevron; "Send feedback" chevron; "Restore purchases" chevron; "Version" value "1.0". Thin hairline separators, 52pt rows minimum. Footer "Keep the speaker away from your ears."

Final targeted revision (previous output used as the reference image):

Recompose this design into a correctly proportioned iPhone screenshot: aspect ratio EXACTLY 1290:2796 (0.46137 width/height), matching a 430x932pt canvas. Full bleed screen, no device frame. Preserve every text and feature. Reflow layout to fill width rather than stretching shapes: circles must stay perfectly circular, letters undistorted. Use equal 24pt margins, 44pt minimum tap targets, 34pt bottom and 62pt top safe areas. DARK THEME REQUIRED: full background #0E1013 graphite black, surfaces #171A1F, warm ivory text #F3F1E8, secondary #9AA3AE, signal yellow accent #E6D84A. NO white background, NO blue, NO teal.

## 08-share-card.png

Initial prompt:

Use case: ui-mockup. Deliver a polished pixel-perfect flat iPhone app screen for Towerless, a precision long-wave time transmitter for radio-controlled watches. Output portrait 1290 x 2796 pixels, aspect 215:466. Entire image is the screen edge to edge, NO phone hardware frame, NO perspective, NO external margins or captions. iPhone safe areas: top 62pt, bottom 34pt. Logical canvas 430x932 pt at 3x. Status bar 9:41, cellular and battery. Instrument panel aesthetic, calm clear high-end lab readout, NOT generic SaaS cards. Background #0E1013, surface #171A1F, text #F3F1E8, secondary #9AA3AE, separators #30353D, single yellow accent #E6D84A, warning red #E8978F only when relevant. SF Pro/system sans body, SF Mono tabular numerals. Precise 8pt spacing, margins 24pt, radii 8/14/28pt, minimum targets 44pt. Title 28pt semibold, body 16pt, meta 12pt. Crisp vector-like UI rendering and perfectly readable exact English text. Avoid brand logos, blue, teal, decorative gradients. OVERRIDE canvas to 1080x1350 pixels portrait 4:5, NO iPhone status bar, NO tab bar, NO home indicator. This is an exportable results card. Margin 80px. Tiny uppercase "SYNC COMPLETE", large "Synced in 3 min", station "JJY · 60 kHz", secondary "Japan · UTC+9". Hero graphic across middle: EXACTLY 60 yellow short/long/marker time-code pulses in a single horizontal row with tiny group labels "min · hour · day · year". Strong whitespace and subtle instrument ticks. Footer "Synced with Towerless" and small square-wave circle emblem. No personal watch name, no controls, no fabricated precision badge.

## 09-components.png

Initial prompt:

Use case: ui-mockup. Deliver a polished pixel-perfect flat iPhone app screen for Towerless, a precision long-wave time transmitter for radio-controlled watches. Output portrait 1290 x 2796 pixels, aspect 215:466. Entire image is the screen edge to edge, NO phone hardware frame, NO perspective, NO external margins or captions. iPhone safe areas: top 62pt, bottom 34pt. Logical canvas 430x932 pt at 3x. Status bar 9:41, cellular and battery. Instrument panel aesthetic, calm clear high-end lab readout, NOT generic SaaS cards. Background #0E1013, surface #171A1F, text #F3F1E8, secondary #9AA3AE, separators #30353D, single yellow accent #E6D84A, warning red #E8978F only when relevant. SF Pro/system sans body, SF Mono tabular numerals. Precise 8pt spacing, margins 24pt, radii 8/14/28pt, minimum targets 44pt. Title 28pt semibold, body 16pt, meta 12pt. Crisp vector-like UI rendering and perfectly readable exact English text. Avoid brand logos, blue, teal, decorative gradients. Design system component sheet on 430x932pt logical canvas, no iOS status bar or tab navigation wrapper. Title "Towerless / Components", small "Dark · 3× · points". Dense but legible organized layout rows with labels and exact size captions. Station pill "JJY · 60 kHz ▾" caption "44h · r22"; six time-code cells showing 0 / 1 / M and idle/current variants caption "pitch 6 · pulse 0.2 / 0.5 / 0.8 s"; active yellow square waveform caption "2pt stroke · 8pt grid"; three 96pt demonstration round buttons Start / Stop / disabled caption "Production Ø136 · ring 3"; placement coach compact "Face down at bottom speaker" / "Rotate 90° · 1:30" caption "r14 · inset 16"; muted red warning banner "Bluetooth output" / "Use the iPhone speaker. Continue anyway" caption "min 64h · r14"; list row "Language   English ›" / yellow toggle row "Hearing reminder"; PRO badge yellow outlined; sample tab bar Transmit / My Watches / Guide; primary "Unlock Pro" and secondary "Restore purchases" buttons caption "52h · r14". Bottom small token swatches "#0E1013 #171A1F #F3F1E8 #E6D84A". Use exact dimensions as annotation, body system sans/SF Mono numbers.

Final targeted revision (previous output used as the reference image):

Recompose this design into a correctly proportioned iPhone screenshot: aspect ratio EXACTLY 1290:2796 (0.46137 width/height), matching a 430x932pt canvas. Full bleed screen, no device frame. Preserve every text and feature. Reflow layout to fill width rather than stretching shapes: circles must stay perfectly circular, letters undistorted. Use equal 24pt margins, 44pt minimum tap targets, 34pt bottom and 62pt top safe areas. DARK THEME REQUIRED: full background #0E1013 graphite black, surfaces #171A1F, warm ivory text #F3F1E8, secondary #9AA3AE, signal yellow accent #E6D84A. NO white background, NO blue, NO teal.

## 01-transmit-idle-light.png

Initial prompt:

Recolor this exact Towerless screen to LIGHT mode. Preserve every UI element, text, hierarchy and layout. Canvas 1290x2796 portrait iPhone 6.7 inch. Background #F7F6F1, surfaces #FFFFFF, text #15171A, secondary #59616B, separators #D5D8DC. Active yellow must be dark mustard #84740C with white text when filled, never bright yellow text on white. Keep flat idle waveform and Start state.

Final targeted revision (previous output used as the reference image):

Recompose this design into a correctly proportioned iPhone screenshot: aspect ratio EXACTLY 1290:2796 (0.46137 width/height), matching a 430x932pt canvas. Full bleed screen, no device frame. Preserve every text and feature. Reflow layout to fill width rather than stretching shapes: circles must stay perfectly circular, letters undistorted. Use equal 24pt margins, 44pt minimum tap targets, 34pt bottom and 62pt top safe areas. LIGHT theme: background #F7F6F1, surface white, ink #15171A, secondary #59616B, mustard accent #84740C, white on filled mustard buttons.

## 06-paywall-light.png

Initial prompt:

undefinedPaywall no tab bar, close x. Small yellow circular square-wave emblem, title "Towerless Pro", subtitle "More control. Every watch." Small capsule "ONE-TIME PURCHASE". Five generous feature rows with simple line icons: "Watch time-zone override" / "Set the time your watch should receive"; "Auto-rotating transmit modes" / "Try different signal settings"; "Unlimited watches & history" / "Remember every successful setup"; "Sync reminders" / "Keep a regular routine"; "Lock-screen countdown" / "Follow progress at a glance". Bottom price "$2.99 · one-time", small "Design price placeholder · Store price shown in app". Large yellow "Unlock Pro" button, footer "Restore purchases" and "Privacy Policy". Tiny "Free sync and lock-screen transmission stay included." No subscriptions or trials. Generated light version retained as the light deliverable.

Final targeted revision (previous output used as the reference image):

Recompose this design into a correctly proportioned iPhone screenshot: aspect ratio EXACTLY 1290:2796 (0.46137 width/height), matching a 430x932pt canvas. Full bleed screen, no device frame. Preserve every text and feature. Reflow layout to fill width rather than stretching shapes: circles must stay perfectly circular, letters undistorted. Use equal 24pt margins, 44pt minimum tap targets, 34pt bottom and 62pt top safe areas. LIGHT theme: background #F7F6F1, surface white, ink #15171A, secondary #59616B, mustard accent #84740C, white on filled mustard buttons.

## 01-transmit-on-zh.png

Initial prompt:

Translate this exact UI to Simplified Chinese, preserving the dark graphite/yellow design, diagram, hierarchy, active waveform, time and station. Canvas 1290x2796. Exact copy: Towerless => 电波校时; Tue 9 Dec · JST (UTC+9) => 12月9日 周二 · 日本时间 (UTC+9); TIME CODE => 时间码; min => 分; hour => 时; day => 日; year => 年; Transmitting · 00:07 => 发射中 · 00:07; +12 ms vs network time => 与网络时间相差 +12 毫秒; Output: iPhone speaker => 输出：iPhone 扬声器; PLACEMENT COACH => 摆放教练; Face down at bottom speaker => 表面朝下，贴近底部扬声器; Rotate 90° in 1:30 => 1:30 后旋转 90°; Stop => 停止; My watch synced => 对上了; Transmit => 发射; My Watches => 我的表; Guide => 指南. Use excellent PingFang Chinese typography. Keep JJY · 60 kHz and all numerals.

Final targeted revision (previous output used as the reference image):

Recompose this design into a correctly proportioned iPhone screenshot: aspect ratio EXACTLY 1290:2796 (0.46137 width/height), matching a 430x932pt canvas. Full bleed screen, no device frame. Preserve every text and feature. Reflow layout to fill width rather than stretching shapes: circles must stay perfectly circular, letters undistorted. Use equal 24pt margins, 44pt minimum tap targets, 34pt bottom and 62pt top safe areas. DARK THEME REQUIRED: full background #0E1013 graphite black, surfaces #171A1F, warm ivory text #F3F1E8, secondary #9AA3AE, signal yellow accent #E6D84A. NO white background, NO blue, NO teal. Fix minute ring: displayed time 10:42:07 and 07/60 means exactly 7/60 of ring circumference is yellow, remaining 53/60 graphite. Clockwise arc begins at 12 o'clock, goes ONLY 42 degrees clockwise. No nearly full yellow ring. Stop circle 136pt. Keep active waveform.
