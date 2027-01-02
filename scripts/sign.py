import base64, hashlib, json, os, pathlib, sys
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
key = Ed25519PrivateKey.from_private_bytes(base64.b64decode(os.environ["UPDATE_SIGNING_KEY"]))
enc = lambda b: base64.b64encode(b).decode("ascii")
if enc(key.public_key().public_bytes_raw()) != "82SuGcs15pIne7xPcTVZN/6Z9EwQmvBt2ZKIUkfLzs0=":
    raise ValueError("Chiave errata")
files = {}
for name in ["Percorsi-Windows-Setup.exe", "Percorsi-Android.apk", "Percorsi-Android.aab"]:
    data = pathlib.Path(name).read_bytes()
    files[name] = dict(size=len(data), sha256=hashlib.sha256(data).hexdigest())
payload = json.dumps(dict(repo="ildodoo05/percorsi-rimborsi-km", tag=sys.argv[1], files=files),sort_keys=True).encode()
pathlib.Path("update.json").write_text(json.dumps(dict(payload=enc(payload),signature=enc(key.sign(payload)))),encoding="utf-8")
