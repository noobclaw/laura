# Rootpass — ASO plan (M1)

Rule: no competitor names or trademarks anywhere (Construction Master, Pipe Trades Pro, Calculated Industries, Pipe Fitter's Blue Book). `store/listing.py` asserts this.

## Primary terms (en-US)
| Term | Field | Why |
|---|---|---|
| pipe fitter / pipefitting | name + keywords | the trade word people search; Apple splits words, so "pipe" + "fitter" cover "pipe fitter calculator" |
| calc / calculator | name | intent word |
| offset, rolling | subtitle + keywords | the #1 calculation fitters look up |
| template, 1:1 | subtitle | our wedge — free tier prints it |
| fishmouth, cope, saddle, miter | keywords | how welders name the cut; pure long tail, weak competition |
| takeout, tee, layout, welder | keywords | secondary |
Name and subtitle words are not repeated in keywords (Apple indexes them already).

## Other locales
Each locale uses the trade words of that market, not literal translations: es-MX *tubero / boca de pescado / desvío rodante*, de *Rohrleger / Fischmaul / Raumversatz*, fr *tuyauteur / gueule de loup / dévoiement*, pt-BR *boca de lobo*, it *bocca di lupo / sfalsamento*, ja *配管 / 魚口 / 型紙*, zh *管工 / 魚嘴 / 放樣*, ko *배관 / 피시마우스*.
es-MX matters most after en-US: a large share of US pipe and welding crews read Spanish first, and no tool in the category is localized.

## Screenshots (order)
1. Offset answer on first screen — "Offsets in seconds"
2. Template preview + page count — "Print 1:1 fish-mouth templates"
3. Rolling offset 3D box — "Rolling offsets you can turn"
4. Paper on the pipe (printed sheet) — "Tape it on. Trace. Cut."
5. Pipe data — "Every size to 48\""
6. Price card — "One payment. No subscription."
Source: CI `ui-shots/<lang>/` (en, es, zh-Hant, ja, de); other locales fall back to en.

## Review after launch
After 14 days pull ASC search-term impressions; swap the weakest keyword per locale. Don't change the name in the first 30 days.
