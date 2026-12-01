"""Verify the exact IPA before it is uploaded; outputs metadata only, no credentials."""
import hashlib
import json
import plistlib
import zipfile
from pathlib import Path

app=Path(__file__).resolve().parents[1]
ipas=list((app/'build/ipa').glob('*.ipa'))
assert len(ipas)==1, 'Expected exactly one IPA'
ipa=ipas[0]
with zipfile.ZipFile(ipa) as archive:
    info_paths=[n for n in archive.namelist() if n.startswith('Payload/') and n.count('/')==2 and n.endswith('.app/Info.plist')]
    assert len(info_paths)==1
    info=plistlib.loads(archive.read(info_paths[0]))
    assert info['CFBundleIdentifier']=='com.laura.lanternbay'
    assert info['CFBundleShortVersionString']=='1.0.0'
    assert info.get('ITSAppUsesNonExemptEncryption') is False
    assert tuple(int(part) for part in info['MinimumOSVersion'].split('.'))>=(15,0), 'StoreKit 2 needs iOS 15'
    executable=archive.read(info_paths[0].rsplit('/',1)[0]+'/'+info['CFBundleExecutable'])
    # Plugin singleton names are string literals in each plugin's init, so they survive symbol stripping.
    linked={name:(name.encode() in executable) for name in ('SharePlugin','IOSInAppPurchase','InappReviewPlugin')}
    assert all(linked.values()), 'Native plugin missing from executable: %s' % linked
    assert any(n.endswith('.pck') for n in archive.namelist()), 'Game pack missing'
    assert any(n.endswith('PrivacyInfo.xcprivacy') for n in archive.namelist()), 'Privacy manifest missing'
report={'bundle_id':info['CFBundleIdentifier'],'version':info['CFBundleShortVersionString'],
        'build':info['CFBundleVersion'],'minimum_ios':info['MinimumOSVersion'],
        'bytes':ipa.stat().st_size,'sha256':hashlib.sha256(ipa.read_bytes()).hexdigest(),
        'signed_ipa':'exported_by_xcode','physical_device_test':'not_run',
        'testflight_upload':'not_yet_run','native_plugins_linked':linked,
        'iap_sandbox_test':'not_run',
        'icon_source_sha256':hashlib.sha256((app/'assets/branding/lantern-bay-icon-v2.png').read_bytes()).hexdigest()}
(ipa.parent/'package-check.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps(report))
