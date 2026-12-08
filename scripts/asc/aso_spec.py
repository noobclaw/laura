#!/usr/bin/env python3
"""Builds store-aso/spec.json for scripts/asc/aso.py (ASO update, 2026-12-08).

Targets come from the 12-08 iTunes search check (keywords branch): long-tail
words whose top-10 results are mostly small apps. Rules enforced below:
name/subtitle <= 30, keywords <= 100 with no spaces after commas, no word that
already sits in the name or subtitle, and no other app's name or trademark.

NOTE (2026-12-08, redesign release): store-aso/spec.json has since been edited
directly (redesign release notes in every locale, zh-Hans listings for AstroPile
and PicWorks, GoldenScout en-US description). Running this script again would
overwrite those edits; port them here first.
"""
import json, os, re, sys

BANNED = ["anki", "quizlet", "snorelab", "shuteye", "astroshader", "photopills", "sun seeker",
          "heavens-above", "starstax", "remini", "notability", "otter", "pillow", "timestamp camera pro"]

GOLDEN_DESC = """Know your light before you shoot. GoldenScout is a fast, offline planner for photographers, filmmakers and anyone who chases good light. Pick a spot, pick a date, and see exactly when — and from which compass direction — the sun and moon will light your scene.

Everything is computed on your device with deterministic astronomy math. There is no account, no ads, and no network permission at all — your locations never leave your phone.

WHAT YOU GET
• Golden hour & blue hour — precise morning and evening start and end times, the minutes photographers actually plan around.
• Sunrise & sunset — to the minute, each with the sun's compass bearing so you know which way it breaks the horizon.
• Sun & moon compass — a live rose plots the current sun and moon direction and altitude; hold your phone up and the rose aligns to where you're pointing.
• Solar noon & peak sun altitude — judge harsh light and shadow length.
• Moon phase & illumination — plus moonrise and moonset (Pro).
• Any location — use your current GPS position or save your favorite shooting spots by name.
• Any date (Pro) — move forward or back to plan a shoot days or months ahead.

PRIVACY BY DESIGN
The sun and moon almanac is pure on-device calculation; GPS and the compass are local sensors. Nothing is uploaded, tracked, or shared. Times are shown in your device's time zone.

FREE VS PRO
Free: today's light for your current location.
Pro (one-time purchase): plan any date, save unlimited shooting spots, and full moon details. No subscription — buy it once, keep it.

Plan the light. Catch the moment."""

WHATS_NEW = {
    "en": "• New \"Rate this app\" row in Settings.\n• After you've used the app a few times, iOS may ask once for a rating — never more than every 90 days, never on first launch.\n• Store page refreshed.",
    "zh-Hans": "• 设置页新增「给我们评分」。\n• 用过几次之后，系统可能会请你评分一次；90 天内不会再问，首次打开不会弹。\n• 商店页更新。",
    "zh-Hant": "• 設定頁新增「給我們評分」。\n• 用過幾次之後，系統可能會請你評分一次；90 天內不會再問，首次開啟不會彈出。\n• 商店頁更新。",
}

# bundle: version, primary, {locale: (name, subtitle, keywords)}; en-GB/AU/CA copy en-US text with own keywords.
APPS = {
    "com.noobclaw.remcard": ("1.2.2", "en-US", {
        "en-US": ("Remcard: FSRS Flashcards", "Spaced Repetition, Offline",
                  "study,memorize,vocabulary,flashcard,maker,cards,decks,learn,exam,language,quiz,apkg,csv,memory"),
        "en-GB": (None, None, "revision,revise,gcse,a-level,memorise,vocab,spelling,flashcard,cards,decks,exam,quiz,csv"),
        "en-AU": (None, None, "hsc,vce,atar,uni,memorise,vocab,flashcard,cards,decks,study,exam,quiz,languages,csv"),
        "en-CA": (None, None, "study,memorize,vocab,french,flashcard,maker,cards,decks,learn,exam,quiz,apkg,csv,memory"),
        "zh-Hans": (None, None, "记忆卡,背单词,间隔重复,闪卡,复习,学习,记忆,SRS,FSRS,离线,考试,单词,刷题,卡片"),
    }),
    "com.noobclaw.daycount": ("1.1.4", "en-US", {
        "en-US": ("Daybird: Days Until Countdown", "Countdown widget for big days",
                  "anniversary,birthday,event,date,counter,timer,holiday,vacation,wedding,exam,since,tracker,reminder"),
        "en-GB": (None, None, "anniversary,birthday,event,date,counter,holiday,wedding,exam,since,tracker,christmas,trip"),
        "en-AU": (None, None, "anniversary,birthday,event,date,counter,holiday,wedding,exam,since,tracker,school,trip"),
        "en-CA": (None, None, "anniversary,birthday,event,date,counter,timer,holiday,vacation,wedding,exam,since,tracker"),
    }),
    "com.noobclaw.echojot": ("1.2.1", "en-US", {
        "en-US": ("EchoJot: Offline Dictation", "Private voice notes to text",
                  "speech,transcribe,transcription,memo,recorder,dictate,whisper,talk,typing,journal,lecture,audio"),
        "en-GB": (None, None, "speech,transcribe,transcription,memo,recorder,dictate,whisper,talk,typing,diary,lecture,audio"),
        "en-AU": (None, None, "speech,transcribe,transcription,memo,recorder,dictate,whisper,talk,typing,journal,uni,audio"),
        "en-CA": (None, None, "speech,transcribe,transcription,memo,recorder,dictate,whisper,talk,typing,journal,lecture,audio"),
    }),
    "com.noobclaw.fieldstamp": ("1.1.3", "en-US", {
        "en-US": ("SiteStamp: GPS Geotag Camera", "Timestamp & location on photos",
                  "coordinates,survey,inspection,field,site,watermark,stamp,construction,evidence,compass,altitude,map"),
        "en-GB": (None, None, "coordinates,survey,inspection,field,site,watermark,stamp,construction,evidence,compass,grid"),
        "en-AU": (None, None, "coordinates,survey,inspection,field,site,watermark,stamp,construction,evidence,compass,farm"),
        "en-CA": (None, None, "coordinates,survey,inspection,field,site,watermark,stamp,construction,evidence,compass,map"),
    }),
    "com.noobclaw.goldenscout": ("1.1.2", "en-US", {
        "en-US": ("GoldenScout: Golden Hour", "Blue hour & sun path planner",
                  "sunset,sunrise,position,tracker,photography,photo,moon,phase,light,compass,twilight,landscape,magic"),
        "en-GB": ("GoldenScout: Golden Hour", "Blue hour & sun path planner",
                  "sunset,sunrise,position,tracker,photography,photo,moon,phase,light,compass,twilight,landscape,magic"),
        "en-AU": ("GoldenScout: Golden Hour", "Blue hour & sun path planner",
                  "sunset,sunrise,position,tracker,photography,photo,moon,phase,light,compass,twilight,beach,magic"),
        "en-CA": ("GoldenScout: Golden Hour", "Blue hour & sun path planner",
                  "sunset,sunrise,position,tracker,photography,photo,moon,phase,light,compass,twilight,landscape,magic"),
    }),
    "com.noobclaw.orbit": ("1.1.3", "en-US", {
        "en-US": ("Orbit: Satellite Pass Alerts", "ISS & Starlink flyover times",
                  "tracker,space,station,tiangong,hubble,stargazing,visible,overhead,predict,offline,night,sky,flyby"),
        "en-GB": (None, None, "tracker,space,station,tiangong,hubble,stargazing,visible,overhead,predict,offline,night,sky"),
        "en-AU": (None, None, "tracker,space,station,tiangong,hubble,stargazing,visible,overhead,predict,offline,night,sky"),
        "en-CA": (None, None, "tracker,space,station,tiangong,hubble,stargazing,visible,overhead,predict,offline,night,sky"),
    }),
    "com.noobclaw.astropile": ("1.1.0", "en-US", {
        "en-US": ("AstroPile: Astro Photo Stacker", "Stack Milky Way & star trails",
                  "astrophotography,night,sky,image,stacking,align,noise,reduction,median,deep,space,telescope,exposure"),
        "en-GB": (None, None, "astrophotography,night,sky,image,stacking,align,noise,reduction,median,deep,space,telescope"),
        "en-AU": (None, None, "astrophotography,night,sky,image,stacking,align,noise,reduction,median,deep,space,outback"),
        "en-CA": (None, None, "astrophotography,night,sky,image,stacking,align,noise,reduction,median,deep,space,aurora"),
    }),
    "com.noobclaw.autosnore": ("1.1.3", "en-US", {
        "en-US": ("AutoSnore: Snore Recorder", "Sleep talk & snoring tracker",
                  "apnea,detector,monitor,log,night,audio,sounds,talking,offline,private,partner,noise,bedroom"),
        "en-GB": (None, None, "apnea,detector,monitor,log,night,audio,sounds,talking,offline,private,partner,noise,bedroom"),
        "en-AU": (None, None, "apnea,detector,monitor,log,night,audio,sounds,talking,offline,private,partner,noise,bedroom"),
        "en-CA": (None, None, "apnea,detector,monitor,log,night,audio,sounds,talking,offline,private,partner,noise,bedroom"),
    }),
    "com.noobclaw.photolift": ("1.1.1", "en-US", {
        "en-US": ("PixelLift: AI Photo Upscaler", "Restore old & blurry photos",
                  "enhancer,unblur,sharpen,denoise,quality,clear,resolution,pixelated,scan,vintage,picture,4k,hd,fix"),
        "en-GB": (None, None, "enhancer,unblur,sharpen,denoise,quality,clear,resolution,pixelated,scan,vintage,picture,4k,hd"),
        "en-AU": (None, None, "enhancer,unblur,sharpen,denoise,quality,clear,resolution,pixelated,scan,vintage,picture,4k,hd"),
        "en-CA": (None, None, "enhancer,unblur,sharpen,denoise,quality,clear,resolution,pixelated,scan,vintage,picture,4k,hd"),
    }),
    "com.noobclaw.picbox": ("1.0.1", "en-US", {
        "en-US": ("PicWorks: Image Compressor", "HEIC to JPG, Remove EXIF data",
                  "resize,converter,webp,png,metadata,strip,gps,batch,crop,watermark,photo,shrink,size,reduce,jpeg"),
        "en-GB": (None, None, "resize,converter,webp,png,metadata,strip,gps,batch,crop,watermark,photo,shrink,size,reduce"),
        "en-AU": (None, None, "resize,converter,webp,png,metadata,strip,gps,batch,crop,watermark,photo,shrink,size,reduce"),
        "en-CA": (None, None, "resize,converter,webp,png,metadata,strip,gps,batch,crop,watermark,photo,shrink,size,reduce"),
    }),
}


def words(s):
    return {w for w in re.split(r"[^a-z0-9一-鿿]+", (s or "").lower()) if w}


def main():
    errors, spec = [], {}
    for bundle, (version, primary, locs) in APPS.items():
        us_name, us_sub, _ = locs["en-US"]
        out = {"version": version, "primaryLocale": primary, "locales": {},
               "whatsNewOther": {"en": WHATS_NEW["en"], "zh": WHATS_NEW["zh-Hans"], "zh-Hant": WHATS_NEW["zh-Hant"]}}
        for loc, (name, sub, kw) in locs.items():
            if loc.startswith("en") and name is None:
                name, sub = us_name, us_sub
            m = {"keywords": kw, "whatsNew": WHATS_NEW.get(loc, WHATS_NEW["en"])}
            if name:
                m["name"], m["subtitle"] = name, sub
            if bundle == "com.noobclaw.goldenscout" and loc.startswith("en"):
                m["description"] = GOLDEN_DESC
                m["supportUrl"] = "https://256btc.com/support/"
            for t in ("name", "subtitle"):
                if m.get(t) and len(m[t]) > 30:
                    errors.append(f"{bundle} {loc} {t} {len(m[t])}>30")
            if len(kw) > 100:
                errors.append(f"{bundle} {loc} keywords {len(kw)}>100")
            if ", " in kw:
                errors.append(f"{bundle} {loc} keywords has spaces after commas")
            low = kw.lower()
            for b in BANNED:
                if b in low:
                    errors.append(f"{bundle} {loc} keywords contain trademark {b!r}")
            shown = words(name) | words(sub) if name else set()
            dup = [k for k in kw.lower().split(",") if k in shown]
            if dup:
                errors.append(f"{bundle} {loc} keywords repeat name/subtitle words: {dup}")
            out["locales"][loc] = m
        spec[bundle] = out
    for e in errors:
        print("!!", e)
    os.makedirs("store-aso", exist_ok=True)
    json.dump(spec, open("store-aso/spec.json", "w"), ensure_ascii=False, indent=1)
    for b, s in spec.items():
        u = s["locales"]["en-US"]
        print(f"{b:28} {u['name']:31} | {u['subtitle']:31} | kw {len(u['keywords'])}")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()
