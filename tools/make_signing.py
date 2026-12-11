"""Makes the App Store signing files once, on Bill's PC, and stores them as GitHub secrets.

Apple's automatic signing in CI needs a registered iPhone, so the TestFlight workflow signs manually instead:
  1. An "Apple Distribution" certificate: a private key made here plus Apple's certificate for it, packed into a
     password-protected .p12 file. Saved to %USERPROFILE%/.keys and to secrets IOS_DIST_P12_B64 / IOS_DIST_P12_PASSWORD.
  2. An App Store provisioning profile for the app and one for the keyboard, tied to that certificate.
     Saved to secrets IOS_PROFILE_APP_B64 / IOS_PROFILE_KEYBOARD_B64.

Both last a year. To renew, run again with --renew (it makes a new certificate and new profiles).
Needs: PyJWT, cryptography, gh logged in. Run from the repo folder:
  python tools/make_signing.py
Nothing secret is printed.
"""
import base64, json, pathlib, secrets, subprocess, sys, time, urllib.error, urllib.request

import jwt
from cryptography import x509
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives.serialization import pkcs12
from cryptography.x509.oid import NameOID

KEY_ID, ISSUER = "3RBBVQKRVG", "c9053e4a-c97c-4493-bd43-52803492be88"
KEYS = pathlib.Path.home() / ".keys"
API = "https://api.appstoreconnect.apple.com/v1"
PROFILES = [("com.billroth.tapkeyboard", "Thumbprint App Store", "IOS_PROFILE_APP_B64"),
            ("com.billroth.tapkeyboard.keyboard", "Thumbprint Keyboard App Store", "IOS_PROFILE_KEYBOARD_B64")]
P12 = KEYS / "thumbprint-distribution.p12"
P12_PW = KEYS / "thumbprint-distribution.password.txt"
renew = "--renew" in sys.argv
api_key = (KEYS / f"AuthKey_{KEY_ID}.p8").read_text()


def call(method, path, body=None):
    token = jwt.encode({"iss": ISSUER, "iat": int(time.time()), "exp": int(time.time()) + 900, "aud": "appstoreconnect-v1"},
                       api_key, algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"})
    req = urllib.request.Request(API + path, method=method, data=json.dumps(body).encode() if body else None,
                                 headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b"{}")


def need(status, resp, ok, what):
    if status not in ok:
        sys.exit(f"Couldn't {what} (HTTP {status}): " + "; ".join(e.get("detail", "") for e in resp.get("errors", [])))
    return resp


def gh_secret(name, value: bytes):
    subprocess.run(["gh", "secret", "set", name], input=value, check=True, capture_output=True)
    print(f"stored secret {name}")


# 1. Distribution certificate (reuse the one on disk unless renewing).
if P12.exists() and not renew:
    pw = P12_PW.read_text().strip().encode()
    _, cert, _ = pkcs12.load_key_and_certificates(P12.read_bytes(), pw)
    serial = format(cert.serial_number, "X")
    resp = need(*call("GET", "/certificates?filter[certificateType]=DISTRIBUTION&limit=50"), (200,), "list certificates")
    cert_id = next((c["id"] for c in resp["data"] if c["attributes"]["serialNumber"].upper().lstrip("0") == serial.lstrip("0")), None)
    if not cert_id:
        sys.exit("The certificate in .keys isn't on the Apple account any more. Run with --renew.")
    print("using the existing distribution certificate")
else:
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    csr = (x509.CertificateSigningRequestBuilder()
           .subject_name(x509.Name([x509.NameAttribute(NameOID.COMMON_NAME, "Thumbprint distribution"),
                                    x509.NameAttribute(NameOID.COUNTRY_NAME, "US")]))
           .sign(key, hashes.SHA256()))
    csr_pem = csr.public_bytes(serialization.Encoding.PEM).decode()
    resp = need(*call("POST", "/certificates", {"data": {"type": "certificates", "attributes": {
        "certificateType": "DISTRIBUTION", "csrContent": csr_pem}}}), (201,), "create a distribution certificate")
    cert_id = resp["data"]["id"]
    cert = x509.load_der_x509_certificate(base64.b64decode(resp["data"]["attributes"]["certificateContent"]))
    pw = secrets.token_urlsafe(24).encode()
    # Older (3DES) encryption: the macOS keychain on the build machine can't always read the newer kind.
    enc = (serialization.PrivateFormat.PKCS12.encryption_builder().kdf_rounds(50000)
           .key_cert_algorithm(pkcs12.PBES.PBESv1SHA1And3KeyTripleDESCBC).hmac_hash(hashes.SHA1()).build(pw))
    KEYS.mkdir(exist_ok=True)
    P12.write_bytes(pkcs12.serialize_key_and_certificates(b"Thumbprint distribution", key, cert, None, enc))
    P12_PW.write_text(pw.decode())
    print("made a new distribution certificate, saved to", P12)
gh_secret("IOS_DIST_P12_B64", base64.b64encode(P12.read_bytes()))
gh_secret("IOS_DIST_P12_PASSWORD", P12_PW.read_text().strip().encode())

# 2. App Store provisioning profiles, one per bundle ID.
for ident, name, secret in PROFILES:
    resp = need(*call("GET", f"/bundleIds?filter[identifier]={ident}&limit=20"), (200,), f"find bundle ID {ident}")
    bid = next(d["id"] for d in resp["data"] if d["attributes"]["identifier"] == ident)
    resp = need(*call("GET", f"/profiles?filter[name]={urllib.request.quote(name)}&limit=20"), (200,), "list profiles")
    for p in resp["data"]:                    # replace any older profile with this name (e.g. tied to an old certificate)
        need(*call("DELETE", f"/profiles/{p['id']}"), (204,), f"remove old profile {name}")
    resp = need(*call("POST", "/profiles", {"data": {"type": "profiles", "attributes": {"name": name, "profileType": "IOS_APP_STORE"},
        "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bid}},
                          "certificates": {"data": [{"type": "certificates", "id": cert_id}]}}}}), (201,), f"create profile {name}")
    print(f"made profile '{name}' for {ident}")
    gh_secret(secret, resp["data"]["attributes"]["profileContent"].encode())
print("done")
