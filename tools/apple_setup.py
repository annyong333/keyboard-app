"""One-time Apple setup, run by the "Apple setup" workflow with the App Store Connect API key.

1. Checks the key works.
2. Registers the app's and the keyboard's bundle IDs (the names Apple knows them by).
3. Looks for the app record in App Store Connect (that one has to be made on the website).
4. Once the app exists: makes an internal TestFlight group that gets every build, and adds you to it.

Safe to run again: it only creates what's missing. Prints a plain-English summary.
"""
import json, os, sys, time, urllib.request, urllib.error
import jwt  # PyJWT

APP_ID = "com.billroth.tapkeyboard"
BUNDLES = [(APP_ID, "Tap Keyboard"), (APP_ID + ".keyboard", "Tap Keyboard keyboard")]
API = "https://api.appstoreconnect.apple.com/v1"
key_id, issuer = os.environ["ASC_KEY_ID"].strip(), os.environ["ASC_ISSUER_ID"].strip()
private_key = open(os.environ["ASC_KEY_PATH"]).read()
tester = (os.environ.get("TESTER_EMAIL") or "").strip()
summary = []

def say(line):
    print(line); summary.append(line)

def call(method, path, body=None):
    token = jwt.encode({"iss": issuer, "iat": int(time.time()), "exp": int(time.time()) + 900, "aud": "appstoreconnect-v1"},
                       private_key, algorithm="ES256", headers={"kid": key_id, "typ": "JWT"})
    req = urllib.request.Request(API + path, method=method, data=json.dumps(body).encode() if body else None,
                                 headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b"{}")

def errors(resp):
    return "; ".join(e.get("detail") or e.get("title", "") for e in resp.get("errors", []))

status, resp = call("GET", "/apps?limit=1")
if status != 200:
    say(f"❌ The API key didn't work (HTTP {status}): {errors(resp)}")
    say("Check ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_P8_BASE64, and that the key has the Admin role.")
    sys.exit(1)
say("✅ The App Store Connect API key works.")

for ident, name in BUNDLES:
    status, resp = call("GET", f"/bundleIds?filter[identifier]={ident}&limit=20")
    if any(d["attributes"]["identifier"] == ident for d in resp.get("data", [])):
        say(f"✅ Bundle ID {ident} is registered.")
        continue
    status, resp = call("POST", "/bundleIds", {"data": {"type": "bundleIds", "attributes": {"identifier": ident, "name": name, "platform": "IOS"}}})
    say(f"✅ Registered bundle ID {ident}." if status == 201 else f"❌ Couldn't register {ident} (HTTP {status}): {errors(resp)}")

status, resp = call("GET", f"/apps?filter[bundleId]={APP_ID}")
apps = [a for a in resp.get("data", []) if a["attributes"]["bundleId"] == APP_ID]
if not apps:
    say(f"⏳ No app record yet. On appstoreconnect.apple.com → Apps → + → New App: platform iOS, any available name, "
        f"language English (U.S.), bundle ID {APP_ID}, SKU tapkeyboard, User Access: Full Access. Then run this again.")
    sys.exit(0)
app = apps[0]["id"]
say(f"✅ App record found: {apps[0]['attributes']['name']}.")

status, resp = call("GET", f"/apps/{app}/betaGroups?limit=50")
group = next((g for g in resp.get("data", []) if g["attributes"].get("isInternalGroup")), None)
if group:
    say(f"✅ Internal TestFlight group: {group['attributes']['name']}.")
else:
    status, resp = call("POST", "/betaGroups", {"data": {"type": "betaGroups",
        "attributes": {"name": "Me", "isInternalGroup": True, "hasAccessToAllBuilds": True},
        "relationships": {"app": {"data": {"type": "apps", "id": app}}}}})
    group = resp.get("data") if status == 201 else None
    say("✅ Made an internal TestFlight group \"Me\" that gets every build." if group else f"❌ Couldn't make the TestFlight group (HTTP {status}): {errors(resp)}")

if group and tester:
    status, resp = call("POST", "/betaTesters", {"data": {"type": "betaTesters", "attributes": {"email": tester},
        "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": group["id"]}]}}}})
    if status in (200, 201): say(f"✅ Added {tester} as a tester. TestFlight will email an invite once a build is ready.")
    elif status == 409: say(f"✅ {tester} is already a tester.")
    else: say(f"⚠️ Couldn't add {tester} (HTTP {status}): {errors(resp)}. You can add yourself in App Store Connect → TestFlight → the group → Testers.")

with open(os.environ.get("GITHUB_STEP_SUMMARY", os.devnull), "a", encoding="utf-8") as f:
    f.write("## Apple setup\n\n" + "\n".join("- " + s for s in summary) + "\n")
