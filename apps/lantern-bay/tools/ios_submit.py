#!/usr/bin/env python3
"""Submit Lantern Bay 1.0 for App Review together with its 3 tip IAPs.

Only run on the user's explicit go-ahead (2026-11-30 18:10: "直接提交吧"). Prints state only.
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ios_testflight import api, all_pages, app_record  # noqa: E402

TIPS = ['com.laura.lanternbay.tip.small', 'com.laura.lanternbay.tip.medium', 'com.laura.lanternbay.tip.large']


def log(step, value):
    print('SUBMIT', step, json.dumps(value, ensure_ascii=False))


def main():
    app_id = app_record()
    import time
    waiting = [x for x in all_pages(f'/v1/reviewSubmissions?filter[app]={app_id}&filter[platform]=IOS&limit=20')
               if x['attributes'].get('state') == 'WAITING_FOR_REVIEW']
    for sub in waiting:
        api(f'/v1/reviewSubmissions/{sub["id"]}', {'data': {'type': 'reviewSubmissions', 'id': sub['id'],
            'attributes': {'canceled': True}}}, 'PATCH')
        log('canceled-previous', sub['id'])
    for _ in range(30):
        states = [v['attributes']['appStoreState'] for v in all_pages(f'/v1/apps/{app_id}/appStoreVersions?limit=20')]
        if not any(st in ('WAITING_FOR_REVIEW', 'IN_REVIEW') for st in states) and not [x for x in all_pages(
                f'/v1/reviewSubmissions?filter[app]={app_id}&filter[platform]=IOS&limit=20') if x['attributes'].get('state') in ('CANCELING', 'WAITING_FOR_REVIEW')]:
            break
        time.sleep(10)
    log('states-after-cancel', states)
    version = [v for v in all_pages(f'/v1/apps/{app_id}/appStoreVersions?limit=20')
               if v['attributes']['appStoreState'] in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED')][0]
    build = api(f'/v1/appStoreVersions/{version["id"]}/build').get('data') or {}
    log('version', {'version': version['attributes']['versionString'], 'build': build.get('attributes', {}).get('version'),
                    'build_short_version': None})
    detail = api(f'/v1/appStoreVersions/{version["id"]}/appStoreReviewDetail').get('data') or {}
    if detail:
        attachments = all_pages(f'/v1/appStoreReviewDetails/{detail["id"]}/appStoreReviewAttachments?limit=10')
        log('review-attachments', [a['attributes'].get('fileName') for a in attachments])
    # Pre-flight fixes reported by ASC: free app price + content rights (copied from Cozy Days' answer).
    cozy = api('/v1/apps?filter[bundleId]=com.laura.cozydays')['data']
    rights = (cozy[0]['attributes'].get('contentRightsDeclaration') if cozy else None) or 'DOES_NOT_USE_THIRD_PARTY_CONTENT'
    api(f'/v1/apps/{app_id}', {'data': {'type': 'apps', 'id': app_id, 'attributes': {'contentRightsDeclaration': rights}}}, 'PATCH')
    log('content-rights', rights)
    try:
        sched = api(f'/v1/apps/{app_id}/appPriceSchedule').get('data') or {}
        has_schedule = bool(sched) and bool(all_pages(f'/v1/appPriceSchedules/{sched["id"]}/manualPrices?limit=5'))
    except RuntimeError:
        has_schedule = False
    if not has_schedule:
        points = all_pages(f'/v1/apps/{app_id}/appPricePoints?filter[territory]=USA&limit=200')
        free = [p for p in points if float(p['attributes']['customerPrice']) == 0][0]
        api('/v1/appPriceSchedules', {'data': {'type': 'appPriceSchedules', 'relationships': {
            'app': {'data': {'type': 'apps', 'id': app_id}},
            'baseTerritory': {'data': {'type': 'territories', 'id': 'USA'}},
            'manualPrices': {'data': [{'type': 'appPrices', 'id': '${free}'}]}}},
            'included': [{'type': 'appPrices', 'id': '${free}', 'attributes': {'startDate': None}, 'relationships': {
                'appPricePoint': {'data': {'type': 'appPricePoints', 'id': free['id']}}}}]}, 'POST')
        log('price', 'free (USD 0) set')
    else:
        log('price', 'schedule exists')
    open_subs = [s for s in all_pages(f'/v1/reviewSubmissions?filter[app]={app_id}&filter[platform]=IOS&limit=20')
                 if s['attributes'].get('state') in ('READY_FOR_REVIEW',)]
    if open_subs:
        submission = open_subs[0]
    else:
        submission = api('/v1/reviewSubmissions', {'data': {'type': 'reviewSubmissions', 'attributes': {'platform': 'IOS'},
            'relationships': {'app': {'data': {'type': 'apps', 'id': app_id}}}}}, 'POST')['data']
    items = all_pages(f'/v1/reviewSubmissions/{submission["id"]}/items?limit=50')
    if not any((i.get('relationships', {}).get('appStoreVersion', {}).get('data') or {}).get('id') == version['id'] for i in items):
        try:
            api('/v1/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems', 'relationships': {
                'reviewSubmission': {'data': {'type': 'reviewSubmissions', 'id': submission['id']}},
                'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': version['id']}}}}}, 'POST')
        except RuntimeError as error:
            log('version-item-FAILED', str(error)[:4000])
            raise
    iap_failed = False
    for product_id in TIPS:
        rows = [r for r in all_pages(f'/v1/apps/{app_id}/inAppPurchasesV2?filter[productId]={product_id}&limit=50') if r['attributes']['productId'] == product_id]
        iap = rows[0]
        if iap['attributes'].get('state') == 'READY_TO_SUBMIT':
            try:
                api('/v1/inAppPurchaseSubmissions', {'data': {'type': 'inAppPurchaseSubmissions', 'relationships': {
                    'inAppPurchaseV2': {'data': {'type': 'inAppPurchases', 'id': iap['id']}}}}}, 'POST')
                log('iap-added', product_id)
            except RuntimeError as error:
                log('iap-add-FAILED', {product_id: str(error)[:2000]})
                iap_failed = True
        else:
            log('iap-state', {product_id: iap['attributes'].get('state')})
    log('submission-items', len(all_pages(f'/v1/reviewSubmissions/{submission["id"]}/items?limit=50')))
    if iap_failed:
        log('HOLD', 'tips not attached; submission left as draft for the web UI')
        return
    result = api(f'/v1/reviewSubmissions/{submission["id"]}', {'data': {'type': 'reviewSubmissions', 'id': submission['id'],
        'attributes': {'submitted': True}}}, 'PATCH')['data']['attributes']
    log('submitted', {'state': result.get('state'), 'submittedDate': result.get('submittedDate')})
    state = api(f'/v1/appStoreVersions/{version["id"]}')['data']['attributes']['appStoreState']
    log('version-state', state)


if __name__ == '__main__':
    main()
