#!/usr/bin/env python3
"""Fill the Lantern Bay App Store version 1.0 from store/listing.json (idempotent). Never submits.

Steps (each prints what it did): app info localizations (name, subtitle, privacy URL once confirmed),
category, age rating (no objectionable content), availability (all territories except China mainland:
no game licence there), version localizations (description, keywords, promo, support URL), copyright,
build (newest VALID), screenshots (iPhone 6.7"/6.9" set 1290x2796, iPad 13" set 2048x2732),
review screenshot for each tip IAP, review contact + notes when REVIEW_* env vars are given.
"""
import hashlib
import io
import json
import os
import sys
import urllib.request
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ios_testflight import api, all_pages, app_record  # noqa: E402

APP = Path(__file__).resolve().parents[1]
LISTING = json.loads((APP / 'store/listing.json').read_text(encoding='utf-8'))
SHOTS = APP / 'store/screenshots'
PRIVACY = 'https://256btc.com/privacy/lantern-bay/'
SUPPORT = 'https://256btc.com/support/'
SHOT_LANG = {'en-US': 'en', 'zh-Hans': 'zh', 'zh-Hant': 'zh'}  # other locales fall back to en-US
SETS = {'APP_IPHONE_67': ('iphone69', (1290, 2796)), 'APP_IPAD_PRO_3GEN_129': ('ipad13', (2048, 2732))}
TIPS = ['com.laura.lanternbay.tip.small', 'com.laura.lanternbay.tip.medium', 'com.laura.lanternbay.tip.large']


def log(step, value):
    print('LISTING', step, json.dumps(value, ensure_ascii=False))


def png_for(tag, lang, name, size):
    from PIL import Image
    src = SHOTS / f'{tag}-{lang}-{name}.png'
    image = Image.open(src).convert('RGB').resize(size, Image.LANCZOS)
    out = io.BytesIO()
    image.save(out, 'PNG', optimize=True)
    return out.getvalue()


def upload(create_path, rel_name, rel_type, rel_id, file_name, data, kind):
    body = {'data': {'type': kind, 'attributes': {'fileName': file_name, 'fileSize': len(data)},
                     'relationships': {rel_name: {'data': {'type': rel_type, 'id': rel_id}}}}}
    reservation = api(create_path, body, 'POST')['data']
    for op in reservation['attributes']['uploadOperations']:
        chunk = data[op['offset']:op['offset'] + op['length']]
        req = urllib.request.Request(op['url'], data=chunk, method=op['method'])
        for header in op.get('requestHeaders', []):
            req.add_header(header['name'], header['value'])
        urllib.request.urlopen(req, timeout=120).read()
    api(f'{create_path}/{reservation["id"]}', {'data': {'type': kind, 'id': reservation['id'],
        'attributes': {'uploaded': True, 'sourceFileChecksum': hashlib.md5(data).hexdigest()}}}, 'PATCH')
    return reservation['id']


def app_info_part(app_id, privacy_ok):
    info = [i for i in all_pages(f'/v1/apps/{app_id}/appInfos?limit=10')
            if (i['attributes'].get('appStoreState') or i['attributes'].get('state')) != 'READY_FOR_DISTRIBUTION'][0]
    existing = {l['attributes']['locale']: l for l in all_pages(f'/v1/appInfos/{info["id"]}/appInfoLocalizations?limit=50')}
    for locale, text in LISTING.items():
        attrs = {'name': text['name'], 'subtitle': text['subtitle']}
        if privacy_ok:
            attrs['privacyPolicyUrl'] = PRIVACY
        if locale in existing:
            api(f'/v1/appInfoLocalizations/{existing[locale]["id"]}', {'data': {'type': 'appInfoLocalizations',
                'id': existing[locale]['id'], 'attributes': attrs}}, 'PATCH')
            log('app-info-localization', {locale: 'updated'})
        else:
            api('/v1/appInfoLocalizations', {'data': {'type': 'appInfoLocalizations', 'attributes': {'locale': locale, **attrs},
                'relationships': {'appInfo': {'data': {'type': 'appInfos', 'id': info['id']}}}}}, 'POST')
            log('app-info-localization', {locale: 'created'})
    api(f'/v1/appInfos/{info["id"]}', {'data': {'type': 'appInfos', 'id': info['id'], 'relationships': {
        'primaryCategory': {'data': {'type': 'appCategories', 'id': 'GAMES'}},
        'primarySubcategoryOne': {'data': {'type': 'appCategories', 'id': 'GAMES_CARD'}},
        'primarySubcategoryTwo': {'data': {'type': 'appCategories', 'id': 'GAMES_CASUAL'}}}}}, 'PATCH')
    log('category', 'GAMES / CARD + CASUAL')
    age = api(f'/v1/appInfos/{info["id"]}/ageRatingDeclaration')['data']
    enum_keys = {'alcoholTobaccoOrDrugUseOrReferences', 'contests', 'gamblingSimulated', 'gunsOrOtherWeapons',
                 'horrorOrFearThemes', 'matureOrSuggestiveThemes', 'medicalOrTreatmentInformation', 'profanityOrCrudeHumor',
                 'sexualContentGraphicAndNudity', 'sexualContentOrNudity', 'violenceCartoonOrFantasy', 'violenceRealistic',
                 'violenceRealisticProlongedGraphicOrSadistic'}
    skip = {'kidsAgeBand', 'ageRatingOverride', 'ageRatingOverrideV2', 'koreaAgeRatingOverride', 'developerAgeRatingInfoUrl'}
    bool_keys = {'gambling', 'unrestrictedWebAccess', 'lootBox', 'messagingAndChat', 'parentalControls', 'ageAssurance',
                 'userGeneratedContent', 'advertising', 'healthOrWellnessTopics', 'socialMedia'}
    attrs = {}
    for key, value in age['attributes'].items():
        if key in skip:
            continue
        if key in enum_keys:
            attrs[key] = 'NONE'
        elif isinstance(value, bool) or (value is None and key in bool_keys):
            attrs[key] = False
    try:
        api(f'/v1/ageRatingDeclarations/{age["id"]}', {'data': {'type': 'ageRatingDeclarations', 'id': age['id'], 'attributes': attrs}}, 'PATCH')
        log('age-rating', 'all none/false')
    except RuntimeError as error:
        log('age-rating-FAILED', {'error': str(error)[:400], 'keys': sorted(attrs)})


def availability_part(app_id):
    try:
        api(f'/v1/apps/{app_id}/appAvailabilityV2')
        log('availability', 'existing')
        return
    except RuntimeError as error:
        if 'HTTP 404' not in str(error):
            raise
    territories = [t['id'] for t in all_pages('/v1/territories?limit=200')]
    body = {'data': {'type': 'appAvailabilities', 'attributes': {'availableInNewTerritories': True},
                     'relationships': {'app': {'data': {'type': 'apps', 'id': app_id}},
                                       'territoryAvailabilities': {'data': [{'type': 'territoryAvailabilities', 'id': '${' + t + '}'} for t in territories]}}},
            'included': [{'type': 'territoryAvailabilities', 'id': '${' + t + '}', 'attributes': {'available': t != 'CHN'},
                          'relationships': {'territory': {'data': {'type': 'territories', 'id': t}}}} for t in territories]}
    api('/v2/appAvailabilities', body, 'POST')
    log('availability', f'{len(territories) - 1} territories available, China mainland not available')


def version_part(app_id):
    version = [v for v in all_pages(f'/v1/apps/{app_id}/appStoreVersions?limit=20') if v['attributes']['appStoreState'] in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED')][0]
    api(f'/v1/appStoreVersions/{version["id"]}', {'data': {'type': 'appStoreVersions', 'id': version['id'],
        'attributes': {'copyright': '2026 noobclaw'}}}, 'PATCH')
    existing = {l['attributes']['locale']: l for l in all_pages(f'/v1/appStoreVersions/{version["id"]}/appStoreVersionLocalizations?limit=50')}
    ids = {}
    for locale, text in LISTING.items():
        attrs = {'description': text['desc'], 'keywords': text['kw'], 'promotionalText': text['promo'], 'supportUrl': SUPPORT}
        if locale in existing:
            api(f'/v1/appStoreVersionLocalizations/{existing[locale]["id"]}', {'data': {'type': 'appStoreVersionLocalizations',
                'id': existing[locale]['id'], 'attributes': attrs}}, 'PATCH')
            ids[locale] = existing[locale]['id']
        else:
            ids[locale] = api('/v1/appStoreVersionLocalizations', {'data': {'type': 'appStoreVersionLocalizations',
                'attributes': {'locale': locale, **attrs},
                'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': version['id']}}}}}, 'POST')['data']['id']
    log('version-localizations', sorted(ids))
    builds = all_pages(f'/v1/builds?filter[app]={app_id}&filter[processingState]=VALID&sort=-uploadedDate&limit=5')
    if builds:
        api(f'/v1/appStoreVersions/{version["id"]}/relationships/build', {'data': {'type': 'builds', 'id': builds[0]['id']}}, 'PATCH')
        log('build', builds[0]['attributes']['version'])
    for locale, lang in SHOT_LANG.items():
        sets = {s['attributes']['screenshotDisplayType']: s for s in all_pages(f'/v1/appStoreVersionLocalizations/{ids[locale]}/appScreenshotSets?limit=50')}
        for display, (tag, size) in SETS.items():
            names = sorted(p.stem.split(f'{tag}-{lang}-', 1)[1] for p in SHOTS.glob(f'{tag}-{lang}-*.png'))
            if not names:
                log('screenshots-missing', {locale: display})
                continue
            if display in sets:
                current = all_pages(f'/v1/appScreenshotSets/{sets[display]["id"]}/appScreenshots?limit=50')
                if len(current) >= len(names):
                    log('screenshots', {locale: f'{display} existing {len(current)}'})
                    continue
                for shot in current:
                    api(f'/v1/appScreenshots/{shot["id"]}', method='DELETE')
                set_id = sets[display]['id']
            else:
                set_id = api('/v1/appScreenshotSets', {'data': {'type': 'appScreenshotSets', 'attributes': {'screenshotDisplayType': display},
                    'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': ids[locale]}}}}}, 'POST')['data']['id']
            for name in names:
                upload('/v1/appScreenshots', 'appScreenshotSet', 'appScreenshotSets', set_id, f'{tag}-{lang}-{name}.png',
                       png_for(tag, lang, name, size), 'appScreenshots')
            log('screenshots', {locale: f'{display} uploaded {len(names)}'})
    return version


def iap_review_shots(app_id):
    shop = png_for('iphone69', 'en', '7-shop', (1290, 2796))
    for product_id in TIPS:
        rows = [r for r in all_pages(f'/v1/apps/{app_id}/inAppPurchasesV2?filter[productId]={product_id}&limit=50') if r['attributes']['productId'] == product_id]
        iap_id = rows[0]['id']
        try:
            current = api(f'/v2/inAppPurchases/{iap_id}/appStoreReviewScreenshot')
            if current.get('data'):
                log('iap-review-screenshot', {product_id: 'existing'})
                continue
        except RuntimeError as error:
            if 'HTTP 404' not in str(error):
                raise
        upload('/v1/inAppPurchaseAppStoreReviewScreenshots', 'inAppPurchaseV2', 'inAppPurchases', iap_id, 'shop-review.png', shop,
               'inAppPurchaseAppStoreReviewScreenshots')
        state = api(f'/v2/inAppPurchases/{iap_id}')['data']['attributes']['state']
        log('iap-review-screenshot', {product_id: 'uploaded', 'state': state})


def review_part(version):
    needed = ['REVIEW_FIRST_NAME', 'REVIEW_LAST_NAME', 'REVIEW_PHONE', 'REVIEW_EMAIL']
    contact = {}
    if all(os.environ.get(k) for k in needed):
        contact = {'contactFirstName': os.environ['REVIEW_FIRST_NAME'], 'contactLastName': os.environ['REVIEW_LAST_NAME'],
                   'contactPhone': os.environ['REVIEW_PHONE'], 'contactEmail': os.environ['REVIEW_EMAIL']}
    else:
        # User 2026-11-30: use the same App Review contact as Cozy Days (read from this team's ASC; values not logged).
        for other in all_pages('/v1/apps?limit=200&fields[apps]=name,bundleId'):
            if 'cozy days' not in other['attributes']['name'].lower():
                continue
            for v in all_pages(f'/v1/apps/{other["id"]}/appStoreVersions?limit=10'):
                try:
                    detail = api(f'/v1/appStoreVersions/{v["id"]}/appStoreReviewDetail').get('data') or {}
                except RuntimeError:
                    continue
                a = detail.get('attributes', {})
                if a.get('contactEmail') and a.get('contactPhone'):
                    contact = {k: a.get(k) for k in ('contactFirstName', 'contactLastName', 'contactPhone', 'contactEmail')}
                    break
            if contact:
                break
    if not contact:
        log('review-detail', 'skipped: no contact given and none found on Cozy Days')
        return
    log('review-detail-contact', 'copied from Cozy Days' if not os.environ.get('REVIEW_EMAIL') else 'from input')
    notes = (APP / 'store/review-notes.txt').read_text(encoding='utf-8') if (APP / 'store/review-notes.txt').exists() else ''
    attrs = {**contact, 'demoAccountRequired': False, 'notes': notes[:4000]}
    current = None
    try:
        current = api(f'/v1/appStoreVersions/{version["id"]}/appStoreReviewDetail').get('data')
    except RuntimeError as error:
        if 'HTTP 404' not in str(error):
            raise
    if current:
        api(f'/v1/appStoreReviewDetails/{current["id"]}', {'data': {'type': 'appStoreReviewDetails', 'id': current['id'], 'attributes': attrs}}, 'PATCH')
    else:
        api('/v1/appStoreReviewDetails', {'data': {'type': 'appStoreReviewDetails', 'attributes': attrs,
            'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': version['id']}}}}}, 'POST')
    log('review-detail', 'contact and notes set')


def main():
    app_id = app_record()
    steps = [('app-info', lambda: app_info_part(app_id, os.environ.get('PRIVACY_CONFIRMED') == '1')),
             ('availability', lambda: availability_part(app_id))]
    for name, step in steps:
        try:
            step()
        except Exception as error:  # keep going; report every failing step at the end
            log(name + '-FAILED', str(error)[:500])
    version = None
    try:
        version = version_part(app_id)
    except Exception as error:
        log('version-FAILED', str(error)[:500])
    try:
        iap_review_shots(app_id)
    except Exception as error:
        log('iap-review-screenshot-FAILED', str(error)[:500])
    for product_id in TIPS:
        try:
            rows = [r for r in all_pages(f'/v1/apps/{app_id}/inAppPurchasesV2?filter[productId]={product_id}&limit=50') if r['attributes']['productId'] == product_id]
            log('iap-state', {product_id: rows[0]['attributes'].get('state')})
        except Exception as error:
            log('iap-state-FAILED', str(error)[:200])
    if version:
        try:
            review_part(version)
        except Exception as error:
            log('review-detail-FAILED', str(error)[:500])


if __name__ == '__main__':
    main()
