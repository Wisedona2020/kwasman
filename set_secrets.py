#!/usr/bin/env python3
"""Encrypt and upload GitHub Actions repo secrets.

GitHub's secrets API requires RSA-OAEP (SHA-1) encryption. The `rsa` library
only ships PKCS#1 v1.5, so OAEP is implemented here on top of encrypt_int.
"""
import base64
import hashlib
import json
import os
import subprocess
import sys

import rsa


def mgf1(seed: bytes, length: int) -> bytes:
    out = b""
    counter = 0
    while len(out) < length:
        out += hashlib.sha1(seed + counter.to_bytes(4, "big")).digest()
        counter += 1
    return out[:length]


def oaep_encrypt(message: bytes, pub: rsa.PublicKey) -> bytes:
    k = (pub.n.bit_length() + 7) // 8
    hlen = 20  # SHA-1
    if len(message) > k - 2 * hlen - 2:
        raise ValueError("message too long for RSA key size")

    lhash = hashlib.sha1(b"").digest()
    ps = b"\x00" * (k - len(message) - 2 * hlen - 2)
    db = lhash + ps + b"\x01" + message

    seed = os.urandom(hlen)
    db_mask = mgf1(seed, k - hlen - 1)
    masked_db = bytes(a ^ b for a, b in zip(db, db_mask))
    seed_mask = mgf1(masked_db, hlen)
    masked_seed = bytes(a ^ b for a, b in zip(seed, seed_mask))

    em = b"\x00" + masked_seed + masked_db
    return rsa.core.encrypt_int(
        int.from_bytes(em, "big"), pub.e, pub.n
    ).to_bytes(k, "big")


def api(token, url, method="GET", data=None):
    cmd = [
        "curl", "-s", "-X", method,
        "-H", f"Authorization: token {token}",
        "-H", "Accept: application/vnd.github+json",
        url,
    ]
    if data is not None:
        cmd += ["-d", json.dumps(data)]
    return subprocess.run(cmd, capture_output=True, text=True).stdout


def main():
    token, repo, secrets = sys.argv[1], sys.argv[2], json.loads(sys.argv[3])

    keyinfo = json.loads(
        api(token, f"https://api.github.com/repos/{repo}/actions/secrets/public-key")
    )
    key_id = keyinfo["key_id"]
    pem = (
        b"-----BEGIN PUBLIC KEY-----\n"
        + keyinfo["key"].encode()
        + b"\n-----END PUBLIC KEY-----\n"
    )
    pub = rsa.PublicKey.load_pkcs1_openssl_pem(pem)

    for name, value in secrets.items():
        enc = base64.b64encode(oaep_encrypt(value.encode(), pub)).decode()
        out = api(
            token,
            f"https://api.github.com/repos/{repo}/actions/secrets/{name}",
            "PUT",
            {"encrypted_value": enc, "key_id": key_id},
        )
        print(f"{name}: {'ok' if not out.strip() else out.strip()[:150]}")


if __name__ == "__main__":
    main()
