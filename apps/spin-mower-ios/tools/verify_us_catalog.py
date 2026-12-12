"""Read the current US product types and prices used by the live iOS release."""
import datetime
import json
import os
import time
from urllib.request import Request, urlopen
from urllib.parse import urlencode
import jwt

now = int(time.time())
token = jwt.encode(
    {"iss": os.environ["ASC_ISSUER"], "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"},
    os.environ["ASC_KEY"], algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"]},
)

def get(path, params=None):
    url = "https://api.appstoreconnect.apple.com/v1/" + path
    if params:
        url += "?" + urlencode(params)
    with urlopen(Request(url, headers={"Authorization": "Bearer " + token}), timeout=30) as reply:
        return json.load(reply)

today = datetime.datetime.now(datetime.timezone.utc).date().isoformat()
products = []
for product in get("apps/6841904131/inAppPurchasesV2", {"limit": 200})["data"]:
    attrs = product["attributes"]
    if attrs["state"] != "APPROVED":
        continue
    for schedule in ["manualPrices", "automaticPrices"]:
        rows = get(f"inAppPurchasePriceSchedules/{product['id']}/{schedule}", {
            "filter[territory]": "USA", "include": "inAppPurchasePricePoint", "limit": 200})
        values = {i["id"]: i["attributes"]["customerPrice"] for i in rows.get("included", [])}
        current = [v for v in rows["data"]
                   if (v["attributes"].get("startDate") or "") <= today < (v["attributes"].get("endDate") or "9999")]
        if current:
            point = current[0]["relationships"]["inAppPurchasePricePoint"]["data"]["id"]
            products.append({"productId": attrs["productId"], "type": attrs["inAppPurchaseType"],
                             "priceUsd": values[point]})
            break
    else:
        raise ValueError("Missing US price for " + attrs["productId"])
assert len(products) == 14
with open("us-catalog.json", "w") as dest:
    json.dump(products, dest, indent=2)
