#!/usr/bin/env python3
"""Read-only: list the team's signing certificates (type, name, expiry). Prints no keys or serials."""
import json, sys, os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '../../lantern-bay/tools'))
from ios_testflight import all_pages  # same narrow ASC transport, keys only from the runner env

certs = all_pages('/v1/certificates?limit=200&fields[certificates]=certificateType,displayName,name,expirationDate,platform')
rows = [{k: c['attributes'].get(k) for k in ('certificateType', 'displayName', 'name', 'expirationDate', 'platform')} for c in certs]
print('CERTIFICATES', json.dumps(rows, ensure_ascii=False, indent=1))
devid = [r for r in rows if (r['certificateType'] or '').startswith('DEVELOPER_ID_APPLICATION')]
print('DEVELOPER_ID_APPLICATION_COUNT=' + str(len(devid)))
