#!/usr/bin/env python3
"""
Read-only App Store Connect API status check (works on Windows/macOS/Linux).

Required environment variables (NEVER commit credentials or .p8 keys to git):
  ASC_ISSUER_ID         - UUID Issuer ID from App Store Connect > Users & Access > Integrations
  ASC_KEY_ID            - 10-char Key ID (e.g. AB12CD34EF)
  ASC_PRIVATE_KEY_PATH  - Absolute path to AuthKey_XXXX.p8 OUTSIDE the repository

Dependencies:
  pip install pyjwt cryptography requests
"""
import os
import sys
import time

BUNDLE_ID = "com.baigorpor.app"


def main() -> int:
    try:
        import jwt  # type: ignore
        import requests  # type: ignore
    except ImportError:
        print("Missing packages. Run: pip install pyjwt cryptography requests")
        return 1

    issuer_id = os.environ.get("ASC_ISSUER_ID", "").strip()
    key_id = os.environ.get("ASC_KEY_ID", "").strip()
    key_path = os.environ.get("ASC_PRIVATE_KEY_PATH", "").strip()

    if not issuer_id or not key_id or not key_path:
        print("Set ASC_ISSUER_ID, ASC_KEY_ID, and ASC_PRIVATE_KEY_PATH first.")
        return 1
    if not os.path.isfile(key_path):
        print(f"Private key file not found: {key_path}")
        return 1

    with open(key_path, "r", encoding="utf-8") as f:
        private_key = f.read()

    now = int(time.time())
    token = jwt.encode(
        {
            "iss": issuer_id,
            "iat": now,
            "exp": now + 1200,
            "aud": "appstoreconnect-v1",
        },
        private_key,
        algorithm="ES256",
        headers={"kid": key_id},
    )

    headers = {"Authorization": f"Bearer {token}"}
    base = "https://api.appstoreconnect.apple.com/v1"

    r = requests.get(f"{base}/apps", params={"filter[bundleId]": BUNDLE_ID}, headers=headers, timeout=20)
    r.raise_for_status()
    apps = r.json().get("data", [])
    if not apps:
        print(f"No app found with bundleId={BUNDLE_ID}. Create it in App Store Connect first.")
        return 0

    app = apps[0]
    app_id = app["id"]
    print(f"App: {app['attributes']['name']} | bundleId={BUNDLE_ID} | APPLE_ID={app_id}")

    br = requests.get(
        f"{base}/builds",
        params={"filter[app]": app_id, "limit": 5, "sort": "-uploadedDate"},
        headers=headers,
        timeout=20,
    )
    br.raise_for_status()
    builds = br.json().get("data", [])
    print(f"\nRecent Builds ({len(builds)}):")
    for b in builds:
        attr = b["attributes"]
        print(f"  - Build {attr.get('version')} | state={attr.get('processingState')} | uploaded={attr.get('uploadedDate')}")

    ir = requests.get(f"{base}/apps/{app_id}/inAppPurchasesV2", params={"limit": 20}, headers=headers, timeout=20)
    ir.raise_for_status()
    iaps = ir.json().get("data", [])
    print(f"\nIn-App Purchases ({len(iaps)}):")
    for iap in iaps:
        attr = iap["attributes"]
        print(f"  - {attr.get('productId')} | type={attr.get('inAppPurchaseType')} | state={attr.get('state')}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
