"""Register ClueGrid's bundle ID or upload a signed IPA and link a TestFlight group."""
import argparse
import base64
import json
import os
from pathlib import Path
import subprocess
import time
from urllib.error import HTTPError
from urllib.parse import urlencode
from urllib.request import Request, urlopen

BUNDLE = "com.laura.cluegrid"
HOST = "https://api.appstoreconnect.apple.com"


def encode(raw):
    return base64.urlsafe_b64encode(raw).rstrip(b"=")


def jwt():
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric.ec import ECDSA
    from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature
    now = int(time.time())
    header = dict(alg="ES256", kid=os.environ["ASC_KEY_ID"], typ="JWT")
    claims = dict(iss=os.environ["ASC_ISSUER_ID"], iat=now, exp=now+900, aud="appstoreconnect-v1")
    data = b".".join(encode(json.dumps(v).encode()) for v in (header, claims))
    key = serialization.load_pem_private_key(Path(os.environ["ASC_KEY_PATH"]).read_bytes(), password=None)
    r, s = decode_dss_signature(key.sign(data, ECDSA(hashes.SHA256())))
    return (data+b"."+encode(r.to_bytes(32,"big")+s.to_bytes(32,"big"))).decode()


def request(method, path, body=None):
    if not path.startswith("/v1/"):
        raise ValueError("Invalid API path")
    req = Request(HOST+path, json.dumps(body).encode() if body else None,
                  headers={"Authorization":"Bearer "+jwt(),"Content-Type":"application/json"}, method=method)
    with urlopen(req, timeout=60) as response:
        return json.loads(response.read() or b"{}")


def pages(url):
    while url:
        page = request("GET",url)
        yield from page["data"]
        url = (page.get("links",{}).get("next") or "").removeprefix(HOST)


def query(path, **filters):
    return pages(path+"?"+urlencode({f"filter[{k}]":v for k,v in filters.items()}))


def register_bundle_id():
    def registered():
        for item in query("/v1/bundleIds", identifier=BUNDLE):
            attrs = item["attributes"]
            if attrs["identifier"] == BUNDLE and attrs["platform"] in ("IOS", "UNIVERSAL"):
                return True
        return False

    if registered():
        return "already registered"
    attributes = {"identifier": BUNDLE, "name": "ClueGrid", "platform": "IOS"}
    try:
        request("POST", "/v1/bundleIds", {"data": {"type": "bundleIds", "attributes": attributes}})
    except HTTPError as error:
        if error.code != 409 or not registered():
            raise
        return "already registered"
    return "registered"


def locate(group):
    app, = query("/v1/apps",bundleId=BUNDLE)
    groups = [g for g in query("/v1/betaGroups",app=app["id"]) if g["attributes"]["name"]==group]
    if len(groups)!=1:
        raise RuntimeError("Expected one existing TestFlight group named "+group)
    return app["id"], groups[0]["id"]


def build_for(app, number, version):
    builds = list(query("/v1/builds",app=app,version=number,**{"preReleaseVersion.version":version}))
    if not builds:
        return None
    if len(builds)!=1:
        raise RuntimeError("Ambiguous build")
    build = builds[0]
    if build["attributes"]["processingState"] in {"FAILED","INVALID"}:
        raise RuntimeError("Build processing failed")
    return build


def link_groups(build_id, group_ids):
    path = f"/v1/builds/{build_id}/relationships/betaGroups"
    ids = sorted(set(group_ids))
    if not ids:
        raise ValueError("Missing group")

    def member(group):
        builds = pages(f"/v1/betaGroups/{group}/relationships/builds")
        return any(build["id"] == build_id for build in builds)

    # Automatic Internal groups can already include this build without a POST.
    missing = [group for group in ids if not member(group)]
    if not missing:
        return "already linked"
    try:
        request("POST",path,{"data":[{"type":"betaGroups","id":g} for g in missing]})
    except HTTPError as error:
        if error.code not in (409, 422) or not all(member(g) for g in missing):
            raise
        return "already linked"
    return "linked"


def publish(ipa, number, version, group, attempts=60):
    app, gid = locate(group)
    build = build_for(app,number,version)
    if not build:
        subprocess.run(["xcrun","altool","--upload-app","-t","ios","-f",str(ipa),
                        "--apiKey",os.environ["ASC_KEY_ID"],"--apiIssuer",os.environ["ASC_ISSUER_ID"]],check=True)
    for _ in range(attempts):
        if build and build["attributes"]["processingState"]=="VALID":
            return link_groups(build["id"],[gid])
        time.sleep(30)
        build = build_for(app,number,version)
    if build and build["attributes"]["processingState"]=="VALID":
        return link_groups(build["id"],[gid])
    raise TimeoutError("Build is still processing. Retry with the same build number.")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--register", action="store_true")
    mode.add_argument("--ipa", type=Path)
    parser.add_argument("--build")
    parser.add_argument("--version", default="1.0.0")
    parser.add_argument("--group", default="Internal")
    args = parser.parse_args(argv)
    if args.register:
        print(BUNDLE, register_bundle_id())
    else:
        if not args.build:
            parser.error("--ipa requires --build")
        print(publish(args.ipa, args.build, args.version, args.group))


if __name__ == "__main__":
    main()
