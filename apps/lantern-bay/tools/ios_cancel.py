#!/usr/bin/env python3
"""Pull Lantern Bay out of the review queue (so the first tip IAPs can be attached on the version page)."""
import json, sys, time
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from ios_testflight import api, all_pages, app_record  # noqa: E402

app_id = app_record()
for sub in all_pages(f'/v1/reviewSubmissions?filter[app]={app_id}&filter[platform]=IOS&limit=20'):
    if sub['attributes'].get('state') == 'WAITING_FOR_REVIEW':
        api(f'/v1/reviewSubmissions/{sub["id"]}', {'data': {'type': 'reviewSubmissions', 'id': sub['id'], 'attributes': {'canceled': True}}}, 'PATCH')
        print('CANCEL', sub['id'], sub['attributes'].get('state'))
for _ in range(30):
    st = [v['attributes']['appStoreState'] for v in all_pages(f'/v1/apps/{app_id}/appStoreVersions?limit=20')]
    if 'WAITING_FOR_REVIEW' not in st:
        break
    time.sleep(10)
print('CANCEL states', json.dumps(st))
