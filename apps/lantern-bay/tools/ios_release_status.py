#!/usr/bin/env python3
"""Read-only: what the App Store version still needs before submission. Prints metadata only."""
import json, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from ios_testflight import api, all_pages, app_record

def safe(path):
    try: return api(path)
    except RuntimeError as e: return {'error': str(e)[:300]}

app_id = app_record()
out = {'app_id': app_id}
versions = all_pages(f'/v1/apps/{app_id}/appStoreVersions?limit=20')
out['versions'] = [{'id': v['id'], **{k: v['attributes'].get(k) for k in ('versionString','platform','appStoreState','releaseType','copyright')}} for v in versions]
infos = all_pages(f'/v1/apps/{app_id}/appInfos?limit=10')
out['app_infos'] = []
for info in infos:
    row = {'id': info['id'], 'state': info['attributes'].get('appStoreState') or info['attributes'].get('state'),
           'age_rating': info['attributes'].get('appStoreAgeRating')}
    locs = all_pages(f'/v1/appInfos/{info["id"]}/appInfoLocalizations?limit=50')
    row['localizations'] = [{'locale': l['attributes']['locale'], 'name': l['attributes'].get('name'), 'subtitle': l['attributes'].get('subtitle'),
                             'privacy_url': l['attributes'].get('privacyPolicyUrl')} for l in locs]
    cat = safe(f'/v1/appInfos/{info["id"]}/primaryCategory')
    row['primary_category'] = (cat.get('data') or {}).get('id') if isinstance(cat.get('data'), dict) else cat.get('error')
    out['app_infos'].append(row)
for v in versions[:1]:
    vl = all_pages(f'/v1/appStoreVersions/{v["id"]}/appStoreVersionLocalizations?limit=50')
    out['version_localizations'] = []
    for l in vl:
        a = l['attributes']
        sets = all_pages(f'/v1/appStoreVersionLocalizations/{l["id"]}/appScreenshotSets?limit=50')
        shots = {s['attributes']['screenshotDisplayType']: len(all_pages(f'/v1/appScreenshotSets/{s["id"]}/appScreenshots?limit=50')) for s in sets}
        out['version_localizations'].append({'locale': a['locale'], 'description': bool(a.get('description')), 'keywords': bool(a.get('keywords')),
            'support_url': a.get('supportUrl'), 'marketing_url': a.get('marketingUrl'), 'promo': bool(a.get('promotionalText')), 'screenshots': shots})
    build = safe(f'/v1/appStoreVersions/{v["id"]}/build')
    out['version_build'] = (build.get('data') or {}).get('attributes', {}).get('version') if isinstance(build.get('data'), dict) else build.get('error', None)
    review = safe(f'/v1/appStoreVersions/{v["id"]}/appStoreReviewDetail')
    out['review_detail'] = (review.get('data') or {}).get('attributes') if isinstance(review.get('data'), dict) else review.get('error', None)
    age = safe(f'/v1/appInfos/{infos[0]["id"]}/ageRatingDeclaration') if infos else {}
    out['age_rating_declared'] = bool((age.get('data') or {}).get('attributes')) if isinstance(age.get('data'), dict) else age.get('error')
avail = safe(f'/v2/appAvailabilities/{app_id}')
out['availability'] = avail.get('data', {}).get('attributes') if 'data' in avail else avail.get('error')
price = safe(f'/v1/apps/{app_id}/appPriceSchedule')
out['price_schedule'] = 'present' if 'data' in price else price.get('error')
privacy = safe(f'/v1/apps/{app_id}/appDataUsages') 
out['privacy_labels_api'] = 'readable' if 'data' in privacy else privacy.get('error')
builds = all_pages(f'/v1/builds?filter[app]={app_id}&sort=-uploadedDate&limit=3&fields[builds]=version,processingState,expired')
out['latest_builds'] = [b['attributes'] for b in builds[:3]]
print('RELEASE_STATUS', json.dumps(out, ensure_ascii=False))
