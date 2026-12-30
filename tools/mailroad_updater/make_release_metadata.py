#!/usr/bin/env python3
"""Generate metadata only for the exact, signed universal MailRoad APK."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

PIN = "6e925fc6a2a2ffe8c18d6902eeb49fe9fece017ac239442ec4604aef858d6036"
PACKAGE = "com.example.mailroad"

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("apk", type=Path)
parser.add_argument("--build-tools", required=True, type=Path,
                    help="Android SDK build-tools/36.1.0")
args = parser.parse_args()
apk = args.apk.resolve(strict=True)
match = re.fullmatch(r"MailRoad-v([1-9][0-9]{0,5})\.0\.apk", apk.name)
if not match:
    parser.error("Expected MailRoad-v<versionCode>.0.apk")
code = int(match.group(1))
version = f"{code}.0"
size = apk.stat().st_size
if not 0 < size <= 512 * 1024 * 1024:
    parser.error("APK size outside the updater's bounds")
badging = subprocess.check_output([str(args.build_tools / "aapt2"), "dump", "badging", str(apk)],
                                  text=True)
pkg = re.search(r"^package: name='([^']+)' versionCode='([^']+)' versionName='([^']+)'", badging, re.M)
if not pkg or pkg.groups() != (PACKAGE, str(code), version):
    raise SystemExit("Wrong package/version; refusing update metadata")
verify = subprocess.check_output([str(args.build_tools / "apksigner"), "verify",
                                  "--verbose", "--print-certs", "--min-sdk-version", "24", str(apk)],
                                 text=True)
digests = re.findall(r"^Signer #\d+ certificate SHA-256 digest: ([a-fA-F0-9]{64})$", verify, re.M)
if len(digests) != 1 or digests[0].lower() != PIN:
    raise SystemExit("Wrong APK signing key or multiple signers")
if "Verified using v2 scheme (APK Signature Scheme v2): true" not in verify:
    raise SystemExit("APK must be verified with v2 signing scheme")
digest = hashlib.sha256()
with apk.open("rb") as stream:
    for block in iter(lambda: stream.read(1024 * 1024), b""):
        digest.update(block)
sha = digest.hexdigest()
metadata = {"schema": 1, "packageName": PACKAGE, "tag": f"v{version}",
            "versionName": version, "versionCode": code, "apk": apk.name,
            "size": size, "sha256": sha, "signerSha256": PIN}
meta_path = apk.with_suffix(".json")
meta_path.write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
apk.with_suffix(".sha256").write_text(f"{sha}  {apk.name}\n", encoding="ascii")
print(meta_path)
print(json.dumps(metadata, ensure_ascii=False))
