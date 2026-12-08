#!/usr/bin/env python3
"""Print the signing certificate of an .ipa (SHA-1 fingerprint and RSA public key) for the China ICP (APP 备案) form.

  sign_info.py <app.ipa>
"""
import hashlib, struct, sys, zipfile
from cryptography.hazmat.primitives.serialization import pkcs7, Encoding, PublicFormat

with zipfile.ZipFile(sys.argv[1]) as z:
    exe = next(n for n in z.namelist() if n.count("/") == 2 and n.startswith("Payload/") and n.endswith(".app/" + n.split("/")[1][:-4]))
    data = z.read(exe)

i = data.find(b"\xfa\xde\x0b\x01")                     # CMS signature blob inside the code-signature superblob
while i >= 0:
    length = struct.unpack(">I", data[i + 4:i + 8])[0]
    blob = data[i + 8:i + length]
    try:
        certs = pkcs7.load_der_pkcs7_certificates(blob)
        break
    except Exception:
        i = data.find(b"\xfa\xde\x0b\x01", i + 4)
else:
    sys.exit("no CMS signature found in " + exe)

for c in certs:
    der = c.public_bytes(Encoding.DER)
    pub = c.public_key()
    print("CERT", c.subject.rfc4514_string())
    print("  expires", c.not_valid_after_utc.isoformat())
    print("  SHA-1:", hashlib.sha1(der).hexdigest().upper())
    if hasattr(pub, "public_numbers"):
        print("  public key modulus (hex):", format(pub.public_numbers().n, "X"))
    print("  public key (PEM body):", "".join(pub.public_bytes(Encoding.PEM, PublicFormat.SubjectPublicKeyInfo).decode().splitlines()[1:-1]))
